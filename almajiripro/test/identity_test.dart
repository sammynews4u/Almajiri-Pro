import 'package:almajiripro/core/theme.dart';
import 'package:almajiripro/data/store.dart';
import 'package:almajiripro/data/services.dart';
import 'package:almajiripro/ui/auth.dart';
import 'package:almajiripro/ui/profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  test(
    'local registration cannot supply a verified tier or identity payload',
    () async {
      final store = AppStore(persist: false);
      addTearDown(store.dispose);
      store.prefs.push = false;
      final account = store.register({
        'first': 'Demo',
        'sur': 'Member',
        'tier': '3',
        'nin': 'fake',
        'bvn': 'fake',
        'idNumber': 'fake',
        'selfie': 'fake',
        'shareCode': 'fake',
        'verified': 'true',
      });
      expect(account.tier, 1);
      expect(account.bio, isEmpty);
      expect(account.toJson().toString(), isNot(contains('fake')));
      expect(await UnavailableNinAuth().isVerified(), isFalse);
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets('NINAuth notice and tier limits at 360px ${brightness.name}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 640);
      addTearDown(tester.view.reset);
      final store = AppStore(persist: false);
      addTearDown(store.dispose);
      store.prefs.push = false;
      store.signInDemo();
      for (final panel in const [IdentityNotice(), TierSheet()]) {
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: store,
            child: MaterialApp(
              theme: buildTheme(brightness, highContrast: true),
              home: Scaffold(
                body: MediaQuery(
                  data: const MediaQueryData(
                    textScaler: TextScaler.linear(1.3),
                  ),
                  child: SingleChildScrollView(child: panel),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.textContaining('NIMC NINAuth'), findsOneWidget);
        expect(find.byType(EditableText), findsNothing);
        expect(find.text('Verify'), findsNothing);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }
    });
  }
}
