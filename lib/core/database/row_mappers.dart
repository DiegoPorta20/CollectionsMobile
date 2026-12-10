import 'package:drift/drift.dart';

import '../../features/clients/domain/client.dart';
import '../../features/finances/domain/movement.dart';
import '../../features/loans/domain/loan.dart';
import '../../features/payments/domain/payment.dart';
import '../utils/clock.dart';
import 'app_database.dart';

/// Conversions between drift rows and domain entities.

Client clientFromRow(ClientRow r) => Client(
      id: r.id,
      fullName: r.fullName,
      phone: r.phone,
      documentId: r.documentId,
      address: r.address,
      notes: r.notes,
      createdAt: millisToUtc(r.createdAt),
      updatedAt: millisToUtc(r.updatedAt),
      deletedAt: r.deletedAt == null ? null : millisToUtc(r.deletedAt!),
    );

ClientsCompanion clientToCompanion(Client c, {required bool dirty}) => ClientsCompanion(
      id: Value(c.id),
      fullName: Value(c.fullName),
      phone: Value(c.phone),
      documentId: Value(c.documentId),
      address: Value(c.address),
      notes: Value(c.notes),
      createdAt: Value(c.createdAt.millisecondsSinceEpoch),
      updatedAt: Value(c.updatedAt.millisecondsSinceEpoch),
      deletedAt: Value(c.deletedAt?.millisecondsSinceEpoch),
      dirty: Value(dirty),
      syncError: const Value(null),
    );

Loan loanFromRow(LoanRow r) => Loan(
      id: r.id,
      clientId: r.clientId,
      principal: r.principal,
      interestRate: r.interestRate,
      frequency: Frequency.fromApi(r.frequency),
      installmentsCount: r.installmentsCount,
      startDate: r.startDate,
      firstDueDate: r.firstDueDate,
      interestAmount: r.interestAmount,
      totalAmount: r.totalAmount,
      lateFeePerInstallment: r.lateFeePerInstallment,
      notes: r.notes,
      createdAt: millisToUtc(r.createdAt),
      updatedAt: millisToUtc(r.updatedAt),
      deletedAt: r.deletedAt == null ? null : millisToUtc(r.deletedAt!),
    );

LoansCompanion loanToCompanion(Loan l, {required bool dirty}) => LoansCompanion(
      id: Value(l.id),
      clientId: Value(l.clientId),
      principal: Value(l.principal),
      interestRate: Value(l.interestRate),
      frequency: Value(l.frequency.apiValue),
      installmentsCount: Value(l.installmentsCount),
      startDate: Value(l.startDate),
      firstDueDate: Value(l.firstDueDate),
      interestAmount: Value(l.interestAmount),
      totalAmount: Value(l.totalAmount),
      lateFeePerInstallment: Value(l.lateFeePerInstallment),
      notes: Value(l.notes),
      createdAt: Value(l.createdAt.millisecondsSinceEpoch),
      updatedAt: Value(l.updatedAt.millisecondsSinceEpoch),
      deletedAt: Value(l.deletedAt?.millisecondsSinceEpoch),
      dirty: Value(dirty),
      syncError: const Value(null),
    );

Payment paymentFromRow(PaymentRow r) => Payment(
      id: r.id,
      loanId: r.loanId,
      amount: r.amount,
      lateFee: r.lateFee,
      paidAt: r.paidAt,
      note: r.note,
      createdAt: millisToUtc(r.createdAt),
      updatedAt: millisToUtc(r.updatedAt),
      deletedAt: r.deletedAt == null ? null : millisToUtc(r.deletedAt!),
      syncError: r.syncError,
    );

PaymentsCompanion paymentToCompanion(Payment p, {required bool dirty}) => PaymentsCompanion(
      id: Value(p.id),
      loanId: Value(p.loanId),
      amount: Value(p.amount),
      lateFee: Value(p.lateFee),
      paidAt: Value(p.paidAt),
      note: Value(p.note),
      createdAt: Value(p.createdAt.millisecondsSinceEpoch),
      updatedAt: Value(p.updatedAt.millisecondsSinceEpoch),
      deletedAt: Value(p.deletedAt?.millisecondsSinceEpoch),
      dirty: Value(dirty),
      syncError: const Value(null),
    );

Movement movementFromRow(MovementRow r) => Movement(
      id: r.id,
      type: MovementType.fromApi(r.type),
      amount: r.amount,
      date: r.date,
      description: r.description,
      createdAt: millisToUtc(r.createdAt),
      updatedAt: millisToUtc(r.updatedAt),
      deletedAt: r.deletedAt == null ? null : millisToUtc(r.deletedAt!),
      syncError: r.syncError,
    );

MovementsCompanion movementToCompanion(Movement m, {required bool dirty}) => MovementsCompanion(
      id: Value(m.id),
      type: Value(m.type.apiValue),
      amount: Value(m.amount),
      date: Value(m.date),
      description: Value(m.description),
      createdAt: Value(m.createdAt.millisecondsSinceEpoch),
      updatedAt: Value(m.updatedAt.millisecondsSinceEpoch),
      deletedAt: Value(m.deletedAt?.millisecondsSinceEpoch),
      dirty: Value(dirty),
      syncError: const Value(null),
    );