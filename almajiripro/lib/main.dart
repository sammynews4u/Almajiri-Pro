import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'core/theme.dart';
import 'data/store.dart';
import 'data/pilot_api.dart';
import 'ui/pilot.dart';
import 'ui/auth.dart';
import 'ui/shell.dart';

final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const origin = String.fromEnvironment('AP_PORTAL');
  if (origin.isNotEmpty) {
    final store = AppStore(persist: false, pilot: PilotApi(Uri.parse(origin)));
    runApp(ChangeNotifierProvider<AppStore>.value(value: store, child: const AlmajiriApp()));
    return;
  }
  final store = AppStore();
  await store.load();
  store.toastHook = (m) {
    messengerKey.currentState?.hideCurrentSnackBar();
    messengerKey.currentState?.showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));
  };
  store.startClock();
  store.watchConnectivity();
  runApp(ChangeNotifierProvider<AppStore>.value(value: store, child: const AlmajiriApp()));
}

class AlmajiriApp extends StatelessWidget {
  const AlmajiriApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    return MaterialApp(
      title: 'AlmajiriPro',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      themeMode: s.themeMode,
      theme: buildTheme(Brightness.light, highContrast: s.highContrast),
      darkTheme: buildTheme(Brightness.dark, highContrast: s.highContrast),
      // Accessibility: text size, bold text and reduced motion apply to the whole app.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(const [1.0, 1.15, 1.3][s.textLevel.clamp(0, 2).toInt()]),
            boldText: s.boldText || mq.boldText,
            disableAnimations: s.reduceMotion || mq.disableAnimations,
          ),
          child: child!,
        );
      },
      home: s.pilot != null ? const PilotScreen() : s.signedIn ? const HomeShell() : const LandingScreen(),
    );
  }
}
