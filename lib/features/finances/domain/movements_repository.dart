import 'movement.dart';

/// Local persistence of movements. Every save marks the record as pending to sync.
abstract interface class MovementsRepository {
  Future<Movement?> findById(String id);
  Future<void> save(Movement movement);
}
