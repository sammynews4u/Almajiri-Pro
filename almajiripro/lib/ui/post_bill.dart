import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../models/models.dart';
import 'billers.dart';
import 'discover.dart';
import 'widgets.dart';

/// Set this to load a draft into the wizard (used by the Drafts screen).
final ValueNotifier<DraftData?> editingDraft = ValueNotifier<DraftData?>(null);

/// Post a Bill wizard: category and urgency, details, proof, story, privacy and vouching,
/// then the animated verification pipeline and a preview.
class PostBillScreen extends StatefulWidget {
  const PostBillScreen({super.key});
  @override
  State<PostBillScreen> createState() => _PostBillState();
}

class _PostBillState extends State<PostBillScreen> {
  DraftData d = DraftData();
  int step = 0;
  String? err;
  final biller = TextEditingController(), ref = TextEditingController(), amt = TextEditingController(), story = TextEditingController();
  Verification? ver;
  int ck = 0;
  Timer? _t;
  static const titles = ['What kind of bill is it?', 'Bill details', 'Upload your bill photo', 'Tell your story', 'Privacy and vouching', 'Verifying your bill…', 'Preview'];

  @override
  void initState() {
    super.initState();
    editingDraft.addListener(_load);
  }

  @override
  void dispose() {
    editingDraft.removeListener(_load);
    _t?.cancel();
    for (final c in [biller, ref, amt, story]) {
      c.dispose();
    }
    super.dispose();
  }

  void _load() {
    final x = editingDraft.value;
    if (x == null) return;
    editingDraft.value = null;
    setState(() {
      d = x;
      biller.text = x.biller;
      ref.text = x.ref;
      amt.text = x.amount == 0 ? '' : '${x.amount}';
      story.text = x.story;
      step = 1;
      err = null;
    });
  }

  void _reset() {
    _t?.cancel();
    setState(() {
      d = DraftData();
      step = 0;
      err = null;
      ver = null;
      for (final c in [biller, ref, amt, story]) {
        c.clear();
      }
    });
  }

  bool get _ok {
    switch (step) {
      case 0:
        return d.cat.isNotEmpty;
      case 1:
        return d.biller.trim().isNotEmpty && d.ref.trim().isNotEmpty && d.amount >= 500 && (d.effectiveLevel == 'Normal' || d.due != null);
      case 2:
        return d.photo && (d.effectiveLevel != 'Emergency' || d.proof);
      case 3:
        return d.story.trim().length >= 10;
      default:
        return true;
    }
  }

  void _next() {
    final s = context.read<AppStore>();
    setState(() => err = null);
    final e = s.gate(d);
    if (e != null) {
      setState(() { err = e; if (step > 1) step = 1; });
      return;
    }
    if (step == 4) {
      if (s.offline) {
        s.saveDraft(d);
        _reset();
        s.tabIndex = 3;
        s.touch();
        return;
      }
      setState(() => step = 5);
      ver = s.verify(d);
      ck = 0;
      _t?.cancel();
      _t = Timer.periodic(const Duration(milliseconds: 450), (t) {
        if (!mounted) { t.cancel(); return; }
        setState(() => ck++);
        if (ck >= 9) { t.cancel(); setState(() => step = 6); }
      });
      return;
    }
    setState(() => step++);
  }

  void _submit(AppStore s) {
    final emg = d.effectiveLevel == 'Emergency';
    final b = s.createBill(d, 'App');
    _reset();
    if (emg && b.status == 'Live') {
      s.mode = 'sponsor';
      s.filter = 'All';
      s.tabIndex = 0;
      s.touch();
      context.toast('🚨 Your emergency bill is live at the top of the feed');
    } else {
      s.tabIndex = 3;
      s.touch();
      context.toast(b.status == 'Live' ? 'Your bill is Live 💚' : 'Sent for review');
    }
  }

  void _loadEmergencyDemo() {
    final due = DateTime.now().add(const Duration(hours: 3));
    setState(() {
      d = DraftData(cat: 'Hospital', level: 'Emergency', biller: 'MedPlus Pharmacy', ref: 'RX${100000 + DateTime.now().millisecond * 99}', amount: 18000, due: due, photo: true, proofType: 'Prescription or drug bill', proof: true, story: 'Dad needs urgent drugs after surgery. ₦18,000 clears the pharmacy bill today.');
      biller.text = d.biller; ref.text = d.ref; amt.text = '18000'; story.text = d.story;
      step = 4;
    });
    context.toast('Emergency example loaded. Tap Verify my bill');
  }

  void _loadSuspiciousDemo() {
    setState(() {
      d = DraftData(cat: 'Electricity', biller: 'Eko Electricity (EKEDC)', ref: '1' * (7 + DateTime.now().second % 5), amount: 19000, photo: true, story: 'URGENT send money to my account now, God bless you', suspicious: true);
      biller.text = d.biller; ref.text = d.ref; amt.text = '19000'; story.text = d.story;
      step = 4;
    });
    context.toast('Demo bill loaded. Tap Verify my bill');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final lvl = d.effectiveLevel;
    Widget body;
    switch (step) {
      case 0:
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in kCats.entries)
              ChoiceChip(label: Text('${e.value} ${e.key}', style: const TextStyle(fontWeight: FontWeight.w700)), selected: d.cat == e.key, onSelected: (_) => setState(() => d.cat = e.key)),
          ]),
          const Section('How urgent is it?'),
          seg(const {'Emergency': '🚨 Emergency', 'Urgent': '⏰ Urgent', 'Normal': '🕐 Normal'}, lvl, (v) => setState(() => d.level = v)),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(lvl == 'Emergency'
                ? 'Emergency: hospital or drug bills, disconnection or eviction notices, exam deadlines, or bills due within 48 hours. Proof is required and an admin reviews it within ${s.rules.emgMin} minutes. You can have ${s.rules.emg ? '${s.rules.emgMax}' : 'any number'} at a time.'
                : (lvl == 'Urgent' ? 'Urgent bills are shown before normal ones. Add a deadline.' : 'Normal bills are shown after urgent ones.'), style: const TextStyle(fontSize: 12)),
          ),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: _loadEmergencyDemo, child: const Text('🧪 Load an emergency example (demo)')),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _loadSuspiciousDemo, child: const Text('🧪 Suspicious activity (demo)')),
        ]);
        break;
      case 1:
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppField(biller, 'Biller', hint: 'e.g. Eko Electricity (EKEDC)', onChanged: (v) => setState(() => d.biller = v)),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () async {
              final b = await Navigator.push<Biller>(context, MaterialPageRoute<Biller>(builder: (_) => BillerDirectoryScreen(pick: true, initialCat: d.cat)));
              if (b != null) setState(() { d.biller = b.name; d.cat = b.cat; biller.text = b.name; });
            },
            child: const Text('📖 Browse the biller directory'),
          ),
          AppField(ref, 'Meter number or invoice reference', onChanged: (v) => setState(() => d.ref = v)),
          AppField(amt, 'Amount in ₦ (minimum 500)', type: TextInputType.number, onChanged: (v) => setState(() => d.amount = int.tryParse(v.replaceAll(',', '')) ?? 0)),
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(lvl == 'Normal' ? 'Deadline (optional)' : 'Deadline (required)', style: const TextStyle(fontWeight: FontWeight.w700))),
          const SizedBox(height: 6),
          OutlinedButton(
            onPressed: () async {
              final now = DateTime.now();
              final x = await showDatePicker(context: context, initialDate: d.due ?? now, firstDate: now, lastDate: now.add(const Duration(days: 365)));
              if (x != null) setState(() => d.due = DateTime(x.year, x.month, x.day, 23, 59));
            },
            child: Text(d.due == null ? 'Choose a date' : '${d.due!.day}/${d.due!.month}/${d.due!.year}'),
          ),
        ]);
        break;
      case 2:
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('A clear photo of the bill or invoice helps us verify it.'),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: () => setState(() => d.photo = !d.photo), child: Text(d.photo ? '✅ bill_photo.jpg attached' : '📷 Tap to upload (mock)')),
          if (lvl == 'Emergency') ...[
            const Section('Proof for your emergency'),
            DropField('Type of proof', d.proofType, kProofs, (v) => setState(() { d.proofType = v; d.proof = false; })),
            if (d.proofType.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: OutlinedButton(onPressed: () => setState(() => d.proof = !d.proof), child: Text(d.proof ? '✅ ${d.proofType} attached' : '📎 Attach ${d.proofType} (mock)'))),
          ],
        ]);
        break;
      case 3:
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Short and dignified. No names needed.'),
          AppField(story, 'Your story', maxLength: 150, maxLines: 4, hint: 'e.g. Final-year student. Need ₦18,000 to clear my exam fees.', onChanged: (v) => setState(() => d.story = v)),
        ]);
        break;
      case 4:
        final act = s.partners.where((p) => p.status == 'Active').toList();
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Sponsors won’t see your name. Leave personal details out of your story.'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('🤝 Ask my community to vouch'),
            subtitle: const Text('A trusted partner confirms your need. This boosts your Trust Score and your place in the feed.'),
            value: d.vouchPid != null,
            onChanged: (v) => setState(() => d.vouchPid = v && act.isNotEmpty ? act.first.id : null),
          ),
          if (d.vouchPid != null) DropField('Choose a partner', s.partner(d.vouchPid!)?.name ?? '', act.map((p) => p.name).toList(), (v) => setState(() => d.vouchPid = firstWhereOrNull(act, (p) => p.name == v)?.id)),
          const Padding(padding: EdgeInsets.only(top: 10), child: Text('Your bill is paid straight to the biller. You never receive cash.', style: TextStyle(fontSize: 12))),
        ]);
        break;
      case 5:
        final v = ver;
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [for (var i = 0; i < 5; i++) Expanded(child: _stage(i, v))]),
          const SizedBox(height: 10),
          for (var i = 0; i < 5; i++)
            ListTile(
              dense: true,
              leading: CircleAvatar(radius: 13, backgroundColor: ck > i ? (v!.checks[i] ? kGreen : kRed) : Colors.grey.shade400, child: Text(ck > i ? (v!.checks[i] ? '✓' : '✕') : '…', style: const TextStyle(color: Colors.white, fontSize: 12))),
              title: Text(Verification.names[i]),
            ),
          if (ck >= 6 && v != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Biller match: ${s.findBiller(d.biller)?.method ?? 'no active biller found'}. Trust score: ${v.score}', style: const TextStyle(fontWeight: FontWeight.w700))),
        ]);
        break;
      default:
        final v = ver!;
        final prev = Bill(id: '0', cat: d.cat, biller: d.biller, need: d.amount, story: d.story, level: lvl, due: d.due, trust: v.score, tier: s.me.tier, reason: d.proofType, anon: d.anon, vouchBy: d.vouchPid == null ? null : s.partner(d.vouchPid!)?.name);
        body = Column(children: [
          CircleAvatar(radius: 30, backgroundColor: v.flagged ? kRed : kGreen, child: Text(v.flagged ? '!' : '✓', style: const TextStyle(color: Colors.white, fontSize: 30))),
          Text(v.flagged ? 'Needs review' : 'Verified', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          Text(v.flagged ? 'A reviewer will check this before it goes live.' : 'This is how your card will look'),
          const SizedBox(height: 10),
          BillCard(prev),
        ]);
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [for (var i = 0; i < 5; i++) Expanded(child: Container(margin: const EdgeInsets.all(2), height: 5, decoration: BoxDecoration(color: step >= i ? kGreen : Colors.grey.shade400, borderRadius: BorderRadius.circular(5))))]),
      const SizedBox(height: 10),
      Text(titles[step], style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      body,
      errBox(err),
      const SizedBox(height: 14),
      if (step < 5) ...[
        FilledButton(onPressed: _ok ? _next : null, child: Text(step == 4 ? 'Verify my bill' : context.t('Continue'))),
        if (step > 0) Padding(padding: const EdgeInsets.only(top: 8), child: OutlinedButton(onPressed: () => setState(() { err = null; step--; }), child: const Text('Back'))),
      ],
      if (step == 6) FilledButton(onPressed: () => _submit(s), child: Text(ver!.flagged ? 'Send for review' : 'Post my bill')),
    ]);
  }

  Widget _stage(int i, Verification? v) {
    const names = ['Submitted', 'Auto-checks', 'Biller match', 'Human review', 'Live'];
    final st = ck < 1 ? 0 : (ck < 6 ? 1 : (ck < 7 ? 2 : ((v?.flagged ?? false) ? 3 : 4)));
    final done = i < st || (i == st && ck >= 8 && !(v?.flagged ?? false));
    final bad = i == st && ck >= 8 && (v?.flagged ?? false);
    final skipped = i == 3 && !(v?.flagged ?? false) && ck >= 7;
    return Container(
      margin: const EdgeInsets.all(2),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      decoration: BoxDecoration(color: bad ? kRed : (done ? kGreen : (i == st ? kYellow : Colors.grey.withValues(alpha: .25))), borderRadius: BorderRadius.circular(10)),
      child: Text(names[i], textAlign: TextAlign.center, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, decoration: skipped ? TextDecoration.lineThrough : null, color: (bad || done) ? Colors.white : Colors.black87)),
    );
  }
}

/// Offline drafts: edit, delete or submit. Drafts also sync automatically when you are back online.
class DraftsScreen extends StatelessWidget {
  const DraftsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    return Scaffold(
      appBar: AppBar(title: const Text('📝 Drafts'), actions: [TextButton(onPressed: () { if (s.offline) { context.toast('Still offline. We’ll sync when you’re back online'); } else { s.syncDrafts(); } }, child: const Text('Sync now'))]),
      body: s.drafts.isEmpty
          ? const Center(child: EmptyState(icon: '📝', title: 'No drafts', body: 'When you’re offline, bills you post are saved here.'))
          : ListView(padding: const EdgeInsets.all(16), children: [
              for (final x in s.drafts)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${kCats[x.cat] ?? '🧾'} ${x.biller.isEmpty ? 'No biller yet' : x.biller}', style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text('${x.amount == 0 ? 'No amount' : naira(x.amount)}\n${x.story}'),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(child: OutlinedButton(onPressed: () { s.drafts.remove(x); editingDraft.value = x; s.tabIndex = 1; s.touch(); Navigator.pop(context); }, child: const Text('Edit'))),
                        const SizedBox(width: 8),
                        Expanded(child: FilledButton(onPressed: () {
                          if (s.offline) { context.toast('You’re offline. It will send when you’re back online'); return; }
                          final e = s.gate(x);
                          if (e != null) { context.toast(e); return; }
                          s.createBill(x, 'Offline draft');
                          s.drafts.remove(x);
                          s.syncs++;
                          s.touch();
                        }, child: const Text('Submit'))),
                      ]),
                      TextButton(onPressed: () { s.drafts.remove(x); s.touch(); }, child: const Text('Delete', style: TextStyle(color: kRed))),
                    ]),
                  ),
                ),
            ]),
    );
  }
}
