import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../models/models.dart';
import 'accessibility.dart';
import 'admin.dart';
import 'billers.dart';
import 'channels_ui.dart';
import 'circles.dart';
import 'notifications.dart';
import 'post_bill.dart';
import 'share.dart';
import 'sponsor.dart';
import 'widgets.dart';

/// Profile: account, mode, verification tier, my bills (requester dashboard) and settings.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _go(BuildContext c, Widget w) => Navigator.push(c, MaterialPageRoute<void>(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final a = s.me;
    final mine = s.myBills;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        CircleAvatar(radius: 28, backgroundColor: kGreen, child: Text(a.initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)), Text([a.phone, a.email].where((x) => x.isNotEmpty).join(' · '), style: const TextStyle(color: Colors.grey))])),
      ]),
      const SizedBox(height: 12),
      seg(const {'sponsor': '💚 Sponsor mode', 'requester': '🙋 Requester mode'}, s.mode, (v) { s.mode = v; s.touch(); }),
      const SizedBox(height: 12),
      Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text('Tier ${a.tier}: ${const ['', 'Phone verified', 'ID and selfie verified', 'BVN/NIN verified'][a.tier.clamp(1, 3).toInt()]}', style: const TextStyle(fontWeight: FontWeight.w800))), Text('${naira(s.rules.tierLimit(a.tier))} limit')]),
        const SizedBox(height: 6),
        Bar(a.tier / 3),
        if (a.tier < 3) Padding(padding: const EdgeInsets.only(top: 8), child: OutlinedButton(onPressed: () => showSheet<void>(context, (_) => const TierSheet()), child: const Text('Upgrade tier'))),
      ]))),
      settingRow(context, '👥', context.t('Sponsor Circles'), () => _go(context, const CirclesScreen())),
      Section('My Bills', trailing: Text('${s.activeMine().length} of ${s.rules.maxBills} active', style: const TextStyle(fontSize: 13))),
      if (mine.isEmpty) const EmptyState(icon: '🧾', title: 'No bills yet', body: 'Post one from the Post a Bill tab.'),
      for (final b in mine) MyBillCard(b),
      const Section('Settings'),
      settingRow(context, '🔔', context.t('Notifications'), () => _go(context, const NotificationsScreen()), trailing: s.unread > 0 ? '${s.unread} new' : null),
      settingRow(context, '⚙️', 'Notification preferences', () => _go(context, const NotifPrefsScreen())),
      settingRow(context, '📖', 'Biller directory', () => _go(context, const BillerDirectoryScreen())),
      settingRow(context, '🎁', 'Invite friends', () => _go(context, const ReferralScreen())),
      settingRow(context, '♿', '${context.t('Accessibility')} and ${context.t('Language').toLowerCase()}', () => showSheet<void>(context, (_) => const AccessibilitySheet())),
      settingRow(context, '💬', 'WhatsApp bot (simulator)', () => _go(context, const WhatsAppScreen())),
      settingRow(context, '📟', 'USSD simulator', () => _go(context, const UssdScreen())),
      settingRow(context, '🏛️', 'Community partner (demo)', () => _go(context, const PartnerScreen())),
      settingRow(context, '🎯', 'Sponsor preferences', () => showSheet<void>(context, (_) => const SponsorPrefsSheet())),
      settingRow(context, '🗓️', 'Scheduled sponsoring', () => _go(context, const ScheduledScreen())),
      settingRow(context, '🏢', 'Corporate matching (demo)', () => _go(context, const CsrScreen())),
      settingRow(context, '📝', 'Drafts', () => _go(context, const DraftsScreen()), trailing: s.drafts.isEmpty ? null : '${s.drafts.length}'),
      Card(margin: const EdgeInsets.only(bottom: 8), child: SwitchListTile(secondary: const Text('📴', style: TextStyle(fontSize: 22)), title: const Text('Simulate offline', style: TextStyle(fontWeight: FontWeight.w700)), value: s.offlineSim, onChanged: (v) { s.offlineSim = v; s.touch(); if (!v) s.syncDrafts(); })),
      Card(margin: const EdgeInsets.only(bottom: 8), child: SwitchListTile(secondary: const Text('🌙', style: TextStyle(fontSize: 22)), title: const Text('Dark mode', style: TextStyle(fontWeight: FontWeight.w700)), value: s.themeMode == ThemeMode.dark, onChanged: (v) { s.themeMode = v ? ThemeMode.dark : ThemeMode.light; s.touch(); })),
      settingRow(context, '🛡️', 'Stay safe', () => showSheet<void>(context, (_) => const StaySafeSheet())),
      settingRow(context, '🔒', 'Privacy', () => context.toast('Privacy controls coming soon')),
      settingRow(context, '❓', 'Help', () => context.toast('Help centre coming soon')),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: () => _go(context, const AdminScreen()), child: const Text('🛡️ Switch to Admin (demo)')),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: () => showDialog<void>(context: context, builder: (c) => AlertDialog(title: const Text('Reset demo data?'), content: const Text('This clears everything you changed and signs you out.'), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')), TextButton(onPressed: () { Navigator.pop(c); Navigator.of(context).popUntil((r) => r.isFirst); s.resetAll(); }, child: const Text('Reset'))])),
        child: const Text('↺ Reset demo data'),
      ),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: () { Navigator.of(context).popUntil((r) => r.isFirst); s.signOut(); }, child: const Text('Sign out')),
    ]);
  }
}

class TierSheet extends StatelessWidget {
  const TierSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final t = s.me.tier;
    const names = ['', 'Phone verified', 'ID and selfie verified', 'BVN/NIN verified'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Verification tiers', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        for (var i = 1; i <= 3; i++)
          ListTile(
            leading: Text(i <= t ? '✅' : '🔒', style: const TextStyle(fontSize: 22)),
            title: Text('Tier $i: ${names[i]}', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('Bill limit ${naira(s.rules.tierLimit(i))}'),
            trailing: i == t + 1 ? FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(90, 40)), onPressed: () { s.me.tier++; s.me.trust = (s.me.trust + 5).clamp(0, 100).toInt(); s.push('You’re now Tier ${s.me.tier}', kind: 'sys'); s.log('User upgraded to Tier ${s.me.tier}'); s.touch(); Navigator.pop(context); }, child: const Text('Verify')) : null,
          ),
      ]),
    );
  }
}

class StaySafeSheet extends StatelessWidget {
  const StaySafeSheet({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('🛡️ Stay safe', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          for (final t in const ['Pay only through AlmajiriPro. Never send money to a person.', 'Money goes straight to the biller. Check the biller name first.', 'Check the Trust Score and Tier badge on every card.', 'Never share your OTP, PIN or BVN with anyone.', 'Report anything that feels off with ⚑ Report.'])
            ListTile(dense: true, leading: const Icon(Icons.check_circle, color: kGreen), title: Text(t)),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Got it')),
        ]),
      );
}

/// A requester's bill with status timeline, latest payment confirmation, edit, withdraw, thank-you and private link.
class MyBillCard extends StatelessWidget {
  const MyBillCard(this.b, {super.key});
  final Bill b;
  static const tl = ['Submitted', 'Verified', 'Live', 'Partly funded', 'Funded', 'Paid to biller'];

  int get k {
    if (['Rejected', 'Withdrawn'].contains(b.status)) return -1;
    if (['Needs Review', 'Info Requested'].contains(b.status)) return 0;
    if (b.funded) return 5;
    if (b.got > 0) return 3;
    return 2;
  }

  String get label => b.paused ? 'Paused' : (b.status == 'Live' ? (b.funded ? 'Funded' : 'Live') : b.status);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final pay = s.latestPaymentFor(b);
    final open = !b.funded && k >= 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text('${kCats[b.cat]} ${b.biller}', style: const TextStyle(fontWeight: FontWeight.w800))), Pill(label, bg: label == 'Live' || label == 'Funded' ? kGreen : (['Rejected', 'Withdrawn', 'Paused'].contains(label) ? tint(kRed) : tint(kOrange, .3)), fg: label == 'Live' || label == 'Funded' ? Colors.white : null)]),
          Text('${naira(b.got)} of ${naira(b.need)}${b.source != null ? ' · via ${b.source}' : ''}${b.vouchBy != null ? ' · 🤝 ${b.vouchBy}' : ''} · trust ${b.trust}', style: const TextStyle(color: Colors.grey, fontSize: 13)),
          const SizedBox(height: 8),
          Row(children: [for (var i = 0; i < 6; i++) Expanded(child: Container(margin: const EdgeInsets.all(2), height: 6, decoration: BoxDecoration(color: i <= k ? kGreen : Colors.grey.shade400, borderRadius: BorderRadius.circular(4))))]),
          Text(k < 0 ? label : tl[k], style: const TextStyle(fontSize: 12, color: Colors.grey)),
          if (b.status == 'Info Requested') errBox('An admin asked for more information. Edit your story and amount, then wait for review.'),
          if (pay != null) Padding(padding: const EdgeInsets.only(top: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Latest payment: ${naira(pay.amt)} from a sponsor', style: const TextStyle(fontSize: 12, color: Colors.grey)), PaymentTimeline(pay, allowRefund: false)])),
          Wrap(spacing: 8, children: [
            if (open && b.got == 0) TextButton(onPressed: () => _edit(context, s), child: const Text('Edit')),
            if (open) TextButton(onPressed: () { b.status = 'Withdrawn'; s.log('Requester withdrew bill ${b.biller}'); s.touch(); }, child: const Text('Withdraw', style: TextStyle(color: kRed))),
            if (open) TextButton(onPressed: () => _private(context), child: const Text('🔒 Share privately')),
            if (b.funded) TextButton(onPressed: () => _thank(context, s), child: const Text('Send thank-you')),
          ]),
        ]),
      ),
    );
  }

  void _edit(BuildContext context, AppStore s) {
    final amt = TextEditingController(text: '${b.need}'), story = TextEditingController(text: b.story);
    showDialog<void>(context: context, builder: (c) => AlertDialog(
      title: const Text('Edit bill'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [AppField(amt, 'Amount (₦)', type: TextInputType.number), AppField(story, 'Story', maxLength: 150, maxLines: 3)]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        TextButton(onPressed: () {
          final a = int.tryParse(amt.text) ?? 0;
          if (a < 500 || a > s.rules.tierLimit(s.me.tier)) { context.toast('Amount must be at least ₦500 and within your tier limit'); return; }
          b.need = a; b.story = story.text; s.touch(); Navigator.pop(c);
        }, child: const Text('Save changes')),
      ],
    ));
  }

  void _thank(BuildContext context, AppStore s) {
    final t = TextEditingController();
    showDialog<void>(context: context, builder: (c) => AlertDialog(
      title: const Text('Thank your sponsors'),
      content: AppField(t, 'Sent anonymously', maxLength: 150, maxLines: 3, hint: 'Thank you for helping me clear this bill.'),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')), TextButton(onPressed: () { if (t.text.trim().isEmpty) return; s.stories.insert(0, Story(t.text.trim(), 'Requester, anonymous')); s.touch(); Navigator.pop(c); context.toast('Thank-you sent 💚'); }, child: const Text('Send thank-you'))],
    ));
  }

  void _private(BuildContext context) {
    final link = 'https://almajiripro.app/p/${rid(10).toLowerCase()}';
    final text = 'Please help with this ${b.cat} bill on AlmajiriPro (private link): $link';
    showSheet<void>(context, (_) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('🔒 Private link', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const Text('Only people with this link can see your bill. Your name stays hidden, and sponsors pay the biller directly.'),
        const SizedBox(height: 8),
        SelectableText(link, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        ShareButtons(text),
      ]),
    ));
  }
}
