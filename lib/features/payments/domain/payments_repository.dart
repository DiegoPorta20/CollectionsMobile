import 'payment.dart';

/// Local persistence of payments. Every save marks the record as pending to sync.
abstract interface class PaymentsRepository {
  Future<Payment?> findById(String id);
  Future<void> save(Payment payment);
}
