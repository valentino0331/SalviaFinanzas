import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/suscripcion.dart';
import 'cuenta_actual.dart';
import 'gestor_gastos.dart';

final suscripcionesProvider =
    StateNotifierProvider<GestorSuscripciones, List<Suscripcion>>((ref) {
  return GestorSuscripciones(ref, cuenta: ref.watch(cuentaActualProvider));
});

final totalMensualSuscripcionesProvider = Provider<double>((ref) {
  return ref.watch(suscripcionesProvider).fold<double>(0, (s, e) => s + e.monto);
});

class GestorSuscripciones extends StateNotifier<List<Suscripcion>> {
  GestorSuscripciones(this._ref, {String cuenta = 'local'})
      : _storageKey = 'salvia_subscriptions_v1_$cuenta',
        super(const <Suscripcion>[]) {
    _cargar();
  }

  final Ref _ref;
  final String _storageKey;
  bool _procesando = false;

  static int indiceMes(DateTime fecha) => fecha.year * 12 + fecha.month - 1;

  static DateTime fechaCobro(int indice, int dia) {
    final anio = indice ~/ 12;
    final mes = indice % 12 + 1;
    final ultimoDia = DateTime(anio, mes + 1, 0).day;
    return DateTime(anio, mes, dia > ultimoDia ? ultimoDia : dia, 12);
  }

  Future<void> _cargar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final lista = (jsonDecode(raw) as List)
            .map((e) => Suscripcion.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList();
        if (!mounted) return;
        state = lista;
      }
    } catch (_) {
      if (!mounted) return;
      state = const <Suscripcion>[];
    }
    await procesarCobros();
  }

  Future<void> _guardar() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(state.map((s) => s.toMap()).toList()),
    );
  }

  Future<void> crear({
    required String app,
    required String plan,
    required double monto,
    required int dia,
    required int colorValue,
  }) async {
    final ahora = DateTime.now();
    final nueva = Suscripcion(
      id: ahora.microsecondsSinceEpoch.toString(),
      app: app.trim(),
      plan: plan.trim(),
      monto: double.parse(monto.toStringAsFixed(2)),
      dia: dia,
      ultimoMes: indiceMes(ahora) - 1,
      colorValue: colorValue,
    );
    state = [...state, nueva];
    await _guardar();
    await procesarCobros();
  }

  Future<void> cancelar(String id) async {
    state = state.where((s) => s.id != id).toList();
    await _guardar();
  }

  Future<void> procesarCobros() async {
    if (_procesando || !mounted || state.isEmpty) return;
    _procesando = true;
    try {
      final gestor = _ref.read(gestorGastosProvider.notifier);
      await gestor.listo;
      if (!mounted) return;
      final ahora = DateTime.now();
      final mesActual = indiceMes(ahora);
      final existentes = _ref.read(gestorGastosProvider).valueOrNull ?? const [];
      final yaCobrados = <String>{
        for (final e in existentes)
          if (e.subscriptionId != null)
            '${e.subscriptionId}-${indiceMes(e.date)}',
      };
      var cambio = false;
      final actualizadas = <Suscripcion>[];
      for (final s in state) {
        var ultimo = s.ultimoMes;
        for (var m = s.ultimoMes + 1; m <= mesActual; m++) {
          final fecha = fechaCobro(m, s.dia);
          if (fecha.isAfter(ahora)) break;
          if (!yaCobrados.contains('${s.id}-$m')) {
            await gestor.registrarCobroSuscripcion(
              monto: s.monto,
              detalle: s.detalle,
              fecha: fecha,
              suscripcionId: s.id,
            );
          }
          ultimo = m;
          cambio = true;
        }
        actualizadas.add(ultimo == s.ultimoMes ? s : s.conUltimoMes(ultimo));
      }
      if (cambio && mounted) {
        state = actualizadas;
        await _guardar();
      }
    } catch (_) {
    } finally {
      _procesando = false;
    }
  }
}
