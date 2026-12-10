/// Biometrics or device PIN / pattern, used for the optional app lock.
abstract interface class DeviceAuth {
  Future<bool> isAvailable();
  Future<bool> authenticate(String reason);
}
