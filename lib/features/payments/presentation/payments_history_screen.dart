import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_only.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_chip.dart';
import '../../dashboard/domain/dashboard.dart';
import '../domain/payment_history.dart';

class PaymentsHistoryScreen extends ConsumerStatefulWidget {
  const PaymentsHistoryScreen({super.key});

  @override
  ConsumerState<PaymentsHistoryScreen> createState() => _PaymentsHistoryScreenState();
}

class _PaymentsHistoryScreenState extends ConsumerState<PaymentsHistoryScreen> {
  late DateRange _range;

  @override
  void initState() {
    super.initState();
    _range = rangeFor(PeriodPreset.thisMonth, ref.read(todayProvider));
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(start: toUtcDate(_range.from), end: toUtcDate(_range.to)),
      helpText: 'Filtrar por fechas',
      saveText: 'Aplicar',
    );
    if (picked != null) setState(() => _range = DateRange(dateOnlyOf(picked.start), dateOnlyOf(picked.end)));
  }

  @override
  Widget build(BuildContext context) {
    final portfolio = ref.watch(portfolioProvider);
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(title: const Text('Pagos')),
      body: portfolio.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: '$e'),
        data: (data) {
          final items = buildPaymentHistory(data, _range);
          final total = items.fold<int>(0, (s, i) => s + i.breakdown.payment.amount);
          final interest = items.fold<int>(0, (s, i) => s + i.breakdown.interestPart);
          final fees = items.fold<int>(0, (s, i) => s + i.breakdown.payment.lateFee);
          return ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.page, 4, AppSpace.page, 32),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _pickRange,
                  icon: const Icon(Icons.date_range_rounded, size: 18),
                  label: Text('${formatDate(_range.from)} – ${formatDate(_range.to)}',
                      style: const TextStyle(fontFeatures: tabularFigures)),
                ),
              ),
              const SizedBox(height: 12),
              SectionCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('COBRADO', style: overlineStyle(context)),
                    const SizedBox(height: 4),
                    MoneyText(total, style: figureStyle(size: 30, weight: FontWeight.w800, color: p.text)),
                    const SizedBox(height: 12),
                    const Divider(),
                    const SizedBox(height: 4),
                    InfoRow(icon: Icons.trending_up_rounded, label: 'Interés (ganancia)', value: MoneyText(interest)),
                    InfoRow(icon: Icons.add_card_rounded, label: 'Mora (no contable)', value: MoneyText(fees)),
                  ],
                ),
              ),
              SectionTitle('Movimientos', count: items.length),
              if (items.isEmpty)
                const EmptyState(
                  icon: Icons.receipt_long_rounded,
                  tone: ChipTone.neutral,
                  title: 'Sin pagos',
                  message: 'No hay pagos en estas fechas.\nCambia el filtro para ver otros.',
                )
              else
                SectionCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      for (final (i, item) in items.indexed) ...[
                        if (i > 0) const RowDivider(),
                        _PaymentTile(item: item),
                      ],
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({required this.item});
  final PaymentHistoryItem item;

  @override
  Widget build(BuildContext context) {
    final pay = item.breakdown.payment;
    final palette = context.palette;
    return ListRow(
      onTap: () => context.push('/prestamos/${pay.loanId}'),
      leading: ClientAvatar(name: item.clientName, size: 40),
      title: Text(item.clientName),
      subtitle: Text(
        [formatDateShort(pay.paidAt), 'interés ${formatMoney(item.breakdown.interestPart)}', if (pay.note != null) pay.note!].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          MoneyText(pay.amount, style: figureStyle(size: 15, weight: FontWeight.w700, color: palette.success)),
          if (pay.lateFee > 0) ...[
            const SizedBox(height: 4),
            StatusChip(label: 'mora ${formatMoney(pay.lateFee)}', tone: ChipTone.warning),
          ],
        ],
      ),
    );
  }
}
