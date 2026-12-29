import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../models/models.dart';
import 'discover.dart';
import 'share.dart';
import 'sponsor.dart';
import 'widgets.dart';

String _chip(Receipt r) {
  if (r.status != 'Success') return r.status;
  return const {'conf': '●●● Confirmed', 'proc': '●●○ Processing', 'sent': '●○○ Sent', 'unconf': '●●✕ Not confirmed'}[r.conf] ?? 'Confirmed';
}

/// My Impact: sponsor dashboard with an Overview tab and an Emergency tab.
class ImpactScreen extends StatefulWidget {
  const ImpactScreen({super.key});
  @override
  State<ImpactScreen> createState() => _ImpactState();
}

class _ImpactState extends State<ImpactScreen> {
  String tab = 'ov', q = '', cat = 'All', status = 'All';

  void _receipt(BuildContext context, Receipt r) => showSheet<void>(
        context,
        (_) => Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: SingleChildScrollView(
            child: Column(children: [
              Text(r.status == 'Refunded' ? 'Refund receipt' : 'Receipt', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              ReceiptCard(r),
              if (r.status == 'Success') FilledButton(onPressed: () { Navigator.pop(context); showSheet<void>(context, (_) => ImpactCardSheet(text: 'I just helped clear a ${naira(r.amt)} ${r.cat} bill on AlmajiriPro 💚')); }, child: Text('📣 ${context.t('Share impact')}')),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    return ListView(padding: const EdgeInsets.all(16), children: [
      seg(const {'ov': 'Overview', 'emg': '🚨 Emergency'}, tab, (v) => setState(() => tab = v)),
      const SizedBox(height: 8),
      if (tab == 'emg') ..._emergency(context, s) else ..._overview(context, s),
    ]);
  }

  List<Widget> _emergency(BuildContext context, AppStore s) {
    final r = s.receipts.where((x) => x.emergency && x.status == 'Success').toList();
    final tot = r.fold<int>(0, (a, x) => a + x.amt);
    final waiting = s.emergencies().length;
    return [
      const Section('Emergencies you helped'),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final e in [['🚨 Emergencies helped', '${r.length}'], ['💚 Given to emergencies', naira(tot)], ['⏳ Waiting for help now', '$waiting'], ['🙌 People helped', '${r.map((x) => x.billId).toSet().length}']]) _stat(e[0], e[1])]),
      const SizedBox(height: 8),
      FilledButton(onPressed: () { s.filter = 'Emergency'; s.tabIndex = 0; s.touch(); }, child: const Text('🚨 See emergencies now')),
      const Section('Your emergency payments'),
      if (r.isEmpty) const EmptyState(icon: '🚨', title: 'You haven’t helped an emergency yet', body: 'They are shown first in Discover.'),
      for (final x in r) ListTile(leading: Text(kCats[x.cat] ?? '🧾', style: const TextStyle(fontSize: 22)), title: Text(x.biller), subtitle: Text('${x.date.day}/${x.date.month}/${x.date.year}, ${naira(x.amt)}'), trailing: const Text('Receipt ›'), onTap: () => _receipt(context, x)),
    ];
  }

  Widget _stat(String label, String value) => SizedBox(width: 165, child: Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)), Text(label, style: const TextStyle(fontSize: 12))]))));

  Widget _tile(String title, String body, VoidCallback onTap) => Expanded(child: Card(child: InkWell(borderRadius: BorderRadius.circular(12), onTap: onTap, child: Padding(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800)), const SizedBox(height: 4), Text(body, style: const TextStyle(fontSize: 12))])))));

  List<Widget> _overview(BuildContext context, AppStore s) {
    final R = s.receipts.where((r) => r.status == 'Success').toList();
    final tot = R.fold<int>(0, (a, r) => a + r.amt);
    final cats = <String, int>{};
    for (final r in R) {
      cats[r.cat] = (cats[r.cat] ?? 0) + r.amt;
    }
    const hist = [['May', 4000], ['Jun', 9000], ['Jul', 6500], ['Aug', 12000], ['Sep', 8000]];
    const prev = 8000;
    final mx = max(tot, 12000);
    final active = s.plans.where((p) => p.who == 'You' && p.status == 'Active').length;
    final matched = s.receipts.fold<int>(0, (a, r) => a + r.matched);
    final conf = s.receipts.where((r) => r.conf != 'none');
    final cf = conf.where((r) => r.conf == 'conf').length;
    final pend = conf.where((r) => r.conf == 'sent' || r.conf == 'proc').length;
    const badges = [['🥉', 'Bronze', 10000], ['🥈', 'Silver', 50000], ['🥇', 'Gold', 150000]];
    final next = firstWhereOrNull(badges, (b) => tot < (b[2] as int));
    final board = <List<Object>>[['Sponsor #2481', 240000], ['Sponsor #1190', 185000], ['Sponsor #3307', 96000], ['Sponsor #0764', 54000], ['You', tot]]..sort((a, b) => (b[1] as int).compareTo(a[1] as int));
    final hl = s.receipts.where((r) => (cat == 'All' || r.cat == cat) && (status == 'All' || r.status == status) && r.biller.toLowerCase().contains(q.toLowerCase())).toList();
    return [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _tile('🗓️ Scheduled', '$active active plan${active == 1 ? '' : 's'}\n${s.scheduled.where((x) => x.who == 'You' && x.status == 'Scheduled').length} upcoming', () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ScheduledScreen()))),
        _tile('🎯 Matched', '${naira(matched)} matched on your gifts', () => showSheet<void>(context, (_) => const MatchedSheet())),
        _tile('✅ Confirmations', '$cf of ${conf.length} confirmed${pend > 0 ? '\n$pend in progress' : ''}', () => showSheet<void>(context, (_) => const ConfirmationsSheet())),
      ]),
      const Section('Your impact'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        _stat('💚 Total given', naira(tot)),
        _stat('✅ Bills cleared', '${R.where((r) => r.cleared).length}'),
        _stat('🙌 Lives touched', '${R.map((r) => r.billId).toSet().length}'),
        _stat('📈 This month vs last', tot >= prev ? '+${((tot - prev) / prev * 100).round()}%' : '${((tot - prev) / prev * 100).round()}%'),
        _stat('🔥 Streak', '${s.streak} days'),
      ]),
      const Section('Giving over time'),
      SizedBox(
        height: 120,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final h in [...hist, ['Now', tot]])
            Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [Container(height: max(4.0, 80.0 * (h[1] as int) / mx), margin: const EdgeInsets.symmetric(horizontal: 6), decoration: BoxDecoration(color: h[0] == 'Now' ? kYellow : kGreen, borderRadius: BorderRadius.circular(6))), const SizedBox(height: 4), Text('${h[0]}', style: const TextStyle(fontSize: 11))])),
        ]),
      ),
      const Section('By category'),
      for (final e in kCats.entries) ...[Row(children: [Expanded(child: Text('${e.value} ${e.key}')), Text(naira(cats[e.key] ?? 0), style: const TextStyle(fontWeight: FontWeight.w800))]), Bar((cats[e.key] ?? 0) / max(1, tot)), const SizedBox(height: 6)],
      const Section('Badges'),
      Row(children: [for (final b in badges) Expanded(child: Opacity(opacity: tot >= (b[2] as int) ? 1 : .4, child: Card(child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [Text('${b[0]}', style: const TextStyle(fontSize: 32)), Text('${b[1]} Sponsor', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)), Text(naira(b[2] as int), style: const TextStyle(fontSize: 11))])))))]),
      if (next != null) ...[Text('Next: ${next[1]} Sponsor  (${naira((next[2] as int) - tot)} to go)', style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 4), Bar(tot / (next[2] as int))] else const Text('You’re a Gold Sponsor 🎉', style: TextStyle(fontWeight: FontWeight.w800)),
      const Section('Transaction history'),
      TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search by biller'), onChanged: (v) => setState(() => q = v)),
      Row(children: [
        Expanded(child: DropdownButton<String>(isExpanded: true, value: cat, items: [for (final c in ['All', ...kCats.keys]) DropdownMenuItem(value: c, child: Text(c))], onChanged: (v) => setState(() => cat = v ?? 'All'))),
        const SizedBox(width: 12),
        Expanded(child: DropdownButton<String>(isExpanded: true, value: status, items: [for (final c in ['All', 'Success', 'Refund in progress', 'Refunded']) DropdownMenuItem(value: c, child: Text(c))], onChanged: (v) => setState(() => status = v ?? 'All'))),
      ]),
      if (hl.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No payments match these filters.')),
      for (final r in hl) ListTile(leading: Text(kCats[r.cat] ?? '🧾', style: const TextStyle(fontSize: 22)), title: Text(r.biller), subtitle: Text('${r.date.day}/${r.date.month}/${r.date.year}, ${naira(r.amt)}'), trailing: Pill(_chip(r), bg: r.status == 'Success' && r.conf == 'conf' ? kGreen : null, fg: r.status == 'Success' && r.conf == 'conf' ? Colors.white : null), onTap: () => _receipt(context, r)),
      const Section('Impact stories'),
      for (final st in s.stories) Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('💬 “${st.text}”'), Text(st.who, style: const TextStyle(color: Colors.grey, fontSize: 12))]))),
      const Section('Leaderboard'),
      for (var i = 0; i < board.length; i++) ListTile(dense: true, tileColor: board[i][0] == 'You' ? tint(kGreen) : null, title: Text('#${i + 1} ${board[i][0]}', style: const TextStyle(fontWeight: FontWeight.w700)), trailing: Text(naira(board[i][1] as int))),
    ];
  }
}
