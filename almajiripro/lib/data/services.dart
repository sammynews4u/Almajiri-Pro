import 'dart:math';

/// Integration seams. The app talks to these contracts; the Mock classes below stand in
/// until you connect real providers. See docs/API_INTEGRATION.md for the wiring guide.

/// SMS or email one-time passwords (for example Termii, Twilio, Africa's Talking, or your own).
abstract class OtpService {
  /// Sends a code and returns it ONLY in the mock so the demo can show it. A real service returns nothing.
  String send(String to);
  bool verify(String to, String code);
}

class MockOtpService implements OtpService {
  final Map<String, String> _codes = {};
  @override
  String send(String to) {
    final c = (100000 + Random().nextInt(900000)).toString();
    _codes[to] = c;
    return c;
  }

  @override
  bool verify(String to, String code) => _codes[to] == code.trim();
}

class ChargeResult {
  const ChargeResult(this.ok, this.reference, [this.message = '']);
  final bool ok;
  final String reference;
  final String message;
}

/// Card, bank transfer or wallet charge (Paystack, Flutterwave). Charge the sponsor
/// amount + fee + tip. Never settle to a requester: settlement goes to the biller only.
abstract class PaymentGateway {
  Future<ChargeResult> charge({required int amountNaira, required String email, required String reference});
}

class MockPaymentGateway implements PaymentGateway {
  @override
  Future<ChargeResult> charge({required int amountNaira, required String email, required String reference}) async =>
      ChargeResult(true, reference);
}

class BillerLookup {
  const BillerLookup(this.exists, this.customerName, this.amountDue);
  final bool exists;
  final String customerName;
  final int? amountDue;
}

/// Biller validation, payment and confirmation (VTpass, Baxi, Flutterwave Bills, or direct biller APIs).
/// Confirmation should arrive by webhook; polling [status] is the fallback.
abstract class BillerGateway {
  Future<BillerLookup> lookup({required String biller, required String reference});
  Future<String> pay({required String biller, required String reference, required int amountNaira});
  Future<String> status(String paymentId); // sent, proc, conf, unconf
}

/// KYC providers for BVN, NIN, ID and selfie checks. Never store raw BVN or NIN on the device.
abstract class KycProvider {
  Future<bool> verifyBvn(String bvn, String fullName);
  Future<bool> verifyNin(String nin, String fullName);
  Future<bool> verifyIdAndSelfie({required String idType, required String idNumber, required List<int> selfieBytes});
}

/// Push, SMS, email and WhatsApp delivery (FCM, a messaging provider, WhatsApp Business API).
abstract class NotificationGateway {
  Future<void> deliver({required String channel, required String to, required String text});
}

/// Simulates the biller's response. Production settlement and status changes
/// must be authorised on a server, never by a client clock.
abstract interface class CircleGateway {
  String? status({required int elapsedMs, required bool refund, required bool timeout});
}

class MockCircleGateway implements CircleGateway {
  @override
  String? status({required int elapsedMs, required bool refund, required bool timeout}) {
    if (refund) return elapsedMs >= 3500 ? 'refunded' : null;
    if (timeout && elapsedMs >= 20000) return 'unconfirmed';
    if (!timeout && elapsedMs >= 7000) return 'confirmed';
    return elapsedMs >= 2500 ? 'processing' : null;
  }
}
