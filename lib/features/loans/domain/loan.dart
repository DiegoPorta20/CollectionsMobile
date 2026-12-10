import '../../../core/utils/date_only.dart';
import '../../../core/utils/money.dart';

enum Frequency {
  daily('DAILY', 30, 'Diario'),
  weekly('WEEKLY', 4, 'Semanal'),
  biweekly('BIWEEKLY', 2, 'Quincenal'),
  monthly('MONTHLY', 1, 'Mensual');

  const Frequency(this.apiValue, this.installmentsPerMonth, this.label);

  final String apiValue;
  final int installmentsPerMonth;
  final String label;

  static Frequency fromApi(String value) =>
      Frequency.values.firstWhere((f) => f.apiValue == value, orElse: () => throw FormatException('Frecuencia desconocida: $value'));
}

enum InstallmentStatus {
  paid('Pagada'),
  partial('Parcial'),
  pending('Pendiente'),
  overdue('Vencida');

  const InstallmentStatus(this.label);
  final String label;
}

enum LoanStatus {
  active('Al día'),
  overdue('Atrasado'),
  paid('Pagado');

  const LoanStatus(this.label);
  final String label;
}

class Loan {
  const Loan({
    required this.id,
    required this.clientId,
    required this.principal,
    required this.interestRate,
    required this.frequency,
    required this.installmentsCount,
    required this.startDate,
    required this.firstDueDate,
    required this.interestAmount,
    required this.totalAmount,
    this.lateFeePerInstallment = 0,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String clientId;
  final Cents principal;

  /// Monthly interest rate in percent, e.g. 10 = 10 % per month.
  final double interestRate;
  final Frequency frequency;
  final int installmentsCount;
  final DateOnly startDate;
  final DateOnly firstDueDate;
  final Cents interestAmount;
  final Cents totalAmount;

  /// Late fee printed per installment on the cartilla (informative, not accounted). See docs/CALCULOS.md.
  final Cents lateFeePerInstallment;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  Loan copyWith({Cents? lateFeePerInstallment, String? Function()? notes, DateTime? updatedAt, DateTime? Function()? deletedAt}) {
    return Loan(
      id: id,
      clientId: clientId,
      principal: principal,
      interestRate: interestRate,
      frequency: frequency,
      installmentsCount: installmentsCount,
      startDate: startDate,
      firstDueDate: firstDueDate,
      interestAmount: interestAmount,
      totalAmount: totalAmount,
      lateFeePerInstallment: lateFeePerInstallment ?? this.lateFeePerInstallment,
      notes: notes != null ? notes() : this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt != null ? deletedAt() : this.deletedAt,
    );
  }
}
