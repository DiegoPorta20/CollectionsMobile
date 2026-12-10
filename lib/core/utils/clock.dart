import 'package:uuid/uuid.dart';

import 'date_only.dart';

/// Difference between the server's clock and the device's (server − device), in milliseconds.
/// Mutable so the sync engine can update it after every `/sync` (docs/API.md, "Sincronización", rule 6).
class ClockOffset {
  ClockOffset([this.ms = 0]);
  int ms;
}

/// Longest `/sync` round trip still trusted to measure the clock offset.
const maxOffsetRoundTrip = Duration(seconds: 30);

/// Offset estimated from one request: the server stamped [serverTime] around the midpoint of [t0]..[t1]
/// (device clock). Returns null when the round trip is too long (or negative) to be meaningful.
int? measureClockOffset({required DateTime t0, required DateTime t1, required DateTime serverTime}) {
  final start = t0.millisecondsSinceEpoch;
  final end = t1.millisecondsSinceEpoch;
  if (end < start || end - start > maxOffsetRoundTrip.inMilliseconds) return null;
  return serverTime.millisecondsSinceEpoch - (start + end) ~/ 2;
}

DateTime _deviceNow() => DateTime.now();

/// Time source, injectable for tests. Timestamps are UTC with millisecond precision (what the API keeps),
/// corrected by the server offset so a phone with the wrong time does not win or lose conflicts.
class Clock {
  const Clock({this.offset, this.deviceNow = _deviceNow});

  final ClockOffset? offset;

  /// Raw device time (no correction).
  final DateTime Function() deviceNow;

  int get offsetMs => offset?.ms ?? 0;

  DateTime now() => DateTime.fromMillisecondsSinceEpoch(deviceNow().millisecondsSinceEpoch + offsetMs, isUtc: true);

  /// Local calendar date of the corrected time.
  DateOnly today() => todayLocal(now());
}

/// Generates v4 UUIDs on the device so records can be created offline.
class IdGenerator {
  const IdGenerator();
  static const _uuid = Uuid();

  String next() => _uuid.v4();
}

DateTime millisToUtc(int millis) => DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);

String isoUtc(DateTime value) => value.toUtc().toIso8601String();

/// Parses an ISO 8601 timestamp from the API into a UTC DateTime truncated to milliseconds.
DateTime parseIsoUtc(String value) =>
    DateTime.fromMillisecondsSinceEpoch(DateTime.parse(value).millisecondsSinceEpoch, isUtc: true);
