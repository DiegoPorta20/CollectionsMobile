import 'dart:convert';

import 'package:collections/features/loans/cartilla/cartilla.dart';
import 'package:collections/features/loans/cartilla/cartilla_excel.dart';
import 'package:collections/features/loans/cartilla/cartilla_pdf.dart';
import 'package:collections/features/loans/domain/loan.dart';
import 'package:collections/features/loans/domain/loan_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../xlsx_reader.dart';
import 'cartilla_fixtures.dart';

int pdfPages(List<int> bytes) => RegExp(r'/Type\s*/Page(?![a-zA-Z])').allMatches(latin1.decode(bytes)).length;

void main() {
  group('buildCartilla', () {
    test('header data of the weekly loan', () {
      final c = weeklyCartilla();
      expect(c.clientName, 'ELOÍSA VENTURA SALAZAR');
      expect(c.addressPhone, 'Jr. Las Flores 123, Huancayo / 987654321');
      expect(c.principal, 100000);
      expect(c.credit, 'SEMANAL');
      expect(c.termLabel, '4 cuotas');
      expect(c.startDateLabel, '01/01/2025');
      expect(c.analyst, 'MARITZA ÑAÑA ROJAS');
      expect(c.analystPhone, '966047465');
      expect(c.pages.single.map((r) => r.dateLabel), ['mié, 08/01', 'mié, 15/01', 'mié, 22/01', 'mié, 29/01']);
      expect(c.pages.single.every((r) => r.amount == 27500 && r.lateFee == 100), isTrue);
    });

    test('daily dates skip Sundays', () {
      final rows = dailyCartilla().pages.single;
      expect(rows, hasLength(30));
      expect(rows.first.dateLabel, 'lun, 09/11');
      expect(rows[5].dateLabel, 'sáb, 14/11');
      expect(rows[6].dateLabel, 'lun, 16/11');
      expect(rows.last.dateLabel, 'sáb, 12/12');
      expect(rows.any((r) => r.dateLabel.startsWith('dom')), isFalse);
      expect(rows.every((r) => r.amount == 2200 && r.lateFee == 50), isTrue);
    });

    test('pages of 30 rows, always at least one', () {
      expect(dailyCartilla(installments: 45).pages.map((p) => p.length), [30, 15]);
      expect(dailyCartilla(installments: 60).pages.map((p) => p.length), [30, 30]);
      final loan = cartillaLoan(principal: 1000, frequency: Frequency.monthly, installments: 1, startDate: '2025-01-01');
      expect(buildCartilla(loan, const <ScheduledInstallment>[], eloisa).pages, [isEmpty]);
      expect(buildCartilla(loan, scheduleOf(loan), eloisa).termLabel, '1 cuota');
    });

    test('address and phone only when present', () {
      final loan = cartillaLoan(principal: 1000, frequency: Frequency.weekly, installments: 4, startDate: '2025-01-01');
      expect(buildCartilla(loan, scheduleOf(loan), const CartillaClient(fullName: 'Ana', phone: ' 999 ')).addressPhone, '999');
      expect(buildCartilla(loan, scheduleOf(loan), const CartillaClient(fullName: 'Ana')).addressPhone, '');
    });

    test('file name without accents', () {
      expect(dailyCartilla().fileBaseName, 'Cartilla-EloisaVenturaSalazar-2026-11-07');
      expect(fileSafeName('Eloísa Ñaña de la Cruz'), 'EloisaNanaDeLaCruz');
      expect(fileSafeName('  '), 'Cliente');
      expect(cartillaPdfFileName(weeklyCartilla()), 'Cartilla-EloisaVenturaSalazar-2025-01-01.pdf');
      expect(cartillaExcelFileName(weeklyCartilla()), 'Cartilla-EloisaVenturaSalazar-2025-01-01.xlsx');
    });

    test('labels', () {
      expect(cartillaDateLabel('2026-11-30'), 'lun, 30/11');
      expect(cartillaMoney(110000), 'S/ 1,100.00');
      expect(cartillaLateFee(0), '');
      expect(cartillaLateFee(100), 'S/ 1.00');
    });
  });

  group('buildCartillaPdf', () {
    test('one A4 page up to 30 installments, then one per 30', () async {
      final logo = cartillaLogo();
      final daily = await buildCartillaPdf(dailyCartilla(), logo: logo, compress: false);
      expect(latin1.decode(daily.sublist(0, 5)), '%PDF-');
      expect(pdfPages(daily), 1);
      expect(pdfPages(await buildCartillaPdf(dailyCartilla(installments: 45), logo: logo, compress: false)), 2);
      expect(pdfPages(await buildCartillaPdf(weeklyCartilla(), logo: logo, compress: false)), 1);
      // Compressed output (the one the app shares) builds too.
      expect((await buildCartillaPdf(weeklyCartilla(), logo: logo)).length, greaterThan(1000));
    });
  });

  group('buildCartillaExcel', () {
    test('both halves side by side with the key cells', () {
      final x = XlsxReadBack(buildCartillaExcel(weeklyCartilla(), logo: cartillaLogo()));
      final cells = x.cells['Cartilla']!;
      expect(cells['A1'], 'COPIA DEL CLIENTE');
      expect(cells['H1'], 'COPIA DE CONTROL');
      for (final col in ['C', 'J']) {
        expect(cells['${col}3'], 'ELOÍSA VENTURA SALAZAR');
        expect(cells['${col}5'], 'Jr. Las Flores 123, Huancayo / 987654321');
        expect(cells['${col}7'], 'SEMANAL');
      }
      expect(cells['E5'], '1000');
      expect(cells['D7'], '4 cuotas');
      expect(cells['E7'], '01/01/2025');
      expect([for (final c in 'ABCDE'.split('')) cells['${c}9']], ['N°', 'FECHA', 'CUOTA', 'MORA', 'FIRMA']);
      expect([cells['A10'], cells['B10'], cells['C10'], cells['D10']], ['1', 'mié, 08/01', '275', '1']);
      expect(cells['B13'], 'mié, 29/01');
      expect(cells['A15'], 'ANALISTA: MARITZA ÑAÑA ROJAS');
      expect(cells['K15'], 'CELULAR: 966047465');
      expect(cells['F2'], '✂ cortar aquí');

      final sheet = x.sheetXml['Cartilla']!;
      expect(sheet, contains('showGridLines="0"'));
      expect(sheet, contains('orientation="landscape"'));
      expect(sheet, contains('paperSize="9"'));
      expect(sheet, contains('fitToWidth="1"'));
      expect(sheet, contains('<mergeCell ref="A2:B7"/>'));
      expect(x.part('xl/workbook.xml'), contains("'Cartilla'!\$A\$1:\$L\$15"));
      expect(RegExp('<xdr:pic>').allMatches(x.part('xl/drawings/drawing1.xml')!).length, 2);
      expect(x.hasPart('xl/media/image1.png'), isTrue);
    });

    test('more than 30 installments: next block after a page break, at 100 %', () {
      final x = XlsxReadBack(buildCartillaExcel(dailyCartilla(installments: 45), logo: cartillaLogo()));
      final cells = x.cells['Cartilla']!;
      // Block 1: rows 1..41 (30 installments); block 2 starts at 42.
      expect(cells['E1'], 'Hoja 1 de 2');
      expect(cells['A39'], '30');
      expect(cells['A42'], 'COPIA DEL CLIENTE');
      expect(cells['E42'], 'Hoja 2 de 2');
      expect(cells['A51'], '31');
      final sheet = x.sheetXml['Cartilla']!;
      expect(sheet, contains('<brk id="41" max="16383" man="1"/>'));
      expect(sheet, contains('scale="100"'));
      expect(sheet, isNot(contains('fitToPage')));
      expect(RegExp('<xdr:pic>').allMatches(x.part('xl/drawings/drawing1.xml')!).length, 4);
    });
  });
}
