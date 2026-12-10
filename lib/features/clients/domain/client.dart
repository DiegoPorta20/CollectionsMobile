class Client {
  const Client({
    required this.id,
    required this.fullName,
    this.phone,
    this.documentId,
    this.address,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String fullName;
  final String? phone;
  final String? documentId;
  final String? address;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  Client copyWith({
    String? fullName,
    String? Function()? phone,
    String? Function()? documentId,
    String? Function()? address,
    String? Function()? notes,
    DateTime? updatedAt,
    DateTime? Function()? deletedAt,
  }) {
    return Client(
      id: id,
      fullName: fullName ?? this.fullName,
      phone: phone != null ? phone() : this.phone,
      documentId: documentId != null ? documentId() : this.documentId,
      address: address != null ? address() : this.address,
      notes: notes != null ? notes() : this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt != null ? deletedAt() : this.deletedAt,
    );
  }
}

/// The editable fields of a client. Empty texts become null.
class ClientInput {
  ClientInput({required String fullName, String? phone, String? documentId, String? address, String? notes})
      : fullName = fullName.trim(),
        phone = _clean(phone),
        documentId = _clean(documentId),
        address = _clean(address),
        notes = _clean(notes);

  final String fullName;
  final String? phone;
  final String? documentId;
  final String? address;
  final String? notes;

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
