import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/i18n.dart';
import '../data/store.dart';
import 'widgets.dart';

/// Accessibility panel: text size, high contrast, bold text, simplified layout, reduce motion,
/// low-data mode, dark mode, Simple Mode, language and read aloud.
class AccessibilitySheet extends StatelessWidget {
  const AccessibilitySheet({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    Widget sw(String label, bool v, void Function(bool) f) => SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)), value: v, onChanged: (x) { f(x); s.touch(); });
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('♿ ${context.t('Accessibility')}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          const Text('Text size', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          seg(const {'0': 'Normal', '1': 'Large', '2': 'Extra large'}, '${s.textLevel}', (v) { s.textLevel = int.parse(v); s.touch(); }),
          sw('High contrast', s.highContrast, (v) => s.highContrast = v),
          sw('Bold text', s.boldText, (v) => s.boldText = v),
          sw('Simplified layout', s.simplified, (v) => s.simplified = v),
          sw('Reduce motion', s.reduceMotion, (v) => s.reduceMotion = v),
          sw('Low-data mode', s.lowData, (v) => s.lowData = v),
          sw('Dark mode', s.themeMode == ThemeMode.dark, (v) => s.themeMode = v ? ThemeMode.dark : ThemeMode.light),
          sw('Simple Mode (3 big buttons)', s.simpleMode, (v) { s.simpleMode = v; s.showSimpleHome = true; }),
          DropField(context.t('Language'), kLangNames[s.lang] ?? 'English', kLangNames.values.toList(), (v) { s.lang = kLangNames.entries.firstWhere((e) => e.value == v).key; s.touch(); }),
          const Padding(padding: EdgeInsets.only(top: 4), child: Text('Translations are a first draft and need review by native speakers.', style: TextStyle(fontSize: 12))),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: () => speak(context, 'This is AlmajiriPro. You can have any bill, notification or screen read aloud.'), child: Text('🔊 ${context.t('Read aloud')}')),
          const SizedBox(height: 8),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
        ]),
      ),
    );
  }
}
