import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/util.dart';
import '../data/store.dart';
import 'accessibility.dart';
import 'discover.dart';
import 'impact.dart';
import 'notifications.dart';
import 'post_bill.dart';
import 'profile.dart';
import 'widgets.dart';

/// Signed-in shell: app bar (accessibility, bell), offline banner and the 4 tabs.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = context.read<AppStore>();
      if (!s.onboarded) {
        s.onboarded = true;
        s.touch();
        Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const OnboardingScreen()));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    const pages = [DiscoverScreen(), PostBillScreen(), ImpactScreen(), ProfileScreen()];
    final home = s.simpleMode && s.showSimpleHome;
    return Scaffold(
      appBar: AppBar(
        title: const Wordmark(),
        actions: [
          if (s.simpleMode && !home) TextButton(onPressed: () { s.showSimpleHome = true; s.touch(); }, child: const Text('🏠 Home')),
          IconButton(tooltip: context.t('Accessibility'), icon: const Text('♿', style: TextStyle(fontSize: 22)), onPressed: () => showSheet<void>(context, (_) => const AccessibilitySheet())),
          IconButton(
            tooltip: context.t('Notifications'),
            icon: Badge(label: Text('${s.unread}'), isLabelVisible: s.unread > 0, child: const Icon(Icons.notifications_outlined)),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationsScreen())),
          ),
        ],
      ),
      body: Column(children: [
        const OfflineBanner(),
        Expanded(child: home ? const SimpleHome() : IndexedStack(index: s.tabIndex, children: pages)),
      ]),
      bottomNavigationBar: s.simpleMode
          ? null
          : NavigationBar(
              selectedIndex: s.tabIndex,
              onDestinationSelected: (i) { s.tabIndex = i; s.touch(); },
              destinations: [
                NavigationDestination(icon: const Icon(Icons.explore_outlined), label: context.t('Discover')),
                NavigationDestination(icon: const Icon(Icons.add_circle_outline), label: context.t('Post a Bill')),
                NavigationDestination(icon: const Icon(Icons.favorite_border), label: context.t('My Impact')),
                NavigationDestination(icon: const Icon(Icons.person_outline), label: context.t('Profile')),
              ],
            ),
    );
  }
}

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final n = s.drafts.length;
    if (!s.offline && n == 0) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: s.offline ? const Color(0xFFFFF1C2) : tint(kGreen, .15),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(children: [
        Expanded(child: Text(s.offline ? '📴 You’re offline. Bills are saved as drafts.${n > 0 ? ' ($n)' : ''}' : '☁️ $n draft${n > 1 ? 's' : ''} waiting.', style: TextStyle(fontWeight: FontWeight.w700, color: s.offline ? const Color(0xFF5C4400) : null))),
        TextButton(
          onPressed: () {
            if (s.offline) { s.toast('Still offline. We’ll sync when you’re back online'); } else { s.syncDrafts(); }
          },
          child: const Text('Sync now'),
        ),
      ]),
    );
  }
}

/// Simple Mode: three big buttons with plain-language labels.
class SimpleHome extends StatelessWidget {
  const SimpleHome({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final n = s.emergencies().length;
    Widget big(String icon, String label, Color bg, Color fg, int tab) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: SizedBox(
            height: 96,
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: bg, foregroundColor: fg, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
              onPressed: () { s.tabIndex = tab; s.showSimpleHome = false; s.touch(); },
              child: Row(children: [Text(icon, style: const TextStyle(fontSize: 30)), const SizedBox(width: 14), Expanded(child: Text(label, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)))]),
            ),
          ),
        );
    return ListView(padding: const EdgeInsets.all(18), children: [
      Text('Hello, ${s.me.first} 👋', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
      if (n > 0) infoBox('🚨 $n emergency bills need help now', color: kRed),
      const SizedBox(height: 14),
      big('💚', context.t('Help me pay a bill'), kGreen, Colors.white, 0),
      big('🙋', context.t('I need help with a bill'), kYellow, const Color(0xFF3A2D00), 1),
      big('🧾', context.t('My bills'), Theme.of(context).colorScheme.surface, Theme.of(context).colorScheme.onSurface, 3),
      OutlinedButton(onPressed: () => speak(context, 'Help me pay a bill. I need help with a bill. My bills.'), child: Text('🔊 ${context.t('Read aloud')}')),
      TextButton(onPressed: () { s.simpleMode = false; s.touch(); }, child: const Text('Exit Simple Mode')),
    ]);
  }
}

/// Five slides shown once after the first sign-in. The last slide offers accessibility settings.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingState();
}

class _OnboardingState extends State<OnboardingScreen> {
  final pc = PageController();
  int i = 0;
  static const slides = [
    ['📝', 'Post it.', 'Share a bill you can’t pay right now. We verify it, and you can stay anonymous.'],
    ['👉', 'Swipe it.', 'Sponsors browse verified bills and swipe right to pay all of it or just part.'],
    ['🏦', 'Paid directly to the biller.', 'Money goes straight to EKEDC, MTN, the school or the hospital. Never to individuals.'],
    ['🛡️', 'Stay safe.', '1. Pay only through AlmajiriPro.\n2. Check the biller name first.\n3. Check the Trust Score and Tier badge.\n4. Never share your OTP, PIN or BVN.\n5. Report anything that feels off.'],
    ['♿', 'Make it easy for you', 'Bigger text, high contrast, Simple Mode and your own language. Change them any time.'],
  ];
  @override
  Widget build(BuildContext context) {
    final last = i == slides.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Skip'))),
          Expanded(
            child: PageView(
              controller: pc,
              onPageChanged: (v) => setState(() => i = v),
              children: [
                for (final s in slides)
                  Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(s[0], style: const TextStyle(fontSize: 84)),
                      const SizedBox(height: 16),
                      Text(s[1], textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 10),
                      Text(s[2], textAlign: TextAlign.center, style: const TextStyle(fontSize: 17)),
                    ]),
                  ),
              ],
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var k = 0; k < slides.length; k++) Container(margin: const EdgeInsets.all(3), width: 22, height: 5, decoration: BoxDecoration(color: k == i ? kGreen : Colors.grey.shade400, borderRadius: BorderRadius.circular(5)))]),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(children: [
              if (last) Padding(padding: const EdgeInsets.only(bottom: 8), child: OutlinedButton(onPressed: () { Navigator.pop(context); showSheet<void>(context, (_) => const AccessibilitySheet()); }, child: const Text('Open accessibility settings'))),
              FilledButton(onPressed: () { if (last) { Navigator.pop(context); } else { pc.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut); } }, child: Text(last ? 'Get started' : 'Next')),
            ]),
          ),
        ]),
      ),
    );
  }
}
