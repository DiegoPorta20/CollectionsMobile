import '../../../core/utils/money.dart';
import '../../loans/domain/loan.dart';
import '../../loans/domain/portfolio.dart';
import 'client.dart';

/// Client list row (backend: ClientSummary).
class ClientSummary {
  const ClientSummary({required this.client, required this.activeLoans, required this.balance, required this.overdueAmount});
  final Client client;
  final int activeLoans;
  final Cents balance;
  final Cents overdueAmount;
}

ClientSummary summarizeClient(Client client, List<LoanView> loansOfClient) {
  final open = loansOfClient.where((v) => v.ledger.status != LoanStatus.paid);
  return ClientSummary(
    client: client,
    activeLoans: open.length,
    balance: open.fold(0, (sum, v) => sum + v.ledger.balance),
    overdueAmount: open.fold(0, (sum, v) => sum + v.ledger.overdueAmount),
  );
}

/// Clients matching [search] by name, phone or document, sorted by name.
List<ClientSummary> buildClientList(Portfolio portfolio, String search) {
  final query = _normalize(search);
  final byClient = <String, List<LoanView>>{};
  for (final v in portfolio.views) {
    byClient.putIfAbsent(v.loan.clientId, () => []).add(v);
  }
  final matches = portfolio.clients.where((c) {
    if (query.isEmpty) return true;
    return _normalize(c.fullName).contains(query) ||
        (c.phone ?? '').replaceAll(' ', '').contains(query.replaceAll(' ', '')) ||
        _normalize(c.documentId ?? '').contains(query);
  }).toList()
    ..sort((a, b) => _normalize(a.fullName).compareTo(_normalize(b.fullName)));
  return matches.map((c) => summarizeClient(c, byClient[c.id] ?? const [])).toList();
}

String _normalize(String value) {
  const from = 'áéíóúüñ';
  const to = 'aeiouun';
  final lower = value.toLowerCase().trim();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    final index = from.indexOf(char);
    buffer.write(index >= 0 ? to[index] : char);
  }
  return buffer.toString();
}
