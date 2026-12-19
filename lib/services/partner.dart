import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/config.dart';

/// The contractor behind the app: the name shown on every screen and the one
/// shared WhatsApp number. Both come from the `app_config` RPC and are kept
/// from the last launch for when the phone is offline.
class Partner {
  Partner._();
  static final instance = Partner._();

  static const _nameKey = 'partner.sponsor_name';
  static const _numberKey = 'partner.whatsapp_number';

  final sponsorName = ValueNotifier<String>('عمّرها');

  /// Digits with the country code, or empty until it is set in the dashboard.
  String _number = '';
  String get whatsappNumber => _number.isEmpty ? '963983520500' : _number;

  /// The purchase inspection fee in dollars; 0 when سنديان tells it directly.
  num inspectionFee = 0;

  Future<void> load(SupabaseClient db) async {
    final prefs = await SharedPreferences.getInstance();
    apply({'sponsor_name': prefs.getString(_nameKey), 'whatsapp_number': prefs.getString(_numberKey)});
    inspectionFee = prefs.getDouble('partner.fee') ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    final age = now - (prefs.getInt('partner.updated') ?? 0);
    if (age >= 0 && age < const Duration(hours: 1).inMilliseconds) return;
    try {
      final json = await db.rpc('app_config').timeout(AppConfig.requestTimeout);
      apply(json as Map<String, dynamic>);
      await prefs.setString(_nameKey, sponsorName.value);
      await prefs.setString(_numberKey, whatsappNumber);
      await prefs.setDouble('partner.fee', inspectionFee.toDouble());
      await prefs.setInt('partner.updated', now);
    } catch (_) {
      // Offline: the saved values stay.
    }
  }

  /// Takes `sponsor_name` and `whatsapp_number` from a backend reply.
  void apply(Map<String, dynamic> json) {
    final name = json['sponsor_name'];
    if (name is String && name.trim().isNotEmpty) sponsorName.value = name.trim();
    final number = json['whatsapp_number'];
    if (number != null) _number = '$number'.replaceAll(RegExp(r'\D'), '');
    final fee = json['inspection_fee_usd'];
    if (fee is num) inspectionFee = fee;
  }
}
