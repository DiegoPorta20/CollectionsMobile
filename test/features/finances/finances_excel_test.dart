import 'package:collections/features/finances/domain/finances.dart';
import 'package:collections/features/finances/export/finances_excel.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../xlsx_reader.dart';

void main() {
  final loan = makeLoan('a', 100000, '2025-01-01');
  final payments = report(loan, [pay('a', 27500, '2025-01-08'), pay('a', 55000, '2025-02-05')], '2025-12-07').ledger.payments;
  final movements = [
    income(150000, '2025-01-15', description: 'Yape Percy'),
    expense(8000, '2025-01-20', description: 'Luz'),
    expense(250000, '2025-02-03', description: 'Alquiler'),
    expense(999, '2025-02-04', description: 'Borrado', deleted: true),
    expense(777, '2025-02-04', description: 'Rechazado', syncError: 'x'),
    income(5000, '2024-12-31', description: 'Otro año'),
  ];
  final finances = buildYearFinances(2025, payments, movements);

  test('file name', () => expect(financesFileName(2025), 'Cuentas-2025.xlsx'));

  test('Resumen: months, formulas with cached values, totals and notes', () {
    final x = XlsxReadBack(buildFinancesExcel(finances: finances, movements: movements, generatedOn: '2025-12-07'));
    expect(x.cells.keys, ['Resumen 2025', 'Movimientos 2025']);
    final s = x.cells['Resumen 2025']!;
    final f = x.formulas['Resumen 2025']!;
    expect(s['A1'], 'Cuentas 2025');
    expect(s['A2'], contains('Generado el 07/12/2025'));
    expect([for (final c in 'ABCDEF'.split('')) s['${c}4']], ['Mes', 'Ganancia', 'Otros ingresos', 'Total', 'Gastos', 'Queda']);
    expect(s['A5'], 'Enero');
    expect(s['A16'], 'Diciembre');
    expect(f['D5'], 'B5+C5');
    expect(f['F5'], 'D5-E5');
    expect(double.parse(s['C5']!), 1500);
    expect(double.parse(s['D5']!), finances.months[0].summary.total / 100);
    expect(double.parse(s['F6']!), finances.months[1].summary.net / 100);
    expect(finances.months[1].summary.net, isNegative);
    expect(s['A17'], 'Total del año');
    expect(f['F17'], 'SUM(F5:F16)');
    expect(double.parse(s['F17']!), finances.totals.net / 100);
    expect(s['A19'], 'Cómo leer esta hoja');
    final sheet = x.sheetXml['Resumen 2025']!;
    expect(sheet, contains('state="frozen"'));
    expect(sheet, contains('showGridLines="0"'));
    final styles = x.part('xl/styles.xml')!;
    expect(styles, contains('formatCode="&quot;S/&quot; #,##0.00;[Red]-&quot;S/&quot; #,##0.00;&quot;–&quot;"'));
    expect(styles, contains('FF0F766E'));
    expect(styles, contains('FFF5F7FA'));
  });

  test('Movimientos: only the year and the ones that count, oldest first, totals and filter', () {
    final x = XlsxReadBack(buildFinancesExcel(finances: finances, movements: movements, generatedOn: '2025-12-07'));
    final s = x.cells['Movimientos 2025']!;
    expect([for (final c in 'ABCDEF'.split('')) s['${c}4']], ['Fecha', 'Mes', 'Tipo', 'Descripción', 'Ingreso', 'Gasto']);
    expect([s['D5'], s['D6'], s['D7']], ['Yape Percy', 'Luz', 'Alquiler']);
    expect(s['A5'], '45672'); // 15/01/2025 as an Excel date
    expect([s['B5'], s['C5'], s['E5'], s['F5']], ['Enero', 'Ingreso', '1500', null]);
    expect([s['C6'], s['E6'], s['F6']], ['Gasto', null, '80']);
    expect(s['A8'], 'Total');
    expect(s['D8'], '3 movimientos');
    expect(x.formulas['Movimientos 2025']!['F8'], 'SUM(F5:F7)');
    expect(double.parse(s['F8']!), 2580);
    expect(x.sheetXml['Movimientos 2025'], contains('<autoFilter ref="A4:F7"/>'));
  });

  test('a year without movements says so', () {
    final empty = buildYearFinances(2030, const [], const []);
    final x = XlsxReadBack(buildFinancesExcel(finances: empty, movements: const [], generatedOn: '2030-01-01'));
    expect(x.cells['Movimientos 2030']!['A5'], 'Sin movimientos en 2030.');
    expect(x.formulas['Resumen 2030']!['B17'], 'SUM(B5:B16)');
  });
}
