import 'loan.dart';
import 'portfolio.dart';

/// Local persistence of loans. Every save marks the record as pending to sync.
abstract interface class LoansRepository {
  Future<Loan?> findById(String id);
  Future<void> save(Loan loan);
}

/// Read side: all non-deleted clients, loans, payments and movements.
abstract interface class PortfolioRepository {
  Stream<PortfolioData> watch();
  Future<PortfolioData> load();
}
