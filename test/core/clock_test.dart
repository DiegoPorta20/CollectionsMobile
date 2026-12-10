import 'package:collections/core/database/app_database.dart';
import 'package:collections/core/sync/sync_engine.dart';
import 'package:collections/core/utils/clock.dart';
import 'package:collections/core/utils/date_only.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sync_test.dart' show FakeSyncApi, response;

/// Device clock that returns the given instants in order (then repeats the last one).
DateTime Function() deviceTimes(List<DateTime> times) {
  var i = 0;
  return () => times[i < times.length - 1 ? i++ : i];
}

void main() {
  group('measureClockOffset', () {
    test('server time minus the midpoint of the round trip', () {
      final offset = measureClockOffset(
        t0: DateTime.utc(2025, 1, 10, 11, 59),
        t1: DateTime.utc(2025, 1, 10, 11, 59, 2),
        serverTime: DateTime.utc(2025, 1, 10, 12),
      );
      expect(offset, 59000); // device is 59 s behind
      expect(
        measureClockOffset(t0: DateTime.utc(2025, 1, 10, 12, 5), t1: DateTime.utc(2025, 1, 10, 12, 5), serverTime: DateTime.utc(2025, 1, 10, 12)),
        -300000, // device 5 min ahead
      );
    });

    test('ignores absurd round trips', () {
      final t0 = DateTime.utc(2025, 1, 10, 12);
      expect(measureClockOffset(t0: t0, t1: t0.add(const Duration(seconds: 31)), serverTime: t0), isNull);
      expect(measureClockOffset(t0: t0, t1: t0.subtract(const Duration(seconds: 1)), serverTime: t0), isNull);
      expect(measureClockOffset(t0: t0, t1: t0.add(const Duration(seconds: 30)), serverTime: t0), -15000);
    });
  });

  group('Clock', () {
    test('without offset uses the device time (const Clock still works)', () {
      const clock = Clock();
      final before = DateTime.now().millisecondsSinceEpoch;
      final now = clock.now();
      expect(now.isUtc, isTrue);
      expect(now.millisecondsSinceEpoch, greaterThanOrEqualTo(before));
      expect(clock.today(), todayLocal());
    });

    test('now() and today() apply the server offset', () {
      final offset = ClockOffset(-90 * 60 * 1000);
      final clock = Clock(offset: offset, deviceNow: () => DateTime.utc(2025, 1, 22, 12, 0, 0, 123));
      expect(clock.now(), DateTime.utc(2025, 1, 22, 10, 30, 0, 123));

      offset.ms = const Duration(days: 2).inMilliseconds; // mutable holder: later reads see the new value
      expect(clock.now(), DateTime.utc(2025, 1, 24, 12, 0, 0, 123));
      // Noon UTC is the same calendar day in every time zone between UTC-12 and UTC+11.
      expect(clock.today(), todayLocal(DateTime.utc(2025, 1, 24, 12)));
      expect(clock.today(), isNot(todayLocal(DateTime.utc(2025, 1, 22, 12))));
    });
  });

  group('SyncEngine clock offset', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    test('measures, updates in memory and persists the offset; startup loads it', () async {
      expect((await loadClockOffset(db)).ms, 0);
      final offset = ClockOffset();
      final clock = Clock(
        offset: offset,
        deviceNow: deviceTimes([DateTime.utc(2025, 1, 10, 11, 59), DateTime.utc(2025, 1, 10, 11, 59, 2)]),
      );
      await SyncEngine(db, FakeSyncApi((_) => response()), clock: clock).run(); // serverTime 12:00:00

      expect(offset.ms, 59000);
      expect(await db.readValue(clockOffsetKey), '59000');
      expect((await loadClockOffset(db)).ms, 59000);
      expect(clock.now(), DateTime.utc(2025, 1, 10, 12, 0, 1)); // device 11:59:02 + 59 s
    });

    test('keeps the previous offset when the round trip is too long', () async {
      await db.writeValue(clockOffsetKey, '1234');
      final offset = await loadClockOffset(db);
      final clock = Clock(
        offset: offset,
        deviceNow: deviceTimes([DateTime.utc(2025, 1, 10, 11, 59), DateTime.utc(2025, 1, 10, 12, 0, 40)]),
      );
      await SyncEngine(db, FakeSyncApi((_) => response()), clock: clock).run();

      expect(offset.ms, 1234);
      expect(await db.readValue(clockOffsetKey), '1234');
    });
  });
}
