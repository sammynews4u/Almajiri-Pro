import 'package:almajiripro/data/store.dart';
import 'package:almajiripro/main.dart';
import 'package:almajiripro/ui/admin.dart';
import 'package:almajiripro/ui/discover.dart';
import 'package:almajiripro/ui/post_bill.dart';
import 'package:almajiripro/ui/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    for (var level = 0; level < 3; level++) {
      testWidgets(
        '360x640 demo, payment, posting and admin in ${theme.name} at level $level',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(360, 640);
          addTearDown(tester.view.reset);
          final store = AppStore(persist: false)
            ..onboarded = true
            ..themeMode = theme
            ..textLevel = level
            ..reduceMotion = true;
          store.prefs.push = false;
          addTearDown(store.dispose);
          await tester.pumpWidget(
            ChangeNotifierProvider.value(
              value: store,
              child: const AlmajiriApp(),
            ),
          );
          expect(find.byType(Wordmark), findsOneWidget);
          store.signInDemo();
          await tester.pumpAndSettle();
          expect(find.byType(DiscoverScreen), findsOneWidget);
          await tester.drag(find.byType(DiscoverScreen), const Offset(0, -450));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.byTooltip('Sponsor'));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Sponsor'));
          await tester.pumpAndSettle();
          expect(find.textContaining(billerNotice), findsOneWidget);
          await tester.tap(find.text('Custom'));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), '1000');
          await tester.pump();
          final pay = find.textContaining('Pay ₦1,020 to');
          await tester.ensureVisible(pay);
          await tester.pumpAndSettle();
          await tester.tap(pay);
          await tester.pumpAndSettle();
          expect(find.byType(ReceiptCard), findsOneWidget);
          expect(find.textContaining(billerNotice), findsOneWidget);
          expect(store.receipts.first.amt, 1000);
          final nav = tester.state<NavigatorState>(find.byType(Navigator));
          nav.pop();
          await tester.pumpAndSettle();
          store.tabIndex = 1;
          store.touch();
          await tester.pumpAndSettle();
          expect(find.byType(PostBillScreen), findsOneWidget);
          nav.push(
            MaterialPageRoute<void>(builder: (_) => const AdminScreen()),
          );
          await tester.pumpAndSettle();
          expect(find.text('Overview'), findsOneWidget);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }
}
