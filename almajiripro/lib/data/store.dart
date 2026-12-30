import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/util.dart';
import '../models/models.dart';
import 'circle_book.dart';
import 'seed.dart';
import 'services.dart';
import 'pilot_api.dart';

export 'circle_book.dart' hide CircleBook;

/// Drafts and posted bills must use the same priority for limits and ranking.
String _priority(String category, String level, String reason, DateTime? due) {
  final remaining = due?.difference(DateTime.now());
  if (level == 'Emergency' || category == 'Hospital' ||
      kProofs.contains(reason) || reason == 'Exam deadline' ||
      (remaining != null && remaining <= const Duration(hours: 48))) {
    return 'Emergency';
  }
  if (level == 'Urgent' || (remaining != null && remaining <= const Duration(days: 7))) {
    return 'Urgent';
  }
  return 'Normal';
}

class Quote {
  const Quote(this.amount, this.fee, this.tip);
  final int amount, fee, tip;
  int get total => amount + fee + tip;
}

class Verification {
  const Verification(this.checks, this.score, this.flagged);
  final List<bool> checks;
  final int score;
  final bool flagged;
  static const names = [
    'Meter or invoice format is valid', 'Biller exists and is active', 'Amount matches the biller’s records',
    'Not a duplicate bill', 'Account is not blacklisted',
  ];
}

/// The bill being posted (wizard, drafts, WhatsApp and USSD all build one of these).
class DraftData {
  DraftData({this.cat = '', this.level = '', this.biller = '', this.ref = '', this.amount = 0, this.due, this.photo = false,
      this.proofType = '', this.proof = false, this.story = '', this.anon = true, this.vouchPid, this.suspicious = false, this.forceReview = false});
  String cat, level, biller, ref, proofType, story;
  int amount;
  DateTime? due;
  bool photo, proof, anon, suspicious, forceReview;
  int? vouchPid;
  String get effectiveLevel => _priority(cat, level, proofType, due);
  Map<String, dynamic> toJson() => {
        'cat': cat, 'level': level, 'biller': biller, 'ref': ref, 'amount': amount, 'due': due?.millisecondsSinceEpoch,
        'photo': photo, 'proofType': proofType, 'proof': proof, 'story': story, 'anon': anon, 'vouchPid': vouchPid,
      };
  factory DraftData.fromJson(Map<String, dynamic> j) => DraftData(
        cat: (j['cat'] ?? '') as String, level: (j['level'] ?? '') as String, biller: (j['biller'] ?? '') as String,
        ref: (j['ref'] ?? '') as String, amount: ((j['amount'] ?? 0) as num).toInt(),
        due: j['due'] == null ? null : DateTime.fromMillisecondsSinceEpoch((j['due'] as num).toInt()),
        photo: (j['photo'] ?? false) as bool, proofType: (j['proofType'] ?? '') as String, proof: (j['proof'] ?? false) as bool,
        story: (j['story'] ?? '') as String, anon: (j['anon'] ?? true) as bool, vouchPid: (j['vouchPid'] as num?)?.toInt(),
      );
}

/// Single source of truth. Screens read it with context.watch<AppStore>().
/// Every rule from the web prototype lives here so it can be unit tested without UI.
class AppStore extends ChangeNotifier {
  AppStore({this.pilot, this.persist = true, DateTime Function()? clock, CircleGateway? circleGateway})
      : _clock = clock ?? DateTime.now, _circleBook = CircleBook(gateway: circleGateway) {
    if (pilot == null) _seed();
  }

  // Connected builds keep server records out of ap4 and never seed demo users.
  final PilotGateway? pilot;
  PilotData? remote;
  bool syncing = false;
  String? syncError;
  Future<PilotData?> syncPilot(String action, [Map<String, String>? fields]) async {
    final api = pilot;
    if (api == null || syncing) return null;
    syncing = true;
    syncError = null;
    notifyListeners();
    try {
      final result = await api.send(action, fields);
      if (action != 'quote' && action != 'logout') remote = result;
      return result;
    } on PilotError catch (error) {
      if (error.expired) remote = null;
      syncError = error.message;
      return null;
    } finally {
      if (action == 'logout') remote = null;
      syncing = false;
      notifyListeners();
    }
  }

  final bool persist;
  void Function(String msg)? toastHook;
  final OtpService otp = MockOtpService();
  final Random _rng = Random();
  Timer? _timer, _saveT;
  StreamSubscription<List<ConnectivityResult>>? _conn;

  // ---- session ----
  List<Account> accounts = [];
  String? currentId;
  bool onboarded = false;
  bool get signedIn => currentId != null;
  Account get me => accounts.firstWhere((a) => a.id == currentId, orElse: () => accounts.first);

  // ---- settings and accessibility ----
  int tabIndex = 0;
  String mode = 'sponsor';
  String lang = 'en';
  ThemeMode themeMode = ThemeMode.system;
  int textLevel = 0;
  bool highContrast = false, boldText = false, simplified = false, reduceMotion = false, lowData = false;
  bool simpleMode = false, showSimpleHome = true, offlineSim = false, onlineReal = true;
  bool get offline => offlineSim || !onlineReal;
  /// Number of accessibility options switched on (feeds the admin KPI).
  int get accessibilityUsers => [highContrast, boldText, simplified, reduceMotion, lowData, simpleMode, textLevel > 0, lang != 'en'].where((x) => x).length;

  // ---- data ----
  List<Bill> bills = [];
  final Set<String> skipped = {};
  String filter = 'All', query = '', stateFilter = 'All', amtFilter = 'Any';
  bool urgentOnly = false;
  List<Receipt> receipts = [], incoming = [];
  List<PayRow> ledger = [];
  List<AppNotification> notifs = [];
  NotifPrefs prefs = NotifPrefs();
  List<Biller> billers = [];
  List<BillerRequest> billerRequests = [];
  List<Partner> partners = [];
  List<VouchReq> vouches = [];
  int partnerId = 1;
  List<MatchFund> funds = [];
  List<MatchRecord> matchRecords = [];
  SponsorPrefs sp = SponsorPrefs();
  List<Plan> plans = [];
  List<Scheduled> scheduled = [];
  List<DraftData> drafts = [];
  int syncs = 3, streak = 3;
  List<Friend> friends = [];
  String referralApplied = '';
  Rules rules = Rules();
  List<AuditEntry> audit = [];
  List<ReportRow> reports = [];
  List<UserRow> users = [];
  List<UssdSession> ussdSessions = [];
  List<Story> stories = [];
  List<double> emergencyHours = [2.5, 4, 6.5, 3];
  List<int> daily = [12, 18, 15, 22, 30, 26, 19, 34, 41, 38, 29, 45, 52, 48];

  // Confirmation timings (demo values). Real build: the biller webhook decides.
  Duration procAfter = const Duration(milliseconds: 2500);
  Duration confirmAfter = const Duration(seconds: 7);
  Duration timeoutAfter = const Duration(seconds: 20);

  void _seed() {
    _circleBook.restore(null);
    accounts = Seed.accounts();
    currentId = null;
    bills = Seed.bills();
    billers = Seed.billers();
    receipts = Seed.receipts();
    incoming = Seed.incoming();
    ledger = Seed.ledger();
    notifs = Seed.notifications();
    partners = Seed.partners();
    vouches = Seed.vouches();
    funds = Seed.funds();
    matchRecords = Seed.matchRecords();
    plans = Seed.plans();
    scheduled = Seed.scheduled();
    friends = Seed.friends();
    reports = Seed.reports();
    users = Seed.users();
    audit = Seed.audit();
    ussdSessions = Seed.ussd();
    stories = Seed.stories();
    Seed.applyVouches(bills, partners);
    drafts = [];
    prefs = NotifPrefs();
    sp = SponsorPrefs();
    rules = Rules();
    referralApplied = '';
  }

  // =============== persistence ===============
  Map<String, dynamic> snapshot() => {
        'circles': _circleBook.save(),
        'accounts': accounts.map((a) => a.toJson()).toList(), 'currentId': currentId, 'onboarded': onboarded,
        'settings': {
          'mode': mode, 'lang': lang, 'theme': themeMode.index, 'textLevel': textLevel, 'highContrast': highContrast,
          'boldText': boldText, 'simplified': simplified, 'reduceMotion': reduceMotion, 'lowData': lowData,
          'simpleMode': simpleMode, 'offlineSim': offlineSim, 'syncs': syncs,
        },
        'bills': bills.map((b) => b.toJson()).toList(), 'receipts': receipts.map((r) => r.toJson()).toList(),
        'notifs': notifs.map((n) => n.toJson()).toList(), 'prefs': prefs.toJson(),
        'drafts': drafts.map((d) => d.toJson()).toList(), 'plans': plans.map((p) => p.toJson()).toList(),
        'friends': friends.map((f) => f.toJson()).toList(), 'referralApplied': referralApplied,
      };

  Future<void> load() async {
    if (!persist) return;
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString('ap4');
      if (raw == null) return;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      List<T> list<T>(String k, T Function(Map<String, dynamic>) f) =>
          ((j[k] as List?) ?? []).map((e) => f(Map<String, dynamic>.from(e as Map))).toList();
      if (j['accounts'] != null) accounts = list('accounts', Account.fromJson);
      if (!accounts.any((a) => a.id == 'demo-member' || a.email == 'member@almajiripro.ng')) {
        accounts.add(Seed.accounts().last);
      }
      currentId = j['currentId'] as String?;
      onboarded = (j['onboarded'] ?? false) as bool;
      final s = Map<String, dynamic>.from((j['settings'] ?? {}) as Map);
      mode = (s['mode'] ?? mode) as String;
      lang = (s['lang'] ?? lang) as String;
      themeMode = ThemeMode.values[((s['theme'] ?? 0) as num).toInt()];
      textLevel = ((s['textLevel'] ?? 0) as num).toInt();
      highContrast = (s['highContrast'] ?? false) as bool;
      boldText = (s['boldText'] ?? false) as bool;
      simplified = (s['simplified'] ?? false) as bool;
      reduceMotion = (s['reduceMotion'] ?? false) as bool;
      lowData = (s['lowData'] ?? false) as bool;
      simpleMode = (s['simpleMode'] ?? false) as bool;
      offlineSim = (s['offlineSim'] ?? false) as bool;
      syncs = ((s['syncs'] ?? syncs) as num).toInt();
      if (j['bills'] != null) bills = list('bills', Bill.fromJson);
      _circleBook.restore(j['circles'] as List?);
      _circleBook.tick(_now, _fundBill);
      if (j['receipts'] != null) receipts = list('receipts', Receipt.fromJson);
      if (j['notifs'] != null) notifs = list('notifs', AppNotification.fromJson);
      if (j['prefs'] != null) prefs.apply(Map<String, dynamic>.from(j['prefs'] as Map));
      if (j['drafts'] != null) drafts = list('drafts', DraftData.fromJson);
      if (j['plans'] != null) plans = list('plans', Plan.fromJson);
      if (j['friends'] != null) friends = list('friends', Friend.fromJson);
      referralApplied = (j['referralApplied'] ?? '') as String;
      notifyListeners();
    } catch (_) {
      // Corrupted data: keep the seed.
    }
  }

  void touch() {
    notifyListeners();
    if (!persist) return;
    _saveT?.cancel();
    _saveT = Timer(const Duration(milliseconds: 400), _saveNow);
  }

  Future<void> _saveNow() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('ap4', jsonEncode(snapshot()));
    } catch (_) {}
  }

  Future<void> resetAll() async {
    _seed();
    if (persist) {
      try {
        final p = await SharedPreferences.getInstance();
        await p.remove('ap4');
      } catch (_) {}
    }
    notifyListeners();
  }

  // =============== clock and connectivity ===============
  void startClock() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  void watchConnectivity() {
    try {
      final c = Connectivity();
      c.checkConnectivity().then(_setOnline);
      _conn = c.onConnectivityChanged.listen(_setOnline);
    } catch (_) {}
  }

  void _setOnline(List<ConnectivityResult> r) {
    final wasOffline = offline;
    onlineReal = r.isNotEmpty && !r.contains(ConnectivityResult.none);
    if (wasOffline && !offline && drafts.isNotEmpty) syncDrafts();
    touch();
  }

  @override
  void dispose() {
    pilot?.close();
    _timer?.cancel();
    _saveT?.cancel();
    _conn?.cancel();
    super.dispose();
  }

  void toast(String m) => toastHook?.call(m);
  void log(String text) => audit.insert(0, AuditEntry(text));

  // =============== auth ===============
  Account? findAccount(String id) {
    final x = id.trim().toLowerCase();
    return firstWhereOrNull(accounts, (a) =>
        (a.email.isNotEmpty && a.email.toLowerCase() == x) ||
        (a.phone.isNotEmpty && validPhone(id) && normPhone(a.phone) == normPhone(id)));
  }

  /// Returns an error message, or null when signed in. Real build: POST /login, session token.
  String? signIn(String id, String pw, bool byPhone) {
    if (byPhone && !validPhone(id)) return 'Please enter a valid phone number, like 0803 123 4567.';
    if (!byPhone && !validEmail(id)) return 'Please enter a valid email, like name@email.com.';
    if (pw.isEmpty) return 'Please enter your password.';
    final a = findAccount(id);
    if (a == null || a.password != pw) {
      return 'The phone number or email, or the password, is not right. Please check and try again, or tap “Forgot password?”.';
    }
    _enter(a);
    return null;
  }

  void signInDemo() => _enter(accounts.first);

  void _enter(Account a) {
    currentId = a.id;
    tabIndex = 0;
    showSimpleHome = true;
    push('🔐 Security alert: new login to your account on this device', kind: 'sys', icon: '🔐', type: 'ts');
    touch();
  }

  void signOut() {
    currentId = null;
    touch();
  }

  /// Creates the account. Raw BVN and NIN are NOT kept: send them to your KYC provider instead.
  Account register(Map<String, String> f) {
    final bio = Map<String, dynamic>.from(f)..remove('pw')..remove('pw2')..remove('bvn')..remove('nin');
    final a = Account(
      id: 'u${DateTime.now().millisecondsSinceEpoch}', name: '${f['first'] ?? ''} ${f['sur'] ?? ''}'.trim(),
      email: (f['email'] ?? '').trim(), phone: (f['phone'] ?? '').isEmpty ? '' : normPhone(f['phone']!),
      password: f['pw'] ?? '', tier: 3, trust: 86, bio: bio,
    );
    accounts.add(a);
    log('New member registered: ${a.name} (Tier 3, mock check)');
    _enter(a);
    return a;
  }

  bool resetPassword(String id, String pw) {
    final a = findAccount(id);
    if (a == null) return false;
    a.password = pw;
    touch();
    return true;
  }

  // =============== feed rules ===============
  Bill? bill(String id) => firstWhereOrNull(bills, (b) => b.id == id);

  String levelOf(Bill b) => _priority(b.cat, b.level, b.reason, b.due);

  /// Emergencies first, then vouched bills, then Urgent, then Normal.
  int rank(Bill b) {
    final l = levelOf(b);
    return l == 'Emergency' ? 0 : (b.vouchBy != null ? 1 : (l == 'Urgent' ? 2 : 3));
  }

  /// Within a rank: nearest deadline first, then lowest funding progress.
  int compare(Bill a, Bill b) {
    final r = rank(a) - rank(b);
    if (r != 0) return r;
    final left = a.due, right = b.due;
    if (left == null && right != null) return 1;
    if (right == null && left != null) return -1;
    final d = left == null ? 0 : left.compareTo(right!);
    if (d != 0) return d;
    return a.progress.compareTo(b.progress);
  }

  bool canSponsor(Bill b) =>
      b.status == 'Live' && b.trust >= rules.thr && !b.paused && !b.funded;

  List<Bill> get liveBills => bills.where(canSponsor).toList();

  bool _passes(Bill b) {
    final q = query.trim().toLowerCase();
    if (q.isNotEmpty && !'${b.biller} ${b.story} ${b.cat}'.toLowerCase().contains(q)) return false;
    if (stateFilter != 'All' && b.loc != stateFilter) return false;
    final r = b.remaining;
    if (amtFilter == 'Under ₦10k' && r >= 10000) return false;
    if (amtFilter == '₦10k–50k' && (r < 10000 || r > 50000)) return false;
    if (amtFilter == 'Over ₦50k' && r <= 50000) return false;
    if (urgentOnly && levelOf(b) == 'Normal') return false;
    return true;
  }

  List<Bill> feed() {
    final f = liveBills.where((b) {
      if (skipped.contains(b.id)) return false;
      if (filter == 'Emergency' && levelOf(b) != 'Emergency') return false;
      if (filter != 'All' && filter != 'Emergency' && b.cat != filter) return false;
      return _passes(b);
    }).toList();
    f.sort(compare);
    return f;
  }

  List<Bill> emergencies() => liveBills.where((b) => levelOf(b) == 'Emergency').toList()..sort(compare);

  MatchFund? fundFor(Bill b) =>
      firstWhereOrNull(funds, (f) => f.on && f.cat == b.cat && f.used < f.budget && !b.funded);

  List<Bill> matchedForYou() {
    final l = liveBills.where((b) =>
        !skipped.contains(b.id) &&
        (sp.cats.isEmpty || sp.cats.contains(b.cat)) &&
        b.remaining >= sp.min && b.remaining <= sp.max &&
        (sp.states.isEmpty || sp.states.contains(b.loc)) &&
        (!sp.emergencyOnly || levelOf(b) == 'Emergency')).toList()
      ..sort(compare);
    return l.take(6).toList();
  }

  String whyMatched(Bill b) {
    final w = <String>[];
    if (sp.cats.contains(b.cat)) w.add('your interest in ${b.cat}');
    if (sp.states.contains(b.loc)) w.add(b.loc);
    if (sp.emergencyOnly) w.add('emergency only');
    w.add('fits ${naira(sp.min)} to ${naira(sp.max)}');
    return 'Matched: ${w.join(', ')}';
  }

  void skip(Bill b) {
    skipped.add(b.id);
    touch();
  }

  List<Bill> get myBills => bills.where((b) => b.mine).toList();
  List<Bill> activeMine() =>
      myBills.where((b) => ['Live', 'Needs Review', 'Info Requested'].contains(b.status) && !b.funded).toList();

  void reportBill(Bill b, String reason) {
    b.reports++;
    reports.insert(0, ReportRow(billId: b.id, reason: reason, severity: (reason == 'Scam story' || reason == 'Fake bill') ? 'High' : 'Medium'));
    if (b.reports >= rules.pause && !b.paused) {
      b.paused = true;
      log('Bill ${b.biller} auto-paused after ${b.reports} reports');
    }
    toast(b.paused ? 'Thanks. This bill is paused for review' : 'Report sent. Thank you');
    touch();
  }

  // Circle receipts stay out of personal history, notifications and public cards.
  final CircleBook _circleBook;
  final DateTime Function() _clock;
  int get _now => _clock().millisecondsSinceEpoch;
  String get _actor => signedIn && currentId == me.id && me.status == 'Active' ? me.id : '';
  List<SponsorCircle> get circles => _circleBook.visible(_actor);
  SponsorCircle? circle(String id) => _circleBook.find(_actor, id);
  bool ownsCircle(String id) => _circleBook.owns(_actor, id);
  bool canSpendCircle(String id) => _circleBook.canSpend(_actor, id);
  String newCircleKey() => _circleBook.newKey();

  String circleMemberName(String id, String user) {
    final c = circle(id);
    if (c == null || (user != c.owner && !c.members.containsKey(user))) return '';
    if (user == _actor) return 'You';
    return firstWhereOrNull(accounts, (a) => a.id == user)?.first ?? 'Member';
  }

  void _commitCircle() {
    _saveT?.cancel();
    if (persist) unawaited(_saveNow());
    notifyListeners();
  }

  SponsorCircle createCircle(String name, int budget) {
    final c = _circleBook.create(_actor, name, budget);
    _commitCircle();
    return c;
  }

  void setCircleBudget(String id, int budget) {
    _circleBook.budget(_actor, id, budget);
    _commitCircle();
  }

  void addCircleMember(String id, String contact) {
    if (!ownsCircle(id)) throw const CircleError('Only the owner can make this change.');
    final a = findAccount(contact);
    if (a == null || a.status != 'Active') throw const CircleError('Use an active account on this device.');
    _circleBook.member(_actor, id, a.id, 'add');
    _commitCircle();
  }

  void updateCircleMember(String id, String user, String action) {
    if (action == 'add') throw const CircleError('Enter the member’s contact.');
    _circleBook.member(_actor, id, user, action);
    _commitCircle();
  }

  static final _directory = Seed.billers();
  CircleTarget? _circleTarget(String id) {
    final b = bill(id);
    if (b == null || !canSponsor(b) || b.refNum.trim().isEmpty) return null;
    bool exact(Biller d) => d.enabled && d.name == b.biller && d.cat == b.cat && d.max >= b.need;
    if (!_directory.any(exact) || !billers.any(exact) ||
        !namedCircleBiller(b.cat, b.biller)) {
      return null;
    }
    return (biller: b.biller, remaining: b.remaining);
  }

  String? circleCheck(String id, String billId, int amount, bool tip) =>
      _circleBook.check(_actor,id,billId,_circleTarget(billId),amount,tip);

  void _fundBill(String id, int amount) {
    final b = bill(id);
    if (b != null) b.got = max(0, b.got + amount);
  }

  CirclePayment sponsorWithCircle(String id, String billId, int amount, {
    required String key, bool tip=false, bool simulateFail=false, bool neverConfirm=false,
  }) {
    final p = _circleBook.pay(actor:_actor, id:id, bill:billId, amount:amount,
      target:_circleTarget(billId),tip:tip,key:key,now:_now,fund:_fundBill,
      fail:simulateFail,timeout:neverConfirm);
    _commitCircle();
    return p;
  }

  bool canResolveCircle(String id,CirclePayment p) => _circleBook.canResolve(_actor,id,p);

  void resolveCirclePayment(String id,String ref,{required bool refund}) {
    _circleBook.resolve(_actor,id,ref,_now,refund:refund);
    _commitCircle();
  }

  // =============== payments and biller confirmation ===============
  Quote quote(Bill b, int amount, bool tip) => Quote(amount, serviceFee(amount), tip ? kTip : 0);

  int matchAmount(Bill b, int amount) {
    final fund = fundFor(b);
    if (fund == null || amount < 100) return 0;
    return max(0, min(min(amount, fund.perDonation),
        min(fund.budget - fund.used, b.remaining - amount)));
  }

  int get givenTotal => receipts.where((r) => r.status == 'Success').fold(0, (a, r) => a + r.amt);

  /// Creates a sponsor payment. Mock: instant. Real build: call PaymentGateway.charge then BillerGateway.pay.
  Receipt? pay(Bill b, int amount, {bool tip = false, bool simulateFail = false, bool neverConfirm = false, String source = 'App'}) {
    if (!canSponsor(b)) return null;
    amount = min(amount, b.remaining);
    if (amount < 100) return null;
    final q = quote(b, amount, tip);
    final id = 'AP-${rid()}';
    if (simulateFail) {
      final r = Receipt(id: id, billId: b.id, biller: b.biller, cat: b.cat, amt: amount, fee: q.fee, tip: q.tip, status: 'Refund in progress', conf: 'none');
      receipts.insert(0, r);
      ledger.insert(0, PayRow(id: id, biller: b.biller, amt: amount, fee: q.fee, status: 'Failed'));
      push('Payment failed. Refund in progress', kind: 'pay');
      Timer(const Duration(milliseconds: 3500), () {
        r.status = 'Refunded';
        final row = firstWhereOrNull(ledger, (p) => p.id == id);
        if (row != null) row.status = 'Refunded';
        push('↩ Refund complete for ${b.biller}', kind: 'pay');
      });
      touch();
      return r;
    }
    final match = matchAmount(b, amount);
    final before = givenTotal;
    b.got = min(b.need, b.got + amount);
    final r = Receipt(
      id: id, billId: b.id, biller: b.biller, cat: b.cat, amt: amount, fee: q.fee, tip: q.tip, conf: 'sent',
      neverConfirm: neverConfirm, emergency: levelOf(b) == 'Emergency', source: source, cleared: b.funded,
    );
    receipts.insert(0, r);
    ledger.insert(0, PayRow(id: id, biller: b.biller, amt: amount, fee: q.fee, status: 'Pending', conf: 'sent'));
    if (match > 0) _applyMatch(b, r, match);
    if (r.emergency && b.funded) emergencyHours.add(max(.1, DateTime.now().difference(b.created).inMinutes / 60.0));
    if (b.mine) {
      push('Someone paid ${naira(amount)} to your ${b.cat} bill', kind: 'pay');
      if (b.funded) push('Your bill is fully funded 🎉', kind: 'bill');
    }
    push('💸 Payment sent: ${naira(amount)} to ${b.biller}${source == 'App' ? '' : ' ($source)'}', kind: 'pay');
    final after = givenTotal;
    for (final t in const [[10000, 'Bronze'], [50000, 'Silver'], [150000, 'Gold']]) {
      if (before < (t[0] as int) && after >= (t[0] as int)) push('🏅 Badge earned: ${t[1]} Sponsor', kind: 'sys', icon: '🏅', type: 'tr');
    }
    touch();
    return r;
  }

  void _applyMatch(Bill b, Receipt r, int m) {
    final f = fundFor(b);
    if (f == null) return;
    b.got = min(b.need, b.got + m);
    f.used += m;
    r.matched = m;
    r.matchedBy = f.company;
    r.cleared = b.funded;
    matchRecords.insert(0, MatchRecord(f.id, b.id, m, f.company, b.cat, b.funded));
    push('🤝 ${f.company} matched your ${naira(r.amt)} with ${naira(m)}', kind: 'pay', icon: '🤝');
  }

  /// Advances confirmation timers and due scheduled payments. Called every second.
  void tick() {
    var changed = _circleBook.tick(_now, _fundBill);
    final now = DateTime.now();
    for (final r in receipts) {
      if (r.status != 'Success' || (r.conf != 'sent' && r.conf != 'proc')) continue;
      final e = now.difference(r.t0);
      final row = firstWhereOrNull(ledger, (p) => p.id == r.id);
      if (r.conf == 'sent' && e >= procAfter) {
        r.conf = 'proc';
        if (row != null) row.conf = 'proc';
        changed = true;
      }
      if (r.neverConfirm) {
        if (e >= timeoutAfter) {
          r.conf = 'unconf';
          _escalate(r, row);
          changed = true;
        }
      } else if (e >= confirmAfter) {
        r.conf = 'conf';
        r.token ??= confirmToken(r.cat);
        if (row != null) {
          row.status = 'Success';
          row.conf = 'conf';
        }
        push('🏦 Confirmed by ${r.biller}. Token ${r.token}', kind: 'pay', icon: '🏦');
        changed = true;
      }
    }
    for (final x in List<Scheduled>.from(scheduled)) {
      if (x.status == 'Scheduled' && x.who == 'You' && !x.when.isAfter(now)) {
        runScheduled(x);
        changed = true;
      }
    }
    if (changed) touch();
  }

  void _escalate(Receipt r, PayRow? row) {
    if (row != null) {
      row.status = 'Unconfirmed';
      row.everUnconfirmed = true;
      row.since = DateTime.now();
    }
    push('⚠ Payment not confirmed by ${r.biller}. We escalated it to our team. You can request a refund.', kind: 'pay', icon: '⚠');
    log('Auto-escalated unconfirmed payment ${r.id} (${r.biller}, ${naira(r.amt)})');
  }

  void refundRequest(Receipt r) {
    r.status = 'Refund in progress';
    final row = firstWhereOrNull(ledger, (p) => p.id == r.id);
    if (row != null) row.status = 'Refund pending';
    log('Sponsor requested a refund for ${r.id}');
    touch();
    Timer(const Duration(milliseconds: 3500), () {
      r.status = 'Refunded';
      if (row != null) row.status = 'Refunded';
      push('↩ Refund complete for ${r.biller}', kind: 'pay');
    });
  }

  void retryPayment(PayRow p) {
    final r = firstWhereOrNull(receipts, (x) => x.id == p.id);
    if (r != null) {
      r.conf = 'sent';
      r.t0 = DateTime.now();
      r.neverConfirm = false;
      r.status = 'Success';
      p.status = 'Pending';
      p.conf = 'sent';
    } else {
      p.status = 'Success';
    }
    log('Retried confirmation for payment ${p.id}');
    touch();
  }

  void refundPayment(PayRow p) {
    p.status = 'Refunded';
    final r = firstWhereOrNull(receipts, (x) => x.id == p.id);
    if (r != null) r.status = 'Refunded';
    push('↩ Refund issued for ${p.biller}', kind: 'pay');
    log('Refunded payment ${p.id}');
    touch();
  }

  int get confRate {
    final c = ledger.where((p) => p.status == 'Success').length;
    final u = ledger.where((p) => p.everUnconfirmed).length;
    return (100 * c / max(1, c + u)).round();
  }

  Receipt? latestPaymentFor(Bill b) {
    final all = [...receipts.where((r) => r.billId == b.id && r.conf != 'none'), ...incoming.where((r) => r.billId == b.id)];
    if (all.isEmpty) return null;
    all.sort((a, b) => b.t0.compareTo(a.t0));
    return all.first;
  }

  // =============== posting: verification, rules, drafts ===============
  Biller? findBiller(String name) {
    final x = name.trim().toLowerCase();
    if (x.length < 3) return null;
    return firstWhereOrNull(billers, (b) {
      final n = b.name.toLowerCase();
      return b.enabled && (n.contains(x) || x.contains(n.split(' (').first));
    });
  }

  /// Mock auto-checks. Real build: BillerGateway.lookup plus server-side duplicate and blacklist checks.
  Verification verify(DraftData d) {
    final b = findBiller(d.biller);
    final ref = d.ref.trim();
    final res = <bool>[
      RegExp(r'^[A-Za-z0-9-]{6,16}$').hasMatch(ref) && !RegExp(r'^(.)\1+$').hasMatch(ref) && !d.suspicious,
      b != null,
      b != null && d.amount <= b.max && !d.suspicious,
      true,
      !d.suspicious && me.status == 'Active',
    ];
    const w = [20, 25, 25, 40, 30];
    var score = 92 + (me.tier - 1) * 4;
    for (var i = 0; i < 5; i++) {
      if (!res[i]) score -= w[i];
    }
    score = score.clamp(0, 100).toInt();
    return Verification(res, score, score < rules.thr);
  }

  /// Returns an error message when the bill may not be posted, otherwise null.
  String? gate(DraftData d) {
    if (me.status != 'Active') return 'Your account is ${me.status.toLowerCase()}. Contact support to continue.';
    final act = activeMine();
    if (act.length >= rules.maxBills) {
      return 'You already have ${act.length} active bills. The limit is ${rules.maxBills}. Wait for one to be funded or withdraw one.';
    }
    final ref = d.ref.trim().toUpperCase();
    if (rules.dup && ref.isNotEmpty && bills.any((b) => b.refNum.toUpperCase() == ref && !['Withdrawn', 'Rejected'].contains(b.status))) {
      return 'This meter or invoice number has already been posted. Each reference can only be used once.';
    }
    final lim = rules.tierLimit(me.tier);
    if (d.amount > lim) return 'Tier ${me.tier} bills are limited to ${naira(lim)}. Upgrade your tier in Profile to post a larger bill.';
    if (d.effectiveLevel == 'Emergency' && rules.emg && act.where((b) => levelOf(b) == 'Emergency').length >= rules.emgMax) {
      return 'You already have ${rules.emgMax} active emergency bill${rules.emgMax > 1 ? 's' : ''}. Please wait until an active emergency bill is funded or withdrawn.';
    }
    return null;
  }

  /// Shared by the wizard, drafts, WhatsApp and USSD.
  Bill createBill(DraftData d, String source) {
    final v = verify(d);
    final lvl = d.effectiveLevel;
    final flag = v.flagged || d.forceReview;
    final b = Bill(
      id: '${DateTime.now().millisecondsSinceEpoch}${_rng.nextInt(99)}', cat: d.cat, biller: d.biller.trim(), need: d.amount,
      story: d.story.trim(), status: flag ? 'Needs Review' : 'Live', trust: v.score, tier: me.tier, level: lvl, due: d.due,
      reason: d.proofType, mine: true, anon: true, source: source == 'App' ? null : source,
      reviewPending: lvl == 'Emergency' || source != 'App', refNum: d.ref.trim().toUpperCase(),
      why: [for (var i = 0; i < 5; i++) if (!v.checks[i]) Verification.names[i]], proof: d.proof ? d.proofType : '',
    );
    bills.insert(0, b);
    push(flag ? 'Your bill needs a quick review' : 'Your bill was verified and is Live', kind: 'bill');
    log('Bill ${b.biller} posted via $source (${b.status}, trust ${b.trust})');
    if (lvl == 'Emergency') {
      push(flag ? '🚨 Your emergency bill is in fast-track review (${rules.emgMin} min target).' : '🚨 Your emergency bill is live. Matching sponsors were notified first.', kind: 'emg');
    }
    if (d.vouchPid != null) requestVouch(b, d.vouchPid!);
    touch();
    return b;
  }

  void saveDraft(DraftData d) {
    drafts.insert(0, d);
    toast('📴 Saved as a draft. It will send when you’re back online');
    touch();
  }

  int syncDrafts() {
    if (offline || drafts.isEmpty) return 0;
    var n = 0;
    for (final d in List<DraftData>.from(drafts)) {
      if (gate(d) != null) continue;
      createBill(d, 'Offline draft');
      drafts.remove(d);
      n++;
    }
    syncs += n;
    if (n > 0) toast('✅ Synced $n draft${n > 1 ? 's' : ''}');
    touch();
    return n;
  }

  // =============== notifications ===============
  static const Map<String, String> _icons = {'pay': '💸', 'bill': '🧾', 'emg': '🚨', 'sys': '🔔'};

  String inferKind(String m) {
    if (RegExp(r'mergency|🚨').hasMatch(m)) return 'emg';
    if (RegExp(r'Tier|badge|Badge|eferral|login|assword|Welcome|reward').hasMatch(m)) return 'sys';
    if (RegExp(r'paid|Paid|payment|Payment|Confirmed by|matched|cheduled').hasMatch(m)) return 'pay';
    return 'bill';
  }

  bool _quiet() {
    if (!prefs.quiet) return false;
    final n = DateTime.now(), m = n.hour * 60 + n.minute;
    int p(String s) => int.parse(s.split(':')[0]) * 60 + int.parse(s.split(':')[1]);
    final a = p(prefs.qf), b = p(prefs.qt);
    return a <= b ? (m >= a && m < b) : (m >= a || m < b);
  }

  /// Adds a notification. Real build: also call NotificationGateway for SMS, email and WhatsApp.
  void push(String text, {String? kind, String? icon, String? type}) {
    final k = kind ?? inferKind(text);
    final ty = type ?? {'pay': 'tp', 'bill': 'tb', 'emg': 'te', 'sys': 'ts'}[k]!;
    if (!prefs.typeOn(ty)) return;
    notifs.insert(0, AppNotification(id: 'n${DateTime.now().microsecondsSinceEpoch}', text: text, kind: k, icon: icon ?? _icons[k]!));
    if (prefs.push && (!_quiet() || (k == 'emg' && prefs.quietOverride))) {
      Future.delayed(const Duration(milliseconds: 1800), () => toast('🔔 $text'));
    }
    notifyListeners();
  }

  int get unread => notifs.where((n) => !n.read).length;
  void markAllRead() {
    for (final n in notifs) {
      n.read = true;
    }
    touch();
  }

  void toggleRead(AppNotification n) {
    n.read = !n.read;
    touch();
  }

  void dismiss(AppNotification n) {
    notifs.remove(n);
    touch();
  }

  /// Demo helper: a new emergency from another requester, matching the first interest.
  void simulateEmergency() {
    final c = prefs.interests.isEmpty ? 'Hospital' : prefs.interests.first;
    final bl = firstWhereOrNull(billers, (b) => b.cat == c && b.enabled) ?? billers.first;
    final b = Bill(
      id: 'sim${DateTime.now().millisecondsSinceEpoch}', cat: c, biller: bl.name, need: 55000, got: 5000,
      story: 'Emergency: a family needs help before tonight’s deadline. Every naira counts.', level: 'Emergency',
      due: DateTime.now().add(const Duration(hours: 5)), trust: 88, tier: 2, reason: 'Hospital invoice', refNum: 'SIM7788',
    );
    bills.insert(0, b);
    push('🚨 New emergency near your interests: $c bill at ${bl.name} needs ${naira(b.remaining)}', kind: 'emg', icon: '🚨');
    touch();
  }

  // =============== referrals (badges only, never cash) ===============
  String get referralCode {
    final letters = me.first.toUpperCase().replaceAll(RegExp(r'[^A-Z]'), '');
    final l = letters.isEmpty ? 'USER' : letters.substring(0, min(5, letters.length));
    final digits = me.id.replaceAll(RegExp(r'\D'), '').padLeft(4, '0');
    return 'AP-$l-${me.id == 'demo' ? '4821' : digits.substring(digits.length - 4)}';
  }

  String get referralLink => 'https://almajiripro.app/r/$referralCode';
  int get referralDone => friends.where((f) => f.status == 'done').length;
  static const List<List<Object>> referralBadges = [['🔗', 'Connector', 1], ['🏘️', 'Community Builder', 5], ['🌟', 'Ambassador', 15]];

  String applyCode(String raw) {
    final v = raw.trim().toUpperCase();
    if (!RegExp(r'^AP-[A-Z]{2,5}-\d{4}$').hasMatch(v)) return 'That code doesn’t look right';
    if (v == referralCode) return 'You can’t use your own code. Self-referrals are blocked';
    referralApplied = v;
    touch();
    return 'Code applied. Your friend gets credit after your first verified action';
  }

  void simulateFriend() {
    final p = firstWhereOrNull(friends, (f) => f.status == 'pending') ?? firstWhereOrNull(friends, (f) => f.status == 'invited');
    if (p == null) {
      toast('Everyone has joined 🎉');
      return;
    }
    final was = referralDone;
    p.status = p.status == 'invited' ? 'pending' : 'done';
    if (p.status == 'done') push('🎁 Referral reward: ${p.name} sponsored their first bill', kind: 'sys', icon: '🎁', type: 'tr');
    for (final b in referralBadges) {
      if (was < (b[2] as int) && referralDone >= (b[2] as int)) push('🏅 Badge earned: ${b[1]}', kind: 'sys', icon: '🏅', type: 'tr');
    }
    touch();
  }

  // =============== community partners ===============
  Partner? partner(int id) => firstWhereOrNull(partners, (p) => p.id == id);
  int partnerAccuracy(Partner p) => p.vouches == 0 ? 100 : (100 * (p.vouches - p.revoked) / p.vouches).round();
  int vouchesToday(int pid) => vouches.where((v) => v.partnerId == pid && v.status == 'Vouched' && DateTime.now().difference(v.ts).inHours < 24 && v.ts.day == DateTime.now().day).length;

  void requestVouch(Bill b, int pid) {
    final p = partner(pid);
    if (p == null) return;
    vouches.insert(0, VouchReq(id: 'v${DateTime.now().microsecondsSinceEpoch}', billId: b.id, partnerId: pid));
    push('🤝 Vouch request sent to ${p.name}', kind: 'bill', icon: '🤝');
  }

  /// Returns an error message, or null on success.
  String? vouch(VouchReq v) {
    final p = partner(v.partnerId)!;
    final b = bill(v.billId);
    if (p.status != 'Active') return 'This partner isn’t verified yet';
    if (vouchesToday(p.id) >= rules.vcap) return 'Daily vouch limit reached (${rules.vcap})';
    v.status = 'Vouched';
    v.ts = DateTime.now();
    p.vouches++;
    if (b != null) {
      b.vouchBy = p.name;
      b.vouchPid = p.id;
      b.vouchBoost = 8;
      b.trust = min(100, b.trust + 8);
    }
    push('🤝 ${p.name} vouched for the ${b?.cat ?? ''} bill. Trust Score +8', kind: 'bill', icon: '🤝');
    log('Partner ${p.name} vouched for ${b?.biller ?? 'a bill'}');
    touch();
    return null;
  }

  void decline(VouchReq v) {
    v.status = 'Declined';
    v.ts = DateTime.now();
    touch();
  }

  /// Admin revokes a vouch (fraud): the badge and boost go, and the partner's own rating drops.
  void revoke(VouchReq v) {
    final p = partner(v.partnerId)!;
    final b = bill(v.billId);
    v.status = 'Revoked';
    p.revoked++;
    p.trust = max(0, p.trust - 15);
    if (p.trust < 40 && p.status == 'Active') p.status = 'Suspended';
    if (b != null && b.vouchBy != null) {
      b.vouchBy = null;
      b.vouchPid = null;
      b.trust = max(0, b.trust - b.vouchBoost);
      b.vouchBoost = 0;
    }
    log('Revoked vouch by ${p.name} (partner trust now ${p.trust}%)');
    touch();
  }

  // =============== scheduled sponsoring ===============
  Bill? nextPick(Plan p) {
    final l = liveBills.where((b) => b.trust >= rules.thr && (p.cats.isEmpty || p.cats.contains(b.cat))).toList();
    if (l.isEmpty) return null;
    l.sort(p.emergencyFirst ? compare : (a, b) => a.progress.compareTo(b.progress));
    return l.first;
  }

  Scheduled? queueScheduled(Plan p) {
    final b = nextPick(p);
    if (b == null) return null;
    final x = Scheduled(
      id: 'sc${DateTime.now().microsecondsSinceEpoch}', planId: p.id, billId: b.id, amount: min(p.amount, b.remaining),
      when: DateTime.now().add(const Duration(hours: 24)), biller: b.biller, cat: b.cat, who: 'You',
    );
    scheduled.insert(0, x);
    push('🗓️ Scheduled payment: ${naira(x.amount)} to ${b.biller} will be sent in 24 hours. You can cancel it until then.', kind: 'pay', icon: '🗓️');
    touch();
    return x;
  }

  void runScheduled(Scheduled x) {
    final p = firstWhereOrNull(plans, (q) => q.id == x.planId);
    var b = bill(x.billId);
    if (p == null || p.status != 'Active') {
      x.status = 'Skipped';
      return;
    }
    if (b == null || b.funded || b.paused || b.trust < rules.thr || b.status != 'Live') b = nextPick(p);
    if (b == null || p.spent + x.amount > p.cap) {
      x.status = 'Skipped';
      push('🗓️ Scheduled payment skipped: no eligible bill or the budget cap was reached', kind: 'pay', icon: '🗓️');
      return;
    }
    final r = pay(b, x.amount, source: 'Scheduled');
    if (r == null) {
      x.status = 'Skipped';
      return;
    }
    p.spent += r.amt;
    x.status = 'Paid';
    push('🗓️ Scheduled payment sent: ${naira(r.amt)} to ${b.biller}', kind: 'pay', icon: '🗓️');
  }

  void cancelScheduled(Scheduled x) {
    x.status = 'Cancelled';
    push('🗓️ Scheduled payment to ${x.biller} was cancelled', kind: 'pay', icon: '🗓️');
    touch();
  }

  void skipAhead() {
    for (final x in scheduled) {
      if (x.who == 'You' && x.status == 'Scheduled') x.when = DateTime.now();
    }
    tick();
  }

  // =============== admin ===============
  void adminBill(Bill b, String action) {
    b.status = action == 'ok' ? 'Live' : (action == 'no' ? 'Rejected' : 'Info Requested');
    b.reviewPending = false;
    if (action == 'ok') b.trust = max(b.trust, 70);
    log('${{'ok': 'Approved', 'no': 'Rejected', 'info': 'Requested more info on'}[action]} bill ${b.biller} (${naira(b.need)})');
    if (b.mine) {
      push(action == 'ok' ? 'Your bill was approved and is Live 💚' : (action == 'no' ? 'Your bill was rejected' : 'We need more info on your bill'), kind: 'bill');
    }
    if (action == 'ok' && levelOf(b) == 'Emergency' && !b.mine && prefs.interests.contains(b.cat)) {
      push('🚨 New emergency near your interests: ${b.cat} bill at ${b.biller}', kind: 'emg', icon: '🚨');
    }
    touch();
  }
}
