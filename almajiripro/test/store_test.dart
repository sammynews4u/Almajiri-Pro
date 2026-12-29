import 'package:flutter_test/flutter_test.dart';
import 'package:almajiripro/core/i18n.dart';
import 'package:almajiripro/core/util.dart';
import 'package:almajiripro/data/channels.dart';
import 'package:almajiripro/data/store.dart';

/// Unit tests for the business rules. They run without any UI or plugins:
/// the store is created with persist: false.
void main() {
  late AppStore s;

  setUp(() {
    s = AppStore(persist: false);
    s.prefs.push = false; // no delayed toast timers in tests
    s.rules.maxBills = 30; // keep the active-bill limit out of the way
    s.signInDemo();
  });

  DraftData cleanDraft({String ref = 'WTR998877', int amount = 7500, String level = ''}) => DraftData(
        cat: 'Water', biller: 'Lagos Water Corporation', ref: ref, amount: amount, level: level,
        story: 'Water bill arrears need help before the cut-off.',
      );

  test('naira formatting', () {
    expect(naira(12500), '₦12,500');
    expect(naira(0), '₦0');
    expect(naira(1234567), '₦1,234,567');
  });

  test('feed is emergency first, then vouched, then urgent, then normal', () {
    final f = s.feed();
    expect(s.levelOf(f.first), 'Emergency');
    for (var i = 1; i < f.length; i++) {
      expect(s.rank(f[i]) >= s.rank(f[i - 1]), isTrue, reason: '${f[i].biller} should not rank before ${f[i - 1].biller}');
    }
  });

  test('emergencies are ordered by nearest deadline', () {
    final em = s.emergencies();
    expect(em.length, greaterThan(4));
    for (var i = 1; i < em.length; i++) {
      expect(em[i].due!.isBefore(em[i - 1].due!), isFalse);
    }
  });

  test('a suspicious draft gets a low trust score and is flagged', () {
    final bad = s.verify(DraftData(cat: 'Electricity', biller: 'Eko Electricity (EKEDC)', ref: '11111111', amount: 19000, suspicious: true));
    expect(bad.flagged, isTrue);
    expect(bad.score, lessThan(60));
    final good = s.verify(DraftData(cat: 'Electricity', biller: 'Eko Electricity (EKEDC)', ref: 'EKE123456', amount: 5000));
    expect(good.flagged, isFalse);
    expect(good.score, 92);
  });

  test('payment moves from sent to processing to confirmed with a token', () {
    final b = s.bill('3')!;
    final r = s.pay(b, 2000)!;
    expect(r.conf, 'sent');
    expect(r.matched, 2000); // Zenith Logistics matches School Fees 1:1
    r.t0 = DateTime.now().subtract(const Duration(seconds: 3));
    s.tick();
    expect(r.conf, 'proc');
    r.t0 = DateTime.now().subtract(const Duration(seconds: 8));
    s.tick();
    expect(r.conf, 'conf');
    expect(r.token, isNotNull);
    expect(s.ledger.firstWhere((p) => p.id == r.id).status, 'Success');
  });

  test('a payment the biller never confirms is escalated and can be retried', () {
    final r = s.pay(s.bill('1')!, 1000, neverConfirm: true)!;
    r.t0 = DateTime.now().subtract(const Duration(seconds: 21));
    s.tick();
    expect(r.conf, 'unconf');
    final row = s.ledger.firstWhere((p) => p.id == r.id);
    expect(row.status, 'Unconfirmed');
    s.retryPayment(row);
    expect(r.conf, 'sent');
    r.t0 = DateTime.now().subtract(const Duration(seconds: 8));
    s.tick();
    expect(r.conf, 'conf');
  });

  test('gate blocks duplicates and bills above the tier limit', () {
    expect(s.gate(cleanDraft(ref: 'REF40137')), contains('already been posted'));
    expect(s.gate(cleanDraft(amount: 25000)), contains('limited to'));
    expect(s.gate(cleanDraft()), isNull);
  });

  test('only one active emergency bill per user, and the admin toggle lifts it', () {
    DraftData emg(String ref) => DraftData(
          cat: 'Hospital', level: 'Emergency', biller: 'MedPlus Pharmacy', ref: ref, amount: 18000,
          due: DateTime.now().add(const Duration(hours: 3)), proofType: 'Prescription or drug bill', proof: true,
          story: 'Dad needs urgent drugs after surgery today.',
        );
    expect(s.gate(emg('RX123456')), isNull);
    s.createBill(emg('RX123456'), 'App');
    expect(s.gate(emg('RX654321')), contains('emergency'));
    s.rules.emg = false;
    expect(s.gate(emg('RX654321')), isNull);
  });

  test('vouching boosts trust, ranks above urgent bills, and the daily cap holds', () {
    final v = s.vouches.firstWhere((x) => x.id == 'v5'); // pending vouch for bill 2 from Grace Chapel
    final b = s.bill('2')!;
    final before = b.trust;
    expect(s.vouch(v), isNull);
    expect(b.vouchBy, isNotNull);
    expect(b.trust, before + 8);
    expect(s.rank(b), lessThan(2));
    s.rules.vcap = 1;
    final v2 = s.vouches.firstWhere((x) => x.id == 'v6');
    expect(s.vouch(v2), contains('limit'));
    s.revoke(v);
    expect(b.vouchBy, isNull);
    expect(s.partner(1)!.trust, 77);
  });

  test('a match fund doubles an eligible gift and stops when the budget is used', () {
    final fund = s.funds.firstWhere((f) => f.id == 1);
    expect(s.fundFor(s.bill('3')!), isNotNull);
    fund.used = fund.budget;
    expect(s.fundFor(s.bill('3')!), isNull);
  });

  test('WhatsApp bot posts a bill from chat', () {
    final bot = WhatsAppBot(s);
    for (final m in ['POST', 'School Fees', 'UNILAG', 'STU123456', '15000', 'Final-year student. Need exam fees.', 'No thanks', '✅ Confirm']) {
      bot.handle(m);
    }
    expect(s.bills.first.source, 'WhatsApp');
    expect(s.bills.first.status, 'Live');
    expect(s.bills.first.biller, 'University of Lagos (UNILAG)');
  });

  test('USSD session posts a bill with numeric menus only', () {
    final u = UssdEngine(s);
    u.input = UssdEngine.code;
    u.send();
    expect(u.on, isTrue);
    for (final k in ['1', '3', '1', '12345678', '12000', '1', '1']) {
      u.input = k;
      u.send();
    }
    expect(s.bills.first.source, 'USSD');
    expect(u.on, isFalse);
  });

  test('referral code cannot be your own and badges are earned by verified friends', () {
    expect(s.applyCode(s.referralCode), contains('own code'));
    expect(s.applyCode('AP-TUNDE-1234'), contains('applied'));
    final before = s.referralDone;
    s.simulateFriend();
    expect(s.referralDone, before + 1);
  });

  test('offline drafts are saved and synced when back online', () {
    s.offlineSim = true;
    s.saveDraft(cleanDraft());
    expect(s.drafts.length, 1);
    expect(s.syncDrafts(), 0); // still offline
    s.offlineSim = false;
    expect(s.syncDrafts(), 1);
    expect(s.bills.first.source, 'Offline draft');
  });

  test('scheduled sponsoring picks a trusted bill and pays after the cancel window', () {
    final plan = s.plans.firstWhere((p) => p.who == 'You');
    plan.status = 'Active';
    final x = s.queueScheduled(plan)!;
    expect(x.status, 'Scheduled');
    expect(s.bill(x.billId)!.trust >= s.rules.thr, isTrue);
    s.skipAhead();
    expect(x.status, 'Paid');
    expect(plan.spent, greaterThan(0));
  });

  test('translations fall back to English', () {
    expect(tr('Discover', 'yo'), 'Ṣàwárí');
    expect(tr('Not a phrase', 'ha'), 'Not a phrase');
  });
}
