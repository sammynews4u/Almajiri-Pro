import 'dart:math';

import 'services.dart';

/// AppStore's circle rules. The HTML demo compiles the same code to JS.
const double kFeeRate = .02;
const int kTip = 200;
int serviceFee(int amount) => (amount * kFeeRate).round();

class CircleError implements Exception {
  const CircleError(this.message);
  final String message;
  @override
  String toString() => message;
}

enum CircleStatus {
  sent,
  processing,
  unconfirmed,
  confirmed,
  refundPending,
  refunded,
  failed,
}

extension CircleLabels on CircleStatus {
  String get label => const [
    'Payment sent',
    'Processing',
    'Unconfirmed',
    'Confirmed by biller',
    'Refund pending',
    'Refunded',
    'Failed',
  ][index];
  bool get held =>
      this == CircleStatus.sent ||
      this == CircleStatus.processing ||
      this == CircleStatus.unconfirmed ||
      this == CircleStatus.refundPending;
}

/// The host resolves this from the active directory and its own bill record.
/// A checkout never supplies a recipient, destination account or cash-out method.
typedef CircleTarget = ({String biller, int remaining});
// A directory search can return generic categories. These have no unique recipient.
bool namedCircleBiller(String category, String name) =>
    category != 'Other' &&
    !RegExp(
      r'\((any\b|other|not listed|rent|facility manager|residents|school portal|Bolt or Uber)',
    ).hasMatch(name) &&
    !const {
      'Secondary school fees',
      'Primary school fees',
      'Local government levy',
    }.contains(name);

typedef FundingChange = void Function(String billId, int amount);

class CirclePayment {
  CirclePayment._(
    this.id,
    this._bill,
    this.biller,
    this.amount,
    this.tip,
    this._actor,
    this._key,
    this._timeout,
    this._status,
    this.created,
    this._since,
  );
  final String id, _bill, biller, _actor, _key;
  final int amount, tip, created;
  int _since;
  bool _timeout;
  CircleStatus _status;
  CircleStatus get status => _status;
  int get fee => serviceFee(amount);
  int get total => amount + fee + tip;
  // Only this projection is suitable for rendering or sharing with members.
  Map<String, dynamic> summary() => {
    'id': id,
    'biller': biller,
    'amount': amount,
    'fee': fee,
    'tip': tip,
    'total': total,
    'created': created,
    'status': status.name,
    'label': status.label,
  };
  Map<String, dynamic> _save() => {
    ...summary(),
    'bill': _bill,
    'actor': _actor,
    'key': _key,
    'timeout': _timeout,
    'since': _since,
  };
  factory CirclePayment._load(Map j) => CirclePayment._(
    j['id'],
    j['bill'],
    j['biller'],
    j['amount'],
    j['tip'],
    j['actor'],
    j['key'],
    j['timeout'],
    CircleStatus.values.byName(j['status']),
    j['created'],
    j['since'],
  );
}

class SponsorCircle {
  SponsorCircle._(this.id, this.name, this.owner, this._budget);
  final String id, name, owner;
  int _budget;
  final Map<String, bool> _members = {};
  final List<CirclePayment> _payments = [];
  int get budget => _budget;
  Map<String, bool> get members => Map.unmodifiable(_members);
  List<CirclePayment> get payments => List.unmodifiable(_payments);
  int _sum(bool Function(CircleStatus) f) =>
      _payments.where((p) => f(p.status)).fold<int>(0, (n, p) => n + p.total);
  int get reserved => _sum((s) => s.held);
  int get spent => _sum((s) => s == CircleStatus.confirmed);
  int get refunded => _sum((s) => s == CircleStatus.refunded);
  int get available => budget - spent - reserved;
  bool _includes(String actor) => actor == owner || _members.containsKey(actor);
  bool _spends(String actor) => actor == owner || _members[actor] == true;
  Map<String, dynamic> _save() => {
    'id': id,
    'name': name,
    'owner': owner,
    'budget': budget,
    'members': Map.of(_members),
    'payments': _payments.map((p) => p._save()).toList(),
  };
  factory SponsorCircle._load(Map j) {
    final c = SponsorCircle._(j['id'], j['name'], j['owner'], j['budget']);
    c._members.addAll(Map<String, bool>.from(j['members']));
    c._payments.addAll(
      (j['payments'] as List).map((p) => CirclePayment._load(p)),
    );
    return c;
  }
}

class CircleBook {
  CircleBook({CircleGateway? gateway})
    : _gateway = gateway ?? MockCircleGateway();
  final CircleGateway _gateway;
  final Map<String, SponsorCircle> _groups = {};
  final _rng = Random.secure();
  String newKey() => List.generate(
    16,
    (_) => _rng.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  List<Map<String, dynamic>> save() =>
      _groups.values.map((c) => c._save()).toList();
  void restore(List? data) {
    final rows = (data ?? []).map((j) => SponsorCircle._load(j)).toList();
    _groups
      ..clear()
      ..addEntries(rows.map((c) => MapEntry(c.id, c)));
  }

  List<SponsorCircle> visible(String actor) => actor.isEmpty
      ? []
      : _groups.values.where((c) => c._includes(actor)).toList();
  SponsorCircle? find(String actor, String id) {
    final c = _groups[id];
    return actor.isNotEmpty && c != null && c._includes(actor) ? c : null;
  }

  bool canSpend(String actor, String id) =>
      find(actor, id)?._spends(actor) ?? false;
  bool owns(String actor, String id) => find(actor, id)?.owner == actor;
  SponsorCircle _owner(String actor, String id) {
    if (!owns(actor, id)) {
      throw const CircleError('Only the owner can make this change.');
    }
    return _groups[id]!;
  }

  void _validateBudget(int amount) {
    if (amount < 102 || amount > 999999999) {
      throw const CircleError('Enter a budget from ₦102 to ₦999,999,999.');
    }
  }

  SponsorCircle create(String actor, String name, int budget) {
    if (actor.isEmpty) {
      throw const CircleError('Sign in with an active account.');
    }
    final clean = name.trim();
    if (clean.length < 2 || clean.length > 48) {
      throw const CircleError('Use 2 to 48 characters for the circle name.');
    }
    if (visible(actor)
        .any((c) => c.name.toLowerCase() == clean.toLowerCase())) {
      throw const CircleError('Choose a different circle name.');
    }
    _validateBudget(budget);
    final id = 'C-${newKey()}';
    return _groups[id] = SponsorCircle._(id, clean, actor, budget);
  }

  void budget(String actor, String id, int amount) {
    final c = _owner(actor, id);
    _validateBudget(amount);
    if (amount < c.spent + c.reserved) {
      throw const CircleError(
        'The budget must cover confirmed and reserved payments.',
      );
    }
    c._budget = amount;
  }

  void member(String actor, String id, String account, String action) {
    final c = _owner(actor, id);
    if (account.isEmpty || account == actor) {
      throw const CircleError('Choose a different active account.');
    }
    if (action == 'add') {
      if (c._members.containsKey(account)) {
        throw const CircleError('Already a member.');
      }
      if (visible(account)
          .any((g) => g.name.toLowerCase() == c.name.toLowerCase())) {
        throw const CircleError(
          'Choose a different name to avoid confusion at checkout.',
        );
      }
      c._members[account] = false;
      return;
    }
    if (!c._members.containsKey(account)) {
      throw const CircleError('Member not found.');
    }
    switch (action) {
      case 'remove':
        c._members.remove(account);
      case 'allow':
        c._members[account] = true;
      case 'block':
        c._members[account] = false;
      default:
        throw const CircleError('Unknown permission.');
    }
  }

  String? check(
    String actor,
    String id,
    String bill,
    CircleTarget? target,
    int amount,
    bool tip,
  ) {
    if (!canSpend(actor, id)) return 'You do not have spending access.';
    if (target == null) return 'Choose a live bill from an approved biller.';
    if (amount < 100 || amount > target.remaining) {
      return 'Check the amount and what the bill still needs.';
    }
    final c = _groups[id]!;
    if (c._payments.any((p) => p._bill == bill && p.status.held)) {
      return 'A payment for this bill is still pending.';
    }
    if (amount + serviceFee(amount) + (tip ? kTip : 0) > c.available) {
      return 'Not enough left for the amount, fee and tip.';
    }
    return null;
  }

  CirclePayment pay({
    required String actor,
    required String id,
    required String bill,
    required CircleTarget? target,
    required int amount,
    required bool tip,
    required String key,
    required int now,
    required FundingChange fund,
    bool fail = false,
    bool timeout = false,
  }) {
    if (!canSpend(actor, id)) {
      throw const CircleError('You do not have spending access.');
    }
    if (key.trim().isEmpty || key.length > 128) {
      throw const CircleError('Missing or invalid payment reference.');
    }
    for (final group in _groups.values) {
      for (final old in group._payments.where((p) => p._key == key)) {
        if (group.id == id &&
            old._actor == actor &&
            old._bill == bill &&
            old.amount == amount &&
            old.tip == (tip ? kTip : 0)) {
          return old;
        }
        throw const CircleError('Payment reference already used.');
      }
    }
    final error = check(actor, id, bill, target, amount, tip);
    if (error != null) throw CircleError(error);
    final p = CirclePayment._(
      'AP-C-${newKey().substring(0, 16).toUpperCase()}',
      bill,
      target!.biller,
      amount,
      tip ? kTip : 0,
      actor,
      key,
      timeout,
      fail ? CircleStatus.failed : CircleStatus.sent,
      now,
      now,
    );
    // Commit the reservation and reference synchronously, before notifying UI.
    _groups[id]!._payments.insert(0, p);
    if (!fail) fund(bill, amount);
    return p;
  }

  bool canResolve(String actor, String id, CirclePayment p) =>
      p.status == CircleStatus.unconfirmed &&
      (owns(actor, id) || (p._actor == actor && canSpend(actor, id))) &&
      (_groups[id]?._payments.contains(p) ?? false);
  void resolve(
    String actor,
    String id,
    String ref,
    int now, {
    required bool refund,
  }) {
    final matches = find(actor, id)?._payments.where((p) => p.id == ref);
    if (matches == null ||
        matches.isEmpty ||
        !canResolve(actor, id, matches.first)) {
      throw const CircleError('This payment cannot be changed.');
    }
    final p = matches.first;
    p._since = now;
    p._timeout = false;
    p._status = refund ? CircleStatus.refundPending : CircleStatus.sent;
  }

  bool tick(int now, FundingChange fund) {
    var changed = false;
    for (final c in _groups.values) {
      for (final p in c._payments) {
        if (!p.status.held || p.status == CircleStatus.unconfirmed) continue;
        final next = _gateway.status(
          elapsedMs: now - p._since,
          refund: p.status == CircleStatus.refundPending,
          timeout: p._timeout,
        );
        if (next == null || next == p.status.name) continue;
        p._status = CircleStatus.values.byName(next);
        if (p.status == CircleStatus.refunded) fund(p._bill, -p.amount);
        changed = true;
      }
    }
    return changed;
  }
}
