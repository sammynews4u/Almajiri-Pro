import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../models/models.dart';
import 'widgets.dart';

/// Sponsor preferences: categories, amount range, states, emergency-only and monthly budget.
class SponsorPrefsSheet extends StatelessWidget {
  const SponsorPrefsSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final p = s.sp;
    final month = DateTime.now().month;
    final spent = s.receipts.where((r) => r.status == 'Success' && r.date.month == month).fold<int>(0, (a, r) => a + r.amt);
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, 18 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('🎯 Sponsor preferences', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const Section('Categories'),
          Wrap(spacing: 8, children: [for (final c in kCats.keys) FilterChip(label: Text('${kCats[c]} $c'), selected: p.cats.contains(c), onSelected: (v) { if (v) { p.cats.add(c); } else { p.cats.remove(c); } s.touch(); })]),
          const Section('Amount range (₦)'),
          Row(children: [
            Expanded(child: TextFormField(initialValue: '${p.min}', keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Min'), onChanged: (v) { p.min = int.tryParse(v) ?? p.min; s.touch(); })),
            const SizedBox(width: 10),
            Expanded(child: TextFormField(initialValue: '${p.max}', keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Max'), onChanged: (v) { p.max = int.tryParse(v) ?? p.max; s.touch(); })),
          ]),
          const Section('States'),
          Wrap(spacing: 8, children: [for (final c in const ['Lagos', 'FCT Abuja', 'Kano', 'Rivers', 'Oyo', 'Ogun', 'Kaduna']) FilterChip(label: Text(c), selected: p.states.contains(c), onSelected: (v) { if (v) { p.states.add(c); } else { p.states.remove(c); } s.touch(); })]),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Emergency only'), value: p.emergencyOnly, onChanged: (v) { p.emergencyOnly = v; s.touch(); }),
          TextFormField(initialValue: '${p.budget}', keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Monthly budget (₦)'), onChanged: (v) { p.budget = int.tryParse(v) ?? p.budget; s.touch(); }),
          const SizedBox(height: 8),
          Bar(spent / max(1, p.budget)),
          Text('${naira(spent)} given this month', style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Save preferences')),
        ]),
      ),
    );
  }
}

class MatchedSheet extends StatelessWidget {
  const MatchedSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final l = context.watch<AppStore>().receipts.where((r) => r.matched > 0).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('🎯 Matched gifts', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        if (l.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('No matched gifts yet. Look for the 2x Matched tag on bills.')),
        for (final r in l) ListTile(leading: const Text('🤝', style: TextStyle(fontSize: 22)), title: Text(r.biller), subtitle: Text('${naira(r.amt)} matched by ${r.matchedBy} with ${naira(r.matched)}')),
      ]),
    );
  }
}

class ConfirmationsSheet extends StatelessWidget {
  const ConfirmationsSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final l = context.watch<AppStore>().receipts.where((r) => r.conf != 'none').take(6).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('✅ Confirmations', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          paymentNotice(),
          for (final r in l) Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${r.biller}  ${naira(r.amt)}', style: const TextStyle(fontWeight: FontWeight.w800)), PaymentTimeline(r)]))),
        ]),
      ),
    );
  }
}

/// Scheduled sponsoring: weekly or monthly plans, a next-payment preview and a 24-hour cancel window.
/// Only bills at or above the Trust threshold are auto-picked.
class ScheduledScreen extends StatefulWidget {
  const ScheduledScreen({super.key});
  @override
  State<ScheduledScreen> createState() => _ScheduledState();
}

class _ScheduledState extends State<ScheduledScreen> {
  final amount = TextEditingController(text: '3000'), cap = TextEditingController(text: '12000');
  String freq = 'weekly';
  bool emergencyFirst = true;
  final Set<String> cats = {};
  DateTime start = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final mine = s.plans.where((p) => p.who == 'You').toList();
    final active = firstWhereOrNull(mine, (p) => p.status == 'Active');
    final nb = active == null ? null : s.nextPick(active);
    final up = s.scheduled.where((x) => x.who == 'You' && x.status == 'Scheduled').toList();
    return Scaffold(
      appBar: AppBar(title: const Text('🗓️ Scheduled sponsoring')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Next payment preview', style: TextStyle(fontWeight: FontWeight.w800)),
          paymentNotice(),
          Text(nb == null ? 'No active plan, or no eligible bill. Only bills with a Trust Score of ${s.rules.thr} or more are picked.' : '${naira(min(active!.amount, nb.remaining))} to ${nb.biller} (${kCats[nb.cat]} ${nb.cat}, Trust ${nb.trust}${s.levelOf(nb) == 'Emergency' ? ', Emergency' : ''})'),
        ]))),
        const Section('Create a plan'),
        AppField(amount, 'Amount per payment (₦)', type: TextInputType.number),
        const SizedBox(height: 8),
        seg(const {'weekly': 'Weekly', 'monthly': 'Monthly'}, freq, (v) => setState(() => freq = v)),
        const Padding(padding: EdgeInsets.only(top: 12), child: Text('Categories (none selected means any)', style: TextStyle(fontWeight: FontWeight.w700))),
        Wrap(spacing: 8, children: [for (final c in kCats.keys) FilterChip(label: Text('${kCats[c]} $c'), selected: cats.contains(c), onSelected: (v) => setState(() { if (v) { cats.add(c); } else { cats.remove(c); } }))]),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Emergency first'), value: emergencyFirst, onChanged: (v) => setState(() => emergencyFirst = v)),
        AppField(cap, 'Budget cap (₦)', type: TextInputType.number),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () async { final d = await showDatePicker(context: context, initialDate: start, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365))); if (d != null) setState(() => start = d); }, child: Text('Start date: ${start.day}/${start.month}/${start.year}')),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () {
            final a = int.tryParse(amount.text) ?? 0, c = int.tryParse(cap.text) ?? 0;
            if (a < 500 || c < a) { context.toast('Amount must be at least ₦500 and the cap at least one payment'); return; }
            s.plans.insert(0, Plan(id: 'p${DateTime.now().microsecondsSinceEpoch}', who: 'You', amount: a, freq: freq, cats: cats.toList(), emergencyFirst: emergencyFirst, cap: c, start: start.toIso8601String().substring(0, 10)));
            s.touch();
            context.toast('Plan created ✅');
          },
          child: const Text('Create plan'),
        ),
        const Padding(padding: EdgeInsets.only(top: 6), child: Text('Safety: only bills with a Trust Score at or above the threshold are picked. Every scheduled payment gives you 24 hours to cancel it.', style: TextStyle(fontSize: 12))),
        const Section('Your plans'),
        if (mine.isEmpty) const Text('No plans yet.'),
        for (final p in mine)
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text('${naira(p.amount)} ${p.freq}', style: const TextStyle(fontWeight: FontWeight.w800))), Pill(p.status, bg: p.status == 'Active' ? kGreen : null, fg: p.status == 'Active' ? Colors.white : null)]),
            Text('${p.cats.isEmpty ? 'Any category' : p.cats.join(', ')}${p.emergencyFirst ? ' · Emergency first' : ''}\nSpent ${naira(p.spent)} of ${naira(p.cap)} cap'),
            const SizedBox(height: 6),
            Bar(p.spent / max(1, p.cap)),
            if (p.status != 'Cancelled') Row(children: [
              TextButton(onPressed: () { p.status = p.status == 'Active' ? 'Paused' : 'Active'; s.touch(); }, child: Text(p.status == 'Active' ? 'Pause' : 'Resume')),
              TextButton(onPressed: () { p.status = 'Cancelled'; for (final x in s.scheduled) { if (x.planId == p.id && x.status == 'Scheduled') x.status = 'Cancelled'; } s.touch(); }, child: const Text('Cancel plan', style: TextStyle(color: kRed))),
            ]),
          ]))),
        const Section('Upcoming payments'),
        if (up.isEmpty) const Text('Nothing scheduled.'),
        for (final x in up) ListTile(title: Text('${naira(x.amount)} to ${x.biller}', style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('Sends ${x.when.day}/${x.when.month} ${x.when.hour.toString().padLeft(2, '0')}:${x.when.minute.toString().padLeft(2, '0')}. You can cancel until then.'), trailing: TextButton(onPressed: () => s.cancelScheduled(x), child: const Text('Cancel this payment', style: TextStyle(color: kRed)))),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () { final pl = firstWhereOrNull(mine, (p) => p.status == 'Active'); if (pl == null) { context.toast('Create or resume a plan first'); } else if (s.queueScheduled(pl) == null) { context.toast('No eligible bill right now'); } }, child: const Text('▶ Schedule the next payment now (demo)')),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: s.skipAhead, child: const Text('⏩ Skip 24 hours (demo)')),
      ]),
    );
  }
}

/// Corporate matching (CSR): create match funds, see budget meters and the impact report.
class CsrScreen extends StatefulWidget {
  const CsrScreen({super.key});
  @override
  State<CsrScreen> createState() => _CsrState();
}

class _CsrState extends State<CsrScreen> {
  final co = TextEditingController(), per = TextEditingController(text: '10000'), budget = TextEditingController(text: '50000');
  String cat = 'School Fees';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final total = s.matchRecords.fold<int>(0, (a, x) => a + x.amt);
    final byCat = <String, int>{};
    for (final x in s.matchRecords) {
      byCat[x.cat] = (byCat[x.cat] ?? 0) + x.amt;
    }
    final summary = 'AlmajiriPro CSR summary\nTotal matched: ${naira(total)}\nBills cleared: ${s.matchRecords.where((x) => x.cleared).length}\nDonations matched: ${s.matchRecords.length}\nFunds: ${s.funds.map((f) => '${f.company} ${naira(f.used)}/${naira(f.budget)}').join('; ')}';
    return Scaffold(
      appBar: AppBar(title: const Text('🏢 Corporate matching (CSR)')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Section('Match funds'),
        paymentNotice(),
        for (final f in s.funds)
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text(f.company, style: const TextStyle(fontWeight: FontWeight.w800))), Pill(f.on ? 'On' : 'Off', bg: f.on ? kGreen : null, fg: f.on ? Colors.white : null)]),
            Text('Matches every ${f.cat} donation 1:1, up to ${naira(f.perDonation)} each.'),
            const SizedBox(height: 6),
            Bar(f.used / max(1, f.budget)),
            Text('${naira(f.used)} of ${naira(f.budget)} used', style: const TextStyle(fontSize: 12)),
          ]))),
        const Section('Create a match fund'),
        AppField(co, 'Company name'),
        DropField('Category', cat, kCats.keys.toList(), (v) => setState(() => cat = v)),
        AppField(per, 'Max match per donation (₦)', type: TextInputType.number),
        AppField(budget, 'Total budget (₦)', type: TextInputType.number),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: () {
            final p = int.tryParse(per.text) ?? 0, b = int.tryParse(budget.text) ?? 0;
            if (co.text.trim().length < 2 || p <= 0 || b < p) { context.toast('Please fill in the company, a per-donation cap and a larger budget'); return; }
            s.funds.insert(0, MatchFund(id: DateTime.now().millisecondsSinceEpoch, company: co.text.trim(), cat: cat, perDonation: p, budget: b));
            s.log('Match fund created: ${co.text.trim()} ($cat)');
            s.touch();
            co.clear();
            context.toast('Match fund is live. Eligible bills show 2x Matched');
          },
          child: const Text('Create match fund'),
        ),
        const Padding(padding: EdgeInsets.only(top: 6), child: Text('Matched money is also paid directly to the biller.', style: TextStyle(fontSize: 12))),
        const Section('CSR impact report'),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final e in [['Total matched', naira(total)], ['Bills cleared', '${s.matchRecords.where((x) => x.cleared).length}'], ['Categories', '${byCat.length}'], ['Donations matched', '${s.matchRecords.length}']]) SizedBox(width: 160, child: Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(e[1], style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)), Text(e[0], style: const TextStyle(fontSize: 12))]))))]),
        for (final e in byCat.entries) kv('${kCats[e.key]} ${e.key}', naira(e.value)),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () { Clipboard.setData(ClipboardData(text: summary)); showDialog<void>(context: context, builder: (_) => AlertDialog(title: const Text('CSR summary'), content: SelectableText(summary), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))])); }, child: const Text('⬇️ Download summary (copies text)')),
      ]),
    );
  }
}

/// Community partner dashboard: bills awaiting vouching, vouch or decline with notes, members and history.
class PartnerScreen extends StatefulWidget {
  const PartnerScreen({super.key});
  @override
  State<PartnerScreen> createState() => _PartnerState();
}

class _PartnerState extends State<PartnerScreen> {
  String tab = 'aw';
  final member = TextEditingController(), pname = TextEditingController();
  String ptype = 'NGO';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final p = s.partner(s.partnerId) ?? s.partners.first;
    final v = s.vouches.where((x) => x.partnerId == p.id).toList();
    final aw = v.where((x) => x.status == 'Pending').toList();
    Widget body;
    if (tab == 'aw') {
      body = aw.isEmpty
          ? const EmptyState(icon: '🤝', title: 'No bills are waiting for your vouch')
          : Column(children: [
              for (final x in aw)
                Builder(builder: (_) {
                  final b = s.bill(x.billId);
                  return Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Expanded(child: Text('${b == null ? '' : kCats[b.cat]} ${b?.biller ?? '(removed)'}', style: const TextStyle(fontWeight: FontWeight.w800))), if (b != null) TrustRing(b.trust)]),
                    Text('${b == null ? '' : naira(b.need)} · “${b?.story ?? ''}”'),
                    TextFormField(initialValue: x.note, decoration: const InputDecoration(hintText: 'Add a note (optional)'), onChanged: (t) => x.note = t),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: FilledButton(onPressed: () { final e = s.vouch(x); if (e != null) context.toast(e); }, child: const Text('🤝 Vouch'))),
                      const SizedBox(width: 8),
                      Expanded(child: OutlinedButton(onPressed: () => s.decline(x), child: const Text('Decline'))),
                    ]),
                  ])));
                }),
            ]);
    } else if (tab == 'mem') {
      body = Column(children: [
        for (final m in p.members) ListTile(leading: const Text('👤', style: TextStyle(fontSize: 22)), title: Text(m)),
        AppField(member, 'Add a member’s name'),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () { if (member.text.trim().isEmpty) return; p.members.add(member.text.trim()); member.clear(); s.touch(); }, child: const Text('Add member')),
      ]);
    } else {
      final h = v.where((x) => x.status != 'Pending').toList();
      body = h.isEmpty
          ? const Text('No vouching history yet.')
          : Column(children: [for (final x in h) ListTile(title: Text(s.bill(x.billId)?.biller ?? '(removed)'), subtitle: Text('${ago(x.ts)}${x.note.isEmpty ? '' : ' · ${x.note}'}'), trailing: Pill(x.status, bg: x.status == 'Vouched' ? kGreen : null, fg: x.status == 'Vouched' ? Colors.white : null))]);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('🏛️ Partner dashboard')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        DropField('Acting as (demo)', p.name, s.partners.map((x) => x.name).toList(), (n) { s.partnerId = s.partners.firstWhere((x) => x.name == n).id; s.touch(); }),
        const SizedBox(height: 10),
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800))), Pill(p.status, bg: p.status == 'Active' ? kGreen : kRed, fg: Colors.white)]),
          Text('${p.type} · Trust rating ${p.trust}% · Vouch accuracy ${s.partnerAccuracy(p)}%\nVouches today ${s.vouchesToday(p.id)} of ${s.rules.vcap}'),
          if (p.status != 'Active') errBox(p.status == 'Pending' ? 'Waiting for admin verification. You can’t vouch yet.' : 'This partner is suspended.'),
        ]))),
        const SizedBox(height: 8),
        seg({'aw': 'Awaiting (${aw.length})', 'mem': 'Members', 'hi': 'History'}, tab, (x) => setState(() => tab = x)),
        const SizedBox(height: 10),
        body,
        const Section('Apply as a new partner'),
        AppField(pname, 'Name (church, mosque, NGO, school…)'),
        DropField('Type', ptype, kPartnerTypes, (v) => setState(() => ptype = v)),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () { if (pname.text.trim().length < 3) { context.toast('Please type the partner’s name'); return; } s.partners.add(Partner(id: DateTime.now().millisecondsSinceEpoch, name: pname.text.trim(), type: ptype, status: 'Pending', trust: 70)); s.log('Partner application: ${pname.text.trim()}'); pname.clear(); s.touch(); context.toast('Application sent. An admin will verify it'); }, child: const Text('Apply')),
        const Padding(padding: EdgeInsets.all(8), child: Text('Partners are verified by an admin before they can vouch.', style: TextStyle(fontSize: 12))),
      ]),
    );
  }
}
