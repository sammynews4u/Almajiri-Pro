/// Plain data classes. Only the classes with toJson/fromJson are persisted locally
/// (see AppStore.snapshot); the rest are re-seeded on launch and belong on your backend.
DateTime? _dt(dynamic v) => v == null ? null : DateTime.fromMillisecondsSinceEpoch((v as num).toInt());
int? _ms(DateTime? d) => d?.millisecondsSinceEpoch;
List<String> _ls(dynamic v) => v == null ? <String>[] : (v as List).map((e) => e.toString()).toList();

class Account {
  Account({required this.id, required this.name, this.email = '', this.phone = '', required this.password,
      this.tier = 1, this.trust = 80, this.status = 'Active', this.role = 'Both', Map<String, dynamic>? bio})
      : bio = bio ?? <String, dynamic>{};
  final String id;
  String name, email, phone, password, status, role;
  int tier, trust;
  Map<String, dynamic> bio;
  String get first => name.split(' ').first;
  String get initials => name.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0].toUpperCase()).join();
  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'email': email, 'phone': phone, 'password': password,
        'tier': tier, 'trust': trust, 'status': status, 'role': role, 'bio': bio,
      };
  factory Account.fromJson(Map<String, dynamic> j) => Account(
        id: j['id'] as String, name: j['name'] as String, email: (j['email'] ?? '') as String,
        phone: (j['phone'] ?? '') as String, password: (j['password'] ?? '') as String,
        tier: (j['tier'] ?? 1) as int, trust: (j['trust'] ?? 80) as int, status: (j['status'] ?? 'Active') as String,
        role: (j['role'] ?? 'Both') as String, bio: Map<String, dynamic>.from((j['bio'] ?? {}) as Map),
      );
}

class Bill {
  Bill({required this.id, required this.cat, required this.biller, required this.need, required this.story,
      this.got = 0, this.loc = 'Lagos', this.status = 'Live', this.trust = 80, this.tier = 1, this.level = 'Normal',
      this.due, DateTime? created, this.reason = '', this.mine = false, this.anon = true, this.source,
      this.vouchBy, this.vouchPid, this.vouchBoost = 0, this.reviewPending = false, this.paused = false,
      this.reports = 0, this.refNum = '', List<String>? why, this.contributors = 0, this.proof = ''})
      : created = created ?? DateTime.now(),
        why = why ?? <String>[];
  final String id;
  final DateTime created;
  String cat, biller, story, loc, status, level, reason, refNum, proof;
  int need, got, trust, tier, vouchBoost, reports, contributors;
  DateTime? due;
  bool mine, anon, reviewPending, paused;
  String? source, vouchBy;
  int? vouchPid;
  List<String> why;
  int get remaining => need - got;
  double get progress => need == 0 ? 0 : got / need;
  bool get funded => got >= need;
  String get refMask => '•••• ${refNum.length > 4 ? refNum.substring(refNum.length - 4) : refNum}';
  Map<String, dynamic> toJson() => {
        'id': id, 'created': _ms(created), 'cat': cat, 'biller': biller, 'story': story, 'loc': loc,
        'status': status, 'level': level, 'reason': reason, 'refNum': refNum, 'proof': proof, 'need': need,
        'got': got, 'trust': trust, 'tier': tier, 'vouchBoost': vouchBoost, 'reports': reports,
        'contributors': contributors, 'due': _ms(due), 'mine': mine, 'anon': anon, 'reviewPending': reviewPending,
        'paused': paused, 'source': source, 'vouchBy': vouchBy, 'vouchPid': vouchPid, 'why': why,
      };
  factory Bill.fromJson(Map<String, dynamic> j) => Bill(
        id: j['id'] as String, created: _dt(j['created']), cat: j['cat'] as String, biller: j['biller'] as String,
        story: (j['story'] ?? '') as String, loc: (j['loc'] ?? 'Lagos') as String, status: (j['status'] ?? 'Live') as String,
        level: (j['level'] ?? 'Normal') as String, reason: (j['reason'] ?? '') as String,
        refNum: (j['refNum'] ?? '') as String, proof: (j['proof'] ?? '') as String, need: (j['need'] as num).toInt(),
        got: ((j['got'] ?? 0) as num).toInt(), trust: ((j['trust'] ?? 80) as num).toInt(),
        tier: ((j['tier'] ?? 1) as num).toInt(), vouchBoost: ((j['vouchBoost'] ?? 0) as num).toInt(),
        reports: ((j['reports'] ?? 0) as num).toInt(), contributors: ((j['contributors'] ?? 0) as num).toInt(),
        due: _dt(j['due']), mine: (j['mine'] ?? false) as bool, anon: (j['anon'] ?? true) as bool,
        reviewPending: (j['reviewPending'] ?? false) as bool, paused: (j['paused'] ?? false) as bool,
        source: j['source'] as String?, vouchBy: j['vouchBy'] as String?, vouchPid: (j['vouchPid'] as num?)?.toInt(),
        why: _ls(j['why']),
      );
}

/// A sponsor payment. [conf] is the biller-callback state: sent, proc, conf or unconf.
class Receipt {
  Receipt({required this.id, required this.billId, required this.biller, required this.cat, required this.amt,
      this.fee = 0, this.tip = 0, this.status = 'Success', this.conf = 'conf', this.token, DateTime? t0,
      this.neverConfirm = false, this.matched = 0, this.matchedBy, this.emergency = false, this.source = 'App',
      this.cleared = false, DateTime? date})
      : t0 = t0 ?? DateTime.now(),
        date = date ?? DateTime.now();
  final String id, billId, biller, cat;
  final int amt, fee, tip;
  final DateTime date;
  String status, conf, source;
  String? token, matchedBy;
  DateTime t0;
  bool neverConfirm, emergency, cleared;
  int matched;
  int get total => amt + fee + tip;
  Map<String, dynamic> toJson() => {
        'id': id, 'billId': billId, 'biller': biller, 'cat': cat, 'amt': amt, 'fee': fee, 'tip': tip,
        'status': status, 'conf': conf, 'token': token, 't0': _ms(t0), 'neverConfirm': neverConfirm,
        'matched': matched, 'matchedBy': matchedBy, 'emergency': emergency, 'source': source,
        'cleared': cleared, 'date': _ms(date),
      };
  factory Receipt.fromJson(Map<String, dynamic> j) => Receipt(
        id: j['id'] as String, billId: j['billId'] as String, biller: j['biller'] as String, cat: j['cat'] as String,
        amt: (j['amt'] as num).toInt(), fee: ((j['fee'] ?? 0) as num).toInt(), tip: ((j['tip'] ?? 0) as num).toInt(),
        status: (j['status'] ?? 'Success') as String, conf: (j['conf'] ?? 'conf') as String, token: j['token'] as String?,
        t0: _dt(j['t0']), neverConfirm: (j['neverConfirm'] ?? false) as bool, matched: ((j['matched'] ?? 0) as num).toInt(),
        matchedBy: j['matchedBy'] as String?, emergency: (j['emergency'] ?? false) as bool,
        source: (j['source'] ?? 'App') as String, cleared: (j['cleared'] ?? false) as bool, date: _dt(j['date']),
      );
}

/// Admin ledger row for a payment.
class PayRow {
  PayRow({required this.id, required this.biller, required this.amt, required this.fee, required this.status,
      this.conf = '', this.everUnconfirmed = false, DateTime? since})
      : since = since ?? DateTime.now();
  String id, biller, status, conf;
  int amt, fee;
  bool everUnconfirmed;
  DateTime since;
}

class AppNotification {
  AppNotification({required this.id, required this.text, required this.kind, required this.icon, DateTime? ts, this.read = false})
      : ts = ts ?? DateTime.now();
  final String id, text, kind, icon;
  final DateTime ts;
  bool read;
  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'kind': kind, 'icon': icon, 'ts': _ms(ts), 'read': read};
  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
      id: j['id'] as String, text: j['text'] as String, kind: j['kind'] as String, icon: j['icon'] as String,
      ts: _dt(j['ts']), read: (j['read'] ?? false) as bool);
}

class NotifPrefs {
  bool push = true, sms = false, email = true, wa = false;
  bool tp = true, tb = true, te = true, tr = true, ts = true;
  bool quiet = false, quietOverride = true;
  String qf = '22:00', qt = '06:00';
  List<String> interests = ['Hospital', 'Electricity', 'School Fees', 'Rent', 'Data'];
  bool typeOn(String k) => {'tp': tp, 'tb': tb, 'te': te, 'tr': tr, 'ts': ts}[k] ?? true;
  Map<String, dynamic> toJson() => {
        'push': push, 'sms': sms, 'email': email, 'wa': wa, 'tp': tp, 'tb': tb, 'te': te, 'tr': tr, 'ts': ts,
        'quiet': quiet, 'quietOverride': quietOverride, 'qf': qf, 'qt': qt, 'interests': interests,
      };
  void apply(Map<String, dynamic> j) {
    push = (j['push'] ?? push) as bool; sms = (j['sms'] ?? sms) as bool; email = (j['email'] ?? email) as bool;
    wa = (j['wa'] ?? wa) as bool; tp = (j['tp'] ?? tp) as bool; tb = (j['tb'] ?? tb) as bool;
    te = (j['te'] ?? te) as bool; tr = (j['tr'] ?? tr) as bool; ts = (j['ts'] ?? ts) as bool;
    quiet = (j['quiet'] ?? quiet) as bool; quietOverride = (j['quietOverride'] ?? quietOverride) as bool;
    qf = (j['qf'] ?? qf) as String; qt = (j['qt'] ?? qt) as String;
    if (j['interests'] != null) interests = _ls(j['interests']);
  }
}

class Biller {
  Biller(this.name, this.cat, this.method, {this.max = 500000, this.enabled = true, this.featured = false});
  String name, cat, method;
  int max;
  bool enabled, featured;
}

class BillerRequest {
  BillerRequest(this.name, this.cat, this.method) : ts = DateTime.now();
  final String name, cat, method;
  final DateTime ts;
}

class Partner {
  Partner({required this.id, required this.name, required this.type, this.status = 'Active', this.trust = 80,
      this.vouches = 0, this.revoked = 0, List<String>? members})
      : members = members ?? <String>[];
  final int id;
  String name, type, status;
  int trust, vouches, revoked;
  List<String> members;
}

class VouchReq {
  VouchReq({required this.id, required this.billId, required this.partnerId, this.status = 'Pending', this.note = '', DateTime? ts})
      : ts = ts ?? DateTime.now();
  final String id, billId;
  final int partnerId;
  String status, note;
  DateTime ts;
}

class MatchFund {
  MatchFund({required this.id, required this.company, required this.cat, required this.perDonation, required this.budget, this.used = 0, this.on = true});
  final int id;
  String company, cat;
  int perDonation, budget, used;
  bool on;
}

class MatchRecord {
  MatchRecord(this.fundId, this.billId, this.amt, this.company, this.cat, this.cleared) : ts = DateTime.now();
  final int fundId, amt;
  final String billId, company, cat;
  final bool cleared;
  final DateTime ts;
}

class SponsorPrefs {
  List<String> cats = ['Hospital', 'Electricity', 'School Fees'];
  int min = 1000, max = 150000, budget = 50000;
  List<String> states = ['Lagos'];
  bool emergencyOnly = false;
}

class Plan {
  Plan({required this.id, required this.who, required this.amount, required this.freq, List<String>? cats,
      this.emergencyFirst = true, required this.cap, this.spent = 0, required this.start, this.status = 'Active'})
      : cats = cats ?? <String>[];
  final String id, who;
  int amount, cap, spent;
  String freq, start, status;
  List<String> cats;
  bool emergencyFirst;
  Map<String, dynamic> toJson() => {
        'id': id, 'who': who, 'amount': amount, 'freq': freq, 'cats': cats, 'emergencyFirst': emergencyFirst,
        'cap': cap, 'spent': spent, 'start': start, 'status': status,
      };
  factory Plan.fromJson(Map<String, dynamic> j) => Plan(
      id: j['id'] as String, who: j['who'] as String, amount: (j['amount'] as num).toInt(), freq: j['freq'] as String,
      cats: _ls(j['cats']), emergencyFirst: (j['emergencyFirst'] ?? true) as bool, cap: (j['cap'] as num).toInt(),
      spent: ((j['spent'] ?? 0) as num).toInt(), start: j['start'] as String, status: (j['status'] ?? 'Active') as String);
}

class Scheduled {
  Scheduled({required this.id, required this.planId, required this.billId, required this.amount, required this.when,
      this.status = 'Scheduled', required this.biller, required this.cat, required this.who});
  final String id, planId, billId, biller, cat, who;
  final int amount;
  DateTime when;
  String status;
}

class Friend {
  Friend(this.name, this.status);
  String name, status; // invited, pending, done
  Map<String, dynamic> toJson() => {'name': name, 'status': status};
  factory Friend.fromJson(Map<String, dynamic> j) => Friend(j['name'] as String, j['status'] as String);
}

class ReportRow {
  ReportRow({required this.billId, required this.reason, required this.severity, this.status = 'Open', this.note = ''});
  final String billId, reason, severity;
  String status, note;
}

class AuditEntry {
  AuditEntry(this.text) : ts = DateTime.now();
  final String text;
  final DateTime ts;
}

class UserRow {
  UserRow(this.name, this.role, this.tier, this.trust, this.status);
  String name, role, status;
  int tier, trust;
}

class UssdSession {
  UssdSession(this.phone, this.result, this.ts);
  String phone, result;
  DateTime ts;
}

class Story {
  const Story(this.text, this.who);
  final String text, who;
}

/// Admin-tunable fraud and policy rules. Changes apply immediately.
class Rules {
  int maxBills = 3, thr = 60, pause = 3, t1 = 20000, t2 = 100000, t3 = 500000, emgMax = 1, emgMin = 30, vcap = 5;
  bool dup = true, emg = true;
  int tierLimit(int t) => t <= 1 ? t1 : (t == 2 ? t2 : t3);
}
