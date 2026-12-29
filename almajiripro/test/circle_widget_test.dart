import 'package:almajiripro/core/theme.dart';
import 'package:almajiripro/data/store.dart';
import 'package:almajiripro/ui/circles.dart';
import 'package:almajiripro/ui/discover.dart';
import 'package:almajiripro/ui/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 1.15, 1.3]) {
      testWidgets(
        'Circle access and checkout 360x640 ${brightness.name} $scale',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(360, 640);
          addTearDown(tester.view.reset);
          final store = AppStore(persist: false)..reduceMotion = true;
          store.prefs.push = false;
          store.signInDemo();
          addTearDown(store.dispose);
          Future<void> tap(Finder f) async {
            await tester.ensureVisible(f);
            await tester.pumpAndSettle();
            await tester.tap(f);
            await tester.pumpAndSettle();
          }

          Future<void> guidelines() async {
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await expectLater(tester, meetsGuideline(textContrastGuideline));
          }

          await tester.pumpWidget(
            ChangeNotifierProvider.value(
              value: store,
              child: MaterialApp(
                theme: buildTheme(brightness, highContrast: scale == 1.15),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: const CirclesScreen(),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await guidelines();
          await tap(find.text('Create circle'));
          await tester.enterText(find.byType(TextFormField).first, 'Friends');
          await tester.enterText(find.byType(TextFormField).last, '5,000');
          await tap(find.widgetWithText(FilledButton, 'Create circle').last);
          expect(find.text('₦5,000'), findsOneWidget);
          expect(find.textContaining(billerNotice), findsOneWidget);
          await guidelines();
          await tester.scrollUntilVisible(find.text('Add member'), 180);
          await tap(find.text('Add member'));
          await tester.enterText(
            find.byType(TextFormField),
            'member@almajiripro.ng',
          );
          await tap(find.widgetWithText(FilledButton, 'Add member'));
          await tester.scrollUntilVisible(find.text('Allow spending'), 160);
          await tap(find.text('Allow spending'));
          expect(store.circles.single.members.values.single, isTrue);
          await guidelines();
          final context = tester.element(find.byType(CircleDetail));
          showSheet<void>(context, (_) => PaySheet(store.bill('1')!));
          await tester.pumpAndSettle();
          await tap(find.text('Personal'));
          await tap(find.text('Friends').last);
          await tap(find.text('Custom'));
          await tester.enterText(find.byType(TextField), '1000');
          await tester.pumpAndSettle();
          final pay = find.textContaining('Pay ₦1,020 to');
          await tap(pay);
          final c = store.circles.single;
          expect(c.available, 3980);
          expect(c.reserved, 1020);
          await tester.scrollUntilVisible(find.text('Payment sent'), 140);
          expect(find.text(c.payments.single.id), findsOneWidget);
          expect(find.textContaining(store.bill('1')!.refNum), findsNothing);
          expect(find.textContaining('member@'), findsNothing);
          await guidelines();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
