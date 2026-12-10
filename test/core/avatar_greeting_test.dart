import 'package:collections/core/theme/app_theme.dart';
import 'package:collections/core/utils/formatters.dart';
import 'package:collections/core/widgets/app_avatar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  group('initialsOf', () {
    test('first letters of the first and last words, uppercase', () {
      expect(initialsOf('Rosa Pérez'), 'RP');
      expect(initialsOf('rosa maría pérez quispe'), 'RQ');
      expect(initialsOf('  Ángel   Ñahui  '), 'ÁÑ');
    });

    test('one word gives one letter; empty gives ?', () {
      expect(initialsOf('Carmen'), 'C');
      expect(initialsOf(''), '?');
      expect(initialsOf('   '), '?');
    });
  });

  group('avatarToneIndex', () {
    test('is stable for the same name, ignoring case and outer spaces', () {
      final index = avatarToneIndex('Rosa Pérez');
      expect(avatarToneIndex('Rosa Pérez'), index);
      expect(avatarToneIndex('  rosa pérez '), index);
      // FNV-1a is deterministic across runs and platforms (unlike String.hashCode).
      expect(avatarToneIndex('Rosa Pérez'), 2);
    });

    test('stays within the palette and spreads names over the 8 tones', () {
      const names = [
        'Rosa Pérez', 'Juan Quispe', 'María Huamán', 'Carlos Rojas', 'Lucía Flores', 'Pedro Castillo',
        'Ana Torres', 'Jorge Díaz', 'Elena Vargas', 'Luis Mendoza', 'Sofía Ramos', 'Miguel Chávez',
        'Carmen Ruiz', 'José Salazar', 'Patricia Gómez', 'Raúl Paredes',
      ];
      final used = <int>{};
      for (final n in names) {
        final i = avatarToneIndex(n);
        expect(i, inInclusiveRange(0, 7));
        used.add(i);
      }
      expect(used.length, greaterThanOrEqualTo(5));
      expect(lightAvatarTones.length, 8);
      expect(darkAvatarTones.length, 8);
    });
  });

  group('greetingFor', () {
    test('by local hour', () {
      DateTime at(int h, [int m = 0]) => DateTime(2025, 1, 22, h, m);
      expect(greetingFor(at(5)), 'Buenos días');
      expect(greetingFor(at(11, 59)), 'Buenos días');
      expect(greetingFor(at(12)), 'Buenas tardes');
      expect(greetingFor(at(19, 59)), 'Buenas tardes');
      expect(greetingFor(at(20)), 'Buenas noches');
      expect(greetingFor(at(0)), 'Buenas noches');
      expect(greetingFor(at(4, 59)), 'Buenas noches');
    });
  });

  test('formatDateLong capitalizes the weekday', () async {
    await initializeDateFormatting('es');
    expect(formatDateLong('2025-01-22'), 'Miércoles, 22 de enero');
  });
}
