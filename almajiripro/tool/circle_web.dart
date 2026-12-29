// The PWA passes its local snapshot and the same vetted bill fields as AppStore.
import 'dart:convert';
import 'dart:js_interop';

import 'package:almajiripro/data/circle_book.dart';
import 'package:almajiripro/core/circle_words.dart';

@JS('circleDispatch')
external set circleDispatch(JSFunction fn);

void main() {
  circleDispatch = ((JSString data) => dispatch(data.toDart).toJS).toJS;
}

String dispatch(String input) {
  try {
    final r = jsonDecode(input) as Map;
    final book = CircleBook()..restore(r['rows']);
    final String actor = r['actor'], id = r['id'] ?? '', bill = r['bill'] ?? '';
    final int now = r['now'], amount = r['amount'] ?? 0;
    final bool tip = r['tip'] ?? false;
    final CircleTarget? target =
        r['target'] == null || !namedCircleBiller(r['category'], r['target'])
        ? null
        : (biller: r['target'], remaining: r['remaining']);
    final changes = <Map>[];
    void fund(String bill, int delta) =>
        changes.add({'bill': bill, 'delta': delta});
    final out = <String, dynamic>{};
    switch (r['op']) {
      case 'read':
        return jsonEncode({
          'words': {
            for (final word in circleWords.keys)
              word: circleText(word, r['lang'] ?? 'en'),
          },
          'groups': [
            for (final c in book.visible(actor))
              {
                'id': c.id,
                'name': c.name,
                'owner': c.owner,
                'members': c.members,
                'owns': book.owns(actor, c.id),
                'canSpend': book.canSpend(actor, c.id),
                'budget': c.budget,
                'available': c.available,
                'spent': c.spent,
                'reserved': c.reserved,
                'refunded': c.refunded,
                'payments': [
                  for (final p in c.payments)
                    {
                      ...p.summary(),
                      'canResolve': book.canResolve(actor, c.id, p),
                    },
                ],
              },
          ],
        });
      case 'key':
        return jsonEncode({'key': book.newKey()});
      case 'create':
        out['id'] = book.create(actor, r['name'], r['budget']).id;
      case 'budget':
        book.budget(actor, id, r['budget']);
      case 'member':
        book.member(actor, id, r['account'], r['action']);
      case 'tick':
        if (!book.tick(now, fund)) return '{}';
      case 'check':
        return jsonEncode({
          'error': book.check(actor, id, bill, target, amount, tip),
        });
      case 'pay':
        book.pay(
          actor: actor,
          id: id,
          bill: bill,
          target: target,
          amount: amount,
          tip: tip,
          key: r['key'],
          now: now,
          fail: r['fail'] ?? false,
          timeout: r['timeout'] ?? false,
          fund: fund,
        );
      case 'resolve':
        book.resolve(actor, id, r['ref'], now, refund: r['refund']);
      default:
        throw const CircleError('Unknown circle action.');
    }
    return jsonEncode({...out, 'changes': changes, 'rows': book.save()});
  } on CircleError catch (e) {
    return jsonEncode({'error': e.message});
  } catch (_) {
    return jsonEncode({'error': 'Check the demo account and amounts.'});
  }
}
