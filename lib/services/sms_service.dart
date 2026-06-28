import 'package:supabase_flutter/supabase_flutter.dart';

class SmsService {
  static Future<bool> sendVerificationSms({
    required String recipientPhone,
    required String code,
  }) async {
    final messageText = "LoopOfis dogrulama kodunuz: $code";
    
    // Normalize phone number to 905xxxxxxxxx format for Turkey
    String normalizedPhone = recipientPhone.replaceAll(RegExp(r'\D'), '');
    if (normalizedPhone.startsWith('0')) {
      normalizedPhone = normalizedPhone.substring(1);
    }
    if (normalizedPhone.startsWith('900')) {
      normalizedPhone = normalizedPhone.substring(3);
    }
    if (!normalizedPhone.startsWith('90')) {
      normalizedPhone = '90$normalizedPhone';
    }

    try {
      // Call the database function to send the SMS via the server (CORS-safe & Secure)
      final response = await Supabase.instance.client.rpc(
        'send_sms_rpc',
        params: {
          'phone': normalizedPhone,
          'msg': messageText,
        },
      );

      print("Sms RPC Response: $response");

      if (response != null && response is Map) {
        final status = response['status'];
        if (status == 200) {
          return true;
        }
      }
      return false;
    } catch (e) {
      print("Error sending SMS via RPC: $e");
      return false;
    }
  }
}
