import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/sync/sync_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_only.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/contact_actions.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/page_header.dart';
import '../../../core/widgets/segmented_control.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/sync_indicator.dart';
import '../../payments/presentation/register_payment_sheet.dart';
import '../domain/agenda.dart';

enum AgendaTab { today, week }

final agendaProvider = Provider.family<AsyncValue<List<AgendaItem>>, AgendaTab>((ref, tab) {
  return ref.watch(portfolioProvider).whenData((p) {
    final until = tab == AgendaTab.today ? p.today : endOfWeek(p.today);
    return buildAgenda(p.views, p.today, until);
  });
});

class AgendaScreen extends ConsumerStatefulWidget {
  const AgendaScreen({super.key});

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen> {
  AgendaTab _tab = AgendaTab.today;

  @override
  Widget build(BuildContext context) {
    final agenda = ref.watch(agendaProvider(_tab));
    final today = ref.watch(todayProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => ref.read(syncControllerProvider.notifier).sync(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, 104),
            children: [
              const PageHeader(title: 'Cobrar', bottom: SyncIndicator()),
              SegmentedControl<AgendaTab>(
                segments: const [Segment(AgendaTab.today, 'Hoy'), Segment(AgendaTab.week, 'Esta semana')],
                selected: _tab,
                onChanged: (t) => setState(() => _tab = t),
              ),
              const SizedBox(height: 16),
              AnimatedSwitcher(
                duration: context.reduceMotion ? Duration.zero : AppMotion.normal,
                switchInCurve: AppMotion.curve,
                child: KeyedSubtree(
                  key: ValueKey(_tab),
                  child: agenda.when(
                    loading: () => const SizedBox(height: 420, child: LoadingView()),
                    error: (e, _) => ErrorView(message: '$e'),
                    data: (items) => items.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.only(top: 48),
                            child: EmptyState(
                              icon: Icons.task_alt_rounded,
                              tone: ChipTone.success,
                              title: 'Todo al día',
                              message: _tab == AgendaTab.today
                                  ? 'No hay cuotas por cobrar hoy.\nLas cuotas vencidas también aparecen aquí.'
                                  : 'No hay cuotas por cobrar esta semana.',
                              actionLabel: 'Ver clientes',
                              onAction: () => context.go('/clientes'),
                            ),
                          )
                        : _AgendaContent(items: items, today: today),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AgendaContent extends StatelessWidget {
  const _AgendaContent({required this.items, required this.today});
  final List<AgendaItem> items;
  final DateOnly today;

  @override
  Widget build(BuildContext context) {
    final total = items.fold<int>(0, (sum, i) => sum + i.amountDue);
    final overdue = items.where((i) => i.isOverdue).toList();
    final dueToday = items.where((i) => i.dueDate == today).toList();
    final later = items.where((i) => i.dueDate.compareTo(today) > 0).toList();
    var index = 0;
    Iterable<Widget> tiles(List<AgendaItem> list) => list.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: FadeSlideIn(index: index++, child: _AgendaTile(item: item, today: today)),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TotalHeader(total: total, count: items.length, overdue: overdue.length),
        if (overdue.isNotEmpty) ...[
          SectionTitle('Vencidas', count: overdue.length),
          ...tiles(overdue),
        ],
        if (dueToday.isNotEmpty) ...[
          SectionTitle('Hoy', count: dueToday.length),
          ...tiles(dueToday),
        ],
        if (later.isNotEmpty) ...[
          SectionTitle('Próximos días', count: later.length),
          ...tiles(later),
        ],
      ],
    );
  }
}

class _TotalHeader extends StatelessWidget {
  const _TotalHeader({required this.total, required this.count, required this.overdue});
  final int total;
  final int count;
  final int overdue;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SectionCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('TOTAL A COBRAR', style: overlineStyle(context)),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: MoneyText(total, style: figureStyle(size: 30, weight: FontWeight.w800, color: p.text)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StatusChip(label: '$count ${count == 1 ? 'cuota' : 'cuotas'}', tone: ChipTone.primary, icon: Icons.receipt_long_rounded),
              if (overdue > 0) ...[
                const SizedBox(height: 6),
                StatusChip(label: '$overdue ${overdue == 1 ? 'vencida' : 'vencidas'}', tone: ChipTone.danger, icon: Icons.schedule_rounded),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _AgendaTile extends StatelessWidget {
  const _AgendaTile({required this.item, required this.today});
  final AgendaItem item;
  final DateOnly today;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isToday = item.dueDate == today;
    final (whenText, whenColor) = item.isOverdue
        ? (formatRelativeDays(item.dueDate, today), p.danger)
        : isToday
            ? ('vence hoy', p.warning)
            : (formatDateShort(item.dueDate), p.textSecondary);
    final hasPhone = item.phone != null && item.phone!.trim().isNotEmpty;
    return Card(
      child: InkWell(
        onTap: () => context.push('/prestamos/${item.loanId}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            children: [
              Row(
                children: [
                  ClientAvatar(name: item.clientName),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.clientName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: p.text)),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text('Cuota ${item.installmentNumber} de ${item.installmentsCount}',
                                style: TextStyle(color: p.textSecondary, fontSize: 13)),
                            Text(' · ', style: TextStyle(color: p.textSecondary, fontSize: 13)),
                            Flexible(
                              child: Text(whenText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: whenColor, fontSize: 13, fontWeight: FontWeight.w600)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  MoneyText(
                    item.amountDue,
                    style: figureStyle(size: 18, weight: FontWeight.w800, color: item.isOverdue ? p.danger : p.text),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (hasPhone)
                    Transform.translate(
                      offset: const Offset(-6, 0),
                      child: ContactActions(
                        phone: item.phone!,
                        whatsAppMessage: 'Hola ${item.clientName}, te recuerdo tu cuota ${item.installmentNumber} '
                            'de ${formatMoney(item.amountDue)}.',
                      ),
                    ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(96, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                    ),
                    onPressed: () => showRegisterPaymentSheet(context, loanId: item.loanId, suggestedAmount: item.amountDue),
                    child: const Text('Cobrar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
