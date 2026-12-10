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
import '../../../core/widgets/icon_bubble.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/segmented_control.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/movement.dart';

/// Opens the movement form. New when [movement] is null: [type] preselected, dated today if [month]
/// (YYYY-MM) is the current month, otherwise the 1st of that month.
Future<bool> showMovementSheet(
  BuildContext context, {
  Movement? movement,
  MovementType type = MovementType.income,
  String? month,
}) async {
  final result = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => MovementSheet(movement: movement, type: type, month: month),
  );
  if (result != null && context.mounted) showMessage(context, result);
  return result != null;
}

/// Shared by the month screen's trailing menu and the edit sheet.
Future<bool> confirmDeleteMovement(BuildContext context, Movement m) => confirmDialog(
      context,
      title: 'Eliminar movimiento',
      message: 'Se eliminará "${m.description}" de ${formatMoney(m.amount)} del ${formatDate(m.date)}. '
          '${m.isIncome ? 'Los ingresos' : 'Los gastos'} y lo que queda del mes cambiarán.',
    );

class MovementSheet extends ConsumerStatefulWidget {
  const MovementSheet({super.key, this.movement, this.type = MovementType.income, this.month});

  final Movement? movement;
  final MovementType type;
  final String? month;

  @override
  ConsumerState<MovementSheet> createState() => _MovementSheetState();
}

class _MovementSheetState extends ConsumerState<MovementSheet> {
  late MovementType _type;
  late final TextEditingController _amount;
  late final TextEditingController _description;
  late DateOnly _date;
  bool _busy = false;
  String? _amountError;
  String? _descriptionError;
  String? _error;

  bool get _editing => widget.movement != null;

  @override
  void initState() {
    super.initState();
    final m = widget.movement;
    _type = m?.type ?? widget.type;
    _amount = TextEditingController(text: m == null ? '' : centsToInput(m.amount));
    _description = TextEditingController(text: m?.description ?? '');
    final today = ref.read(todayProvider);
    final month = widget.month;
    _date = m?.date ?? (month == null || month == monthOf(today) ? today : '$month-01');
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: toUtcDate(_date),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
      helpText: 'Fecha del movimiento',
    );
    if (picked != null) setState(() => _date = dateOnlyOf(picked));
  }

  Future<void> _save() async {
    final amount = parseMoneyInput(_amount.text);
    setState(() {
      _error = null;
      _amountError = validateMovementAmount(amount);
      _descriptionError = validateMovementDescription(_description.text);
    });
    if (_amountError != null || _descriptionError != null) return;
    setState(() => _busy = true);
    try {
      final input = MovementInput(type: _type, amount: amount!, date: _date, description: _description.text);
      final useCases = ref.read(movementUseCasesProvider);
      if (_editing) {
        await useCases.update(widget.movement!.id, input);
      } else {
        await useCases.create(input);
      }
      if (mounted) {
        Navigator.of(context).pop(_editing ? 'Movimiento guardado' : (_type == MovementType.income ? 'Ingreso guardado' : 'Gasto guardado'));
      }
    } on DomainException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final m = widget.movement!;
    if (!await confirmDeleteMovement(context, m) || !mounted) return;
    try {
      await ref.read(movementUseCasesProvider).delete(m.id);
      if (mounted) Navigator.of(context).pop('Movimiento eliminado');
    } on DomainException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = context.palette;
    final income = _type == MovementType.income;
    final title = _editing ? 'Editar movimiento' : (income ? 'Nuevo ingreso' : 'Nuevo gasto');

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
                IconBubble(
                  icon: income ? Icons.add_rounded : Icons.remove_rounded,
                  tone: income ? ChipTone.success : ChipTone.danger,
                  size: 44,
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: theme.textTheme.titleLarge)),
              ],
            ),
            const SizedBox(height: 20),
            SegmentedControl<MovementType>(
              segments: const [Segment(MovementType.income, 'Ingreso'), Segment(MovementType.expense, 'Gasto')],
              selected: _type,
              onChanged: (t) => setState(() => _type = t),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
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
            const SizedBox(height: 12),
            SectionCard(
              padding: EdgeInsets.zero,
              child: ListRow(
                leading: const IconBubble(icon: Icons.event_rounded, size: 40),
                title: const Text('Fecha'),
                trailing: Text(formatDate(_date),
                    style: TextStyle(fontWeight: FontWeight.w600, color: p.text, fontFeatures: tabularFigures)),
                showChevron: true,
                onTap: _pickDate,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              maxLength: maxMovementDescription,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Descripción',
                hintText: income ? 'Ej.: Yape Percy' : 'Ej.: Luz, alquiler',
                counterText: '',
                errorText: _descriptionError,
                prefixIcon: const Icon(Icons.edit_note_rounded),
              ),
              onChanged: (_) {
                if (_descriptionError != null) setState(() => _descriptionError = null);
              },
            ),
            if (widget.movement?.syncError != null) ...[
              const SizedBox(height: 12),
              Callout(tone: ChipTone.danger, text: 'El servidor lo rechazó: ${widget.movement!.syncError}. Corrígelo y guarda.'),
            ],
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
                  : const Text('Guardar'),
            ),
            if (_editing) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: p.danger, minimumSize: const Size.fromHeight(48)),
                onPressed: _busy ? null : _delete,
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Eliminar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
