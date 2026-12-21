import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'format.dart';

/// Opens WhatsApp with a prepared message. Nothing is sent automatically.
Future<bool> openWhatsApp(String? phone, String text) async {
  final number = whatsappNumber(phone);
  final uri = Uri.parse(
    number == null
        ? 'https://wa.me/?text=${Uri.encodeComponent(text)}'
        : 'https://wa.me/$number?text=${Uri.encodeComponent(text)}',
  );
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Opens the device SMS app with a prepared message. Nothing is sent automatically.
String? normalizedSmsRecipient(String? phone) {
  final number = (phone ?? '').replaceAll(RegExp(r'[^0-9+]'), '');
  final digitCount = number.replaceAll(RegExp(r'[^0-9]'), '').length;
  if (digitCount < 6 || number.indexOf('+', 1) >= 0) return null;
  return number;
}

Future<bool> openSms(String? phone, String text) async {
  final number = normalizedSmsRecipient(phone);
  if (number == null) return false;
  final uri = Uri.parse('sms:$number?body=${Uri.encodeComponent(text)}');
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

Future<void> copyText(String text) =>
    Clipboard.setData(ClipboardData(text: text));
