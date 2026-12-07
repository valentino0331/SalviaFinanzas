import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/app_theme.dart';
import '../../expenses/application/gestor_gastos.dart';
import '../../expenses/application/gestor_suscripciones.dart';
import '../../expenses/presentation/expense_form.dart';
import '../../expenses/presentation/monthly_expenses_sheet.dart';
import '../../../core/formatters.dart';
import 'balance_card.dart';
import 'category_chart_card.dart';
import 'edit_income_sheet.dart';
import 'health_card.dart';
import 'quick_expense_bar.dart';
import 'recent_expenses_section.dart';


final userInitialsProvider = Provider<String>((ref) => 'MR');


class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(expenseSummaryProvider);
    final hasExpenses = ref.watch(gestorGastosProvider).valueOrNull?.isNotEmpty ?? false;

    return Scaffold(
      backgroundColor: AppColors.background,
      // Con gastos registrados aparece el botón flotante; sin gastos, el botón
      // vive dentro de la tarjeta "Tu jardín financiero".
      floatingActionButton: hasExpenses
          ? FloatingActionButton.extended(
              onPressed: () => showExpenseForm(context),
              backgroundColor: AppColors.actionGreen,
              foregroundColor: Colors.white,
              elevation: 2,
              icon: const Icon(Icons.add_rounded),
              label: Text('Registrar Gasto',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
            )
          : null,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.brandGreen,
          onRefresh: () async {
            await ref.read(gestorGastosProvider.notifier).cargar();
            await ref.read(suscripcionesProvider.notifier).procesarCobros();
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 90),
            children: [
              _Header(initials: ref.watch(userInitialsProvider)),
              const SizedBox(height: 18),
              BalanceCard(
                summary: summary,
                onEditIncome: () => showEditIncomeSheet(context),
              ),
              const SizedBox(height: 14),
              const HealthCard(),
              const SizedBox(height: 14),
              const _MonthlyExpensesCard(),
              const SizedBox(height: 14),
              CategoryChartCard(summary: summary),
              const SizedBox(height: 24),
              const QuickExpenseBar(),
              const RecentExpensesSection(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SALVIA',
              style: GoogleFonts.outfit(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.6,
                color: AppColors.brandGreen,
              ),
            ),
            Text(
              'Inicio',
              style: GoogleFonts.outfit(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
        Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: AppColors.brandGreen, shape: BoxShape.circle),
          child: Text(
            initials,
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ),
      ],
    );
  }
}

class _MonthlyExpensesCard extends ConsumerWidget {
  const _MonthlyExpensesCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cantidad = ref.watch(suscripcionesProvider).length;
    final total = ref.watch(totalMensualSuscripcionesProvider);

    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => showGastosMensuales(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.ringTrack,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.autorenew_rounded, color: AppColors.brandGreen),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Gastos mensuales',
                        style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w800)),
                    Text(
                      cantidad == 0
                          ? 'Suscripciones y planes que se cobran cada mes'
                          : '$cantidad ${cantidad == 1 ? 'plan' : 'planes'} · S/ ${formatMoney(total)} al mes',
                      style: GoogleFonts.outfit(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
