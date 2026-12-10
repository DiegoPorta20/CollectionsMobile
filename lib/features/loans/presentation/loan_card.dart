import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/progress_bar.dart';
import '../../../core/widgets/status_chip.dart';
import '../domain/loan.dart';
import '../domain/portfolio.dart';

/// Loan summary card: amount, status, progress and next installment.
class LoanCard extends StatelessWidget {
  const LoanCard({super.key, required this.view});
  final LoanView view;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final loan = view.loan;
    final ledger = view.ledger;
    final progress = loan.totalAmount == 0 ? 1.0 : ledger.paidAmount / loan.totalAmount;
    final next = ledger.nextDue;
    final paid = ledger.status == LoanStatus.paid;
    return Card(
      child: InkWell(
        onTap: () => context.push('/prestamos/${loan.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MoneyText(loan.principal, style: figureStyle(size: 17, weight: FontWeight.w700, color: p.text)),
                        const SizedBox(height: 2),
                        Text('${loan.frequency.label} · ${loan.installmentsCount} cuotas · ${formatDateShort(loan.startDate)}',
                            style: TextStyle(color: p.textSecondary, fontSize: 13)),
                      ],
                    ),
                  ),
                  StatusChip.loan(ledger.status),
                ],
              ),
              const SizedBox(height: 14),
              AppProgressBar(
                value: progress,
                semanticsLabel: 'Pagado',
                color: ledger.status == LoanStatus.overdue ? p.danger : (paid ? p.success : p.primary),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text('Saldo ', style: TextStyle(color: p.textSecondary, fontSize: 13)),
                  MoneyText(ledger.balance, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: p.text)),
                  const Spacer(),
                  if (ledger.overdueAmount > 0)
                    Text.rich(
                      TextSpan(children: [
                        const TextSpan(text: 'Vencido '),
                        TextSpan(text: formatMoney(ledger.overdueAmount), style: const TextStyle(fontFeatures: tabularFigures)),
                      ]),
                      style: TextStyle(color: p.danger, fontWeight: FontWeight.w600, fontSize: 13),
                    )
                  else if (next != null)
                    Text('Próxima ${formatDateShort(next.dueDate)}', style: TextStyle(color: p.textSecondary, fontSize: 13))
                  else
                    Text('${(progress * 100).round()} % pagado', style: TextStyle(color: p.success, fontSize: 13, fontWeight: FontWeight.w600)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
