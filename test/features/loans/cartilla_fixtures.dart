import 'dart:io';
import 'dart:typed_data';

import 'package:collections/features/loans/cartilla/cartilla.dart';
import 'package:collections/features/loans/domain/loan.dart';
import 'package:collections/features/loans/domain/loan_calculator.dart';

/// Same samples as web/src/app/features/loans/cartilla/cartilla.fixtures.ts.

Loan cartillaLoan({
  required int principal,
  required Frequency frequency,
  required int installments,
  required String startDate,
  int lateFee = 0,
  double rate = 10,
}) {
  final calc = calculateLoan(LoanTerms(
    principal: principal,
    interestRate: rate,
    frequency: frequency,
    installmentsCount: installments,
    startDate: startDate,
  ));
  final at = DateTime.parse('${startDate}T10:00:00Z');
  return Loan(
    id: 'loan-$startDate',
    clientId: 'client-1',
    principal: principal,
    interestRate: rate,
    frequency: frequency,
    installmentsCount: installments,
    startDate: startDate,
    firstDueDate: calc.firstDueDate,
    interestAmount: calc.interestAmount,
    totalAmount: calc.totalAmount,
    lateFeePerInstallment: lateFee,
    createdAt: at,
    updatedAt: at,
  );
}

const eloisa = CartillaClient(fullName: 'Eloísa Ventura Salazar', phone: '987654321', address: 'Jr. Las Flores 123, Huancayo');

/// S/ 1,000.00, 4 weekly installments of S/ 275.00, mora S/ 1.00, 01/01/2025.
Cartilla weeklyCartilla() {
  final loan = cartillaLoan(principal: 100000, frequency: Frequency.weekly, installments: 4, startDate: '2025-01-01', lateFee: 100);
  return buildCartilla(loan, scheduleOf(loan), eloisa);
}

/// S/ 600.00, 30 daily installments of S/ 22.00, mora S/ 0.50, 07/11/2026.
Cartilla dailyCartilla({int installments = 30}) {
  final loan =
      cartillaLoan(principal: 60000, frequency: Frequency.daily, installments: installments, startDate: '2026-11-07', lateFee: 50);
  return buildCartilla(loan, scheduleOf(loan), eloisa);
}

Uint8List cartillaLogo() => File('assets/images/logo-cartilla.png').readAsBytesSync();
