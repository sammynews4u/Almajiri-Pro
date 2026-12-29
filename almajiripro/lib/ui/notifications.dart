import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/util.dart';
import '../data/store.dart';
import 'widgets.dart';

/// Notifications center: tabs, mark read or unread, mark all read, swipe to dismiss, empty state.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});
  static const tabs = [['all', 'All'], ['pay', 'Payments'], ['bill', 'Bills'], ['emg', 'Emergency'], ['sys', 'System']];
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text('🔔 ${context.t('Notifications')}'),
          actions: [
            IconButton(tooltip: 'Read aloud', icon: const Icon(Icons.volume_up_outlined), onPressed: () => speak(context, s.notifs.where((n) => !n.read).map((n) => n.text).join('. ').isEmpty ? 'No new notifications' : s.notifs.where((n) => !n.read).map((n) => n.text).join('. '))),
            IconButton(tooltip: 'Mark all read', icon: const Icon(Icons.done_all), onPressed: s.markAllRead),
            IconButton(tooltip: 'Preferences', icon: const Icon(Icons.settings_outlined), onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const NotifPrefsScreen()))),
          ],
          bottom: TabBar(isScrollable: true, tabs: [for (final t in tabs) Tab(text: '${t[1]}${s.notifs.where((n) => !n.read && (t[0] == 'all' || n.kind == t[0])).isEmpty ? '' : ' (${s.notifs.where((n) => !n.read && (t[0] == 'all' || n.kind == t[0])).length})'}')]),
        ),
        body: TabBarView(children: [for (final t in tabs) _list(context, s, t[0])]),
      ),
    );
  }

  Widget _list(BuildContext context, AppStore s, String kind) {
    final l = s.notifs.where((n) => kind == 'all' || n.kind == kind).toList();
    if (l.isEmpty) return const Center(child: EmptyState(icon: '🔔', title: 'You’re all caught up', body: 'New alerts will show up here.'));
    return ListView(padding: const EdgeInsets.all(12), children: [
      for (final n in l)
        Dismissible(
          key: ValueKey(n.id),
          onDismissed: (_) => s.dismiss(n),
          background: Container(color: kRed.withValues(alpha: .3)),
          child: Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: n.read ? Colors.transparent : kGreen, width: 1.5)),
            child: ListTile(
              leading: Text(n.icon, style: const TextStyle(fontSize: 24)),
              title: Text(n.text, style: TextStyle(fontWeight: n.read ? FontWeight.w500 : FontWeight.w800)),
              subtitle: Text(ago(n.ts)),
              trailing: TextButton(onPressed: () => s.toggleRead(n), child: Text(n.read ? 'Mark unread' : 'Mark read')),
              onTap: () {
                n.read = true;
                if (n.kind == 'emg') { s.filter = 'Emergency'; s.tabIndex = 0; s.touch(); Navigator.pop(context); } else { s.touch(); }
              },
            ),
          ),
        ),
    ]);
  }
}

class NotifPrefsScreen extends StatelessWidget {
  const NotifPrefsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final p = s.prefs;
    Widget sw(String label, bool v, void Function(bool) f) => SwitchListTile(title: Text(label), value: v, onChanged: (x) { f(x); s.touch(); });
    Future<void> pick(bool from) async {
      final cur = (from ? p.qf : p.qt).split(':');
      final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.parse(cur[0]), minute: int.parse(cur[1])));
      if (t == null) return;
      final v = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
      if (from) { p.qf = v; } else { p.qt = v; }
      s.touch();
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Notification preferences')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        const Section('Channels'),
        sw('📲 Push', p.push, (v) => p.push = v), sw('💬 SMS', p.sms, (v) => p.sms = v), sw('✉️ Email', p.email, (v) => p.email = v), sw('🟢 WhatsApp', p.wa, (v) => p.wa = v),
        const Section('What to tell me about'),
        sw('Payments', p.tp, (v) => p.tp = v), sw('Bill updates', p.tb, (v) => p.tb = v), sw('Emergencies', p.te, (v) => p.te = v), sw('Referrals and badges', p.tr, (v) => p.tr = v), sw('Security alerts', p.ts, (v) => p.ts = v),
        const Section('Quiet hours'),
        sw('Pause alerts at night', p.quiet, (v) => p.quiet = v),
        ListTile(title: const Text('From'), trailing: OutlinedButton(onPressed: () => pick(true), child: Text(p.qf))),
        ListTile(title: const Text('To'), trailing: OutlinedButton(onPressed: () => pick(false), child: Text(p.qt))),
        sw('Let emergencies through', p.quietOverride, (v) => p.quietOverride = v),
        const Section('My interests'),
        Wrap(spacing: 8, children: [for (final c in kCats.keys) FilterChip(label: Text('${kCats[c]} $c'), selected: p.interests.contains(c), onSelected: (v) { if (v) { p.interests.add(c); } else { p.interests.remove(c); } s.touch(); })]),
        const SizedBox(height: 16),
        OutlinedButton(onPressed: () { s.simulateEmergency(); context.toast('Demo emergency added'); }, child: const Text('🧪 Simulate a new emergency (demo)')),
        const Padding(padding: EdgeInsets.all(12), child: Text('Real SMS, email and WhatsApp delivery needs a messaging provider. See docs/API_INTEGRATION.md.', style: TextStyle(fontSize: 12))),
      ]),
    );
  }
}
