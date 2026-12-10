/// A business rule was broken. [message] is user facing (Spanish).
class DomainException implements Exception {
  const DomainException(this.message);
  final String message;

  @override
  String toString() => message;
}
