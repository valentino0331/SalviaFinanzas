import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../advisor/domain/financial_health_engine.dart';
import '../../expenses/application/gestor_gastos.dart';

class AdvisorHealth {
  const AdvisorHealth({
    required this.score,
    required this.status,
    required this.tip,
  });

  final int score;
  final String status;
  final String tip;

  Color get color {
    switch (status) {
      case 'Excelente':
        return const Color(0xFF2DB84D);
      case 'Moderado':
        return const Color(0xFFE3A857);
      default:
        return const Color(0xFFD94841);
    }
  }
}

final advisorHealthProvider = Provider<AdvisorHealth>((ref) {
  final expenses = ref.watch(gestorGastosProvider).valueOrNull ?? const [];
  final income = ref.watch(monthlyIncomeProvider);
  final missions = ref.watch(savingsProvider).valueOrNull ?? const <dynamic>[];

  final report = FinancialHealthEngine.calculate(
    monthlyIncome: income,
    expenses: expenses.map((e) => e.toMap()).toList(),
    savingsMissions: missions,
  );

  return AdvisorHealth(
    score: report.score,
    status: report.status.label,
    tip: report.tips.first,
  );
});
