import 'dart:typed_data';

import '../../../core/export/xlsx_writer.dart';
import 'cartilla.dart';

/// Excel version of the loan cartilla (docs/DISENO.md 8c), laid out like the PDF: one sheet, the client copy in
/// columns A–E, a narrow gap (F–G) with a dashed cut line between them, and the control copy in H–L. Each block
/// of 30 installments is one A4 landscape page. Port of web/src/app/features/loans/cartilla/cartilla-excel.ts.

const _blue = 'FF1F3A93';
const _text = 'FF111827';
const _muted = 'FF5F6978';
const _line = 'FF374151';
const _headFill = 'FFE8EDF8';
const _money = '"S/" #,##0.00';

/// Columns of one half: N° | FECHA | CUOTA | MORA | FIRMA (character widths). ~980 px: fits A4 landscape at 100 %.
const _halfWidths = [5.0, 12.0, 12.0, 10.0, 24.0];
const _gapWidth = 2.5;
const _halfCols = 5;
const _halves = [(col: 1, label: 'COPIA DEL CLIENTE'), (col: _halfCols + 3, label: 'COPIA DE CONTROL')];
const _lastCol = _halfCols * 2 + 2;
const _gapCol = _halfCols + 1;

/// Row heights in points. A block of 30 rows (~550 pt) fits the 566 pt of A4 landscape with 0.2" margins.
const _copyH = 14.0;
const _headerH = [13.0, 22.0, 12.0, 24.0, 12.0, 17.0];
const _spacerH = 6.0;
const _tableHeadH = 18.0;
const _footerH = 16.0;
const _rowsSpace = 390.0;
const _maxRowH = 22.0;

/// Logo is 400 × 380 px.
const _logoRatio = 400 / 380;

const _thin = XlsxBorder('thin', _line);
const _medium = XlsxBorder('medium', _line);
const _dashed = XlsxBorder('dashed', _muted);

String cartillaExcelFileName(Cartilla c) => '${c.fileBaseName}.xlsx';

/// Builds the .xlsx bytes. [logo] is the PNG (`assets/images/logo-cartilla.png`).
List<int> buildCartillaExcel(Cartilla c, {required Uint8List logo}) {
  final wb = XlsxWorkbook(creator: c.businessName)..image = logo;
  final ws = wb.addSheet('Cartilla')
    ..showGridLines = false
    ..defaultRowHeight = 15;
  final widths = [..._halfWidths, _gapWidth, _gapWidth, ..._halfWidths];
  for (final (i, w) in widths.indexed) {
    ws.columnWidths[i + 1] = w;
  }

  var row = 1;
  for (final (index, rows) in c.pages.indexed) {
    final pageLabel = c.pages.length > 1 ? 'Hoja ${index + 1} de ${c.pages.length}' : '';
    final last = _addBlock(ws, c, rows, row, pageLabel);
    if (index < c.pages.length - 1) ws.rowBreaks.add(last);
    row = last + 1;
  }
  final lastRow = row - 1;

  // Excel ignores manual page breaks with "Fit to", so several sheets print at 100 % (the width fits A4).
  final multiPage = c.pages.length > 1;
  ws.pageSetup = XlsxPageSetup(
    landscape: true,
    fitToWidth: multiPage ? null : 1,
    fitToHeight: multiPage ? null : 0,
    scale: multiPage ? 100 : null,
    margin: 0.2,
    centerHorizontally: true,
  );
  ws.printArea = 'A1:${cellRef(lastRow, _lastCol)}';
  return wb.save();
}

/// Writes one page (both halves) starting at row [r0]; returns its last row.
int _addBlock(XlsxSheet ws, Cartilla c, List<CartillaRow> rows, int r0, String pageLabel) {
  final header = r0 + 1;
  final tableHead = header + _headerH.length + 1;
  final firstRow = tableHead + 1;
  final rowH = (_rowsSpace / (rows.isEmpty ? 1 : rows.length)).clamp(13.0, _maxRowH);
  final footer = firstRow + rows.length + 1;

  ws.rowHeights[r0] = _copyH;
  for (final (i, h) in _headerH.indexed) {
    ws.rowHeights[header + i] = h;
  }
  ws.rowHeights[tableHead - 1] = _spacerH;
  ws.rowHeights[tableHead] = _tableHeadH;
  for (var i = 0; i < rows.length; i++) {
    ws.rowHeights[firstRow + i] = rowH;
  }
  ws.rowHeights[footer - 1] = _spacerH;
  ws.rowHeights[footer] = _footerH;

  for (final half in _halves) {
    _addCopyLabel(ws, r0, half.col, half.label, pageLabel);
    _addHeader(ws, c, header, half.col);
    _addTable(ws, rows, tableHead, half.col);
    _addFooter(ws, c, footer, half.col);
  }
  _addCutLine(ws, r0, footer, header);
  return footer;
}

XlsxFont _font(double size, String color, {bool bold = false}) => XlsxFont(size: size, color: color, bold: bold);

void _set(
  XlsxSheet ws,
  int r,
  int col,
  Object? value,
  XlsxFont font,
  XlsxHAlign h, {
  XlsxVAlign v = XlsxVAlign.center,
  bool wrap = false,
  bool shrink = false,
  String? numFmt,
}) {
  final cell = ws.cell(r, col)..value = value;
  cell.style = cell.style.copyWith(
    font: font,
    hAlign: h,
    vAlign: v,
    indent: h == XlsxHAlign.center ? 0 : 1,
    wrap: wrap,
    shrink: shrink,
    numFmt: numFmt,
  );
}

void _addCopyLabel(XlsxSheet ws, int r, int col, String text, String pageLabel) {
  ws.merge(r, col, r, col + 3);
  _set(ws, r, col, text, _font(8, _muted, bold: true), XlsxHAlign.left);
  if (pageLabel.isNotEmpty) _set(ws, r, col + 4, pageLabel, _font(8, _muted), XlsxHAlign.right);
}

/// Approximate pixel width of an Excel column (Calibri 11).
double _px(double chars) => (chars * 7 + 5).roundToDouble();

void _addHeader(XlsxSheet ws, Cartilla c, int r, int col) {
  final cC = col + 2, cD = col + 3, cE = col + 4;
  // Logo area (two columns, all header rows).
  ws.merge(r, col, r + 5, col + 1);
  final areaW = _px(_halfWidths[0]) + _px(_halfWidths[1]);
  final areaH = _headerH.fold(0.0, (s, h) => s + h) * 4 / 3;
  final byHeight = areaH - 14;
  final byWidth = (areaW - 12) / _logoRatio;
  final logoH = byHeight < byWidth ? byHeight : byWidth;
  final logoW = logoH * _logoRatio;
  ws.pictures.add(XlsxPicture(
    row: r,
    col: col,
    offsetX: (areaW - logoW) / 2,
    offsetY: (areaH - logoH) / 2,
    width: logoW,
    height: logoH,
  ));

  ws.merge(r, cC, r, cE);
  _set(ws, r, cC, 'Nombre del cliente', _font(8, _muted), XlsxHAlign.left, v: XlsxVAlign.bottom);
  ws.merge(r + 1, cC, r + 1, cE);
  _set(ws, r + 1, cC, c.clientName, _font(_nameSize(c.clientName), _blue, bold: true), XlsxHAlign.left, shrink: true);

  ws.merge(r + 2, cC, r + 2, cD);
  _set(ws, r + 2, cC, 'Dirección / Celular', _font(8, _muted), XlsxHAlign.left, v: XlsxVAlign.bottom);
  ws.merge(r + 3, cC, r + 3, cD);
  _set(ws, r + 3, cC, c.addressPhone.isEmpty ? null : c.addressPhone, _font(9, _text), XlsxHAlign.left, wrap: true);
  _set(ws, r + 2, cE, 'Monto', _font(8, _muted), XlsxHAlign.left, v: XlsxVAlign.bottom);
  _set(ws, r + 3, cE, c.principal / 100, _font(12, _text, bold: true), XlsxHAlign.left, numFmt: _money);

  final data = [('Crédito', c.credit), ('Plazo', c.termLabel), ('Fecha', c.startDateLabel)];
  for (final (i, (name, value)) in data.indexed) {
    _set(ws, r + 4, cC + i, name, _font(8, _muted), XlsxHAlign.left, v: XlsxVAlign.bottom);
    _set(ws, r + 5, cC + i, value, _font(11, _text, bold: true), XlsxHAlign.left);
  }

  // Inner lines first, then the thicker outer box.
  ws.outline(r, col, r + 5, col + 1, _thin);
  ws.outline(r, cC, r + 1, cE, _thin);
  ws.outline(r + 2, cC, r + 3, cD, _thin);
  ws.outline(r + 2, cE, r + 3, cE, _thin);
  for (var i = 0; i < 3; i++) {
    ws.outline(r + 4, cC + i, r + 5, cC + i, _thin);
  }
  ws.outline(r, col, r + 5, cE, _medium);
}

void _addTable(XlsxSheet ws, List<CartillaRow> rows, int r, int col) {
  for (final (i, title) in const ['N°', 'FECHA', 'CUOTA', 'MORA', 'FIRMA'].indexed) {
    _set(ws, r, col + i, title, _font(10, _text, bold: true), XlsxHAlign.center);
    final cell = ws.cell(r, col + i);
    cell.style = cell.style.copyWith(fill: _headFill).boxed(_thin);
  }
  for (final (i, row) in rows.indexed) {
    final values = <Object?>[row.number, row.dateLabel, row.amount / 100, row.lateFee > 0 ? row.lateFee / 100 : null, null];
    for (final (j, value) in values.indexed) {
      _set(ws, r + 1 + i, col + j, value, _font(10, j == 1 ? _text : _blue, bold: j == 0), XlsxHAlign.center,
          numFmt: j == 2 || j == 3 ? _money : null);
      final cell = ws.cell(r + 1 + i, col + j);
      cell.style = cell.style.boxed(_thin);
    }
  }
  ws.outline(r, col, r, col + 4, _medium);
  ws.outline(r, col, r + rows.length, col + 4, _medium);
}

void _addFooter(XlsxSheet ws, Cartilla c, int r, int col) {
  final bold = _font(10, _text, bold: true);
  final normal = _font(10, _text);
  ws.merge(r, col, r, col + 2);
  ws.cell(r, col)
    ..richText = [XlsxRun('ANALISTA: ', bold), XlsxRun(c.analyst, normal)]
    ..style = const XlsxStyle(hAlign: XlsxHAlign.left);
  ws.merge(r, col + 3, r, col + 4);
  ws.cell(r, col + 3)
    ..richText = [XlsxRun('CELULAR: ', bold), XlsxRun(c.analystPhone, normal)]
    ..style = const XlsxStyle(hAlign: XlsxHAlign.right);
}

/// Dashed line between the two gap columns, with "✂ cortar aquí" written upwards beside the header.
void _addCutLine(XlsxSheet ws, int top, int bottom, int header) {
  final textTop = header;
  final textBottom = header + _headerH.length - 1;
  for (var r = top; r <= bottom; r++) {
    if (r >= textTop && r <= textBottom) continue;
    final cell = ws.cell(r, _gapCol);
    cell.style = cell.style.copyWith(right: _dashed);
  }
  ws.merge(textTop, _gapCol, textBottom, _gapCol + 1);
  ws.cell(textTop, _gapCol)
    ..value = '✂ cortar aquí'
    ..style = XlsxStyle(font: _font(8, _muted), hAlign: XlsxHAlign.center, rotation: 90);
}

/// Long names get a smaller font so they stay on one line of the name cell (Excel shrinks the rest).
double _nameSize(String name) => name.length <= 24 ? 14 : (name.length <= 32 ? 12 : 10);

/// Exposed for tests.
final cartillaExcelLastColumn = columnLetter(_lastCol);
