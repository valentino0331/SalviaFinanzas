import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/expense_repository.dart';
import '../domain/expense.dart';
import '../domain/expense_category.dart';
import '../domain/expense_validators.dart';
import 'cuenta_actual.dart';
import 'gestor_ingresos.dart';

export 'gestor_ingresos.dart' show monthlyIncomeProvider;

final expenseRepositoryProvider = Provider<ExpenseRepository>(
  (ref) => LocalExpenseRepository(cuenta: ref.watch(cuentaActualProvider)),
);

final gestorGastosProvider =
    StateNotifierProvider<GestorGastos, AsyncValue<List<Expense>>>(
  (ref) => GestorGastos(ref.watch(expenseRepositoryProvider)),
);

class ExpenseSummary {
  const ExpenseSummary({
    required this.total,
    required this.byCategory,
    required this.income,
    this.previousTotal = 0,
  });

  final double total;
  final double previousTotal;
  final Map<ExpenseCategory, double> byCategory;
  final double income;

  double get balance => income - total;

  double? get changeVsPrevious {
    if (previousTotal <= 0) return null;
    return (total - previousTotal) / previousTotal * 100;
  }
  bool get isEmpty => total <= 0;

  double percentOf(ExpenseCategory category) =>
      total > 0 ? (byCategory[category] ?? 0) / total * 100 : 0;

  List<MapEntry<ExpenseCategory, double>> get sortedCategories {
    final list = byCategory.entries.toList();
    list.sort((a, b) => b.value.compareTo(a.value));
    return list;
  }
}

final expenseSummaryProvider = Provider<ExpenseSummary>((ref) {
  final expenses = ref.watch(gestorGastosProvider).valueOrNull ?? const [];
  final income = ref.watch(monthlyIncomeProvider);
  final now = DateTime.now();
  final previous = DateTime(now.year, now.month - 1, 1);

  final byCategory = <ExpenseCategory, double>{};
  var total = 0.0;
  var previousTotal = 0.0;
  for (final e in expenses) {
    if (e.date.year == previous.year && e.date.month == previous.month) {
      previousTotal += e.amount;
      continue;
    }
    if (e.date.year != now.year || e.date.month != now.month) continue;
    total += e.amount;
    byCategory[e.category] = (byCategory[e.category] ?? 0) + e.amount;
  }
  return ExpenseSummary(
    total: double.parse(total.toStringAsFixed(2)),
    byCategory: byCategory,
    income: income,
    previousTotal: double.parse(previousTotal.toStringAsFixed(2)),
  );
});

class GestorGastos extends StateNotifier<AsyncValue<List<Expense>>> {
  GestorGastos(this._repo) : super(const AsyncValue.loading()) {
    cargar();
  }

  final ExpenseRepository _repo;
  final Completer<void> _listo = Completer<void>();

  Future<void> get listo => _listo.future;

  Future<void> cargar() async {
    try {
      final lista = await _repo.obtenerTodos();
      if (!mounted) return;
      state = AsyncValue.data(lista);
    } catch (e, st) {
      if (!mounted) return;
      state = AsyncValue.error(e, st);
    } finally {
      if (!_listo.isCompleted) _listo.complete();
    }
  }

  Future<void> registrarCobroSuscripcion({
    required double monto,
    required String detalle,
    required DateTime fecha,
    required String suscripcionId,
  }) async {
    final nuevo = await _repo.insertar(
      amount: double.parse(monto.toStringAsFixed(2)),
      category: ExpenseCategory.ocio,
      detail: detalle.trim(),
      date: fecha,
      subscriptionId: suscripcionId,
    );
    if (!mounted) return;
    final actuales = state.valueOrNull ?? const <Expense>[];
    final lista = [nuevo, ...actuales]..sort((a, b) => b.date.compareTo(a.date));
    state = AsyncValue.data(lista);
  }

  Future<Expense> agregarGasto({
    required double monto,
    required ExpenseCategory categoria,
    String detalle = '',
  }) async {
    final error = ExpenseValidators.validateExpense(
      amount: monto,
      category: categoria,
      detail: detalle,
    );
    if (error != null) throw ExpenseValidationException(error);

    final nuevo = await _repo.insertar(
      amount: double.parse(monto.toStringAsFixed(2)),
      category: categoria,
      detail: detalle.trim(),
      date: DateTime.now(),
    );

    final actuales = state.valueOrNull ?? const <Expense>[];
    final lista = [nuevo, ...actuales]..sort((a, b) => b.date.compareTo(a.date));
    state = AsyncValue.data(lista);
    return nuevo;
  }

  Future<Expense> editarGasto({
    required int idGasto,
    required double monto,
    required ExpenseCategory categoria,
    String detalle = '',
  }) async {
    final error = ExpenseValidators.validateExpense(
      amount: monto,
      category: categoria,
      detail: detalle,
    );
    if (error != null) throw ExpenseValidationException(error);

    final actuales = state.valueOrNull ?? const <Expense>[];
    if (!actuales.any((e) => e.id == idGasto)) {
      throw ExpenseValidationException('El gasto ya no existe');
    }

    final editado = await _repo.actualizar(
      id: idGasto,
      amount: double.parse(monto.toStringAsFixed(2)),
      category: categoria,
      detail: detalle.trim(),
    );

    final lista = [
      for (final e in actuales)
        if (e.id == idGasto) editado else e,
    ]..sort((a, b) => b.date.compareTo(a.date));
    state = AsyncValue.data(lista);
    return editado;
  }

  Future<void> eliminarGasto(int idGasto) async {
    final actuales = state.valueOrNull ?? const <Expense>[];
    if (!actuales.any((e) => e.id == idGasto)) return;
    final respaldo = List<Expense>.of(actuales);
    state = AsyncValue.data(actuales.where((e) => e.id != idGasto).toList());

    try {
      await _repo.eliminarPorId(idGasto);
    } catch (_) {
      if (mounted) state = AsyncValue.data(respaldo);
      rethrow;
    }
  }
}
