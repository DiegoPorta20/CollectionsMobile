import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/di/providers.dart';
import '../../../core/errors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_only.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/hero_card.dart';
import '../../../core/widgets/icon_bubble.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/segmented_control.dart';
import '../../../core/widgets/state_views.dart';
import '../../clients/domain/client.dart';
import '../domain/loan.dart';
import '../domain/loan_calculator.dart';
import '../domain/loan_use_cases.dart';

class NewLoanScreen extends ConsumerStatefulWidget {
  const NewLoanScreen({super.key, this.clientId});
  final String? clientId;

  @override
  ConsumerState<NewLoanScreen> createState() => _NewLoanScreenState();
}

class _NewLoanScreenState extends ConsumerState<NewLoanScreen> {
  final _form = GlobalKey<FormState>();
  final _principal = TextEditingController();
  final _rate = TextEditingController(text: '10');
  final _installments = TextEditingController(text: '4');
  final _lateFee = TextEditingController(text: '1.00');
  final _notes = TextEditingController();
  String? _clientId;
  Frequency _frequency = Frequency.weekly;
  late DateOnly _startDate;
  DateOnly? _firstDueDate;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _clientId = widget.clientId;
    _startDate = ref.read(todayProvider);
  }

  @override
  void dispose() {
    for (final c in [_principal, _rate, _installments, _lateFee, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  LoanTerms? get _terms {
    final principal = parseMoneyInput(_principal.text);
    final rate = double.tryParse(_rate.text.trim().replaceAll(',', '.'));
    final count = int.tryParse(_installments.text.trim());
    if (principal == null || rate == null || count == null) return null;
    return LoanTerms(
      principal: principal,
      interestRate: rate,
      frequency: _frequency,
      installmentsCount: count,
      startDate: _startDate,
      firstDueDate: _firstDueDate,
    );
  }

  Future<DateOnly?> _pickDate(DateOnly initial, {DateOnly? first, String? help}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: toUtcDate(initial),
      firstDate: first == null ? DateTime(2000) : toUtcDate(first),
      lastDate: DateTime(2100),
      helpText: help,
    );
    return picked == null ? null : dateOnlyOf(picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final terms = _terms;
    if (_clientId == null) {
      showMessage(context, 'Elige un cliente.', error: true);
      return;
    }
    final lateFee = parseMoneyInput(_lateFee.text);
    if (terms == null || lateFee == null) return;
    setState(() => _busy = true);
    try {
      final loan = await ref.read(loanUseCasesProvider).create(NewLoanInput(clientId: _clientId!, terms: terms, lateFeePerInstallment: lateFee, notes: _notes.text));
      if (mounted) context.pushReplacement('/prestamos/${loan.id}');
    } on DomainException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final clients = ref.watch(portfolioProvider).value?.clients ?? const <Client>[];
    final terms = _terms;
    final preview = previewLoan(terms);
    final termsError = terms == null ? null : validateLoanTerms(terms);
    final defaultFirst = defaultFirstDueDate(_startDate, _frequency);
    final moneyFormatter = FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'));

    return Scaffold(
      appBar: AppBar(title: const Text('Nuevo préstamo')),
      body: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.page, 4, AppSpace.page, 32),
          children: [
            DropdownButtonFormField<String>(
              initialValue: clients.any((c) => c.id == _clientId) ? _clientId : null,
              isExpanded: true,
              icon: const Icon(Icons.expand_more_rounded),
              borderRadius: BorderRadius.circular(AppRadius.field),
              decoration: const InputDecoration(labelText: 'Cliente', prefixIcon: Icon(Icons.person_rounded)),
              items: [for (final c in clients) DropdownMenuItem(value: c.id, child: Text(c.fullName, overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _clientId = v),
              validator: (v) => v == null ? 'Elige un cliente' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _principal,
              autofocus: widget.clientId != null,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [moneyFormatter],
              style: figureStyle(size: 22, weight: FontWeight.w700, color: p.text),
              decoration: const InputDecoration(labelText: 'Capital', prefixText: '${AppConfig.currencySymbol} '),
              validator: (v) {
                final cents = parseMoneyInput(v ?? '');
                if (cents == null || cents <= 0) return 'Escribe el monto prestado';
                if (cents > 1000000000) return 'Máximo 10,000,000';
                return null;
              },
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _rate,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [moneyFormatter],
                    decoration: const InputDecoration(labelText: 'Tasa mensual', suffixText: '%'),
                    validator: (v) {
                      final rate = double.tryParse((v ?? '').trim().replaceAll(',', '.'));
                      if (rate == null || rate < 0 || rate > 100) return 'Entre 0 y 100';
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _installments,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Número de cuotas'),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      if (n == null || n < 1 || n > 120) return 'Entre 1 y 120';
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text('FRECUENCIA', style: overlineStyle(context)),
            ),
            SegmentedControl<Frequency>(
              segments: [for (final f in Frequency.values) Segment(f, f.label)],
              selected: _frequency,
              onChanged: (f) => setState(() => _frequency = f),
            ),
            if (_frequency == Frequency.daily)
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 8),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 16, color: p.textSecondary),
                    const SizedBox(width: 6),
                    Text('No se cobra los domingos', style: TextStyle(color: p.textSecondary, fontSize: 13)),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _lateFee,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [moneyFormatter],
              decoration: const InputDecoration(
                labelText: 'Mora por cuota',
                prefixText: '${AppConfig.currencySymbol} ',
                helperText: 'Se imprime en la cartilla; no cambia el total.',
              ),
              validator: (v) {
                final cents = parseMoneyInput(v ?? '');
                if (cents == null) return 'Escribe la mora (0 si no hay)';
                return validateLateFeePerInstallment(cents);
              },
            ),
            const SizedBox(height: 16),
            SectionCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListRow(
                    leading: const IconBubble(icon: Icons.event_rounded, size: 40),
                    title: const Text('Fecha del préstamo'),
                    trailing: Text(formatDateWithWeekday(_startDate), style: TextStyle(fontWeight: FontWeight.w600, color: p.text, fontFeatures: tabularFigures)),
                    onTap: () async {
                      final picked = await _pickDate(_startDate, help: 'Fecha del préstamo');
                      if (picked != null) {
                        setState(() {
                          _startDate = picked;
                          if (_firstDueDate != null && _firstDueDate!.compareTo(picked) < 0) _firstDueDate = null;
                        });
                      }
                    },
                  ),
                  const RowDivider(),
                  ListRow(
                    leading: const IconBubble(icon: Icons.event_repeat_rounded, size: 40),
                    title: const Text('Primera cuota'),
                    subtitle: Text(_firstDueDate == null ? 'Calculada' : 'Elegida'),
                    padding: EdgeInsets.fromLTRB(16, 12, _firstDueDate == null ? 16 : 4, 12),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(formatDateWithWeekday(_firstDueDate ?? defaultFirst),
                            style: TextStyle(fontWeight: FontWeight.w600, color: p.text, fontFeatures: tabularFigures)),
                        if (_firstDueDate != null)
                          IconButton(
                            tooltip: 'Usar fecha calculada',
                            icon: const Icon(Icons.close_rounded, size: 20),
                            onPressed: () => setState(() => _firstDueDate = null),
                          ),
                      ],
                    ),
                    onTap: () async {
                      final picked = await _pickDate(_firstDueDate ?? defaultFirst, first: _startDate, help: 'Primera cuota');
                      if (picked != null) setState(() => _firstDueDate = picked);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notes,
              maxLength: 2000,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Notas (opcional)', counterText: ''),
            ),
            const SizedBox(height: 20),
            _Preview(preview: preview, error: termsError, frequency: _frequency),
            const SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: _busy ? null : _save,
              child: const Text('Crear préstamo'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Live preview: installment, interest and total on the brand hero, then the payment dates.
class _Preview extends StatelessWidget {
  const _Preview({required this.preview, required this.error, required this.frequency});

  final LoanCalculation? preview;
  final String? error;
  final Frequency frequency;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final p = preview;
    if (p == null) {
      return Callout(
        tone: error == null ? ChipTone.neutral : ChipTone.danger,
        icon: error == null ? Icons.calculate_rounded : null,
        text: error ?? 'Escribe el capital para ver la vista previa.',
      );
    }
    final uneven = p.installments.length > 1 && p.installments.last.amount != p.installments.first.amount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HeroCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome_rounded, size: 16, color: Colors.white),
                  const SizedBox(width: 6),
                  Text('Vista previa', style: TextStyle(color: palette.onHeroSecondary, fontWeight: FontWeight.w600, fontSize: 13)),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                uneven ? 'Cuota (la última ${formatMoney(p.installments.last.amount)})' : 'Cuota',
                style: TextStyle(color: palette.onHeroSecondary, fontSize: 13),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: MoneyText(p.installments.first.amount, style: figureStyle(size: 36, weight: FontWeight.w800, color: palette.onHero)),
              ),
              Text('${p.installments.length} ${p.installments.length == 1 ? 'cuota' : 'cuotas'} · ${frequency.label}',
                  style: TextStyle(color: palette.onHeroSecondary, fontSize: 13)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _HeroFigure(label: 'Interés', cents: p.interestAmount)),
                  const SizedBox(width: 10),
                  Expanded(child: _HeroFigure(label: 'Total a cobrar', cents: p.totalAmount)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Fechas de pago',
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            children: [
              for (final i in p.installments.take(24))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: palette.surfaceElevated, shape: BoxShape.circle),
                        child: Text('${i.number}',
                            style: TextStyle(color: palette.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w700, fontFeatures: tabularFigures)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(formatDateShort(i.dueDate), style: TextStyle(color: palette.text, fontSize: 14))),
                      MoneyText(i.amount, style: TextStyle(color: palette.text, fontWeight: FontWeight.w600, fontSize: 14)),
                    ],
                  ),
                ),
              if (p.installments.length > 24)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text('… y ${p.installments.length - 24} cuotas más', style: TextStyle(color: palette.textSecondary)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeroFigure extends StatelessWidget {
  const _HeroFigure({required this.label, required this.cents});
  final String label;
  final int cents;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: const Color(0x29000000), borderRadius: BorderRadius.circular(AppRadius.field)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 12)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: MoneyText(cents, style: figureStyle(size: 16, weight: FontWeight.w700, color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
