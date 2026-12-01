import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';

String formatRupees(double amount) {
  final rounded = double.parse(amount.toStringAsFixed(2));
  if (rounded == rounded.roundToDouble()) {
    return '₹${rounded.toInt()}';
  }
  return '₹${rounded.toStringAsFixed(2)}';
}

String formatWeight(double grams) {
  if (grams >= 1000) {
    final kg = grams / 1000.0;
    if (kg == kg.roundToDouble()) {
      return '${kg.toInt()} kg';
    }
    return '${kg.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')} kg';
  }
  return '${grams.round()}g';
}

String buildUpiUri({
  required String upiId,
  required String shopName,
  required double amount,
  String note = 'Kirana Bill',
}) {
  final cleanVpa = upiId.trim();
  final cleanName = shopName.trim().isEmpty ? 'Kirana Store' : shopName.trim();
  final formattedAmount = amount.toStringAsFixed(2);
  final params = <String, String>{
    'pa': cleanVpa,
    'pn': cleanName,
    'am': formattedAmount,
    'cu': 'INR',
    'tn': note,
  };
  final query = params.entries
      .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
      .join('&');
  return 'upi://pay?$query';
}

String formatReceiptText({
  required ShopSettings settings,
  required List<CartItem> items,
  required double total,
  required int billNumber,
  DateTime? timestamp,
  String? paymentMode,
  double? cashReceived,
  double? changeReturned,
}) {
  final now = timestamp ?? DateTime.now();
  final dateStr = DateFormat('dd MMM yyyy, hh:mm a').format(now);
  final buf = StringBuffer();
  buf.writeln('*${settings.shopName.toUpperCase()}*');
  if (settings.shopPhone.trim().isNotEmpty) {
    buf.writeln('Ph: ${settings.shopPhone.trim()}');
  }
  buf.writeln('Bill #$billNumber  |  $dateStr');
  buf.writeln('--------------------------------');
  for (final item in items) {
    final qtyPart = item.isLoose
        ? ''
        : (item.quantity > 1 ? ' x${item.quantity}' : '');
    buf.writeln('${item.name}$qtyPart — ${formatRupees(item.lineTotal)}');
  }
  buf.writeln('--------------------------------');
  buf.writeln('*TOTAL: ${formatRupees(total)}*');
  if (paymentMode != null) {
    buf.writeln('Paid via: $paymentMode');
  }
  if (paymentMode == 'CASH' &&
      cashReceived != null &&
      changeReturned != null &&
      changeReturned >= 0) {
    buf.writeln(
      'Cash: ${formatRupees(cashReceived)}  |  Change: ${formatRupees(changeReturned)}',
    );
  }
  if (settings.upiId.trim().isNotEmpty) {
    buf.writeln('UPI: ${settings.upiId.trim()}');
  }
  buf.writeln('Thank you! Visit again.');
  return buf.toString().trim();
}

Future<bool> launchWhatsAppReceipt({
  required String message,
  String? phone,
}) async {
  final digits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
  String? normalized;
  if (digits.length == 10) {
    normalized = '91$digits';
  } else if (digits.length >= 11) {
    normalized = digits;
  }

  final encoded = Uri.encodeComponent(message);
  final uri = normalized != null
      ? Uri.parse('https://wa.me/$normalized?text=$encoded')
      : Uri.parse('https://wa.me/?text=$encoded');

  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (launched) return true;
  } catch (_) {
    // Fall through to system share sheet when WhatsApp isn't installed.
  }

  await SharePlus.instance.share(
    ShareParams(
      text: message,
      subject: 'Kirana Bill Receipt',
    ),
  );
  return false;
}

class BeepService {
  BeepService._();
  static final BeepService instance = BeepService._();

  final AudioPlayer _player = AudioPlayer();

  Future<void> playBeep({required bool enabled}) async {
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {}
    if (!enabled) return;
    try {
      await _player.stop();
      await _player.play(AssetSource('beep.wav'), volume: 0.9);
    } catch (_) {
      // Ignore audio errors on emulators without audio sinks.
    }
  }
}
