import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../../../core/config/app_config.dart';
import '../../../core/export/share_file.dart';
import '../../../core/widgets/state_views.dart';
import '../../clients/domain/client.dart';
import '../domain/portfolio.dart';
import 'cartilla.dart';
import 'cartilla_excel.dart';
import 'cartilla_pdf.dart';

/// Cartilla of [view] from local data (works offline). [client] adds the address when it still exists.
Cartilla cartillaOf(LoanView view, Client? client) => buildCartilla(
      view.loan,
      [for (final s in view.ledger.installments) s.installment],
      CartillaClient(
        fullName: client?.fullName ?? view.client.fullName,
        phone: client?.phone ?? view.client.phone,
        address: client?.address,
      ),
    );

Future<Uint8List> _logo() async => (await rootBundle.load(CartillaConfig.logoAsset)).buffer.asUint8List();

/// Bottom sheet with the two formats of the cartilla (docs/DISENO.md 8c).
Future<void> showCartillaSheet(BuildContext context, {required LoanView view, Client? client}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text('Cartilla del préstamo', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_rounded),
            title: const Text('PDF (imprimir o compartir)'),
            onTap: () {
              Navigator.pop(sheetContext);
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _CartillaPdfScreen(cartilla: cartillaOf(view, client))));
            },
          ),
          ListTile(
            leading: const Icon(Icons.table_chart_rounded),
            title: const Text('Excel (compartir)'),
            onTap: () {
              Navigator.pop(sheetContext);
              _shareExcel(context, cartillaOf(view, client));
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

Future<void> _shareExcel(BuildContext context, Cartilla cartilla) async {
  try {
    final bytes = buildCartillaExcel(cartilla, logo: await _logo());
    await shareGeneratedFile(bytes, cartillaExcelFileName(cartilla), mimeType: xlsxMimeType);
  } catch (e) {
    if (context.mounted) showMessage(context, 'No se pudo generar el Excel: $e', error: true);
  }
}

/// Preview of the PDF with the print and share buttons of the `printing` package.
class _CartillaPdfScreen extends StatelessWidget {
  const _CartillaPdfScreen({required this.cartilla});
  final Cartilla cartilla;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cartilla')),
      body: PdfPreview(
        build: (_) async => buildCartillaPdf(cartilla, logo: await _logo()),
        pdfFileName: cartillaPdfFileName(cartilla),
        canChangeOrientation: false,
        canChangePageFormat: false,
        canDebug: false,
        allowPrinting: true,
        allowSharing: true,
      ),
    );
  }
}
