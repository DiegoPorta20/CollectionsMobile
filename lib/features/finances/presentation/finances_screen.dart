import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_only.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/icon_bubble.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/export/share_file.dart';
import '../domain/finances.dart';
import '../export/finances_excel.dart';
import 'finances_providers.dart';

/// "Cuentas": what is left each month (profit from loans + other income − expenses). docs/DISENO.md, 8b.
class FinancesScreen extends ConsumerStatefulWidget {
  const FinancesScreen({super.key});

  @override
  ConsumerState<FinancesScreen> createState() => _FinancesScreenState();
}

class _FinancesScreenState extends ConsumerState<FinancesScreen> {
  int? _year;

  /// Builds `Cuentas-<año>.xlsx` from the local data and opens the share sheet (docs/DISENO.md 8b).
  Future<void> _exportExcel(int year) async {
    final finances = ref.read(yearFinancesProvider(year)).value;
    final portfolio = ref.read(portfolioProvider).value;
    if (finances == null || portfolio == null) return;
    try {
      final bytes = buildFinancesExcel(finances: finances, movements: portfolio.data.movements, generatedOn: ref.read(todayProvider));
      await shareGeneratedFile(bytes, financesFileName(year), mimeType: xlsxMimeType);
    } catch (e) {
      if (mounted) showMessage(context, 'No se pudo generar el Excel: $e', error: true);
    }
  }
  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final currentYear = int.parse(today.substring(0, 4));
    final year = _year ?? currentYear;
    final finances = ref.watch(yearFinancesProvider(year));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cuentas'),
        actions: [
          IconButton(
            tooltip: 'Exportar Excel',
            icon: const Icon(Icons.file_download_rounded),
            onPressed: finances.hasValue ? () => _exportExcel(year) : null,
          ),
        ],
      ),
      body: finances.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: 'No se pudieron calcular las cuentas.\n$e'),
        data: (f) {
          // Current year: only up to the current month. Most recent first.
          final shown = year == currentYear ? f.months.where((m) => m.month.compareTo(monthOf(today)) <= 0) : f.months;
          final months = shown.toList().reversed.toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, 32),
            children: [
              _YearSelector(
                year: year,
                onPrevious: () => setState(() => _year = year - 1),
                onNext: year < currentYear ? () => setState(() => _year = year + 1) : null,
              ),
              const SizedBox(height: 8),
              FadeSlideIn(child: _YearCard(totals: f.totals)),
              const SectionTitle('Por mes'),
              if (months.isEmpty)
                const EmptyState(icon: Icons.calendar_month_rounded, tone: ChipTone.neutral, message: 'Este año aún no empieza.')
              else
                for (final (i, m) in months.indexed) ...[
                  if (i > 0) const SizedBox(height: 12),
                  FadeSlideIn(index: i + 1, child: _MonthCard(month: m)),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _YearSelector extends StatelessWidget {
  const _YearSelector({required this.year, required this.onPrevious, required this.onNext});
  final int year;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(tooltip: 'Año anterior', onPressed: onPrevious, icon: const Icon(Icons.chevron_left_rounded)),
        SizedBox(
          width: 88,
          child: Text('$year',
              textAlign: TextAlign.center, style: figureStyle(size: 20, weight: FontWeight.w700, color: context.palette.text)),
        ),
        IconButton(tooltip: 'Año siguiente', onPressed: onNext, icon: const Icon(Icons.chevron_right_rounded)),
      ],
    );
  }
}

class _YearCard extends StatelessWidget {
  const _YearCard({required this.totals});
  final FinanceSummary totals;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SectionCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('QUEDA EN EL AÑO', style: overlineStyle(context)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: MoneyText(totals.net, style: figureStyle(size: 32, weight: FontWeight.w800, color: totals.net < 0 ? p.danger : p.text)),
          ),
          const SizedBox(height: 10),
          FinanceBreakdownLine(summary: totals),
        ],
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({required this.month});
  final MonthFinances month;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = month.summary;
    return Card(
      child: InkWell(
        onTap: () => context.push('/mas/cuentas/${month.month}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(formatMonthNameTitle(month.month),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: p.text)),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          flex: 2,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: MoneyText(s.net,
                                style: figureStyle(size: 20, weight: FontWeight.w800, color: s.net < 0 ? p.danger : p.success)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    FinanceBreakdownLine(summary: s),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: p.textSecondary, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Ganancia S/ 4,638.00 · Ingresos S/ 500.00 · Gastos S/ 3,437.00"; wraps between items, never inside one.
class FinanceBreakdownLine extends StatelessWidget {
  const FinanceBreakdownLine({super.key, required this.summary});
  final FinanceSummary summary;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final items = [
      ('Ganancia', summary.interestEarned),
      ('Ingresos', summary.otherIncome),
      ('Gastos', summary.expenses),
    ];
    return Wrap(
      runSpacing: 2,
      children: [
        for (final (i, (label, cents)) in items.indexed)
          Text.rich(
            TextSpan(children: [
              TextSpan(text: '$label '),
              TextSpan(text: formatMoney(cents), style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
              if (i < items.length - 1) const TextSpan(text: '  ·  '),
            ]),
            style: TextStyle(color: p.textSecondary, fontSize: 12.5, fontFeatures: tabularFigures),
          ),
      ],
    );
  }
}
