import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../utils/clock.dart';
import '../utils/money.dart';

/// JSON <-> drift rows for `POST /sync` (shapes in docs/API.md and backend sync.controller.ts).

String _iso(int millis) => isoUtc(millisToUtc(millis));
String? _isoOrNull(int? millis) => millis == null ? null : _iso(millis);
int _millis(Object? value) => parseIsoUtc(value as String).millisecondsSinceEpoch;
int? _millisOrNull(Object? value) => value == null ? null : _millis(value);
String? _text(Object? value) => value == null ? null : '$value';
int _cents(Object? value) => toCents(value as num);

Map<String, dynamic> _meta(String id, int createdAt, int updatedAt, int? deletedAt) => {
      'id': id,
      'createdAt': _iso(createdAt),
      'updatedAt': _iso(updatedAt),
      'deletedAt': _isoOrNull(deletedAt),
    };

Map<String, dynamic> clientRowToJson(ClientRow r) => {
      ..._meta(r.id, r.createdAt, r.updatedAt, r.deletedAt),
      'fullName': r.fullName,
      'phone': r.phone,
      'documentId': r.documentId,
      'address': r.address,
      'notes': r.notes,
    };

Map<String, dynamic> loanRowToJson(LoanRow r) => {
      ..._meta(r.id, r.createdAt, r.updatedAt, r.deletedAt),
      'clientId': r.clientId,
      'principal': fromCents(r.principal),
      'interestRate': r.interestRate,
      'frequency': r.frequency,
      'installmentsCount': r.installmentsCount,
      'startDate': r.startDate,
      'firstDueDate': r.firstDueDate,
      'interestAmount': fromCents(r.interestAmount),
      'totalAmount': fromCents(r.totalAmount),
      'lateFeePerInstallment': fromCents(r.lateFeePerInstallment),
      'notes': r.notes,
    };

Map<String, dynamic> paymentRowToJson(PaymentRow r) => {
      ..._meta(r.id, r.createdAt, r.updatedAt, r.deletedAt),
      'loanId': r.loanId,
      'amount': fromCents(r.amount),
      'lateFee': fromCents(r.lateFee),
      'paidAt': r.paidAt,
      'note': r.note,
    };

Map<String, dynamic> movementRowToJson(MovementRow r) => {
      ..._meta(r.id, r.createdAt, r.updatedAt, r.deletedAt),
      'type': r.type,
      'amount': fromCents(r.amount),
      'date': r.date,
      'description': r.description,
    };

/// Remote records are stored clean (not dirty) and without a sync error.
ClientsCompanion clientFromJson(Map<String, dynamic> j) => ClientsCompanion(
      id: Value(j['id'] as String),
      fullName: Value(j['fullName'] as String),
      phone: Value(_text(j['phone'])),
      documentId: Value(_text(j['documentId'])),
      address: Value(_text(j['address'])),
      notes: Value(_text(j['notes'])),
      createdAt: Value(_millis(j['createdAt'])),
      updatedAt: Value(_millis(j['updatedAt'])),
      deletedAt: Value(_millisOrNull(j['deletedAt'])),
      dirty: const Value(false),
      syncError: const Value(null),
    );

LoansCompanion loanFromJson(Map<String, dynamic> j) => LoansCompanion(
      id: Value(j['id'] as String),
      clientId: Value(j['clientId'] as String),
      principal: Value(_cents(j['principal'])),
      interestRate: Value((j['interestRate'] as num).toDouble()),
      frequency: Value(j['frequency'] as String),
      installmentsCount: Value((j['installmentsCount'] as num).toInt()),
      startDate: Value(j['startDate'] as String),
      firstDueDate: Value(j['firstDueDate'] as String),
      interestAmount: Value(_cents(j['interestAmount'])),
      totalAmount: Value(_cents(j['totalAmount'])),
      lateFeePerInstallment: Value(_cents(j['lateFeePerInstallment'] ?? 0)),
      notes: Value(_text(j['notes'])),
      createdAt: Value(_millis(j['createdAt'])),
      updatedAt: Value(_millis(j['updatedAt'])),
      deletedAt: Value(_millisOrNull(j['deletedAt'])),
      dirty: const Value(false),
      syncError: const Value(null),
    );

PaymentsCompanion paymentFromJson(Map<String, dynamic> j) => PaymentsCompanion(
      id: Value(j['id'] as String),
      loanId: Value(j['loanId'] as String),
      amount: Value(_cents(j['amount'])),
      lateFee: Value(_cents(j['lateFee'] ?? 0)),
      paidAt: Value(j['paidAt'] as String),
      note: Value(_text(j['note'])),
      createdAt: Value(_millis(j['createdAt'])),
      updatedAt: Value(_millis(j['updatedAt'])),
      deletedAt: Value(_millisOrNull(j['deletedAt'])),
      dirty: const Value(false),
      syncError: const Value(null),
    );

MovementsCompanion movementFromJson(Map<String, dynamic> j) => MovementsCompanion(
      id: Value(j['id'] as String),
      type: Value(j['type'] as String),
      amount: Value(_cents(j['amount'])),
      date: Value(j['date'] as String),
      description: Value(j['description'] as String),
      createdAt: Value(_millis(j['createdAt'])),
      updatedAt: Value(_millis(j['updatedAt'])),
      deletedAt: Value(_millisOrNull(j['deletedAt'])),
      dirty: const Value(false),
      syncError: const Value(null),
    );