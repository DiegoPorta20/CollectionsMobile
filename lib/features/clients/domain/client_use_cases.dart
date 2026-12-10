import '../../../core/errors.dart';
import '../../../core/utils/clock.dart';
import '../../loans/domain/loans_repository.dart';
import '../../loans/domain/portfolio.dart';
import 'client.dart';
import 'clients_repository.dart';

/// Client commands, applied locally first (same rules as backend ClientsService).
class ClientUseCases {
  ClientUseCases({required this.clients, required this.portfolio, this.clock = const Clock(), this.ids = const IdGenerator()});

  final ClientsRepository clients;
  final PortfolioRepository portfolio;
  final Clock clock;
  final IdGenerator ids;

  Future<Client> create(ClientInput input) async {
    _validate(input);
    final now = clock.now();
    final client = Client(
      id: ids.next(),
      fullName: input.fullName,
      phone: input.phone,
      documentId: input.documentId,
      address: input.address,
      notes: input.notes,
      createdAt: now,
      updatedAt: now,
    );
    await clients.save(client);
    return client;
  }

  Future<Client> update(String id, ClientInput input) async {
    _validate(input);
    final current = await _require(id);
    final updated = current.copyWith(
      fullName: input.fullName,
      phone: () => input.phone,
      documentId: () => input.documentId,
      address: () => input.address,
      notes: () => input.notes,
      updatedAt: clock.now(),
    );
    await clients.save(updated);
    return updated;
  }

  /// Soft delete. Paid loans stay in the reports.
  Future<void> delete(String id) async {
    final client = await _require(id);
    final data = await portfolio.load();
    final view = Portfolio.build(data, clock.today());
    if (view.loansOf(id).any((v) => v.ledger.balance > 0)) {
      throw const DomainException('El cliente tiene préstamos con saldo pendiente.');
    }
    final now = clock.now();
    await clients.save(client.copyWith(updatedAt: now, deletedAt: () => now));
  }

  Future<Client> _require(String id) async {
    final client = await clients.findById(id);
    if (client == null || client.isDeleted) throw const DomainException('El cliente no existe.');
    return client;
  }

  static void _validate(ClientInput input) {
    if (input.fullName.isEmpty) throw const DomainException('Escribe el nombre del cliente.');
    if (input.fullName.length > 150) throw const DomainException('El nombre es muy largo (máx. 150).');
    if ((input.phone?.length ?? 0) > 30) throw const DomainException('El teléfono es muy largo (máx. 30).');
    if ((input.documentId?.length ?? 0) > 30) throw const DomainException('El documento es muy largo (máx. 30).');
    if ((input.address?.length ?? 0) > 255) throw const DomainException('La dirección es muy larga (máx. 255).');
    if ((input.notes?.length ?? 0) > 2000) throw const DomainException('Las notas son muy largas (máx. 2000).');
  }
}
