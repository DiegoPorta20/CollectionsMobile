import 'client.dart';

/// Local persistence of clients. Every save marks the record as pending to sync.
abstract interface class ClientsRepository {
  Future<Client?> findById(String id);
  Future<void> save(Client client);
}
