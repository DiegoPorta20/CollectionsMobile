import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/errors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/icon_bubble.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/finances.dart';
import '../domain/movement.dart';
import 'finances_providers.dart';
import 'movement_sheet.dart';

/// One month of "Cuentas": Ganancia + Otros ingresos = Total − Gastos = Queda, and the month's movements.
class MonthAccountScreen extends ConsumerWidget {
  const MonthAccountScreen({super.key, required this.month});

  /// YYYY-MM
  final String month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isValidMonth(month)) {
      return Scaffold(appBar: AppBar(), body: const ErrorView(message: 'El mes no es válido.'));
    }
    final account = ref.watch(monthAccountProvider(month));
    return Scaffold(
      appBar: AppBar(title: Text(formatMonthTitle(month))),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: context.palette.surface,
          border: Border(top: BorderSide(color: context.palette.border)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: () => showMovementSheet(context, type: MovementType.income, month: month),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Ingreso'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: () => showMovementSheet(context, type: MovementType.expense, month: month),
                    icon: const Icon(Icons.remove_rounded),
                    label: const Text('Gasto'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: account.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: 'No se pudieron calcular las cuentas.\n$e'),
        data: (a) => ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.page, 4, AppSpace.page, 32),
          children: [
            _AccountCard(summary: a.summary),
            SectionTitle('Movimientos', count: a.movements.length),
            if (a.movements.isEmpty)
              EmptyState(
                icon: Icons.account_balance_wallet_rounded,
                tone: ChipTone.neutral,
                message: 'Sin movimientos en ${formatMonthName(month)}. Agrega un ingreso o un gasto.',
              )
            else
              SectionCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (final (i, m) in a.movements.indexed) ...[
                      if (i > 0) const RowDivider(),
                      _MovementTile(movement: m, month: month),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The month as an account: Ganancia, + Otros ingresos, = Total, − Gastos, = Queda.
class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.summary});
  final FinanceSummary summary;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Line(label: 'Ganancia', hint: 'Interés cobrado', cents: summary.interestEarned),
          _Line(label: '+ Otros ingresos', cents: summary.otherIncome),
          const Divider(),
          _Line(label: '= Total', cents: summary.total, bold: true),
          _Line(label: '− Gastos', cents: summary.expenses),
          const Divider(),
          const SizedBox(height: 8),
          Text('QUEDA', style: overlineStyle(context)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: MoneyText(summary.net,
                style: figureStyle(size: 32, weight: FontWeight.w800, color: summary.net < 0 ? p.danger : p.success)),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.cents, this.hint, this.bold = false});
  final String label;
  final String? hint;
  final Cents cents;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: label),
                if (hint != null) TextSpan(text: '  $hint', style: TextStyle(fontSize: 12, color: p.textSecondary)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: bold ? p.text : p.textSecondary, fontSize: 14, fontWeight: bold ? FontWeight.w600 : null),
            ),
          ),
          const SizedBox(width: 12),
          MoneyText(cents,
              style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w600, color: p.text, fontSize: 14.5)),
        ],
      ),
    );
  }
}

class _MovementTile extends ConsumerWidget {
  const _MovementTile({required this.movement, required this.month});
  final Movement movement;
  final String month;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    if (!await confirmDeleteMovement(context, movement)) return;
    try {
      await ref.read(movementUseCasesProvider).delete(movement.id);
      if (context.mounted) showMessage(context, 'Movimiento eliminado');
    } on DomainException catch (e) {
      if (context.mounted) showMessage(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final m = movement;
    final color = m.isIncome ? p.success : p.danger;
    // U+2212 minus sign, so "+" and "−" line up.
    final amount = '${m.isIncome ? '+' : '\u2212'}${formatMoney(m.amount)}';
    return ListRow(
      onTap: () => showMovementSheet(context, movement: m, month: month),
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
      leading: IconBubble(
        icon: m.isIncome ? Icons.add_rounded : Icons.remove_rounded,
        tone: m.isIncome ? ChipTone.success : ChipTone.danger,
        size: 40,
      ),
      title: Text(m.description),
      subtitle: m.isRejected
          ? Text('${formatDateShort(m.date)} · Rechazado por el servidor',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.danger, fontWeight: FontWeight.w600))
          : Text(formatDateShort(m.date)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(amount, style: figureStyle(size: 15, weight: FontWeight.w700, color: color)),
          PopupMenuButton<String>(
            tooltip: 'Más opciones',
            icon: Icon(Icons.more_vert_rounded, color: p.textSecondary),
            onSelected: (value) {
              if (value == 'edit') showMovementSheet(context, movement: m, month: month);
              if (value == 'delete') _delete(context, ref);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Editar')),
              PopupMenuItem(value: 'delete', child: Text('Eliminar')),
            ],
          ),
        ],
      ),
    );
  }
}
