import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../models/models.dart';
import 'widgets.dart';

/// Admin dashboard (demo). Every action writes to the audit log and updates the user screens.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminState();
}

class _AdminState extends State<AdminScreen> {
  int sec = 0;
  String bq = '';
  final addName = TextEditingController();
  String addCat = 'Other', addMethod = 'Invoice reference';
  // Referral abuse rows are mock data kept here (move to your backend).
  final List<List<String>> rfa = [
    ['Amaka O.', 'Chidi N.', 'Verified', ''], ['Amaka O.', 'Tolu B.', 'Verified', ''],
    ['Tunde A.', 'Tunde A. (second account)', 'Pending', 'Self-referral attempt blocked'],
    ['Ngozi E.', 'Phone 0803•••1190', 'Pending', 'Same device as referrer'],
    ['Bola K.', '5 new accounts', 'Pending', '5 signups in 2 minutes'], ['Sponsor #2481', 'Femi R.', 'Verified', ''],
  ];
  static const names = ['Overview', '🚨 Review queue', 'Reports', 'Users', 'Payments', 'Billers', 'Fraud rules', 'Referrals', 'Partners', 'Match funds', 'Scheduled', 'Channels', 'Audit log'];

  Widget _kpi(String label, String value) => SizedBox(width: 165, child: Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)), Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey))]))));
  Widget _btn(String label, VoidCallback f, {Color? color}) => TextButton(onPressed: f, child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700)));
  Widget _row(String title, String sub, List<Widget> actions, {Widget? lead}) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [if (lead != null) ...[lead, const SizedBox(width: 8)], Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)))]),
            if (sub.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub, style: const TextStyle(color: Colors.grey, fontSize: 13))),
            if (actions.isNotEmpty) Wrap(spacing: 4, children: actions),
          ]),
        ),
      );
  Widget _num(AppStore s, String label, int v, void Function(int) set) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [Expanded(child: Text(label)), SizedBox(width: 110, child: TextFormField(initialValue: '$v', keyboardType: TextInputType.number, onChanged: (x) { final n = int.tryParse(x); if (n != null) { set(n); s.touch(); } }, onFieldSubmitted: (x) => s.log('Fraud rule "$label" set to $x')))]),
      );

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final emgCount = s.bills.where((b) => s.levelOf(b) == 'Emergency' && (b.reviewPending || ['Needs Review', 'Info Requested'].contains(b.status))).length;
    return Scaffold(
      appBar: AppBar(title: const Text('🛡️ AlmajiriPro Admin (demo)'), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Exit admin'))]),
      body: Column(children: [
        SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), child: Row(children: [for (var i = 0; i < names.length; i++) Padding(padding: const EdgeInsets.all(4), child: ChoiceChip(label: Text('${names[i]}${i == 1 && emgCount > 0 ? ' ($emgCount)' : ''}'), selected: sec == i, onSelected: (_) => setState(() => sec = i)))])),
        Expanded(child: ListView(padding: const EdgeInsets.all(12), children: [if (sec == 4 || sec == 9 || sec == 10) paymentNotice(), ..._body(context, s)])),
      ]),
    );
  }

  List<Widget> _body(BuildContext context, AppStore s) {
    switch (sec) {
      case 0:
        return _overview(s);
      case 1:
        return _review(s);
      case 2:
        return _reports(s);
      case 3:
        return _users(s);
      case 4:
        return _payments(s);
      case 5:
        return _billers(context, s);
      case 6:
        return _rules(s);
      case 7:
        return _referrals(s);
      case 8:
        return _partners(s);
      case 9:
        return _funds(s);
      case 10:
        return _scheduled(s);
      case 11:
        return _channels(s);
      default:
        return [for (final a in s.audit) ListTile(dense: true, title: Text(a.text), subtitle: Text('${a.ts.day}/${a.ts.month} ${a.ts.hour.toString().padLeft(2, '0')}:${a.ts.minute.toString().padLeft(2, '0')}'))];
    }
  }

  List<Widget> _overview(AppStore s) {
    final paid = s.ledger.where((p) => p.status == 'Success');
    final flagged = s.bills.where((b) => ['Needs Review', 'Info Requested', 'Rejected'].contains(b.status) || b.paused).length;
    final emg = s.bills.where((b) => s.levelOf(b) == 'Emergency').toList();
    final avg = s.emergencyHours.isEmpty ? '–' : (s.emergencyHours.reduce((a, b) => a + b) / s.emergencyHours.length).toStringAsFixed(1);
    final mx = s.daily.reduce(max);
    final flags = [s.accessibilityUsers, 0];
    return [
      Wrap(spacing: 8, runSpacing: 8, children: [
        _kpi('Total bills', '${s.bills.length}'), _kpi('Active bills', '${s.liveBills.length}'),
        _kpi('Total paid out', naira(paid.fold<int>(0, (a, p) => a + p.amt))), _kpi('Fees earned', naira(paid.fold<int>(0, (a, p) => a + p.fee))),
        _kpi('Open reports', '${s.reports.where((r) => r.status != 'Resolved').length}'), _kpi('Fraud rate', '${(100 * flagged / max(1, s.bills.length)).round()}%'),
        _kpi('Emergency bills open', '${emg.where((b) => b.status == 'Live' && !b.funded).length}'), _kpi('Emergency bills funded', '${emg.where((b) => b.funded).length + s.emergencyHours.length}'),
        _kpi('Avg time to fund', '$avg h'), _kpi('Notifications delivered', '${96 + s.notifs.length % 4}%'),
        _kpi('Referral signups', '${rfa.where((r) => r[2] != 'Blocked').length + s.friends.where((f) => f.status != 'invited').length}'), _kpi('Accessibility mode users', '${12 + flags[0]}%'),
        _kpi('Confirmation rate', '${s.confRate}%'), _kpi('WhatsApp-sourced bills', '${s.bills.where((b) => b.source == 'WhatsApp').length}'),
        _kpi('USSD sessions', '${s.ussdSessions.length}'), _kpi('Partner vouches', '${s.vouches.where((v) => v.status == 'Vouched').length}'),
        _kpi('Match funds used', naira(s.funds.fold<int>(0, (a, f) => a + f.used))), _kpi('Scheduled sponsorships', '${s.plans.where((p) => p.status == 'Active').length}'),
        _kpi('Offline syncs', '${s.syncs}'),
      ]),
      const Section('Daily volume (₦ thousands, last 14 days)'),
      SizedBox(height: 110, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [for (final v in s.daily) Expanded(child: Container(height: max(4.0, 100.0 * v / mx), margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(4))))])),
    ];
  }

  List<Widget> _review(AppStore s) {
    final e = s.bills.where((b) => s.levelOf(b) == 'Emergency' && (b.reviewPending || ['Needs Review', 'Info Requested'].contains(b.status))).toList()..sort((a, b) => a.created.compareTo(b.created));
    final q = s.bills.where((b) => (['Needs Review', 'Info Requested'].contains(b.status) || (b.source != null && b.reviewPending)) && !e.contains(b)).toList();
    final target = Duration(minutes: s.rules.emgMin);
    Widget item(Bill b, bool emergency) {
      final w = DateTime.now().difference(b.created);
      final over = w > target;
      return _row(
        '${kCats[b.cat]} ${b.biller}${b.source != null ? '  [Source: ${b.source}]' : ''}',
        '${naira(b.need)}: ${b.story}\nReasons: ${b.why.isEmpty ? 'Low trust score' : b.why.join(', ')}\nProof: 📄 ${b.proof.isEmpty ? 'bill_photo.jpg' : b.proof}${emergency ? '\nWaiting ${w.inMinutes} min · ${over ? '⚠ Overdue by ${(w - target).inMinutes} min' : '⏱ ${(target - w).inMinutes} min left'}${b.status == 'Live' ? ' · live, awaiting confirmation' : ''}' : ''}',
        [_btn('Approve', () => s.adminBill(b, 'ok'), color: kGreen), _btn('Reject', () => s.adminBill(b, 'no'), color: kRed), _btn('Request info', () => s.adminBill(b, 'info'))],
        lead: TrustRing(b.trust),
      );
    }
    return [
      Section('🚨 Emergency queue (target ${s.rules.emgMin} min)'),
      if (e.isEmpty) const Text('Nothing here right now'),
      for (final b in e) item(b, true),
      const Section('Standard review queue'),
      if (q.isEmpty) const Text('Nothing here right now'),
      for (final b in q) item(b, false),
    ];
  }

  List<Widget> _reports(AppStore s) => [
        for (final r in s.reports)
          Builder(builder: (_) {
            final b = s.bill(r.billId);
            return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text(b?.biller ?? '(removed)', style: const TextStyle(fontWeight: FontWeight.w800))), Pill(r.severity), const SizedBox(width: 6), Pill(r.status)]),
              Text(r.reason),
              TextFormField(initialValue: r.note, decoration: const InputDecoration(hintText: 'Notes'), onChanged: (v) => r.note = v),
              Wrap(children: [
                if (r.status != 'Resolved') _btn(r.status == 'Open' ? 'Investigate' : 'Resolve', () { r.status = r.status == 'Open' ? 'Investigating' : 'Resolved'; s.log('Report on ${b?.biller} moved to ${r.status}'); s.touch(); }, color: kGreen),
                if (b != null) _btn(b.paused ? 'Unpause bill' : 'Pause bill', () { b.paused = !b.paused; if (!b.paused) b.reports = 0; s.log('${b.paused ? 'Paused' : 'Unpaused'} bill ${b.biller}'); s.touch(); }),
              ]),
            ])));
          }),
      ];

  void _syncMe(AppStore s, UserRow u) {
    if (s.users.indexOf(u) != 0) return;
    s.me.status = (u.status == 'Suspended' || u.status == 'Blacklisted') ? u.status : 'Active';
    s.me.tier = u.tier;
    s.me.trust = u.trust;
  }

  List<Widget> _users(AppStore s) => [
        for (final u in s.users)
          _row(u.name, '${u.role} · Tier ${u.tier} · ${u.status}', [
            _btn(u.status == 'Suspended' ? 'Reinstate' : 'Suspend', () { u.status = u.status == 'Suspended' ? 'Active' : 'Suspended'; _syncMe(s, u); s.log('Suspend toggled for ${u.name}'); s.touch(); }),
            _btn('Verify +1 tier', () { u.tier = min(3, u.tier + 1); u.trust = min(100, u.trust + 5); _syncMe(s, u); s.log('Verified +1 tier: ${u.name}'); s.touch(); }, color: kGreen),
            _btn('Blacklist', () { u.status = 'Blacklisted'; _syncMe(s, u); s.log('Blacklisted ${u.name}'); s.touch(); }, color: kRed),
          ], lead: TrustRing(u.trust)),
      ];

  List<Widget> _payments(AppStore s) {
    final escalated = [for (final c in s.circles) for (final p in c.payments)
      if (p.status == CircleStatus.unconfirmed) (c, p)];
    final un = s.ledger.where((p) => p.status == 'Unconfirmed').toList();
    return [
      Wrap(spacing: 8, runSpacing: 8, children: [_kpi('Confirmation rate', '${s.confRate}%'), _kpi('Unconfirmed now', '${un.length}'), _kpi('Processing', '${s.ledger.where((p) => p.conf == 'proc' || p.conf == 'sent').length}')]),
      if (escalated.isNotEmpty) const Section('Circle payments for review'),
      for (final (c, p) in escalated)
        _row('${p.id} · ${p.biller}', '${naira(p.amount)} · Unconfirmed', [
          if (s.canResolveCircle(c.id, p)) ...[
            _btn('Retry confirmation', () => s.resolveCirclePayment(c.id, p.id, refund: false)),
            _btn('Request refund', () => s.resolveCirclePayment(c.id, p.id, refund: true)),
          ],
        ]),
      const Section('⚠ Unconfirmed payments'),
      if (un.isEmpty) const Text('Nothing here right now'),
      for (final p in un) _row('${p.id} · ${p.biller}', '${naira(p.amt)} · waiting ${DateTime.now().difference(p.since).inMinutes} min', [_btn('Retry confirmation', () => s.retryPayment(p), color: kGreen), _btn('Refund', () => s.refundPayment(p), color: kRed)]),
      const Section('Payment ledger'),
      for (final p in s.ledger) _row('${p.id} · ${p.biller}', '${naira(p.amt)} + fee ${naira(p.fee)} · ${p.status}', [
        if (p.status == 'Failed' || p.status == 'Unconfirmed') _btn('Retry', () => s.retryPayment(p), color: kGreen),
        if (p.status == 'Success' || p.status == 'Failed' || p.status == 'Unconfirmed') _btn('Refund', () => s.refundPayment(p), color: kRed),
      ]),
    ];
  }

  List<Widget> _billers(BuildContext context, AppStore s) {
    final l = s.billers.where((b) => bq.isEmpty || b.name.toLowerCase().contains(bq.toLowerCase())).toList();
    return [
      Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Add a biller', style: TextStyle(fontWeight: FontWeight.w800)),
        AppField(addName, 'Biller name'),
        DropField('Category', addCat, kCats.keys.toList(), (v) => setState(() => addCat = v)),
        DropField('Verification method', addMethod, kMethods, (v) => setState(() => addMethod = v)),
        const SizedBox(height: 8),
        FilledButton(onPressed: () { final n = addName.text.trim(); if (n.isEmpty) { context.toast('Type a biller name'); return; } s.billers.insert(0, Biller(n, addCat, addMethod)); s.log('Added biller $n'); addName.clear(); s.touch(); }, child: const Text('Add biller')),
      ]))),
      if (s.billerRequests.isNotEmpty) ...[
        const Section('Requests from users'),
        for (final r in List<BillerRequest>.from(s.billerRequests)) _row(r.name, '${r.cat} · ${r.method}', [_btn('Add to directory', () { s.billers.insert(0, Biller(r.name, r.cat, r.method)); s.billerRequests.remove(r); s.log('Added requested biller ${r.name}'); s.touch(); }, color: kGreen), _btn('Dismiss', () { s.billerRequests.remove(r); s.log('Dismissed requested biller ${r.name}'); s.touch(); })]),
      ],
      Section('All billers (${s.billers.length})'),
      TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search billers'), onChanged: (v) => setState(() => bq = v)),
      for (final b in l.take(120))
        Card(child: ListTile(
          title: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('${b.cat} · ${b.method}'),
          leading: IconButton(tooltip: 'Feature', icon: Icon(b.featured ? Icons.star : Icons.star_border, color: kYellow), onPressed: () { b.featured = !b.featured; s.log('${b.featured ? 'Featured' : 'Unfeatured'} biller ${b.name}'); s.touch(); }),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => _editBiller(context, s, b)),
            Switch(value: b.enabled, onChanged: (v) { b.enabled = v; s.log('${v ? 'Enabled' : 'Disabled'} biller ${b.name}'); s.touch(); }),
          ]),
        )),
    ];
  }

  void _editBiller(BuildContext context, AppStore s, Biller b) {
    final n = TextEditingController(text: b.name);
    var cat = b.cat, m = b.method;
    showDialog<void>(context: context, builder: (c) => StatefulBuilder(builder: (c, set) => AlertDialog(
      title: const Text('Edit biller'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        AppField(n, 'Name'),
        DropField('Category', cat, kCats.keys.toList(), (v) => set(() => cat = v)),
        DropField('Verification method', m, kMethods, (v) => set(() => m = v)),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')), TextButton(onPressed: () { s.log('Edited biller ${b.name}: now ${n.text.trim()}, $cat, $m'); b.name = n.text.trim().isEmpty ? b.name : n.text.trim(); b.cat = cat; b.method = m; s.touch(); Navigator.pop(c); }, child: const Text('Save'))],
    )));
  }

  List<Widget> _rules(AppStore s) {
    final r = s.rules;
    return [
      Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
        _num(s, 'Max active bills per user', r.maxBills, (v) => r.maxBills = v),
        _num(s, 'Trust score threshold (below goes to review)', r.thr, (v) => r.thr = v),
        _num(s, 'Reports before auto-pause', r.pause, (v) => r.pause = v),
        _num(s, 'Tier 1 bill limit (₦)', r.t1, (v) => r.t1 = v),
        _num(s, 'Tier 2 bill limit (₦)', r.t2, (v) => r.t2 = v),
        _num(s, 'Tier 3 bill limit (₦)', r.t3, (v) => r.t3 = v),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Block duplicate references'), value: r.dup, onChanged: (v) { r.dup = v; s.log('Fraud rule duplicate check set to $v'); s.touch(); }),
      ]))),
      Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('🚨 Emergency rules', style: TextStyle(fontWeight: FontWeight.w800)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Limit emergency bills per user'), value: r.emg, onChanged: (v) { r.emg = v; s.log('Emergency limit rule set to $v'); s.touch(); }),
        _num(s, 'Max active emergency bills per user', r.emgMax, (v) => r.emgMax = v),
        _num(s, 'Target response time (minutes)', r.emgMin, (v) => r.emgMin = v),
      ]))),
      Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('🤝 Partner rules', style: TextStyle(fontWeight: FontWeight.w800)),
        _num(s, 'Max vouches per partner per day', r.vcap, (v) => r.vcap = v),
      ]))),
      const Padding(padding: EdgeInsets.all(8), child: Text('Changes apply instantly to posting, review, reporting and vouching.', style: TextStyle(fontSize: 12))),
    ];
  }

  List<Widget> _referrals(AppStore s) => [
        const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('Rewards are badges only (no cash). A referral counts after the friend’s first verified action. Suspicious patterns are flagged.', style: TextStyle(fontSize: 12))),
        for (final r in rfa)
          _row('${r[0]} → ${r[1]}', '${r[2]}${r[3].isEmpty ? '' : '\n🚩 ${r[3]}'}', [
            if (r[2] != 'Blocked') _btn('Mark OK', () => setState(() { r[3] = ''; if (r[2] == 'Pending') r[2] = 'Verified'; s.log('Cleared referral ${r[0]} to ${r[1]}'); s.touch(); }), color: kGreen),
            if (r[2] != 'Blocked') _btn('Block', () => setState(() { r[2] = 'Blocked'; s.log('Blocked referral ${r[0]} to ${r[1]}'); s.touch(); }), color: kRed),
          ]),
      ];

  List<Widget> _partners(AppStore s) => [
        Wrap(spacing: 8, runSpacing: 8, children: [_kpi('Active partners', '${s.partners.where((p) => p.status == 'Active').length}'), _kpi('Pending verification', '${s.partners.where((p) => p.status == 'Pending').length}'), _kpi('Vouches (all time)', '${s.vouches.where((v) => v.status == 'Vouched').length}'), _kpi('Revoked', '${s.vouches.where((v) => v.status == 'Revoked').length}')]),
        const SizedBox(height: 8),
        for (final p in s.partners)
          _row(p.name, '${p.type} · ${p.status} · trust ${p.trust}% · ${p.vouches} vouches · accuracy ${s.partnerAccuracy(p)}%', [
            if (p.status == 'Pending') _btn('Approve', () { p.status = 'Active'; s.log('Approved partner ${p.name}'); s.touch(); }, color: kGreen),
            if (p.status == 'Active') _btn('Suspend', () { p.status = 'Suspended'; s.log('Suspended partner ${p.name}'); s.touch(); }, color: kRed),
            if (p.status == 'Suspended') _btn('Reinstate', () { p.status = 'Active'; s.log('Reinstated partner ${p.name}'); s.touch(); }),
          ]),
        const Section('Recent vouches'),
        for (final v in s.vouches.where((v) => v.status == 'Vouched' || v.status == 'Revoked').take(12))
          _row('${s.partner(v.partnerId)?.name ?? ''} → ${s.bill(v.billId)?.biller ?? '(removed)'}', v.status, [if (v.status == 'Vouched') _btn('Revoke (fraud)', () => s.revoke(v), color: kRed)]),
      ];

  List<Widget> _funds(AppStore s) => [
        for (final f in s.funds)
          Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text('${f.company} · ${f.cat}', style: const TextStyle(fontWeight: FontWeight.w800))), Switch(value: f.on, onChanged: (v) { f.on = v; s.log('Match fund ${f.company} turned ${v ? 'on' : 'off'}'); s.touch(); })]),
            Text('Up to ${naira(f.perDonation)} per donation'),
            const SizedBox(height: 6),
            Bar(f.used / max(1, f.budget)),
            Text('${naira(f.used)} of ${naira(f.budget)} used', style: const TextStyle(fontSize: 12)),
          ]))),
      ];

  List<Widget> _scheduled(AppStore s) {
    final active = s.plans.where((p) => p.status == 'Active').toList();
    final vol = active.fold<int>(0, (a, p) => a + p.amount * (p.freq == 'weekly' ? 4 : 1));
    final paid = s.receipts.where((r) => r.source == 'Scheduled').fold<int>(0, (a, r) => a + r.amt) + s.plans.fold<int>(0, (a, p) => a + p.spent);
    return [
      Wrap(spacing: 8, runSpacing: 8, children: [_kpi('Active plans', '${active.length}'), _kpi('Projected monthly volume', naira(vol)), _kpi('Paid so far', naira(paid)), _kpi('Upcoming payments', '${s.scheduled.where((x) => x.status == 'Scheduled').length}')]),
      const Section('Recurring volume report'),
      for (final p in s.plans) _row(p.who, '${naira(p.amount)} ${p.freq} · ${p.cats.isEmpty ? 'Any' : p.cats.join(', ')}\nSpent ${naira(p.spent)} of ${naira(p.cap)} · ${p.status}', []),
    ];
  }

  List<Widget> _channels(AppStore s) => [
        Wrap(spacing: 8, runSpacing: 8, children: [_kpi('WhatsApp bills', '${s.bills.where((b) => b.source == 'WhatsApp').length}'), _kpi('USSD bills', '${s.bills.where((b) => b.source == 'USSD').length}'), _kpi('USSD sessions', '${s.ussdSessions.length}'), _kpi('Offline syncs', '${s.syncs}')]),
        const Section('Bills from channels'),
        for (final b in s.bills.where((b) => b.source != null)) _row('${b.biller} ${naira(b.need)}', 'Source: ${b.source} · ${b.status} · trust ${b.trust}', [], lead: TrustRing(b.trust)),
        const Section('USSD sessions'),
        for (final u in s.ussdSessions.take(12)) ListTile(dense: true, title: Text(u.phone), subtitle: Text(ago(u.ts)), trailing: Text(u.result)),
      ];
}
