import 'package:almajiripro/data/pilot_api.dart';
import 'package:almajiripro/data/store.dart';
import 'package:almajiripro/main.dart';
import 'package:almajiripro/ui/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FakePilot implements PilotGateway {
  int available = 7500;
  bool expired = false;
  @override
  void close() {}
  @override
  Future<PilotData> send(String action, [Map<String, String>? fields]) async {
    if (expired) throw const PilotError('Sign in again.', expired: true);
    if (action == 'quote') {
      expect(fields?['amount'], '1000');
      return {
        'quote': {
          'circle': 'Friends',
          'destination': 'MTN',
          'total': 1020,
          'amount': 1000,
          'fee': 20,
          'tip': 0,
          'after': 6480,
          'token': 'test',
        },
      };
    }
    if (action == 'sponsor') {
      expect(fields, {'token': 'test'});
      available = 6480;
    }
    return {
      'handle': 'sponsor',
      'billers': [],
      'mine': [],
      'feed': [
        {
          'id': 'bill',
          'priority': 'Emergency',
          'biller': 'MTN',
          'remaining': 3000,
        },
      ],
      'circles': [
        {
          'name': 'Friends',
          'id': 'group',
          'owner': 'owner',
          'owns': false,
          'canSpend': true,
          'available': available,
          'budget': 7500,
          'reserved': 7500 - available,
          'confirmed': 0,
          'refunded': 0,
          'members': [],
          'payments': [],
        },
      ],
    };
  }
}

void main() {
  test('remote traffic requires a fixed HTTPS origin', () {
    for (final value in [
      'http://example.org',
      'https://example.org/path',
      'https://account@example.org',
      'http://127.0.0.1',
    ]) {
      expect(() => PilotApi(Uri.parse(value)), throwsA(isA<PilotError>()));
    }
  });
  test('a revoked login clears the previous snapshot without loading demo accounts', () async {
    final api = FakePilot();
    final s = AppStore(persist: false, pilot: api);
    await s.syncPilot('login', {});
    expect(s.remote!['handle'], 'sponsor');
    api.expired = true;
    await s.syncPilot('state');
    expect(s.remote, isNull);
    expect(s.accounts, isEmpty);
    s.dispose();
  });
  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    for (int level = 0; level < 3; level++) {
      testWidgets(
        'connected checkout and refresh 360x640 ${theme.name} level $level',
        (t) async {
          t.view.devicePixelRatio = 1;
          t.view.physicalSize = const Size(360, 640);
          addTearDown(t.view.reset);
          final s = AppStore(persist: false, pilot: FakePilot())
            ..textLevel = level
            ..themeMode = theme
            ..reduceMotion = true;
          addTearDown(s.dispose);
          await t.pumpWidget(
            ChangeNotifierProvider.value(value: s, child: const AlmajiriApp()),
          );
          Future<void> tap(String label) async {
            final target = find.text(label).last;
            await t.ensureVisible(target);
            await t.pumpAndSettle();
            await t.tap(target);
            await t.pumpAndSettle();
          }

          await tap('Sign in');
          for (int i = 0; i < 3; i++) {
            await t.enterText(find.byType(TextFormField).at(i), 'example');
          }
          await tap('Sign in');
          await tap('Sponsor this bill');
          await t.enterText(find.byType(TextFormField), '1000');
          await tap('Review sponsorship');
          expect(find.textContaining(billerNotice), findsWidgets);
          await tap('Confirm mock payment');
          await tap('Refresh');
          await tap('Sponsor Circles');
          expect(find.textContaining('₦6,480'), findsOneWidget);
          await expectLater(t, meetsGuideline(androidTapTargetGuideline));
          await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
          await tap('Sign out');
          expect(s.remote, isNull);
          expect(t.takeException(), isNull);
        },
      );
    }
  }
}
