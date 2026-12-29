import 'package:almajiripro/data/store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'deadlines within the same millisecond sort before funding progress',
    () {
      final store = AppStore(persist: false);
      final first = store.bill('5')!, second = store.bill('16')!;
      first.due = DateTime.utc(2030);
      second.due = first.due!.add(const Duration(microseconds: 1));
      expect(store.compare(first, second), lessThan(0));
      second.due = first.due;
      expect(store.compare(first, second), greaterThan(0));
      second.due = null;
      expect(store.compare(first, second), lessThan(0));
    },
  );

  test('raising the trust threshold hides bills and stops stale checkouts', () {
    final store = AppStore(persist: false);
    final bill = store.feed().first;
    store.rules.thr = bill.trust + 1;
    expect(store.feed(), isNot(contains(bill)));
    expect(store.emergencies(), isNot(contains(bill)));
    expect(store.matchedForYou(), isNot(contains(bill)));
    expect(store.pay(bill, 1000), isNull);
  });

  test('the emergency limit also covers automatic priority changes', () {
    final store = AppStore(persist: false);
    store.prefs.push = false;
    store.signInDemo();
    store.bill('102')!.due = DateTime.now().add(const Duration(hours: 24));
    for (final draft in [
      DraftData(cat: 'Hospital', level: 'Normal'),
      DraftData(cat: 'Rent', level: 'Urgent', proofType: 'Eviction notice'),
      DraftData(
        cat: 'Water',
        due: DateTime.now().add(const Duration(hours: 48)),
      ),
    ]) {
      expect(store.gate(draft), contains('emergency'));
    }
  });

  test('the quoted match never exceeds the remaining bill', () {
    final store = AppStore(persist: false);
    store.prefs.push = false;
    store.signInDemo();
    final bill = store.bill('3')!;
    expect(store.matchAmount(bill, bill.remaining), 0);
    final amount = bill.remaining - 500;
    expect(store.matchAmount(bill, amount), 500);
    expect(store.pay(bill, amount)!.matched, 500);
    expect(bill.remaining, 0);
  });
}
