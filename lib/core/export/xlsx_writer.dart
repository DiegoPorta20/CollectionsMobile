import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Minimal SpreadsheetML (.xlsx) writer for the app's exports (cartilla and "Cuentas").
///
/// Written in-house because no Dart package covered everything the exports need: `excel` has no images,
/// page setup, print area or cached formula values; `syncfusion_flutter_xlsio` has no rich text, manual
/// page breaks or image offsets, and needs a Syncfusion license. This file only writes what the exports
/// use: styled cells (fonts, fills, borders, number formats, alignment, rotation), rich text, formulas
/// with cached values, merged cells, column widths, row heights, PNG images, frozen rows, autofilter,
/// hidden gridlines, A4 page setup (orientation, fit to width or scale, margins, centering), print area
/// and manual row breaks.

class XlsxFont {
  const XlsxFont({this.size = 11, this.bold = false, this.italic = false, this.color = 'FF000000', this.name = 'Calibri'});
  final double size;
  final bool bold;
  final bool italic;

  /// ARGB hex, e.g. `FF1F3A93`.
  final String color;
  final String name;

  XlsxFont copyWith({double? size, bool? bold, bool? italic, String? color}) =>
      XlsxFont(size: size ?? this.size, bold: bold ?? this.bold, italic: italic ?? this.italic, color: color ?? this.color, name: name);

  String get _key => '$size|$bold|$italic|$color|$name';

  String _xml(String tag) {
    final b = StringBuffer('<$tag>');
    if (bold) b.write('<b/>');
    if (italic) b.write('<i/>');
    b.write('<sz val="${_num(size)}"/><color rgb="$color"/>');
    b.write(tag == 'rPr' ? '<rFont val="${_esc(name)}"/>' : '<name val="${_esc(name)}"/>');
    b.write('<family val="2"/></$tag>');
    return b.toString();
  }
}

class XlsxBorder {
  const XlsxBorder(this.style, this.color);

  /// `thin`, `medium`, `dashed`...
  final String style;
  final String color;
}

enum XlsxHAlign { general, left, center, right }

enum XlsxVAlign { top, center, bottom }

class XlsxStyle {
  const XlsxStyle({
    this.font = const XlsxFont(),
    this.fill,
    this.numFmt,
    this.hAlign = XlsxHAlign.general,
    this.vAlign = XlsxVAlign.center,
    this.indent = 0,
    this.wrap = false,
    this.shrink = false,
    this.rotation = 0,
    this.top,
    this.left,
    this.bottom,
    this.right,
  });

  final XlsxFont font;

  /// Solid fill ARGB.
  final String? fill;
  final String? numFmt;
  final XlsxHAlign hAlign;
  final XlsxVAlign vAlign;
  final int indent;
  final bool wrap;
  final bool shrink;

  /// Text rotation in degrees (90 = upwards).
  final int rotation;
  final XlsxBorder? top;
  final XlsxBorder? left;
  final XlsxBorder? bottom;
  final XlsxBorder? right;

  XlsxStyle copyWith({
    XlsxFont? font,
    String? fill,
    String? numFmt,
    XlsxHAlign? hAlign,
    XlsxVAlign? vAlign,
    int? indent,
    bool? wrap,
    bool? shrink,
    int? rotation,
    XlsxBorder? top,
    XlsxBorder? left,
    XlsxBorder? bottom,
    XlsxBorder? right,
  }) =>
      XlsxStyle(
        font: font ?? this.font,
        fill: fill ?? this.fill,
        numFmt: numFmt ?? this.numFmt,
        hAlign: hAlign ?? this.hAlign,
        vAlign: vAlign ?? this.vAlign,
        indent: indent ?? this.indent,
        wrap: wrap ?? this.wrap,
        shrink: shrink ?? this.shrink,
        rotation: rotation ?? this.rotation,
        top: top ?? this.top,
        left: left ?? this.left,
        bottom: bottom ?? this.bottom,
        right: right ?? this.right,
      );

  /// Same style with all four borders set to [border].
  XlsxStyle boxed(XlsxBorder border) => copyWith(top: border, left: border, bottom: border, right: border);
}

/// A run of rich text.
class XlsxRun {
  const XlsxRun(this.text, this.font);
  final String text;
  final XlsxFont font;
}

class XlsxCell {
  /// `String`, `num`, `DateTime` (date only, as an Excel serial) or null.
  Object? value;

  /// Formula without the leading `=`; [value] is written as its cached result.
  String? formula;
  List<XlsxRun>? richText;
  XlsxStyle style = const XlsxStyle();
}

class XlsxPicture {
  const XlsxPicture({required this.row, required this.col, required this.width, required this.height, this.offsetX = 0, this.offsetY = 0});

  /// 1-based top-left cell.
  final int row;
  final int col;

  /// Offsets inside that cell and size, in pixels (96 dpi).
  final double offsetX;
  final double offsetY;
  final double width;
  final double height;
}

class XlsxPageSetup {
  const XlsxPageSetup({
    this.landscape = false,
    this.fitToWidth,
    this.fitToHeight,
    this.scale,
    this.margin = 0.7,
    this.centerHorizontally = false,
  });

  final bool landscape;

  /// When set, the sheet is printed "fit to" this many pages wide ([fitToHeight] 0 = automatic).
  final int? fitToWidth;
  final int? fitToHeight;
  final int? scale;

  /// All four margins, in inches; header and footer margins are 0.
  final double margin;
  final bool centerHorizontally;
}

class XlsxSheet {
  XlsxSheet(this.name);
  final String name;
  final Map<int, double> columnWidths = {};
  final Map<int, double> rowHeights = {};
  final Map<int, Map<int, XlsxCell>> _rows = {};
  final List<String> _merges = [];
  final List<XlsxPicture> pictures = [];

  /// Rows after which a manual page break goes.
  final List<int> rowBreaks = [];
  bool showGridLines = true;

  /// Number of rows frozen at the top.
  int frozenRows = 0;

  /// e.g. `A4:F20`.
  String? autoFilter;

  /// e.g. `A1:L20`.
  String? printArea;
  XlsxPageSetup pageSetup = const XlsxPageSetup();
  double? defaultRowHeight;

  /// 1-based row and column.
  XlsxCell cell(int row, int col) => _rows.putIfAbsent(row, () => {}).putIfAbsent(col, XlsxCell.new);

  /// Reads a cell without creating it.
  XlsxCell? peek(int row, int col) => _rows[row]?[col];

  void merge(int top, int left, int bottom, int right) {
    if (top == bottom && left == right) return;
    _merges.add('${cellRef(top, left)}:${cellRef(bottom, right)}');
  }

  /// Sets the outer edges of a range, keeping the other borders of each cell.
  void outline(int top, int left, int bottom, int right, XlsxBorder edge) {
    for (var r = top; r <= bottom; r++) {
      for (var c = left; c <= right; c++) {
        final cl = cell(r, c);
        cl.style = cl.style.copyWith(
          top: r == top ? edge : null,
          bottom: r == bottom ? edge : null,
          left: c == left ? edge : null,
          right: c == right ? edge : null,
        );
      }
    }
  }
}

class XlsxWorkbook {
  XlsxWorkbook({this.creator = ''});
  final String creator;
  final List<XlsxSheet> sheets = [];

  /// PNG used by every [XlsxPicture] (the exports only need one image).
  Uint8List? image;

  XlsxSheet addSheet(String name) {
    final sheet = XlsxSheet(name);
    sheets.add(sheet);
    return sheet;
  }

  List<int> save() => _XlsxSerializer(this).build();
}

/// `A1` style reference, 1-based.
String cellRef(int row, int col) => '${columnLetter(col)}$row';

String columnLetter(int n) {
  var s = '';
  for (var x = n; x > 0; x = (x - 1) ~/ 26) {
    s = String.fromCharCode(65 + (x - 1) % 26) + s;
  }
  return s;
}

/// Calendar date to the Excel serial number (1900 system).
double excelSerial(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).difference(DateTime.utc(1899, 12, 30)).inDays.toDouble();

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _num(num v) {
  if (v is int || v == v.roundToDouble()) return v.round().toString();
  return v.toString();
}

const _emuPerPixel = 9525;

class _XlsxSerializer {
  _XlsxSerializer(this.wb);
  final XlsxWorkbook wb;

  final _fonts = <String>[const XlsxFont()._key];
  final _fontXml = <String>[const XlsxFont()._xml('font')];
  final _fills = <String>['<fill><patternFill patternType="none"/></fill>', '<fill><patternFill patternType="gray125"/></fill>'];
  final _borders = <String>['<border><left/><right/><top/><bottom/><diagonal/></border>'];
  final _numFmts = <String, int>{};
  final _xfs = <String>['<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'];
  final _xfIndex = <String, int>{};
  final _strings = <String>[];
  final _stringIndex = <String, int>{};

  int _index(List<String> list, String key) {
    final i = list.indexOf(key);
    if (i >= 0) return i;
    list.add(key);
    return list.length - 1;
  }

  int _font(XlsxFont f) {
    final i = _fonts.indexOf(f._key);
    if (i >= 0) return i;
    _fonts.add(f._key);
    _fontXml.add(f._xml('font'));
    return _fonts.length - 1;
  }

  String _side(String tag, XlsxBorder? b) =>
      b == null ? '<$tag/>' : '<$tag style="${b.style}"><color rgb="${b.color}"/></$tag>';

  int _style(XlsxStyle s) {
    final fontId = _font(s.font);
    final fillId = s.fill == null
        ? 0
        : _index(_fills, '<fill><patternFill patternType="solid"><fgColor rgb="${s.fill}"/><bgColor indexed="64"/></patternFill></fill>');
    final hasBorder = s.left != null || s.right != null || s.top != null || s.bottom != null;
    final borderId = !hasBorder
        ? 0
        : _index(_borders,
            '<border>${_side('left', s.left)}${_side('right', s.right)}${_side('top', s.top)}${_side('bottom', s.bottom)}<diagonal/></border>');
    final numFmtId = s.numFmt == null || s.numFmt == 'General' ? 0 : _numFmts.putIfAbsent(s.numFmt!, () => 164 + _numFmts.length);
    final align = StringBuffer('<alignment');
    if (s.hAlign != XlsxHAlign.general) align.write(' horizontal="${s.hAlign.name}"');
    align.write(' vertical="${s.vAlign.name}"');
    if (s.indent > 0) align.write(' indent="${s.indent}"');
    if (s.wrap) align.write(' wrapText="1"');
    if (s.shrink) align.write(' shrinkToFit="1"');
    if (s.rotation != 0) align.write(' textRotation="${s.rotation}"');
    align.write('/>');
    final xf = '<xf numFmtId="$numFmtId" fontId="$fontId" fillId="$fillId" borderId="$borderId" xfId="0" applyNumberFormat="1" '
        'applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1">$align</xf>';
    return _xfIndex.putIfAbsent(xf, () {
      _xfs.add(xf);
      return _xfs.length - 1;
    });
  }

  int _string(String key, String xml) => _stringIndex.putIfAbsent(key, () {
        _strings.add(xml);
        return _strings.length - 1;
      });

  int _plainString(String s) => _string('t:$s', '<si><t xml:space="preserve">${_esc(s)}</t></si>');

  int _richString(List<XlsxRun> runs) {
    final key = 'r:${runs.map((r) => '${r.font._key}\u0000${r.text}').join('\u0001')}';
    final xml = StringBuffer('<si>');
    for (final r in runs) {
      xml.write('<r>${r.font._xml('rPr')}<t xml:space="preserve">${_esc(r.text)}</t></r>');
    }
    xml.write('</si>');
    return _string(key, xml.toString());
  }

  String _sheetXml(XlsxSheet ws, int index) {
    final b = StringBuffer('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">');
    final p = ws.pageSetup;
    if (p.fitToWidth != null) b.write('<sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>');

    // Used range.
    var maxRow = 1, maxCol = 1;
    ws._rows.forEach((r, cells) {
      if (r > maxRow) maxRow = r;
      for (final c in cells.keys) {
        if (c > maxCol) maxCol = c;
      }
    });
    b.write('<dimension ref="A1:${cellRef(maxRow, maxCol)}"/>');

    b.write('<sheetViews><sheetView workbookViewId="0"${index == 0 ? ' tabSelected="1"' : ''}'
        '${ws.showGridLines ? '' : ' showGridLines="0"'}>');
    if (ws.frozenRows > 0) {
      final top = cellRef(ws.frozenRows + 1, 1);
      b.write('<pane ySplit="${ws.frozenRows}" topLeftCell="$top" activePane="bottomLeft" state="frozen"/>'
          '<selection pane="bottomLeft" activeCell="$top" sqref="$top"/>');
    }
    b.write('</sheetView></sheetViews>');
    b.write('<sheetFormatPr defaultRowHeight="${_num(ws.defaultRowHeight ?? 15)}"'
        '${ws.defaultRowHeight != null ? ' customHeight="1"' : ''}/>');

    if (ws.columnWidths.isNotEmpty) {
      b.write('<cols>');
      final cols = ws.columnWidths.keys.toList()..sort();
      for (final c in cols) {
        b.write('<col min="$c" max="$c" width="${_num(ws.columnWidths[c]!)}" customWidth="1"/>');
      }
      b.write('</cols>');
    }

    b.write('<sheetData>');
    final rowNumbers = {...ws._rows.keys, ...ws.rowHeights.keys}.toList()..sort();
    for (final r in rowNumbers) {
      final height = ws.rowHeights[r];
      b.write('<row r="$r"${height != null ? ' ht="${_num(height)}" customHeight="1"' : ''}>');
      final cells = ws._rows[r] ?? const <int, XlsxCell>{};
      final cols = cells.keys.toList()..sort();
      for (final c in cols) {
        b.write(_cellXml(cells[c]!, r, c));
      }
      b.write('</row>');
    }
    b.write('</sheetData>');

    if (ws.autoFilter != null) b.write('<autoFilter ref="${ws.autoFilter}"/>');
    if (ws._merges.isNotEmpty) {
      b.write('<mergeCells count="${ws._merges.length}">');
      for (final m in ws._merges) {
        b.write('<mergeCell ref="$m"/>');
      }
      b.write('</mergeCells>');
    }
    if (p.centerHorizontally) b.write('<printOptions horizontalCentered="1"/>');
    final m = _num(p.margin);
    b.write('<pageMargins left="$m" right="$m" top="$m" bottom="$m" header="0" footer="0"/>');
    b.write('<pageSetup paperSize="9" orientation="${p.landscape ? 'landscape' : 'portrait'}"');
    if (p.scale != null) b.write(' scale="${p.scale}"');
    if (p.fitToWidth != null) b.write(' fitToWidth="${p.fitToWidth}" fitToHeight="${p.fitToHeight ?? 0}"');
    b.write('/>');
    if (ws.rowBreaks.isNotEmpty) {
      b.write('<rowBreaks count="${ws.rowBreaks.length}" manualBreakCount="${ws.rowBreaks.length}">');
      for (final r in ws.rowBreaks) {
        b.write('<brk id="$r" max="16383" man="1"/>');
      }
      b.write('</rowBreaks>');
    }
    if (ws.pictures.isNotEmpty) b.write('<drawing r:id="rId1"/>');
    b.write('</worksheet>');
    return b.toString();
  }

  String _cellXml(XlsxCell cell, int r, int c) {
    final s = _style(cell.style);
    final ref = cellRef(r, c);
    final attrs = 'r="$ref"${s > 0 ? ' s="$s"' : ''}';
    final f = cell.formula == null ? '' : '<f>${_esc(cell.formula!)}</f>';
    final v = cell.value;
    if (cell.richText != null) return '<c $attrs t="s"><v>${_richString(cell.richText!)}</v></c>';
    if (v is num) return '<c $attrs>$f<v>${_num(v)}</v></c>';
    if (v is DateTime) return '<c $attrs>$f<v>${_num(excelSerial(v))}</v></c>';
    if (v is String) {
      if (cell.formula != null) return '<c $attrs t="str">$f<v>${_esc(v)}</v></c>';
      return '<c $attrs t="s"><v>${_plainString(v)}</v></c>';
    }
    return cell.formula != null ? '<c $attrs>$f</c>' : '<c $attrs/>';
  }

  String _drawingXml(XlsxSheet ws) {
    final b = StringBuffer('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '<xdr:wsDr xmlns:xdr="http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing" '
        'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">');
    for (final (i, p) in ws.pictures.indexed) {
      final cx = (p.width * _emuPerPixel).round();
      final cy = (p.height * _emuPerPixel).round();
      b.write('<xdr:oneCellAnchor><xdr:from><xdr:col>${p.col - 1}</xdr:col><xdr:colOff>${(p.offsetX * _emuPerPixel).round()}</xdr:colOff>'
          '<xdr:row>${p.row - 1}</xdr:row><xdr:rowOff>${(p.offsetY * _emuPerPixel).round()}</xdr:rowOff></xdr:from>'
          '<xdr:ext cx="$cx" cy="$cy"/>'
          '<xdr:pic><xdr:nvPicPr><xdr:cNvPr id="${i + 2}" name="Logo ${i + 1}"/><xdr:cNvPicPr><a:picLocks noChangeAspect="1"/></xdr:cNvPicPr></xdr:nvPicPr>'
          '<xdr:blipFill><a:blip r:embed="rId1"/><a:stretch><a:fillRect/></a:stretch></xdr:blipFill>'
          '<xdr:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="$cx" cy="$cy"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></xdr:spPr>'
          '</xdr:pic><xdr:clientData/></xdr:oneCellAnchor>');
    }
    b.write('</xdr:wsDr>');
    return b.toString();
  }

  List<int> build() {
    final archive = Archive();
    void add(String path, String text) {
      final bytes = utf8.encode(text);
      archive.addFile(ArchiveFile(path, bytes.length, bytes));
    }

    const header = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';
    const relNs = 'http://schemas.openxmlformats.org/package/2006/relationships';
    const docRel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

    // Sheets first: they fill the style and string tables.
    final sheetXml = [for (final (i, ws) in wb.sheets.indexed) _sheetXml(ws, i)];
    var drawings = 0;
    for (final (i, ws) in wb.sheets.indexed) {
      add('xl/worksheets/sheet${i + 1}.xml', sheetXml[i]);
      if (ws.pictures.isNotEmpty) {
        drawings++;
        add('xl/drawings/drawing$drawings.xml', _drawingXml(ws));
        add('xl/drawings/_rels/drawing$drawings.xml.rels',
            '$header<Relationships xmlns="$relNs"><Relationship Id="rId1" Type="$docRel/image" Target="../media/image1.png"/></Relationships>');
        add('xl/worksheets/_rels/sheet${i + 1}.xml.rels',
            '$header<Relationships xmlns="$relNs"><Relationship Id="rId1" Type="$docRel/drawing" Target="../drawings/drawing$drawings.xml"/></Relationships>');
      }
    }
    if (drawings > 0) {
      final image = wb.image ?? (throw StateError('XlsxWorkbook.image is required for pictures'));
      archive.addFile(ArchiveFile('xl/media/image1.png', image.length, image));
    }

    final types = StringBuffer('$header<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Default Extension="png" ContentType="image/png"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
        '<Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/>'
        '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>');
    for (var i = 1; i <= wb.sheets.length; i++) {
      types.write('<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>');
    }
    for (var i = 1; i <= drawings; i++) {
      types.write('<Override PartName="/xl/drawings/drawing$i.xml" ContentType="application/vnd.openxmlformats-officedocument.drawing+xml"/>');
    }
    types.write('</Types>');
    add('[Content_Types].xml', types.toString());

    add('_rels/.rels', '$header<Relationships xmlns="$relNs">'
        '<Relationship Id="rId1" Type="$docRel/officeDocument" Target="xl/workbook.xml"/>'
        '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>'
        '</Relationships>');
    final now = DateTime.now().toUtc().toIso8601String().split('.').first;
    add('docProps/core.xml', '$header<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" '
        'xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"><dc:creator>${_esc(wb.creator)}</dc:creator>'
        '<dcterms:created xsi:type="dcterms:W3CDTF">${now}Z</dcterms:created></cp:coreProperties>');

    final workbook = StringBuffer('$header<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="$docRel"><bookViews><workbookView/></bookViews><sheets>');
    final rels = StringBuffer('$header<Relationships xmlns="$relNs">');
    final names = StringBuffer();
    for (final (i, ws) in wb.sheets.indexed) {
      workbook.write('<sheet name="${_esc(ws.name)}" sheetId="${i + 1}" r:id="rId${i + 1}"/>');
      rels.write('<Relationship Id="rId${i + 1}" Type="$docRel/worksheet" Target="worksheets/sheet${i + 1}.xml"/>');
      final quoted = "'${_esc(ws.name.replaceAll("'", "''"))}'";
      if (ws.autoFilter != null) {
        names.write('<definedName name="_xlnm._FilterDatabase" localSheetId="$i" hidden="1">$quoted!${_absolute(ws.autoFilter!)}</definedName>');
      }
      if (ws.printArea != null) {
        names.write('<definedName name="_xlnm.Print_Area" localSheetId="$i">$quoted!${_absolute(ws.printArea!)}</definedName>');
      }
    }
    workbook.write('</sheets>');
    if (names.isNotEmpty) workbook.write('<definedNames>$names</definedNames>');
    workbook.write('<calcPr calcId="191029"/></workbook>');
    final n = wb.sheets.length;
    rels.write('<Relationship Id="rId${n + 1}" Type="$docRel/styles" Target="styles.xml"/>'
        '<Relationship Id="rId${n + 2}" Type="$docRel/sharedStrings" Target="sharedStrings.xml"/></Relationships>');
    add('xl/workbook.xml', workbook.toString());
    add('xl/_rels/workbook.xml.rels', rels.toString());

    final strings = StringBuffer('$header<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'count="${_strings.length}" uniqueCount="${_strings.length}">');
    _strings.forEach(strings.write);
    strings.write('</sst>');
    add('xl/sharedStrings.xml', strings.toString());

    final styles = StringBuffer('$header<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">');
    if (_numFmts.isNotEmpty) {
      styles.write('<numFmts count="${_numFmts.length}">');
      _numFmts.forEach((code, id) => styles.write('<numFmt numFmtId="$id" formatCode="${_esc(code)}"/>'));
      styles.write('</numFmts>');
    }
    styles
      ..write('<fonts count="${_fontXml.length}">${_fontXml.join()}</fonts>')
      ..write('<fills count="${_fills.length}">${_fills.join()}</fills>')
      ..write('<borders count="${_borders.length}">${_borders.join()}</borders>')
      ..write('<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>')
      ..write('<cellXfs count="${_xfs.length}">${_xfs.join()}</cellXfs>')
      ..write('<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>')
      ..write('</styleSheet>');
    add('xl/styles.xml', styles.toString());

    return ZipEncoder().encode(archive);
  }

  /// `A1:F20` → `$A$1:$F$20`.
  String _absolute(String range) => range.split(':').map((r) {
        final m = RegExp(r'^([A-Z]+)(\d+)$').firstMatch(r)!;
        return '\$${m.group(1)}\$${m.group(2)}';
      }).join(':');
}
