import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/di/providers.dart';
import '../../../core/errors.dart';
import '../../../core/sync/sync_controller.dart';
import '../../../core/sync/sync_merge.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/icon_bubble.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/progress_bar.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_chip.dart';
import '../../payments/domain/payment.dart';
import '../../payments/presentation/register_payment_sheet.dart';
import '../cartilla/cartilla_sheet.dart';
import '../domain/loan.dart';
import '../domain/loan_ledger.dart';
import '../domain/loan_use_cases.dart';
import '../domain/portfolio.dart';

class LoanDetailScreen extends ConsumerWidget {
  const LoanDetailScreen({super.key, required this.loanId});
  final String loanId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final portfolio = ref.watch(portfolioProvider);
    return portfolio.when(
      loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
      error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(message: '$e')),
      data: (p) {
        final view = p.loan(loanId);
        if (view == null) return Scaffold(appBar: AppBar(), body: const ErrorView(message: 'Este préstamo ya no existe.'));
        final paid = view.ledger.status == LoanStatus.paid;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Préstamo'),
            // More actions (e.g. export) go before the overflow menu.
            actions: [
              IconButton(
                tooltip: 'Cartilla',
                icon: const Icon(Icons.print_rounded),
                onPressed: () => showCartillaSheet(context, view: view, client: p.client(view.loan.clientId)),
              ),
              _LoanMenu(view: view),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.page, 4, AppSpace.page, 24),
            children: [
              FadeSlideIn(child: _Header(view: view)),
              const SectionTitle('Datos'),
              FadeSlideIn(index: 1, child: _Terms(loan: view.loan, onEditLateFee: () => _editLateFee(context, ref, view.loan))),
              SectionTitle('Cronograma', count: view.ledger.installments.length),
              FadeSlideIn(index: 2, child: _Schedule(installments: view.ledger.installments)),
              SectionTitle('Pagos (${view.ledger.payments.length})'),
              _Payments(view: view),
            ],
          ),
          bottomNavigationBar: paid
              ? null
              : DecoratedBox(
                  decoration: BoxDecoration(
                    color: context.palette.surface,
                    border: Border(top: BorderSide(color: context.palette.border)),
                  ),
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        onPressed: () => showRegisterPaymentSheet(context, loanId: loanId),
                        icon: const Icon(Icons.payments_rounded),
                        label: const Text('Registrar pago'),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _LoanMenu extends ConsumerWidget {
  const _LoanMenu({required this.view});
  final LoanView view;

  Future<void> _editNotes(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(text: view.loan.notes ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Notas del préstamo'),
        content: TextField(controller: controller, maxLength: 2000, minLines: 2, maxLines: 6, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Guardar')),
        ],
      ),
    );
    controller.dispose();
    if (result == null) return;
    await ref.read(loanUseCasesProvider).updateNotes(view.loan.id, result);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    if (view.ledger.payments.isNotEmpty || view.ledger.rejectedPayments.isNotEmpty) {
      showMessage(context, 'El préstamo tiene pagos registrados. Elimina los pagos primero.', error: true);
      return;
    }
    final ok = await confirmDialog(
      context,
      title: 'Eliminar préstamo',
      message: 'Se eliminará el préstamo de ${formatMoney(view.loan.principal)} de ${view.client.fullName}. '
          'Úsalo si lo registraste por error.',
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(loanUseCasesProvider).delete(view.loan.id);
      if (context.mounted) {
        context.pop();
        showMessage(context, 'Préstamo eliminado');
      }
    } on DomainException catch (e) {
      if (context.mounted) showMessage(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
      tooltip: 'Más opciones',
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (value) {
        if (value == 'client') context.push('/clientes/${view.client.id}');
        if (value == 'notes') _editNotes(context, ref);
        if (value == 'lateFee') _editLateFee(context, ref, view.loan);
        if (value == 'delete') _delete(context, ref);
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'client', child: Text('Ver cliente')),
        PopupMenuItem(value: 'notes', child: Text('Editar notas')),
        PopupMenuItem(value: 'lateFee', child: Text('Editar mora por cuota')),
        PopupMenuItem(value: 'delete', child: Text('Eliminar préstamo')),
      ],
    );
  }
}

/// Small dialog to change the late fee printed per installment; updates the loan locally (dirty) like notes.
Future<void> _editLateFee(BuildContext context, WidgetRef ref, Loan loan) async {
  final result = await showDialog<Cents>(context: context, builder: (_) => _LateFeeDialog(initial: loan.lateFeePerInstallment));
  if (result == null || result == loan.lateFeePerInstallment) return;
  try {
    await ref.read(loanUseCasesProvider).updateLateFeePerInstallment(loan.id, result);
  } on DomainException catch (e) {
    if (context.mounted) showMessage(context, e.message, error: true);
  }
}

class _LateFeeDialog extends StatefulWidget {
  const _LateFeeDialog({required this.initial});
  final Cents initial;

  @override
  State<_LateFeeDialog> createState() => _LateFeeDialogState();
}

class _LateFeeDialogState extends State<_LateFeeDialog> {
  late final _controller = TextEditingController(text: centsToInput(widget.initial));
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final cents = parseMoneyInput(_controller.text);
    final error = cents == null ? 'Escribe la mora (0 si no hay)' : validateLateFeePerInstallment(cents);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, cents);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mora por cuota'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        decoration: InputDecoration(
          prefixText: '${AppConfig.currencySymbol} ',
          helperText: 'Se imprime en la cartilla; no cambia el total.',
          errorText: _error,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _submit, child: const Text('Guardar')),
      ],
    );
  }
}

class _Header extends StatelessWidget {  const _Header({required this.view});
  final LoanView view;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ledger = view.ledger;
    final loan = view.loan;
    final next = ledger.nextDue;
    final overdue = ledger.status == LoanStatus.overdue;
    final progress = loan.totalAmount == 0 ? 1.0 : ledger.paidAmount / loan.totalAmount;
    return SectionCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.field),
            onTap: () => context.push('/clientes/${view.client.id}'),
            child: Row(
              children: [
                ClientAvatar(name: view.client.fullName, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(view.client.fullName,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
                ),
                const SizedBox(width: 8),
                StatusChip.loan(ledger.status),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('SALDO', style: overlineStyle(context)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: MoneyText(ledger.balance, style: figureStyle(size: 36, weight: FontWeight.w800, color: overdue ? p.danger : p.text)),
          ),
          const SizedBox(height: 16),
          AppProgressBar(value: progress, color: p.success, semanticsLabel: 'Pagado'),
          const SizedBox(height: 8),
          Row(
            children: [
              Text('Pagado ', style: TextStyle(color: p.textSecondary, fontSize: 13)),
              MoneyText(ledger.paidAmount, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: p.text)),
              Text(' de ', style: TextStyle(color: p.textSecondary, fontSize: 13)),
              MoneyText(loan.totalAmount, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: p.text)),
              const Spacer(),
              Text('${(progress * 100).clamp(0, 100).round()} %',
                  style: TextStyle(color: p.success, fontWeight: FontWeight.w700, fontSize: 13, fontFeatures: tabularFigures)),
            ],
          ),
          if (ledger.overdueAmount > 0) ...[
            const SizedBox(height: 14),
            Callout(
              tone: ChipTone.danger,
              icon: Icons.schedule_rounded,
              text: 'Vencido ${formatMoney(ledger.overdueAmount)}'
                  ' · ${ledger.overdueInstallments} ${ledger.overdueInstallments == 1 ? 'cuota' : 'cuotas'}'
                  ' · ${ledger.daysOverdue} ${ledger.daysOverdue == 1 ? 'día' : 'días'}',
            ),
          ],
          if (next != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: p.surfaceElevated, borderRadius: BorderRadius.circular(AppRadius.field)),
              child: Row(
                children: [
                  IconBubble(icon: Icons.event_rounded, size: 36, tone: overdue ? ChipTone.danger : ChipTone.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Próxima cuota (${next.number} de ${loan.installmentsCount})',
                            style: TextStyle(color: p.textSecondary, fontSize: 12.5)),
                        const SizedBox(height: 2),
                        Text(formatDateShort(next.dueDate), style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 14)),
                      ],
                    ),
                  ),
                  MoneyText(next.pending, style: figureStyle(size: 17, weight: FontWeight.w800, color: p.text)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Terms extends StatelessWidget {
  const _Terms({required this.loan, required this.onEditLateFee});
  final Loan loan;
  final VoidCallback onEditLateFee;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final items = <(String, Widget)>[
      ('Capital', MoneyText(loan.principal)),
      ('Tasa mensual', Text(formatPercent(loan.interestRate))),
      ('Interés', MoneyText(loan.interestAmount)),
      ('Total', MoneyText(loan.totalAmount)),
      ('Frecuencia', Text(loan.frequency.label)),
      ('Cuotas', Text('${loan.installmentsCount}')),
      ('Fecha del préstamo', Text(formatDateWithWeekday(loan.startDate))),
      (
        'Mora por cuota',
        InkWell(
          key: const Key('editLateFee'),
          onTap: onEditLateFee,
          borderRadius: BorderRadius.circular(6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              MoneyText(loan.lateFeePerInstallment),
              const SizedBox(width: 6),
              Icon(Icons.edit_rounded, size: 16, color: p.textSecondary, semanticLabel: 'Editar mora por cuota'),
            ],
          ),
        ),
      ),
    ];
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final width = (constraints.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                children: [
                  for (final (label, value) in items)
                    SizedBox(
                      width: width,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: TextStyle(color: p.textSecondary, fontSize: 12.5)),
                            const SizedBox(height: 2),
                            DefaultTextStyle.merge(
                              style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 15, fontFeatures: tabularFigures),
                              child: value,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          if (loan.notes != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: p.surfaceElevated, borderRadius: BorderRadius.circular(AppRadius.field)),
              child: Text(loan.notes!, style: TextStyle(color: p.textSecondary, fontSize: 13.5)),
            ),
          ],
        ],
      ),
    );
  }
}

class _Schedule extends StatelessWidget {
  const _Schedule({required this.installments});
  final List<InstallmentState> installments;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SectionCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          for (final (index, i) in installments.indexed) ...[
            if (index > 0) const Divider(height: 1, indent: 56, endIndent: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i.status == InstallmentStatus.paid ? p.successBg : p.surfaceElevated,
                      shape: BoxShape.circle,
                    ),
                    child: i.status == InstallmentStatus.paid
                        ? Icon(Icons.check_rounded, size: 16, color: p.success)
                        : Text('${i.number}',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textSecondary, fontFeatures: tabularFigures)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(formatDateShort(i.dueDate), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: p.text)),
                        if (i.paidAmount > 0 && i.status != InstallmentStatus.paid)
                          Text.rich(
                            TextSpan(children: [
                              const TextSpan(text: 'Pagado '),
                              TextSpan(text: formatMoney(i.paidAmount), style: const TextStyle(fontFeatures: tabularFigures)),
                            ]),
                            style: TextStyle(fontSize: 12, color: p.textSecondary),
                          ),
                      ],
                    ),
                  ),
                  MoneyText(i.amount, textAlign: TextAlign.right, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: p.text)),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 92,
                    child: Align(alignment: Alignment.centerRight, child: StatusChip.installment(i.status)),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Payments extends ConsumerWidget {
  const _Payments({required this.view});
  final LoanView view;

  Future<void> _delete(BuildContext context, WidgetRef ref, PaymentBreakdown p) async {
    final ok = await confirmDialog(
      context,
      title: 'Eliminar pago',
      message: 'Se eliminará el pago de ${formatMoney(p.payment.amount)} del ${formatDate(p.payment.paidAt)}. '
          'El saldo del préstamo volverá a subir en ese monto.',
    );
    if (!ok) return;
    try {
      await ref.read(paymentUseCasesProvider).delete(p.payment.id);
      if (context.mounted) showMessage(context, 'Pago eliminado');
    } on DomainException catch (e) {
      if (context.mounted) showMessage(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final payments = view.ledger.payments.reversed.toList();
    final rejected = view.ledger.rejectedPayments.reversed.toList();
    if (payments.isEmpty && rejected.isEmpty) {
      return const SectionCard(
        child: Callout(
          tone: ChipTone.neutral,
          icon: Icons.receipt_long_rounded,
          text: 'Aún no hay pagos. Usa "Registrar pago" cuando el cliente pague.',
        ),
      );
    }
    return SectionCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          for (final p in rejected) _RejectedPaymentTile(payment: p),
          for (final (index, p) in payments.indexed) ...[
            if (index > 0 || rejected.isNotEmpty) const Divider(height: 1, indent: 68, endIndent: 16),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
              child: Row(
                children: [
                  const IconBubble(icon: Icons.south_west_rounded, tone: ChipTone.success, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            MoneyText(p.payment.amount, style: figureStyle(size: 16, weight: FontWeight.w700, color: palette.text)),
                            if (p.payment.lateFee > 0)
                              StatusChip(label: '+ mora ${formatMoney(p.payment.lateFee)}', tone: ChipTone.warning),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            formatDateShort(p.payment.paidAt),
                            'interés ${formatMoney(p.interestPart)}',
                            if (p.payment.note != null) p.payment.note!,
                          ].join(' · '),
                          style: TextStyle(color: palette.textSecondary, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Eliminar pago',
                    icon: Icon(Icons.delete_outline_rounded, color: palette.danger),
                    onPressed: () => _delete(context, ref, p),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A local payment the server rejected (e.g. a duplicate). Not counted in the balance; kept until the
/// user discards it.
class _RejectedPaymentTile extends ConsumerWidget {
  const _RejectedPaymentTile({required this.payment});
  final Payment payment;

  Future<void> _discard(BuildContext context, WidgetRef ref) async {
    final ok = await confirmDialog(
      context,
      title: 'Descartar pago',
      message: 'Se borrará del teléfono el pago de ${formatMoney(payment.amount)} del ${formatDate(payment.paidAt)}, '
          'que el servidor no aceptó. Los pagos ya guardados en el servidor no cambian.',
      confirmLabel: 'Descartar',
    );
    if (!ok) return;
    await ref.read(syncControllerProvider.notifier).discard(SyncRejection(
          entity: SyncEntity.payment,
          id: payment.id,
          reason: payment.syncError ?? '',
        ));
    if (context.mounted) showMessage(context, 'Pago descartado');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    return Container(
      margin: const EdgeInsets.fromLTRB(6, 0, 6, 6),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(color: palette.dangerBg, borderRadius: BorderRadius.circular(AppRadius.field)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const IconBubble(icon: Icons.error_outline_rounded, tone: ChipTone.danger, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    MoneyText(
                      payment.amount,
                      style: figureStyle(size: 16, weight: FontWeight.w700, color: palette.textSecondary)
                          .copyWith(decoration: TextDecoration.lineThrough),
                    ),
                    const StatusChip(label: 'Rechazado', tone: ChipTone.danger, icon: Icons.error_outline_rounded),
                  ],
                ),
                const SizedBox(height: 2),
                Text([formatDateShort(payment.paidAt), if (payment.note != null) payment.note!].join(' · '),
                    style: TextStyle(color: palette.textSecondary, fontSize: 13)),
                const SizedBox(height: 4),
                Text(
                  'Este pago fue rechazado por el servidor: ${payment.syncError}',
                  style: TextStyle(color: palette.danger, fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Descartar pago rechazado',
            icon: Icon(Icons.delete_outline_rounded, color: palette.danger),
            onPressed: () => _discard(context, ref),
          ),
        ],
      ),
    );
  }
}
