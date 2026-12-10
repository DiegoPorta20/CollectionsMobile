import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/sync/sync_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_only.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/hero_card.dart';
import '../../../core/widgets/icon_bubble.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/page_header.dart';
import '../../../core/widgets/stat_card.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/sync_indicator.dart';
import '../domain/dashboard.dart';
import 'dashboard_providers.dart';
import 'monthly_chart.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(dashboardProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => ref.read(syncControllerProvider.notifier).sync(),
          child: dashboard.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(message: 'No se pudo calcular el panel.\n$e'),
            data: (d) => ListView(
              padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, 104),
              children: [
                const _Header(),
                const FadeSlideIn(child: _DueTodayHero()),
                const SectionTitle('Resumen'),
                const _PeriodSelector(),
                const SizedBox(height: 12),
                FadeSlideIn(index: 1, child: _KpiGrid(period: d.period, portfolio: d.portfolio)),
                const SizedBox(height: 12),
                FadeSlideIn(index: 2, child: _NetCard(period: d.period)),
                if (d.period.lateFeesCollected > 0) _LateFeeNote(cents: d.period.lateFeesCollected),
                const SectionTitle('Últimos 12 meses'),
                FadeSlideIn(index: 3, child: MonthlyChart(months: d.monthly)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final now = ref.watch(clockProvider).now().toLocal();
    return PageHeader(
      overline: formatDateLong(today),
      title: greetingFor(now),
      bottom: const SyncIndicator(),
    );
  }
}

class _DueTodayHero extends ConsumerWidget {
  const _DueTodayHero();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final items = ref.watch(dueTodayProvider).value ?? const [];
    final total = items.fold<int>(0, (sum, i) => sum + i.amountDue);
    final count = items.length;
    final overdue = items.where((i) => i.isOverdue).length;
    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('POR COBRAR HOY', style: overlineStyle(context, color: p.onHeroSecondary))),
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(color: Color(0x2EFFFFFF), shape: BoxShape.circle),
                child: const Icon(Icons.today_rounded, size: 18, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: MoneyText(total, style: figureStyle(size: 38, weight: FontWeight.w800, color: p.onHero)),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: HeroPill(
                    icon: count == 0 ? Icons.check_circle_rounded : Icons.receipt_long_rounded,
                    child: Text(
                      count == 0
                          ? 'Nada por cobrar hoy'
                          : '$count ${count == 1 ? 'cuota' : 'cuotas'}'
                              '${overdue > 0 ? ' · $overdue ${overdue == 1 ? 'vencida' : 'vencidas'}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.primary,
                  padding: const EdgeInsets.only(left: 18, right: 12),
                ),
                onPressed: () => context.go('/cobrar'),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [Text('Ir a cobrar'), SizedBox(width: 4), Icon(Icons.arrow_forward_rounded, size: 18)],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PeriodSelector extends ConsumerWidget {
  const _PeriodSelector();

  static const _labels = {
    PeriodPreset.thisMonth: 'Este mes',
    PeriodPreset.lastMonth: 'Mes anterior',
    PeriodPreset.thisYear: 'Este año',
    PeriodPreset.custom: 'Personalizado',
  };

  Future<void> _select(BuildContext context, WidgetRef ref, PeriodPreset preset, DateRange range) async {
    if (preset != PeriodPreset.custom) {
      ref.read(periodProvider.notifier).select(preset);
      return;
    }
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(start: toUtcDate(range.from), end: toUtcDate(range.to)),
      helpText: 'Elige el periodo',
      saveText: 'Aplicar',
    );
    if (picked != null) {
      ref.read(periodProvider.notifier).custom(DateRange(dateOnlyOf(picked.start), dateOnlyOf(picked.end)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selection = ref.watch(periodProvider);
    final range = ref.watch(dashboardRangeProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (final preset in PeriodPreset.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: preset == PeriodPreset.custom ? const Icon(Icons.date_range_rounded, size: 16) : null,
                    label: Text(_labels[preset]!),
                    selected: selection.preset == preset,
                    onSelected: (_) => _select(context, ref, preset, range),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4, top: 6),
          child: Text('${formatDate(range.from)} – ${formatDate(range.to)}',
              style: TextStyle(color: context.palette.textSecondary, fontSize: 12.5, fontFeatures: tabularFigures)),
        ),
      ],
    );
  }
}

/// Ganancia · Inversión · Cobrado · Por cobrar (docs/DISENO.md, screen 2). Cobrado = capital devuelto + ganancia.
class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.period, required this.portfolio});
  final PeriodSummary period;
  final PortfolioSummary portfolio;

  @override
  Widget build(BuildContext context) {
    final hasOverdue = portfolio.overdue > 0;
    return Column(
      children: [
        EqualHeightRow(children: [
          StatCard(
            icon: Icons.trending_up_rounded,
            tone: ChipTone.success,
            label: 'Ganancia',
            amount: period.interestEarned,
            caption: 'Interés cobrado',
          ),
          StatCard(
            icon: Icons.north_east_rounded,
            tone: ChipTone.warning,
            label: 'Inversión',
            amount: period.lent,
            caption: '${period.newLoans} ${period.newLoans == 1 ? 'préstamo' : 'préstamos'}',
          ),
        ]),
        const SizedBox(height: 12),
        EqualHeightRow(children: [
          StatCard(
            icon: Icons.south_west_rounded,
            label: 'Cobrado',
            amount: period.collected,
            caption: 'Capital devuelto + ganancia',
          ),
          StatCard(
            icon: Icons.account_balance_wallet_rounded,
            tone: hasOverdue ? ChipTone.danger : ChipTone.neutral,
            label: 'Por cobrar',
            amount: portfolio.receivable,
            caption: hasOverdue ? 'Vencido ${formatMoney(portfolio.overdue)}' : 'Nada vencido',
            captionColor: hasOverdue ? context.palette.danger : null,
          ),
        ]),
      ],
    );
  }
}

/// "Queda" of the period (Ganancia + otros ingresos − gastos); opens Cuentas.
class _NetCard extends StatelessWidget {
  const _NetCard({required this.period});
  final PeriodSummary period;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Card(
      child: InkWell(
        onTap: () => context.push('/mas/cuentas'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
          child: Row(
            children: [
              IconBubble(icon: Icons.savings_rounded, tone: period.net < 0 ? ChipTone.danger : ChipTone.primary, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Queda en el periodo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.textSecondary, fontSize: 13, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: MoneyText(period.net,
                          style: figureStyle(size: 22, weight: FontWeight.w800, color: period.net < 0 ? p.danger : p.text)),
                    ),
                    const SizedBox(height: 2),
                    Text('Ganancia + ingresos − gastos',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.textSecondary, fontSize: 12)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.textSecondary, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _LateFeeNote extends StatelessWidget {
  const _LateFeeNote({required this.cents});
  final int cents;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 16, color: p.textSecondary),
          const SizedBox(width: 6),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'Mora cobrada: '),
                TextSpan(text: formatMoney(cents), style: TextStyle(fontWeight: FontWeight.w600, color: p.text, fontFeatures: tabularFigures)),
                const TextSpan(text: ' · no se suma a la ganancia'),
              ]),
              style: TextStyle(color: p.textSecondary, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
