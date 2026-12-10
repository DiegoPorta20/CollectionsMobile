import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';
import 'state_views.dart';

/// Digits only, keeping a leading +. WhatsApp needs the international number without +.
String phoneDigits(String phone) {
  final trimmed = phone.trim();
  final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
  return trimmed.startsWith('+') ? '+$digits' : digits;
}

Uri callUri(String phone) => Uri(scheme: 'tel', path: phoneDigits(phone));

/// Numbers without country code are assumed to be from Peru (+51), matching the default currency S/.
Uri whatsAppUri(String phone, {String defaultCountryCode = '51', String? message}) {
  var digits = phoneDigits(phone);
  if (digits.startsWith('+')) {
    digits = digits.substring(1);
  } else if (digits.length <= 9) {
    digits = '$defaultCountryCode$digits';
  }
  return Uri.https('wa.me', '/$digits', message == null ? null : {'text': message});
}

Future<void> launchCall(BuildContext context, String phone) => _launch(context, callUri(phone));

Future<void> launchWhatsApp(BuildContext context, String phone, {String? message}) =>
    _launch(context, whatsAppUri(phone, message: message));

Future<void> _launch(BuildContext context, Uri uri) async {
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && context.mounted) showMessage(context, 'No se pudo abrir la aplicación.', error: true);
}

/// Call and WhatsApp as round tonal buttons (48 px touch target, labeled for screen readers).
class ContactActions extends StatelessWidget {
  const ContactActions({super.key, required this.phone, this.whatsAppMessage});

  final String phone;
  final String? whatsAppMessage;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _RoundAction(
          tooltip: 'Llamar',
          icon: Icons.call_rounded,
          color: p.primary,
          background: p.primaryContainer,
          onPressed: () => launchCall(context, phone),
        ),
        _RoundAction(
          tooltip: 'WhatsApp',
          icon: Icons.chat_rounded,
          color: p.success,
          background: p.successBg,
          onPressed: () => launchWhatsApp(context, phone, message: whatsAppMessage),
        ),
      ],
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({required this.tooltip, required this.icon, required this.color, required this.background, required this.onPressed});

  final String tooltip;
  final IconData icon;
  final Color color;
  final Color background;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: color,
      ),
      icon: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Icon(icon, size: 18, color: color),
      ),
      padding: EdgeInsets.zero,
    );
  }
}
