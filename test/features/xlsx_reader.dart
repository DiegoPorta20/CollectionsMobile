import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Reads back an .xlsx produced by the app (test helper): cell texts, formulas and raw parts.
class XlsxReadBack {
  XlsxReadBack(List<int> bytes) : _archive = ZipDecoder().decodeBytes(bytes) {
    final sst = part('xl/sharedStrings.xml');
    final strings = sst == null
        ? <String>[]
        : [for (final si in XmlDocument.parse(sst).findAllElements('si')) si.findAllElements('t').map((t) => t.innerText).join()];
    final workbook = XmlDocument.parse(part('xl/workbook.xml')!);
    for (final (i, sheet) in workbook.findAllElements('sheet').indexed) {
      final name = sheet.getAttribute('name')!;
      final xml = part('xl/worksheets/sheet${i + 1}.xml')!;
      sheetXml[name] = xml;
      final values = <String, String>{};
      final formulas = <String, String>{};
      for (final c in XmlDocument.parse(xml).findAllElements('c')) {
        final ref = c.getAttribute('r')!;
        final v = c.getElement('v')?.innerText;
        final f = c.getElement('f')?.innerText;
        if (f != null) formulas[ref] = f;
        if (v != null) values[ref] = c.getAttribute('t') == 's' ? strings[int.parse(v)] : v;
      }
      cells[name] = values;
      this.formulas[name] = formulas;
    }
  }

  final Archive _archive;
  final cells = <String, Map<String, String>>{};
  final formulas = <String, Map<String, String>>{};
  final sheetXml = <String, String>{};

  bool hasPart(String path) => _archive.findFile(path) != null;

  String? part(String path) {
    final file = _archive.findFile(path);
    return file == null ? null : utf8.decode(file.content as List<int>);
  }
}
