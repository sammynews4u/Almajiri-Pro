import 'dart:convert';

import 'package:almajiripro/data/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppStore s;
  late SponsorCircle c;
  late DateTime now;
  const email = 'member@almajiripro.ng';
  const member = 'demo-member';
  final blocked = throwsA(isA<CircleError>());
  void advance(int ms) {
    now = now.add(Duration(milliseconds: ms));
    s.tick();
  }

  CirclePayment pay({
    String key = 'key',
    String bill = '1',
    int amount = 1000,
    bool tip = false,
    bool fail = false,
    bool timeout = false,
  }) => s.sponsorWithCircle(
    c.id,
    bill,
    amount,
    key: key,
    tip: tip,
    simulateFail: fail,
    neverConfirm: timeout,
  );
  setUp(() {
    now = DateTime.utc(2031);
    s = AppStore(persist: false, clock: () => now);
    s.prefs.push = false;
    s.signInDemo();
    c = s.createCircle('Friends', 5000);
  });
  tearDown(() => s.dispose());

  test(
    'owner controls a view-only member and revocation takes effect at checkout',
    () {
      s.addCircleMember(c.id, email);
      expect(() => s.addCircleMember(c.id, email), blocked);
      expect(() => s.addCircleMember(c.id, s.me.email), blocked);
      expect(s.signIn(email, 'Demo1234', false), isNull);
      expect(s.circle(c.id), isNotNull);
      expect(() => s.setCircleBudget(c.id, 9999), blocked);
      expect(() => s.updateCircleMember(c.id, member, 'allow'), blocked);
      expect(() => pay(), blocked);
      s.signInDemo();
      s.updateCircleMember(c.id, member, 'allow');
      s.signIn(email, 'Demo1234', false);
      expect(s.circleCheck(c.id, '1', 1000, false), isNull);
      pay();
      s.signInDemo();
      expect(c.available, 3980);
      s.updateCircleMember(c.id, member, 'remove');
      s.signIn(email, 'Demo1234', false);
      expect(s.circles, isEmpty);
      expect(() => pay(), blocked);
      expect(s.circleMemberName(c.id, 'demo'), isEmpty);
    },
  );

  test(
    'signed out, suspended and unrelated sessions cannot access or spend',
    () {
      s.signOut();
      expect(s.circles, isEmpty);
      expect(() => pay(), blocked);
      expect(() => s.createCircle('Demo', 500), blocked);
      s.signIn(email, 'Demo1234', false);
      expect(s.circle(c.id), isNull);
      expect(() => pay(), blocked);
      s.signInDemo();
      s.me.status = 'Suspended';
      expect(() => pay(), blocked);
      expect(s.circles, isEmpty);
    },
  );

  test('a shared receipt exposes no requester, account or circle details', () {
    final b = s.bill('1')!;
    b.story = 'Secret story';
    final personal = s.receipts.length, notes = s.notifs.length;
    final p = pay();
    final data = jsonEncode(p.summary());
    for (final secret in [
      s.me.name,
      s.me.email,
      s.me.phone,
      b.refNum,
      b.story,
      c.name,
      c.id,
      'actor',
      'token',
      'key',
    ]) {
      expect(data, isNot(contains(secret)));
    }
    expect(p.biller, b.biller);
    expect(s.receipts.length, personal);
    expect(s.notifs.length, notes);
    expect(() => c.members['other'] = true, throwsUnsupportedError);
    expect(() => c.payments.clear(), throwsUnsupportedError);
  });

  test(
    'a live bill must resolve to an enabled, exact directory destination',
    () {
      final b = s.bill('1')!;
      final name = b.biller;
      b.biller = 'Amaka Okafor';
      expect(() => pay(), blocked);
      b.biller = '$name account 1234';
      expect(() => pay(), blocked);
      b.biller = name;
      b.trust = 59;
      expect(() => pay(), blocked);
      b.trust = 90;
      s.billers.firstWhere((d) => d.name == name).enabled = false;
      expect(() => pay(), blocked);
      expect(() => pay(bill: 'unknown'), blocked);
      expect(c.payments, isEmpty);
    },
  );

  test(
    'fee and tip count, holds cannot be spent or removed by budget edits',
    () {
      s.setCircleBudget(c.id, 1219);
      expect(() => pay(tip: true), blocked);
      s.setCircleBudget(c.id, 1220);
      final p = pay(tip: true);
      expect([p.amount, p.fee, p.tip], [1000, 20, 200]);
      expect([c.reserved, c.spent, c.available], [1220, 0, 0]);
      expect(() => s.setCircleBudget(c.id, 1200), blocked);
      expect(() => pay(key: 'second', bill: '2'), blocked);
      advance(2500);
      expect(p.status, CircleStatus.processing);
      advance(4500);
      expect(
        [p.status, c.spent, c.reserved, c.available],
        [CircleStatus.confirmed, 1220, 0, 0],
      );
      expect(() => s.resolveCirclePayment(c.id, p.id, refund: true), blocked);
    },
  );

  test('double submit, changed payload and simultaneous checkouts cannot debit twice', () {
    final b = s.bill('1')!, before = b.got;
    final p = pay();
    expect(pay(), same(p));
    expect(() => pay(amount: 2000), blocked);
    expect(() => pay(key: 'second'), blocked);
    expect(() => pay(bill: '2'), blocked);
    advance(8000);
    expect(pay(), same(p));
    expect(c.payments, hasLength(1));
    expect(b.got, before + 1000);
    expect(c.available, 3980);
  });

  test('a full payment replay returns its original result after funding', () {
    final p = pay(bill: '2', amount: 2000);
    expect(s.bill('2')!.funded, isTrue);
    expect(pay(bill: '2', amount: 2000), same(p));
    expect(() => pay(bill: '2', amount: 2000, key: 'another'), blocked);
  });

  test('timeout holds funds and retry confirms the same payment once', () {
    final p = pay(timeout: true);
    advance(20000);
    expect(p.status, CircleStatus.unconfirmed);
    expect(c.reserved, 1020);
    s.resolveCirclePayment(c.id, p.id, refund: false);
    advance(7100);
    expect(c.spent, 1020);
    expect(c.payments, hasLength(1));
    expect(c.available, 3980);
  });

  test(
    'refund restores all costs and only this bill contribution, exactly once',
    () {
      final b = s.bill('1')!, before = b.got;
      final p = pay(tip: true, timeout: true);
      advance(21000);
      s.resolveCirclePayment(c.id, p.id, refund: true);
      expect(c.reserved, 1220);
      expect(() => s.resolveCirclePayment(c.id, p.id, refund: true), blocked);
      s.pay(b, 200);
      advance(3500);
      advance(9000);
      expect(
        [c.reserved, c.spent, c.available, c.refunded],
        [0, 0, 5000, 1220],
      );
      expect(p.status, CircleStatus.refunded);
      expect(b.got, before + 200);
      expect(pay(tip: true, timeout: true), same(p));
      expect(c.available, 5000);
    },
  );

  test('failures and invalid amounts never debit the bill or budget', () {
    final before = s.bill('1')!.got;
    for (final n in [-1, 0, 99, 999999]) {
      expect(() => pay(amount: n), blocked);
    }
    expect(() => pay(key: ''), blocked);
    final p = pay(fail: true);
    expect(p.status, CircleStatus.failed);
    expect(c.available, 5000);
    expect(s.bill('1')!.got, before);
  });

  test('ap4 reload resumes a refund and preserves replay protection', () async {
    final p = pay(timeout: true);
    advance(21000);
    s.resolveCirclePayment(c.id, p.id, refund: true);
    SharedPreferences.setMockInitialValues({'ap4': jsonEncode(s.snapshot())});
    now = now.add(const Duration(seconds: 5));
    final other = AppStore(clock: () => now);
    await other.load();
    final restored = other.circle(c.id)!;
    expect(restored.available, 5000);
    expect(
      other.sponsorWithCircle(c.id, '1', 1000, key: 'key').status,
      CircleStatus.refunded,
    );
    expect(restored.payments, hasLength(1));
    await other.resetAll();
    expect(other.circles, isEmpty);
    other.dispose();
  });

  test(
    'generic directory results and individual rent invoices are ineligible',
    () {
      for (final entry in [
        ('4', 'Landlord invoice (rent)'),
        ('5', 'Federal Medical Centre (any)'),
        ('3', 'Primary school fees'),
      ]) {
        final b = s.bill(entry.$1)!;
        b.biller = entry.$2;
        expect(() => pay(bill: b.id), blocked);
      }
      expect(c.available, 5000);
    },
  );
  test('one member cannot see two indistinguishable funding sources', () {
    s.signIn(email, 'Demo1234', false);
    s.createCircle('FRIENDS', 9500);
    s.signInDemo();
    expect(() => s.addCircleMember(c.id, email), blocked);
    expect(c.members, isEmpty);
  });
  test(
    'revocation blocks timeout resolution but an owner can still refund',
    () {
      s.addCircleMember(c.id, email);
      s.updateCircleMember(c.id, member, 'allow');
      s.signIn(email, 'Demo1234', false);
      final p = pay(timeout: true);
      advance(20000);
      expect(s.canResolveCircle(c.id, p), isTrue);
      s.signInDemo();
      s.updateCircleMember(c.id, member, 'block');
      s.signIn(email, 'Demo1234', false);
      expect(s.canResolveCircle(c.id, p), isFalse);
      expect(() => s.resolveCirclePayment(c.id, p.id, refund: true), blocked);
      s.signInDemo();
      s.resolveCirclePayment(c.id, p.id, refund: true);
      advance(4000);
      expect(c.available, 5000);
    },
  );
}
