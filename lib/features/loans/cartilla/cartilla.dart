import '../../../core/config/app_config.dart';
import '../../../core/utils/date_only.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/money.dart';
import '../domain/loan.dart';
import '../domain/loan_calculator.dart';

/// Model of the printed loan card ("cartilla", docs/DISENO.md 8c), shared by the PDF and Excel exports.
/// Pure Dart port of web/src/app/features/loans/cartilla/cartilla.ts.

/// Installments per sheet. 30 = a one-month daily loan, which must fit one A4 page.
const cartillaRowsPerPage = 30;

class CartillaRow {
  const CartillaRow({required this.number, required this.dateLabel, required this.amount, required this.lateFee});
  final int number;

  /// `lun, 30/11`
  final String dateLabel;
  final Cents amount;

  /// Late fee printed in the MORA column; 0 prints an empty cell.
  final Cents lateFee;
}

class CartillaClient {
  const CartillaClient({required this.fullName, this.phone, this.address});
  final String fullName;
  final String? phone;
  final String? address;
}

class Cartilla {
  const Cartilla({
    required this.businessName,
    required this.analyst,
    required this.analystPhone,
    required this.clientName,
    required this.addressPhone,
    required this.principal,
    required this.credit,
    required this.term,
    required this.startDateLabel,
    required this.pages,
    required this.fileBaseName,
  });

  final String businessName;
  final String analyst;
  final String analystPhone;

  /// Client name in capitals.
  final String clientName;

  /// "Dirección / Celular": address and phone that exist, joined by " / ". Empty if none.
  final String addressPhone;

  /// Principal ("Monto").
  final Cents principal;

  /// DIARIO / SEMANAL / QUINCENAL / MENSUAL
  final String credit;

  /// Number of installments ("Plazo").
  final int term;

  /// Loan date as `dd/mm/yyyy`.
  final String startDateLabel;

  /// Rows split in sheets of at most [cartillaRowsPerPage]. Always at least one (possibly empty) page.
  final List<List<CartillaRow>> pages;

  /// `Cartilla-<Cliente>-<yyyy-mm-dd>`, without extension.
  final String fileBaseName;

  String get termLabel => '$term ${term == 1 ? 'cuota' : 'cuotas'}';
}

/// Builds the cartilla from local data. [schedule] is the loan's schedule (`scheduleOf(loan)` or the ledger's).
Cartilla buildCartilla(Loan loan, List<ScheduledInstallment> schedule, CartillaClient client) {
  final sorted = [...schedule]..sort((a, b) => a.number.compareTo(b.number));
  final rows = [
    for (final i in sorted)
      CartillaRow(number: i.number, dateLabel: cartillaDateLabel(i.dueDate), amount: i.amount, lateFee: loan.lateFeePerInstallment),
  ];
  final pages = <List<CartillaRow>>[
    for (var i = 0; i < rows.length; i += cartillaRowsPerPage)
      rows.sublist(i, i + cartillaRowsPerPage > rows.length ? rows.length : i + cartillaRowsPerPage),
  ];
  if (pages.isEmpty) pages.add(const []);

  final name = client.fullName.trim();
  return Cartilla(
    businessName: CartillaConfig.businessName,
    analyst: CartillaConfig.analyst,
    analystPhone: CartillaConfig.analystPhone,
    clientName: name.toUpperCase(),
    addressPhone: [client.address, client.phone].map((v) => v?.trim() ?? '').where((v) => v.isNotEmpty).join(' / '),
    principal: loan.principal,
    credit: loan.frequency.label.toUpperCase(),
    term: loan.installmentsCount,
    startDateLabel: _fullDate(loan.startDate),
    pages: pages,
    fileBaseName: 'Cartilla-${fileSafeName(name)}-${loan.startDate}',
  );
}

/// `2026-11-07` → `07/11/2026` (no locale data needed).
String _fullDate(DateOnly date) {
  final p = date.substring(0, 10).split('-');
  return '${p[2]}/${p[1]}/${p[0]}';
}

const _weekdays = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
String _pad(int n) => n.toString().padLeft(2, '0');

/// `2026-11-30` → `lun, 30/11`.
String cartillaDateLabel(DateOnly date) {
  final d = toUtcDate(date);
  return '${_weekdays[d.weekday - 1]}, ${_pad(d.day)}/${_pad(d.month)}';
}

/// `S/ 1,100.00`
String cartillaMoney(Cents value) => formatMoney(value);

/// MORA cell: money, or empty when there is no late fee.
String cartillaLateFee(Cents value) => value > 0 ? cartillaMoney(value) : '';

const _accents = {
  'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ã': 'a', //
  'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e', //
  'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i', //
  'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'õ': 'o', //
  'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u', //
  'ñ': 'n', 'ç': 'c',
};

/// "Eloísa Ñaña de la Cruz" → "EloisaNanaDeLaCruz".
String fileSafeName(String name) {
  final plain = name.split('').map((ch) {
    final lower = ch.toLowerCase();
    final mapped = _accents[lower];
    if (mapped == null) return ch;
    return ch == lower ? mapped : mapped.toUpperCase();
  }).join();
  final words = plain
      .split(RegExp(r'[^A-Za-z0-9]+'))
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase());
  final joined = words.join();
  return joined.isEmpty ? 'Cliente' : joined;
}
