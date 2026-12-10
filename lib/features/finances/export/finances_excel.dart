import '../../../core/export/xlsx_writer.dart';
import '../../../core/utils/date_only.dart';
import '../../../core/utils/money.dart';
import '../domain/finances.dart';
import '../domain/movement.dart';

/// Excel export of "Cuentas" (docs/DISENO.md 8b): a "Resumen" sheet with the 12 months (Ganancia, Otros
/// ingresos, Total, Gastos, Queda) and a "Movimientos" sheet with the detail. Total and Queda are formulas with
/// their values cached, so the file reads right in any viewer and still recalculates if the user edits a number.
/// Port of web/src/app/features/finances/export/finances-excel.ts.

const _brand = 'FF0F766E';
const _brandSoft = 'FFE6F4F1';
const _text = 'FF0B1220';
const _muted = 'FF5B6676';
const _border = 'FFD5DCE4';
const _zebra = 'FFF5F7FA';
const _success = 'FF15803D';
const _danger = 'FFB91C1C';
const _white = 'FFFFFFFF';

/// S/ 1,234.50; negatives in red with a minus sign; zero as a dash so empty months don't look like data.
const financesMoneyFormat = '"S/" #,##0.00;[Red]-"S/" #,##0.00;"–"';

const _thin = XlsxBorder('thin', _border);
const _grid = XlsxStyle(top: _thin, left: _thin, bottom: _thin, right: _thin);

const _monthNames = [
  'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio', //
  'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
];

/// `2025-03` → `Marzo`.
String monthLabel(String month) => _monthNames[int.parse(month.substring(5, 7)) - 1];

String financesFileName(int year) => 'Cuentas-$year.xlsx';

double _money(Cents c) => c / 100;

/// Builds the .xlsx bytes. [movements] may contain any year: only the ones of `finances.year` that count
/// (not deleted, not rejected by the server) are listed, the same ones the totals use.
List<int> buildFinancesExcel({required YearFinances finances, required List<Movement> movements, required DateOnly generatedOn}) {
  final wb = XlsxWorkbook(creator: 'Cobranza');
  _addSummarySheet(wb, finances, generatedOn);
  final year = '${finances.year}'.padLeft(4, '0');
  _addMovementsSheet(wb, finances.year, movements.where((m) => countsInFinances(m) && m.date.startsWith('$year-')).toList());
  return wb.save();
}

XlsxSheet _sheet(XlsxWorkbook wb, String name, List<double> widths) {
  final ws = wb.addSheet(name)
    ..showGridLines = false
    ..frozenRows = 4
    ..defaultRowHeight = 20
    ..pageSetup = const XlsxPageSetup(fitToWidth: 1, fitToHeight: 0);
  for (final (i, w) in widths.indexed) {
    ws.columnWidths[i + 1] = w;
  }
  return ws;
}

void _addSummarySheet(XlsxWorkbook wb, YearFinances finances, DateOnly generatedOn) {
  final ws = _sheet(wb, 'Resumen ${finances.year}', [18, 16, 17, 16, 16, 17]);
  _title(ws, 'Cuentas ${finances.year}');
  _subtitle(ws, 'Ganancia de los préstamos, otros ingresos y gastos de cada mes · Generado el ${_formatDate(generatedOn)}');
  _header(ws, 4, ['Mes', 'Ganancia', 'Otros ingresos', 'Total', 'Gastos', 'Queda']);

  const first = 5;
  for (final (i, m) in finances.months.indexed) {
    final r = first + i;
    final s = m.summary;
    _values(ws, r, [monthLabel(m.month), _money(s.interestEarned), _money(s.otherIncome), _money(s.total), _money(s.expenses), _money(s.net)]);
    ws.cell(r, 4).formula = 'B$r+C$r';
    ws.cell(r, 6).formula = 'D$r-E$r';
    _bodyRow(ws, r, i.isOdd);
    final color = s.net < 0 ? _danger : (s.net > 0 ? _success : _muted);
    _font(ws.cell(r, 6), XlsxFont(bold: true, color: color));
  }

  final last = first + finances.months.length - 1;
  final t = finances.totals;
  final tr = last + 1;
  _values(ws, tr, ['Total del año', _money(t.interestEarned), _money(t.otherIncome), _money(t.total), _money(t.expenses), _money(t.net)]);
  for (var c = 2; c <= 6; c++) {
    final col = columnLetter(c);
    ws.cell(tr, c).formula = 'SUM($col$first:$col$last)';
  }
  _totalsRow(ws, tr);
  _font(ws.cell(tr, 6), XlsxFont(bold: true, size: 12, color: t.net < 0 ? _danger : _brand));

  final notesStart = last + 3;
  const notes = [
    ('Cómo leer esta hoja', true),
    ('Ganancia: interés cobrado de los préstamos en el mes. La mora no se suma.', false),
    ('Otros ingresos y Gastos: lo que anotaste en Cuentas, fuera del negocio. El detalle está en la hoja "Movimientos".', false),
    ('Total = Ganancia + Otros ingresos.   Queda = Total − Gastos (en rojo cuando es negativo).', false),
  ];
  for (final (i, (text, bold)) in notes.indexed) {
    final r = notesStart + i;
    ws.merge(r, 1, r, 6);
    ws.cell(r, 1)
      ..value = text
      ..style = XlsxStyle(font: XlsxFont(size: bold ? 11 : 10, bold: bold, color: bold ? _text : _muted), wrap: true);
    ws.rowHeights[r] = bold ? 20 : 18;
  }
}

void _addMovementsSheet(XlsxWorkbook wb, int year, List<Movement> movements) {
  final ws = _sheet(wb, 'Movimientos $year', [13, 13, 11, 42, 16, 16]);
  _title(ws, 'Movimientos $year');
  _subtitle(ws, 'Otros ingresos y gastos fuera del negocio de préstamos, del más antiguo al más reciente');
  _header(ws, 4, ['Fecha', 'Mes', 'Tipo', 'Descripción', 'Ingreso', 'Gasto']);

  final sorted = [...movements]..sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      return byDate != 0 ? byDate : a.createdAt.compareTo(b.createdAt);
    });
  const first = 5;
  if (sorted.isEmpty) {
    ws.merge(first, 1, first, 6);
    ws.cell(first, 1)
      ..value = 'Sin movimientos en $year.'
      ..style = const XlsxStyle(font: XlsxFont(italic: true, color: _muted), hAlign: XlsxHAlign.center);
    ws.rowHeights[first] = 24;
    return;
  }

  for (final (i, m) in sorted.indexed) {
    final r = first + i;
    final income = m.isIncome;
    _values(ws, r, [
      toUtcDate(m.date),
      monthLabel(monthOf(m.date)),
      income ? 'Ingreso' : 'Gasto',
      m.description,
      income ? _money(m.amount) : null,
      income ? null : _money(m.amount),
    ]);
    _bodyRow(ws, r, i.isOdd);
    final date = ws.cell(r, 1);
    date.style = date.style.copyWith(numFmt: 'dd/mm/yyyy', hAlign: XlsxHAlign.left, indent: 1);
    _font(ws.cell(r, 3), XlsxFont(bold: true, color: income ? _success : _danger));
    for (final c in [2, 3, 4]) {
      final cell = ws.cell(r, c);
      cell.style = XlsxStyle(
        font: cell.style.font,
        fill: cell.style.fill,
        hAlign: XlsxHAlign.left,
        top: _thin,
        left: _thin,
        bottom: _thin,
        right: _thin,
      );
    }
  }

  final last = first + sorted.length - 1;
  Cents sum(MovementType type) => sorted.where((m) => m.type == type).fold(0, (s, m) => s + m.amount);
  final tr = last + 1;
  _values(ws, tr, [
    'Total',
    null,
    null,
    '${sorted.length} ${sorted.length == 1 ? 'movimiento' : 'movimientos'}',
    _money(sum(MovementType.income)),
    _money(sum(MovementType.expense)),
  ]);
  ws.cell(tr, 5).formula = 'SUM(E$first:E$last)';
  ws.cell(tr, 6).formula = 'SUM(F$first:F$last)';
  _totalsRow(ws, tr);
  final desc = ws.cell(tr, 4);
  desc.style = desc.style.copyWith(hAlign: XlsxHAlign.left, indent: 0, numFmt: 'General');
  _font(ws.cell(tr, 5), const XlsxFont(bold: true, color: _success));
  _font(ws.cell(tr, 6), const XlsxFont(bold: true, color: _danger));

  ws.autoFilter = 'A4:${cellRef(last, 6)}';
}

void _values(XlsxSheet ws, int r, List<Object?> values) {
  for (final (i, v) in values.indexed) {
    ws.cell(r, i + 1).value = v;
  }
}

void _font(XlsxCell cell, XlsxFont font) => cell.style = cell.style.copyWith(font: font);

void _title(XlsxSheet ws, String text) {
  ws.merge(1, 1, 1, 6);
  ws.cell(1, 1)
    ..value = text
    ..style = const XlsxStyle(font: XlsxFont(size: 18, bold: true, color: _brand));
  ws.rowHeights[1] = 32;
}

void _subtitle(XlsxSheet ws, String text) {
  ws.merge(2, 1, 2, 6);
  ws.cell(2, 1)
    ..value = text
    ..style = const XlsxStyle(font: XlsxFont(size: 10, color: _muted));
  ws.rowHeights[2] = 18;
}

void _header(XlsxSheet ws, int r, List<String> labels) {
  ws.rowHeights[r] = 26;
  for (final (i, label) in labels.indexed) {
    ws.cell(r, i + 1)
      ..value = label
      ..style = _grid.copyWith(
        fill: _brand,
        font: const XlsxFont(bold: true, color: _white),
        hAlign: i == 0 ? XlsxHAlign.left : XlsxHAlign.center,
        indent: i == 0 ? 1 : 0,
      );
  }
}

void _bodyRow(XlsxSheet ws, int r, bool zebra) {
  ws.rowHeights[r] = 21;
  for (var c = 1; c <= 6; c++) {
    final cell = ws.cell(r, c);
    cell.style = _grid.copyWith(
      fill: zebra ? _zebra : null,
      font: const XlsxFont(color: _text),
      hAlign: c == 1 ? XlsxHAlign.left : XlsxHAlign.right,
      indent: 1,
      numFmt: c == 1 ? null : financesMoneyFormat,
    );
  }
}

void _totalsRow(XlsxSheet ws, int r) {
  ws.rowHeights[r] = 26;
  const top = XlsxBorder('medium', _brand);
  for (var c = 1; c <= 6; c++) {
    final cell = ws.cell(r, c);
    cell.style = _grid.copyWith(
      fill: _brandSoft,
      top: top,
      bottom: top,
      font: const XlsxFont(bold: true, color: _text),
      hAlign: c == 1 ? XlsxHAlign.left : XlsxHAlign.right,
      indent: 1,
      numFmt: c == 1 ? null : financesMoneyFormat,
    );
  }
}

String _formatDate(DateOnly date) {
  final p = date.split('-');
  return '${p[2]}/${p[1]}/${p[0]}';
}
