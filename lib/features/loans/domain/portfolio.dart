import '../../../core/utils/date_only.dart';
import '../../clients/domain/client.dart';
import '../../finances/domain/movement.dart';
import '../../payments/domain/payment.dart';
import 'loan.dart';
import 'loan_ledger.dart';

/// Everything stored locally (deleted records excluded). Screens derive their numbers from it, offline.
class PortfolioData {
  const PortfolioData({
    required this.clients,
    required this.loans,
    required this.payments,
    this.movements = const [],
    this.deletedClients = const {},
  });

  static const empty = PortfolioData(clients: [], loans: [], payments: []);

  final List<Client> clients;
  final List<Loan> loans;
  final List<Payment> payments;

  /// Income and expenses outside the lending business ("Cuentas").
  final List<Movement> movements;

  /// Names of soft-deleted clients that still own (paid) loans, so reports can show them.
  final Map<String, String> deletedClients;
}

class ClientRef {
  const ClientRef({required this.id, required this.fullName, this.phone});
  final String id;
  final String fullName;
  final String? phone;
}

/// A loan with its client and the balances derived from its payments (backend: LoanView).
class LoanView {
  const LoanView({required this.loan, required this.client, required this.ledger});
  final Loan loan;
  final ClientRef client;
  final LoanLedger ledger;
}

/// Ledgers of every loan as of [today]. Mirrors backend LoanViews: loans of deleted clients are kept.
class Portfolio {
  Portfolio._(this.data, this.today, this.views, this._clientsById, this._viewsById);

  factory Portfolio.build(PortfolioData data, DateOnly today) {
    final clientsById = {for (final c in data.clients) c.id: c};
    final paymentsByLoan = <String, List<Payment>>{};
    for (final p in data.payments) {
      paymentsByLoan.putIfAbsent(p.loanId, () => []).add(p);
    }
    final views = data.loans.map((loan) {
      final client = clientsById[loan.clientId];
      return LoanView(
        loan: loan,
        client: ClientRef(
          id: loan.clientId,
          fullName: client?.fullName ?? data.deletedClients[loan.clientId] ?? '(cliente eliminado)',
          phone: client?.phone,
        ),
        ledger: buildLedger(loan, paymentsByLoan[loan.id] ?? const [], today),
      );
    }).toList();
    return Portfolio._(data, today, views, clientsById, {for (final v in views) v.loan.id: v});
  }

  final PortfolioData data;
  final DateOnly today;
  final List<LoanView> views;
  final Map<String, Client> _clientsById;
  final Map<String, LoanView> _viewsById;

  List<Client> get clients => data.clients;

  Client? client(String id) => _clientsById[id];

  LoanView? loan(String id) => _viewsById[id];

  List<LoanView> loansOf(String clientId) => views.where((v) => v.loan.clientId == clientId).toList();
}
