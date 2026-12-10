import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Up to two initials: first letter of the first and last words ("Rosa María Pérez" → "RP").
String initialsOf(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return '?';
  final first = words.first.characters.first;
  if (words.length == 1) return first.toUpperCase();
  return (first + words.last.characters.first).toUpperCase();
}

/// Stable index in 0..[tones)-1 from the name (FNV-1a over the normalized name), so a client keeps
/// its color on every screen and every run.
int avatarToneIndex(String name, {int tones = 8}) {
  var hash = 0x811c9dc5;
  for (final unit in name.trim().toLowerCase().codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash % tones;
}

/// Circle with the client's initials over a soft tone picked from the name.
class ClientAvatar extends StatelessWidget {
  const ClientAvatar({super.key, required this.name, this.size = 44});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tones = context.palette.avatarTones;
    final tone = tones[avatarToneIndex(name, tones: tones.length)];
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: tone.background, shape: BoxShape.circle),
        child: Text(
          initialsOf(name),
          style: TextStyle(
            fontFamily: AppFonts.heading,
            fontWeight: FontWeight.w700,
            fontSize: size * 0.36,
            color: tone.foreground,
            height: 1,
          ),
        ),
      ),
    );
  }
}
