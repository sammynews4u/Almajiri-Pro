import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../models/models.dart';
import 'share.dart';
import 'circles.dart';
import 'sponsor.dart';
import 'widgets.dart';

/// Discover: emergency-first feed, emergency strip, matched-for-you row, filters and the swipe stack.
class DiscoverScreen extends StatelessWidget {
  const DiscoverScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    if (s.mode != 'sponsor') {
      return Center(child: EmptyState(icon: '🙋', title: 'You’re in Requester mode', body: 'Switch to Sponsor mode to browse and pay bills.', action: 'Switch to Sponsor', onAction: () { s.mode = 'sponsor'; s.touch(); }));
    }
    final feed = s.feed();
    final em = s.emergencies();
    final matched = s.matchedForYou();
    final bod = firstWhereOrNull(s.liveBills, (b) => b.id == '5');
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
      if (!s.simplified) ...[
        _chips(context, s, em.length),
        if (s.filter != 'Emergency' && em.isNotEmpty) _strip(context, '🚨 Emergencies now', em.take(6).toList(), false),
        if (matched.isNotEmpty) _strip(context, '🎯 Matched for you', matched, true),
        _filters(context, s),
        if (bod != null)
          InkWell(
            onTap: () => showSheet<void>(context, (_) => BillInfoSheet(bod)),
            child: Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(gradient: const LinearGradient(colors: [kYellow, Color(0xFFFFE08A)]), borderRadius: BorderRadius.circular(18)),
              child: Row(children: [const Text('⭐', style: TextStyle(fontSize: 24)), const SizedBox(width: 12), Expanded(child: Text('Bill of the Day\n${bod.biller}: ${naira(bod.remaining)} to go', style: const TextStyle(color: Color(0xFF3A2D00), fontWeight: FontWeight.w700))), const Icon(Icons.chevron_right, color: Color(0xFF3A2D00))]),
            ),
          ),
      ],
      const SizedBox(height: 12),
      SwipeStack(
        bills: feed,
        onSponsor: (b) => showSheet<void>(context, (_) => PaySheet(b)),
        onSkip: s.skip,
        onInfo: (b) => showSheet<void>(context, (_) => BillInfoSheet(b)),
      ),
    ]);
  }

  Widget _chips(BuildContext context, AppStore s, int emCount) {
    Widget chip(String key, String label, {bool emergency = false}) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: (emergency && s.filter != key) ? kRed : null)),
            selected: s.filter == key,
            selectedColor: emergency ? kRed.withValues(alpha: .25) : null,
            onSelected: (_) { s.filter = key; s.touch(); },
          ),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        chip('Emergency', '🚨 ${context.t('Emergency')} ($emCount)', emergency: true),
        chip('All', '✨ All'),
        for (final e in kCats.entries) chip(e.key, '${e.value} ${e.key}'),
      ]),
    );
  }

  Widget _strip(BuildContext context, String title, List<Bill> bills, bool matched) {
    final s = context.read<AppStore>();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          Flexible(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800))),
          if (matched) TextButton(onPressed: () => showSheet<void>(context, (_) => const SponsorPrefsSheet()), child: const Text('Edit')),
        ]),
      ),
      SizedBox(
        height: 36 + MediaQuery.textScalerOf(context).scale(matched ? 96 : 80),
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final b in bills)
            Padding(
              padding: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => showSheet<void>(context, (_) => BillInfoSheet(b)),
                child: Container(
                  width: MediaQuery.textScalerOf(context).scale(matched ? 210 : 165),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: matched ? kGreen : kRed, width: 1.5)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (!matched && b.due != null) Countdown(b.due!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: kRed)),
                    Text(b.biller, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${naira(b.remaining)} needed${s.fundFor(b) != null ? ' · 2x Matched' : ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                    if (matched) Text(s.whyMatched(b), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    ]);
  }

  Widget _filters(BuildContext context, AppStore s) => Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('🔍 Search and filters', style: TextStyle(fontWeight: FontWeight.w700)),
          children: [
            TextField(decoration: const InputDecoration(hintText: 'Search billers or stories'), onChanged: (v) { s.query = v; s.touch(); }),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: DropdownButton<String>(isExpanded: true, value: s.stateFilter, items: [for (final x in ['All', 'Lagos', 'FCT Abuja', 'Kano', 'Rivers', 'Oyo', 'Ogun', 'Kaduna']) DropdownMenuItem(value: x, child: Text(x))], onChanged: (v) { s.stateFilter = v ?? 'All'; s.touch(); })),
              const SizedBox(width: 12),
              Expanded(child: DropdownButton<String>(isExpanded: true, value: s.amtFilter, items: [for (final x in ['Any', 'Under ₦10k', '₦10k–50k', 'Over ₦50k']) DropdownMenuItem(value: x, child: Text(x))], onChanged: (v) { s.amtFilter = v ?? 'Any'; s.touch(); })),
            ]),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Urgent only'), value: s.urgentOnly, onChanged: (v) { s.urgentOnly = v; s.touch(); }),
          ],
        ),
      );
}

class BillCard extends StatelessWidget {
  const BillCard(this.b, {super.key});
  final Bill b;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final cs = Theme.of(context).colorScheme;
    final lvl = s.levelOf(b);
    final fund = s.fundFor(b);
    final p = (b.progress * 100).round();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: lvl == 'Emergency' ? kRed : cs.outline.withValues(alpha: .3), width: lvl == 'Emergency' ? 2 : 1),
        boxShadow: s.lowData ? null : [BoxShadow(color: (lvl == 'Emergency' ? kRed : Colors.black).withValues(alpha: .12), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Pill('${kCats[b.cat]} ${b.cat}'),
          TrustRing(b.trust),
          Text('✔ Tier ${b.tier} verified', style: const TextStyle(color: kGreen, fontWeight: FontWeight.w700, fontSize: 12)),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (lvl != 'Normal') Pill(lvl == 'Emergency' ? '🚨 EMERGENCY' : '⏰ URGENT', bg: lvl == 'Emergency' ? kRed : const Color(0xFFE6A700), fg: lvl == 'Emergency' ? Colors.white : const Color(0xFF2B2000)),
          if (b.due != null) Countdown(b.due!),
          if (b.reason.isNotEmpty) Pill(b.reason),
          if (b.vouchBy != null) Pill('🤝 Vouched by ${b.vouchBy}', bg: tint(kGreen), fg: kGreen),
          if (fund != null) const Pill('2x Matched', bg: kYellow, fg: Color(0xFF3A2D00)),
          if (b.source != null) Pill('via ${b.source}'),
        ]),
        const SizedBox(height: 8),
        Text.rich(TextSpan(children: [TextSpan(text: naira(b.remaining), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)), const TextSpan(text: '  still needed', style: TextStyle(color: Colors.grey))])),
        const SizedBox(height: 4),
        Bar(b.progress),
        const SizedBox(height: 4),
        Text('${naira(b.got)} funded of ${naira(b.need)} ($p%)', style: const TextStyle(color: Colors.grey, fontSize: 13)),
        const SizedBox(height: 8),
        Text('“${b.story}”', maxLines: 5, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17)),
        const Divider(),
        Text.rich(TextSpan(children: [TextSpan(text: '${context.t('Paid directly to')} ', style: const TextStyle(color: Colors.grey, fontSize: 13)), TextSpan(text: b.biller, style: const TextStyle(fontWeight: FontWeight.w800))])),
        Text('Posted anonymously${b.contributors > 0 ? ' · 👥 ${b.contributors} chipped in' : ''}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
        if (b.id != '0')
          Row(children: [
            Expanded(child: TextButton(onPressed: () => speak(context, '${lvl == 'Normal' ? '' : '$lvl. '}${b.cat} bill. ${b.biller}. ${b.remaining} naira still needed. ${b.story}. Paid directly to the biller.'), child: const Text('🔊 Listen'))),
            Expanded(child: TextButton(onPressed: () => showSheet<void>(context, (_) => ReportSheet(b)), child: const Text('⚑ Report'))),
          ]),
      ]),
    );
  }
}

/// Drag right to sponsor, left to skip. Buttons do the same. The top card stays after a right swipe
/// until the payment succeeds, like the web prototype.
class SwipeStack extends StatefulWidget {
  const SwipeStack({super.key, required this.bills, required this.onSponsor, required this.onSkip, required this.onInfo});
  final List<Bill> bills;
  final void Function(Bill) onSponsor, onSkip, onInfo;
  @override
  State<SwipeStack> createState() => _SwipeStackState();
}

class _SwipeStackState extends State<SwipeStack> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  double _dx = 0, _from = 0, _to = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 280))
      ..addListener(() => setState(() => _dx = _from + (_to - _from) * Curves.easeOut.transform(_c.value)));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _swipe(int dir, double w) async {
    if (_busy || widget.bills.isEmpty) return;
    _busy = true;
    _from = _dx;
    _to = dir * w * 1.3;
    await _c.forward(from: 0);
    final b = widget.bills.first;
    if (!mounted) return;
    setState(() { _dx = 0; _busy = false; });
    if (dir > 0) { widget.onSponsor(b); } else { widget.onSkip(b); }
  }

  void _end(double w) {
    if (_dx.abs() > 100) {
      _swipe(_dx > 0 ? 1 : -1, w);
    } else {
      _from = _dx;
      _to = 0;
      _c.forward(from: 0);
    }
  }

  Widget _stamp(String t, Color c, double o, double angle) =>
      Opacity(opacity: o.clamp(0, 1).toDouble(), child: Transform.rotate(angle: angle, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10), decoration: BoxDecoration(border: Border.all(color: c, width: 4), borderRadius: BorderRadius.circular(10)), child: Text(t, style: TextStyle(color: c, fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 2)))));

  @override
  Widget build(BuildContext context) {
    final list = widget.bills;
    final s = context.read<AppStore>();
    if (list.isEmpty) {
      return EmptyState(icon: '🎉', title: context.t('You’re all caught up'), body: 'No more bills here right now. Check back soon or try another category.', action: 'Review skipped bills', onAction: () { s.skipped.clear(); s.filter = 'All'; s.touch(); });
    }
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final n = min(3, list.length);
      return Column(children: [
        Stack(clipBehavior: Clip.none, children: [
          for (var i = n - 1; i > 0; i--)
            Positioned.fill(
              child: Transform.translate(
                offset: Offset(0, 8.0 * i),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8.0 * i),
                  child: DecoratedBox(decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(26),
                  )),
                ),
              ),
            ),
          GestureDetector(
            onHorizontalDragUpdate: (d) => setState(() => _dx += d.delta.dx),
            onHorizontalDragEnd: (_) => _end(w),
            child: Transform.translate(
              offset: Offset(_dx, 0),
              child: Transform.rotate(
                angle: _dx / 900,
                child: Stack(children: [
                  BillCard(list.first),
                  Positioned(top: 20, left: 16, child: _stamp('PAY', kGreen, _dx / 100, -.25)),
                  Positioned(top: 20, right: 16, child: _stamp('SKIP', kRed, -_dx / 100, .25)),
                ]),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton.filledTonal(iconSize: 30, tooltip: 'Skip', onPressed: () => _swipe(-1, w), icon: const Text('✕', style: TextStyle(fontSize: 24))),
          const SizedBox(width: 18),
          IconButton.outlined(tooltip: 'Info', onPressed: () => widget.onInfo(list[0]), icon: const Text('ℹ️', style: TextStyle(fontSize: 20))),
          const SizedBox(width: 18),
          IconButton.filled(iconSize: 36, style: IconButton.styleFrom(backgroundColor: kGreen, minimumSize: const Size(72, 72)), tooltip: 'Sponsor', onPressed: () => _swipe(1, w), icon: const Text('💚', style: TextStyle(fontSize: 30))),
        ]),
      ]);
    });
  }
}

class BillInfoSheet extends StatelessWidget {
  const BillInfoSheet(this.b, {super.key});
  final Bill b;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${kCats[b.cat]} ${b.cat} bill', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
            kv('Biller', b.biller, bold: true), kv('Reference', b.refMask), kv('Still needed', naira(b.remaining), bold: true),
            kv('Level', s.levelOf(b)), if (b.due != null) kv('Deadline', countdownText(b.due!)),
            kv('Verification', '✔ Tier ${b.tier}, Trust ${b.trust}'), if (b.vouchBy != null) kv('Vouched by', b.vouchBy!),
          ]))),
          const SizedBox(height: 8),
          paymentNotice(),
          FilledButton(onPressed: () { Navigator.pop(context); showSheet<void>(context, (_) => PaySheet(b)); }, child: Text(context.t('Sponsor this bill'))),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () => shareText(context, 'A ${naira(b.remaining)} ${b.cat} bill still needs help on AlmajiriPro. Paid directly to the biller: https://almajiripro.app/b/${b.id}'), child: const Text('🔗 Share link')),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () { Navigator.pop(context); showSheet<void>(context, (_) => ImpactCardSheet(text: 'A ${naira(b.remaining)} ${b.cat} bill still needs help on AlmajiriPro. Join me 💚')); }, child: Text('📣 ${context.t('Share impact')}')),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () => speak(context, '${b.cat} bill. ${b.biller}. ${b.remaining} naira still needed. ${b.story}'), child: Text('🔊 ${context.t('Read aloud')}')),
        ]),
      ),
    );
  }
}

class ReportSheet extends StatelessWidget {
  const ReportSheet(this.b, {super.key});
  final Bill b;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Report this bill', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          Text('Bills pause automatically after ${context.st.rules.pause} reports.'),
          const SizedBox(height: 10),
          for (final r in const ['Fake bill', 'Wrong amount', 'Duplicate', 'Scam story', 'Other'])
            Padding(padding: const EdgeInsets.only(bottom: 8), child: OutlinedButton(onPressed: () { Navigator.pop(context); context.st.reportBill(b, r); }, child: Text(r))),
        ]),
      );
}

class PaySheet extends StatefulWidget {
  const PaySheet(this.b, {super.key});
  final Bill b;
  @override
  State<PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends State<PaySheet> {
  String mode = 'full';
  String? circleId;
  bool submitting = false;
  late final paymentKey = context.st.newCircleKey();

  @override
  void dispose() {
    custom.dispose();
    super.dispose();
  }
  bool tip = false, fail = false, never = false;
  final custom = TextEditingController();

  int get amount {
    final r = widget.b.remaining;
    if (mode == 'full') return r;
    if (mode == 'half') return (r / 2).ceil();
    final v = parseBudget(custom.text);
    if (circleId != null) return v;
    return v.clamp(0, r).toInt();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final b = widget.b;
    final q = s.quote(b, amount, tip);
    final fund = s.fundFor(b);
    final selected = circleId;
    final m = selected == null ? s.matchAmount(b, amount) : 0;
    final error = selected == null ? null : s.circleCheck(selected, b.id, amount, tip);
    final groups = s.circles.where((c) => s.canSpendCircle(c.id)).toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, 18 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${kCats[b.cat]} ${b.contributors > 0 ? 'Chip in' : context.t('Sponsor this bill')}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          paymentNotice(),
          Text('${b.biller} needs ${naira(b.remaining)}'),
          if (groups.isNotEmpty || selected != null) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey(selected),
              isExpanded: true,
              decoration: InputDecoration(labelText: context.t('Pay with')),
              initialValue: selected ?? '',
              items: [
                DropdownMenuItem(value: '', child: Text(context.t('Personal'))),
                for (final c in groups) DropdownMenuItem(value: c.id, child: Text(c.name, overflow: TextOverflow.ellipsis)),
                if (selected != null && !s.canSpendCircle(selected))
                  DropdownMenuItem(value: selected, enabled: false, child: const Text('Circle unavailable')),
              ],
              onChanged: (v) => setState(() => circleId = v == '' ? null : v),
            ),
            if (selected != null && s.circle(selected) != null)
              Text('${context.t("Available")} ${naira(s.circle(selected)!.available)} · Personal matches excluded'),
          ],
          const SizedBox(height: 10),
          seg({'full': 'Full ${naira(b.remaining)}', 'half': 'Half ${naira((b.remaining / 2).ceil())}', 'custom': 'Custom'}, mode, (v) => setState(() => mode = v)),
          if (mode == 'custom') AppField(custom, 'Amount in ₦ (up to ${b.remaining})', type: TextInputType.number, onChanged: (_) => setState(() {})),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: Text('💛 Add a ${naira(kTip)} tip'), subtitle: const Text('Helps keep AlmajiriPro running'), value: tip, onChanged: (v) => setState(() => tip = v)),
          kv('Biller receives', naira(amount), bold: true),
          if (m > 0) kv('${fund!.company} matches (2x)', '+${naira(m)}', bold: true),
          kv('Service fee (2%)', naira(q.fee)),
          if (tip) kv('Tip', naira(q.tip)),
          const Divider(),
          kv('Total', naira(q.total), bold: true),
          CheckboxListTile(contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, title: const Text('Demo: simulate a failed payment', style: TextStyle(fontSize: 13)), value: fail, onChanged: (v) => setState(() => fail = v ?? false)),
          CheckboxListTile(contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, title: const Text('Demo: biller never confirms', style: TextStyle(fontSize: 13)), value: never, onChanged: (v) => setState(() => never = v ?? false)),
          if (error != null) Semantics(liveRegion: true, child: Text(error)),
          FilledButton(
            onPressed: submitting || error != null || amount < 100
                ? null
                : () {
                    if (submitting) return;
                    final nav = Navigator.of(context);
                    submitting = true;
                    if (selected != null) {
                      try {
                        s.sponsorWithCircle(selected, b.id, amount, key: paymentKey, tip: tip,
                            simulateFail: fail, neverConfirm: never);
                        nav.pop();
                        nav.push(MaterialPageRoute<void>(builder: (_) => CircleDetail(selected)));
                      } on CircleError catch (e) {
                        submitting = false;
                        context.toast(e.message);
                      }
                      return;
                    }
                    final r = s.pay(b, amount, tip: tip, simulateFail: fail, neverConfirm: never);
                    nav.pop();
                    if (r != null) nav.push(MaterialPageRoute<void>(builder: (_) => SuccessScreen(r)));
                  },
            child: Text('Pay ${naira(q.total)} to ${b.biller}'),
          ),
        ]),
      ),
    );
  }
}

class SuccessScreen extends StatelessWidget {
  const SuccessScreen(this.r, {super.key});
  final Receipt r;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final failed = r.conf == 'none';
    return Scaffold(
      body: Stack(children: [
        if (!failed && !s.lowData && !s.reduceMotion) const Positioned.fill(child: IgnorePointer(child: _Confetti())),
        SafeArea(
          child: ListView(padding: const EdgeInsets.all(20), children: [
            Center(child: CircleAvatar(radius: 36, backgroundColor: failed ? kRed : kGreen, child: Text(failed ? '!' : '✓', style: const TextStyle(color: Colors.white, fontSize: 38)))),
            const SizedBox(height: 8),
            Text(failed ? 'Payment failed' : 'Payment sent', textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            Text(failed ? 'Refund in progress. Nothing was sent to the biller.' : '${context.t('Paid directly to')} ${r.biller}', textAlign: TextAlign.center),
            ReceiptCard(r),
            const SizedBox(height: 8),
            if (!failed) FilledButton(onPressed: () => showSheet<void>(context, (_) => ImpactCardSheet(text: 'I just helped clear a ${naira(r.amt)} ${r.cat} bill on AlmajiriPro 💚')), child: Text('📣 ${context.t('Share impact')}')),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Keep swiping')),
            TextButton(onPressed: () { s.tabIndex = 2; s.touch(); Navigator.pop(context); }, child: const Text('See my impact')),
          ]),
        ),
      ]),
    );
  }
}

class ReceiptCard extends StatelessWidget {
  const ReceiptCard(this.r, {super.key});
  final Receipt r;
  @override
  Widget build(BuildContext context) {
    context.watch<AppStore>(); // rebuild as the biller confirmation timeline advances
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          paymentNotice(),
          kv('Receipt', r.id, bold: true),
          kv('Date', '${r.date.day}/${r.date.month}/${r.date.year}'),
          kv('Biller', r.biller, bold: true),
          kv('Category', '${kCats[r.cat]} ${r.cat}'),
          kv('Paid to biller', naira(r.amt), bold: true),
          kv('Service fee', naira(r.fee)),
          if (r.tip > 0) kv('Tip', naira(r.tip)),
          if (r.matched > 0) kv('Matched by ${r.matchedBy}', '+${naira(r.matched)}', bold: true),
          const Divider(),
          kv('Total', naira(r.total), bold: true),
          const SizedBox(height: 8),
          if (r.conf != 'none') PaymentTimeline(r),
          const SizedBox(height: 8),
          Text(r.conf == 'none' || r.status == 'Refunded' ? '↩ Nothing was sent to the biller. Your money is returned in full.' : '✅ Paid directly to ${r.biller}', style: const TextStyle(fontSize: 12)),
        ]),
      ),
    );
  }
}

class _Confetti extends StatefulWidget {
  const _Confetti();
  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 3))..forward();
  final Random rng = Random();
  late final List<List<double>> p = List.generate(36, (_) => [rng.nextDouble(), rng.nextDouble() * .4, .6 + rng.nextDouble() * .6, rng.nextDouble() * 6.28]);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: c, builder: (_, __) => CustomPaint(painter: _ConfettiPainter(c.value, p)));
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t, this.p);
  final double t;
  final List<List<double>> p;
  static const colors = [kGreen, kYellow, Color(0xFF5DD28F), kOrange, Color(0xFF7AA7FF)];
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < p.length; i++) {
      final y = (p[i][1] + t * p[i][2]) * size.height * 1.2 - 20;
      canvas.save();
      canvas.translate(p[i][0] * size.width, y);
      canvas.rotate(p[i][3] + t * 8);
      canvas.drawRect(const Rect.fromLTWH(0, 0, 9, 15), Paint()..color = colors[i % colors.length]);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
}
