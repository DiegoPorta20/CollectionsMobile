import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show Matrix4;
import 'package:pdf/pdf.dart';

import 'cartilla.dart';

/// PDF of the loan cartilla (docs/DISENO.md 8c): A4 landscape cut in two identical halves.
/// Port of web/src/app/features/loans/cartilla/cartilla-pdf.ts: the same fixed form drawn with absolute
/// positions (mm), built-in Helvetica (covers á, ñ, °) and vector scissors.

typedef _Rgb = (int, int, int);

const _blue = (31, 58, 147);
const _text = (17, 24, 39);
const _muted = (95, 105, 120);
const _line = (55, 65, 81);
const _headFill = (232, 237, 248);

/// All sizes in mm.
const _pageW = 297.0;
const _pageH = 210.0;
const _margin = 6.0;
const _gutter = 12.0;
const _halfW = (_pageW - 2 * _margin - _gutter) / 2;
const _headerTop = _margin + 5;
const _headerH = 36.0;
const _logoColW = 37.5;
const _tableTop = _headerTop + _headerH + 3;
const _headRowH = 6.5;
const _footerH = 8.0;

/// Space for the rows; 30 rows get ~4.6 mm each.
const _rowsSpace = _pageH - _margin - _footerH - 2 - (_tableTop + _headRowH);
const _maxRowH = 9.0;

/// Logo is 400 × 380 px.
const _logoRatio = 400 / 380;

const _columns = [('N°', 10.0), ('FECHA', 27.0), ('CUOTA', 27.0), ('MORA', 22.0), ('FIRMA', _halfW - 86)];
const _copies = [('COPIA DEL CLIENTE', _margin), ('COPIA DE CONTROL', _margin + _halfW + _gutter)];

String cartillaPdfFileName(Cartilla c) => '${c.fileBaseName}.pdf';

/// Builds the PDF bytes. [logo] is the PNG (`assets/images/logo-cartilla.png`).
Future<Uint8List> buildCartillaPdf(Cartilla c, {required Uint8List logo, bool compress = true}) {
  final doc = PdfDocument(compress: compress, version: compress ? PdfVersion.pdf_1_5 : PdfVersion.pdf_1_4);
  PdfInfo(doc, title: c.fileBaseName, author: c.businessName, creator: c.businessName);
  final fonts = (normal: PdfFont.helvetica(doc), bold: PdfFont.helveticaBold(doc));
  final image = PdfImage.file(doc, bytes: logo);
  for (final (index, rows) in c.pages.indexed) {
    final page = PdfPage(doc, pageFormat: PdfPageFormat.a4.landscape);
    final pen = _Pen(page.getGraphics(), fonts.normal, fonts.bold);
    final pageLabel = c.pages.length > 1 ? 'Hoja ${index + 1} de ${c.pages.length}' : '';
    for (final (label, x) in _copies) {
      _drawHalf(pen, c, rows, image, x, label, pageLabel);
    }
    _drawCutLine(pen);
  }
  return doc.save();
}

/// Drawing helper in mm with the origin at the top-left corner (like jsPDF).
class _Pen {
  _Pen(this.g, this.normal, this.bold);
  final PdfGraphics g;
  final PdfFont normal;
  final PdfFont bold;

  static const k = 72 / 25.4;
  late PdfFont _font = normal;
  double _size = 10;

  double _x(double mm) => mm * k;
  double _y(double mm) => (_pageH - mm) * k;

  void font(bool isBold, double size, _Rgb color) {
    _font = isBold ? bold : normal;
    _size = size;
    g.setFillColor(PdfColor.fromInt(0xFF000000 | color.$1 << 16 | color.$2 << 8 | color.$3));
  }

  void stroke(double width, [_Rgb color = _line]) {
    g.setStrokeColor(PdfColor.fromInt(0xFF000000 | color.$1 << 16 | color.$2 << 8 | color.$3));
    g.setLineWidth(width * k);
  }

  /// Text width in mm for the current font.
  double width(String s, [double? size]) => _font.stringMetrics(s).advanceWidth * (size ?? _size) / k;

  /// [x], [y]: baseline start in mm. [middle] centres the text vertically on [y].
  void text(String s, double x, double y, {String align = 'left', bool middle = false, double charSpace = 0}) {
    if (s.isEmpty) return;
    var w = width(s);
    if (charSpace > 0) w += charSpace * (s.length - 1);
    final left = align == 'center' ? x - w / 2 : (align == 'right' ? x - w : x);
    final baseline = middle ? y + _size / k * 0.35 : y;
    g.drawString(_font, _size, s, _x(left), _y(baseline), charSpace: charSpace * k); // Tc persists: always set it.
  }

  /// Text written upwards with its baseline start at ([x], [y]).
  void textUp(String s, double x, double y) {
    g.saveContext();
    g.setTransform(Matrix4.identity()
      ..translateByDouble(_x(x), _y(y), 0, 1)
      ..rotateZ(math.pi / 2));
    g.drawString(_font, _size, s, 0, 0, charSpace: 0);
    g.restoreContext();
  }

  void line(double x1, double y1, double x2, double y2) {
    g.drawLine(_x(x1), _y(y1), _x(x2), _y(y2));
    g.strokePath();
  }

  void rect(double x, double y, double w, double h, {_Rgb? fill}) {
    g.drawRect(_x(x), _y(y + h), w * k, h * k);
    if (fill != null) {
      g.setFillColor(PdfColor.fromInt(0xFF000000 | fill.$1 << 16 | fill.$2 << 8 | fill.$3));
      g.fillPath();
    } else {
      g.strokePath();
    }
  }

  void circle(double x, double y, double r) {
    g.drawEllipse(_x(x), _y(y), r * k, r * k);
    g.strokePath();
  }

  void image(PdfImage img, double x, double y, double w, double h) => g.drawImage(img, _x(x), _y(y + h), w * k, h * k);

  /// Shrinks the font down to [min] so the text fits [maxWidth]; cuts it with "..." if still too long.
  String fit(String s, double maxWidth, double min) {
    while (_size > min && width(s) > maxWidth) {
      _size -= 0.5;
    }
    if (width(s) <= maxWidth) return s;
    var cut = s;
    while (cut.length > 1 && width('$cut...') > maxWidth) {
      cut = cut.substring(0, cut.length - 1);
    }
    return '${cut.trimRight()}...';
  }
}

void _drawHalf(_Pen pen, Cartilla c, List<CartillaRow> rows, PdfImage logo, double x0, String copyLabel, String pageLabel) {
  // Copy label above the header box.
  pen.font(true, 7.5, _muted);
  pen.text(copyLabel, x0, _margin + 3, charSpace: 0.4);
  if (pageLabel.isNotEmpty) {
    pen.font(false, 7.5, _muted);
    pen.text(pageLabel, x0 + _halfW, _margin + 3, align: 'right');
  }
  _drawHeader(pen, c, logo, x0);
  final tableBottom = _drawTable(pen, rows, x0);
  _drawFooter(pen, c, x0, tableBottom + 5.5);
}

void _label(_Pen pen, String text, double x, double y) {
  pen.font(false, 7, _muted);
  pen.text(text, x, y);
}

void _drawHeader(_Pen pen, Cartilla c, PdfImage logo, double x0) {
  const top = _headerTop;
  const bottom = top + _headerH;
  final xi = x0 + _logoColW;
  const wi = _halfW - _logoColW;
  const pad = 2.5;
  const band2 = top + 13;
  const band3 = top + 24.5;

  pen.stroke(0.35);
  pen.rect(x0, top, _halfW, _headerH);
  pen.stroke(0.2);
  pen.line(xi, top, xi, bottom);
  pen.line(xi, band2, x0 + _halfW, band2);
  pen.line(xi, band3, x0 + _halfW, band3);

  const logoH = _headerH - 6;
  const logoW = logoH * _logoRatio;
  pen.image(logo, x0 + (_logoColW - logoW) / 2, top + 3, logoW, logoH);

  // Band 1: client name.
  _label(pen, 'Nombre del cliente', xi + pad, top + 4.3);
  pen.font(true, 14, _blue);
  pen.text(pen.fit(c.clientName, wi - 2 * pad, 9), xi + pad, top + 10.5);

  // Band 2: address / phone and amount.
  const addrW = wi * 0.64;
  pen.line(xi + addrW, band2, xi + addrW, band3);
  _label(pen, 'Dirección / Celular', xi + pad, band2 + 4);
  pen.font(false, 9, _text);
  pen.text(pen.fit(c.addressPhone, addrW - 2 * pad, 6.5), xi + pad, band2 + 8.6);
  _label(pen, 'Monto', xi + addrW + pad, band2 + 4);
  pen.font(true, 11, _text);
  pen.text(cartillaMoney(c.principal), xi + addrW + pad, band2 + 8.8);

  // Band 3: credit, term and date.
  const cellW = wi / 3;
  final cells = [('Crédito', c.credit), ('Plazo', c.termLabel), ('Fecha', c.startDateLabel)];
  for (final (i, (name, value)) in cells.indexed) {
    final x = xi + i * cellW;
    if (i > 0) pen.line(x, band3, x, bottom);
    _label(pen, name, x + pad, band3 + 4);
    pen.font(true, 10, _text);
    pen.text(pen.fit(value, cellW - 2 * pad, 7), x + pad, band3 + 9);
  }
}

/// Returns the y of the bottom border.
double _drawTable(_Pen pen, List<CartillaRow> rows, double x0) {
  final rowH = math.min(_maxRowH, _rowsSpace / math.max(rows.length, cartillaRowsPerPage / 3));
  final size = rowH >= 6 ? 10.0 : 9.0;
  var y = _tableTop;

  pen.rect(x0, y, _halfW, _headRowH, fill: _headFill);
  pen.font(true, 8.5, _text);
  var x = x0;
  for (final (title, w) in _columns) {
    pen.text(title, x + w / 2, y + _headRowH / 2, align: 'center', middle: true);
    x += w;
  }
  y += _headRowH;

  for (final row in rows) {
    final mid = y + rowH / 2;
    final cells = ['${row.number}', row.dateLabel, cartillaMoney(row.amount), cartillaLateFee(row.lateFee)];
    x = x0;
    for (final (i, text) in cells.indexed) {
      pen.font(i == 0, size, i != 1 ? _blue : _text);
      pen.text(text, x + _columns[i].$2 / 2, mid, align: 'center', middle: true);
      x += _columns[i].$2;
    }
    y += rowH;
  }

  // Grid: outer border thicker, inner lines thin.
  final bottom = y;
  pen.stroke(0.18);
  for (var i = 1; i <= rows.length; i++) {
    final ly = _tableTop + _headRowH + (i - 1) * rowH;
    pen.line(x0, ly, x0 + _halfW, ly);
  }
  x = x0;
  for (final (_, w) in _columns.take(_columns.length - 1)) {
    x += w;
    pen.line(x, _tableTop, x, bottom);
  }
  pen.stroke(0.35);
  pen.line(x0, _tableTop + _headRowH, x0 + _halfW, _tableTop + _headRowH);
  pen.rect(x0, _tableTop, _halfW, bottom - _tableTop);
  return bottom;
}

void _drawFooter(_Pen pen, Cartilla c, double x0, double y) {
  void pair(String name, String value, double x, bool left) {
    pen.font(true, 9, _text);
    final nameW = pen.width('$name ');
    pen.font(false, 9, _text);
    final valueW = pen.width(value);
    final start = left ? x : x - nameW - valueW;
    pen.font(true, 9, _text);
    pen.text('$name ', start, y);
    pen.font(false, 9, _text);
    pen.text(value, start + nameW, y);
  }

  pair('ANALISTA:', c.analyst, x0 + 1, true);
  pair('CELULAR:', c.analystPhone, x0 + _halfW - 1, false);
}

/// Dashed vertical line in the middle with drawn scissors and "cortar aquí".
void _drawCutLine(_Pen pen) {
  const x = _pageW / 2;
  const cy = _pageH / 2;
  pen.stroke(0.3, _muted);
  pen.g.setLineDashPattern([2 * _Pen.k, 1.5 * _Pen.k]);
  pen.line(x, _margin, x, cy - 14);
  pen.line(x, cy + 12, x, _pageH - _margin);
  pen.g.setLineDashPattern();

  // Scissors, blades up, cutting along the line.
  const sy = cy - 9;
  pen.stroke(0.35, _muted);
  pen.circle(x - 1.4, sy + 4.3, 1.1);
  pen.circle(x + 1.4, sy + 4.3, 1.1);
  pen.line(x - 0.9, sy + 3.4, x + 1, sy - 2.5);
  pen.line(x + 0.9, sy + 3.4, x - 1, sy - 2.5);

  pen.font(false, 7.5, _muted);
  pen.textUp('cortar aquí', x + 1.1, cy + 10);
}
