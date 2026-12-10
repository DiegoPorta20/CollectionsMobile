/// Pure merge rules of the offline sync (docs/API.md, "Sincronización").
library;

enum SyncEntity {
  client('client'),
  loan('loan'),
  payment('payment'),
  movement('movement');

  const SyncEntity(this.apiValue);
  final String apiValue;

  static SyncEntity? fromApi(String value) {
    for (final e in values) {
      if (e.apiValue == value) return e;
    }
    return null;
  }
}

class SyncRejection {
  const SyncRejection({required this.entity, required this.id, required this.reason});

  final SyncEntity entity;
  final String id;
  final String reason;

  static List<SyncRejection> listFromJson(Object? json) {
    if (json is! List) return const [];
    return [
      for (final item in json)
        if (item is Map && SyncEntity.fromApi('${item['entity']}') != null)
          SyncRejection(
            entity: SyncEntity.fromApi('${item['entity']}')!,
            id: '${item['id']}',
            reason: '${item['reason'] ?? 'Rechazado por el servidor'}',
          ),
    ];
  }
}

/// The version of a record currently stored on the device.
class LocalVersion {
  const LocalVersion({required this.updatedAt, required this.dirty});

  /// UTC milliseconds since epoch.
  final int updatedAt;
  final bool dirty;
}

/// Rule 4 of docs/API.md: a local record without pending changes always takes the server's version (even an
/// older `updatedAt`, e.g. when the server clamped a timestamp from a clock running ahead). A local record
/// with unsent changes is only replaced by a strictly newer remote one.
bool shouldApplyRemote(LocalVersion? local, int remoteUpdatedAt) {
  if (local == null || !local.dirty) return true;
  return remoteUpdatedAt > local.updatedAt;
}

/// After a push, a sent record stops being dirty only if the server did not reject it and it was not
/// edited again while the request was in flight (its `updatedAt` is still the one that was sent).
bool shouldClearDirty({required int sentUpdatedAt, required LocalVersion? current, required bool rejected}) {
  if (rejected || current == null) return false;
  return current.updatedAt == sentUpdatedAt;
}
