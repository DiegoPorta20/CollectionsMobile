import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/di/providers.dart';
import '../../../core/errors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_only.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/icon_bubble.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/state_views.dart';
import '../../loans/domain/loan.dart';
import '../../loans/domain/portfolio.dart';
import '../domain/payment_use_cases.dart';

/// Opens "Registrar pago". [suggestedAmount] defaults to what is pending of the next installment.
Future<bool> showRegisterPaymentSheet(BuildContext context, {required String loanId, Cents? suggestedAmount}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => RegisterPaymentSheet(loanId: loanId, suggestedAmount: suggestedAmount),
  );
  if (saved == true && context.mounted) showMessage(context, 'Pago registrado');
  return saved ?? false;
}

class RegisterPaymentSheet extends ConsumerWidget {
  const RegisterPaymentSheet({super.key, required this.loanId, this.suggestedAmount});

  final String loanId;
  final Cents? suggestedAmount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final portfolio = ref.watch(portfolioProvider);
    return portfolio.when(
      loading: () => const SizedBox(height: 240, child: LoadingView(header: false)),
      error: (e, _) => SizedBox(height: 240, child: ErrorView(message: '$e')),
      data: (p) {
        final view = p.loan(loanId);
        if (view == null) return const SizedBox(height: 240, child: ErrorView(message: 'El préstamo ya no existe.'));
        return _PaymentForm(view: view, today: p.today, suggestedAmount: suggestedAmount);
      },
    );
  }
}

class _PaymentForm extends ConsumerStatefulWidget {
  const _PaymentForm({required this.view, required this.today, this.suggestedAmount});

  final LoanView view;
  final DateOnly today;
  final Cents? suggestedAmount;

  @override
  ConsumerState<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends ConsumerState<_PaymentForm> {
  late final TextEditingController _amount;
  final _lateFee = TextEditingController();
  final _note = TextEditingController();
  late DateOnly _paidAt;
  bool _chargeLateFee = false;
  bool _busy = false;
  String? _amountError;
  String? _lateFeeError;
  String? _error;

  Cents get _installmentPending => widget.view.ledger.nextDue?.pending ?? widget.view.ledger.balance;

  @override
  void initState() {
    super.initState();
    final balance = widget.view.ledger.balance;
    var initial = widget.suggestedAmount ?? _installmentPending;
    if (initial > balance) initial = balance;
    _amount = TextEditingController(text: initial > 0 ? centsToInput(initial) : '');
    _paidAt = widget.today.compareTo(widget.view.loan.startDate) < 0 ? widget.view.loan.startDate : widget.today;
  }

  @override
  void dispose() {
    _amount.dispose();
    _lateFee.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: toUtcDate(_paidAt),
      firstDate: toUtcDate(widget.view.loan.startDate),
      lastDate: toUtcDate(addDays(widget.today, 365)),
      helpText: 'Fecha del pago',
    );
    if (picked != null) setState(() => _paidAt = dateOnlyOf(picked));
  }

  Future<void> _save() async {
    final amount = parseMoneyInput(_amount.text);
    final lateFee = _chargeLateFee ? parseMoneyInput(_lateFee.text) : 0;
    setState(() {
      _error = null;
      _amountError = amount == null
          ? 'Escribe un monto válido'
          : validatePayment(amount: amount, lateFee: 0, paidAt: _paidAt, loan: widget.view);
      _lateFeeError = lateFee == null || lateFee < 0 ? 'Escribe una mora válida' : null;
    });
    if (_amountError != null || _lateFeeError != null) return;
    setState(() => _busy = true);
    try {
      await ref.read(paymentUseCasesProvider).register(NewPaymentInput(
            loanId: widget.view.loan.id,
            amount: amount!,
            lateFee: lateFee!,
            paidAt: _paidAt,
            note: _note.text,
          ));
      if (mounted) Navigator.of(context).pop(true);
    } on DomainException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _setAmount(Cents cents) {
    _amount.text = centsToInput(cents);
    setState(() => _amountError = null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = context.palette;
    final ledger = widget.view.ledger;
    final overdue = ledger.status == LoanStatus.overdue;
    final moneyKeyboard = const TextInputType.numberWithOptions(decimal: true);
    final moneyFormatter = FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'));
    final entered = parseMoneyInput(_amount.text) ?? 0;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                ClientAvatar(name: widget.view.client.fullName, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Registrar pago', style: theme.textTheme.titleLarge),
                      const SizedBox(height: 2),
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(text: '${widget.view.client.fullName} · Saldo '),
                          TextSpan(
                            text: formatMoney(ledger.balance),
                            style: TextStyle(fontFeatures: tabularFigures, fontWeight: FontWeight.w600, color: p.text),
                          ),
                        ]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.textSecondary, fontSize: 13.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _amount,
              autofocus: false,
              keyboardType: moneyKeyboard,
              inputFormatters: [moneyFormatter],
              style: figureStyle(size: 30, weight: FontWeight.w800, color: p.text),
              decoration: InputDecoration(
                labelText: 'Monto',
                prefixText: '${AppConfig.currencySymbol} ',
                prefixStyle: figureStyle(size: 30, weight: FontWeight.w700, color: p.textSecondary),
                errorText: _amountError,
                contentPadding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
              ),
              onChanged: (_) => setState(() => _amountError = null),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text('Cuota · ${formatMoney(_installmentPending)}'),
                  onPressed: () => _setAmount(_installmentPending),
                ),
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text('Saldo total · ${formatMoney(ledger.balance)}'),
                  onPressed: () => _setAmount(ledger.balance),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (overdue) ...[
              Callout(
                tone: ChipTone.warning,
                text: 'Préstamo atrasado ${ledger.daysOverdue} ${ledger.daysOverdue == 1 ? 'día' : 'días'}. Puedes cobrar mora.',
              ),
              const SizedBox(height: 12),
            ],
            SectionCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListRow(
                    leading: const IconBubble(icon: Icons.event_rounded, size: 40),
                    title: const Text('Fecha'),
                    trailing: Text(formatDate(_paidAt),
                        style: TextStyle(fontWeight: FontWeight.w600, color: p.text, fontFeatures: tabularFigures)),
                    showChevron: true,
                    onTap: _pickDate,
                  ),
                  const RowDivider(),
                  MergeSemantics(
                    child: ListRow(
                      leading: const IconBubble(icon: Icons.add_card_rounded, tone: ChipTone.warning, size: 40),
                      title: const Text('Cobrar mora'),
                      subtitle: const Text('No se suma a la ganancia'),
                      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                      trailing: Switch(value: _chargeLateFee, onChanged: (v) => setState(() => _chargeLateFee = v)),
                      onTap: () => setState(() => _chargeLateFee = !_chargeLateFee),
                    ),
                  ),
                ],
              ),
            ),
            if (_chargeLateFee) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _lateFee,
                keyboardType: moneyKeyboard,
                inputFormatters: [moneyFormatter],
                decoration: InputDecoration(
                  labelText: 'Mora',
                  prefixText: '${AppConfig.currencySymbol} ',
                  errorText: _lateFeeError,
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Nota (opcional)',
                counterText: '',
                prefixIcon: Icon(Icons.edit_note_rounded),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Callout(tone: ChipTone.danger, text: _error!),
            ],
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: _busy ? null : _save,
              child: _busy
                  ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: p.onPrimary))
                  : const Text('Registrar pago'),
            ),
            const SizedBox(height: 10),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Pendiente después: ', style: TextStyle(color: p.textSecondary, fontSize: 12.5)),
                  MoneyText(
                    (ledger.balance - entered).clamp(0, ledger.balance),
                    style: TextStyle(color: p.text, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
