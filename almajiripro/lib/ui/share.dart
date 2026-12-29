import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/util.dart';
import '../data/store.dart';
import 'widgets.dart';

/// Opens the system share sheet. Falls back to copying the text.
Future<void> shareText(BuildContext context, String text) async {
  try {
    await Share.share(text);
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) context.toast('Copied. Paste it to share');
  }
}

/// Opens WhatsApp, X or SMS with the text. Instagram has no web share intent, so the text is copied.
Future<void> openChannel(BuildContext context, String ch, String text) async {
  final enc = Uri.encodeComponent(text);
  final url = {'wa': 'https://wa.me/?text=$enc', 'x': 'https://twitter.com/intent/tweet?text=$enc', 'sms': 'sms:?&body=$enc'}[ch];
  try {
    if (url == null) throw Exception('copy only');
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok) throw Exception('cannot launch');
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) context.toast(ch == 'ig' ? 'Text copied. Open Instagram and paste it' : 'Copied. Paste it to share');
  }
}

class ShareButtons extends StatelessWidget {
  const ShareButtons(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    Widget b(String ch, String label) => Expanded(child: Padding(padding: const EdgeInsets.all(4), child: OutlinedButton(onPressed: () => openChannel(context, ch, text), child: Text(label, style: const TextStyle(fontSize: 14)))));
    return Column(children: [
      Row(children: [b('wa', '🟢 WhatsApp'), b('x', '𝕏 X')]),
      Row(children: [b('ig', '📸 Instagram'), b('sms', '💬 SMS')]),
    ]);
  }
}

/// Shareable impact card. Requester details are never shown. The card can be shared as a PNG image.
class ImpactCardSheet extends StatefulWidget {
  const ImpactCardSheet({super.key, required this.text});
  final String text;
  @override
  State<ImpactCardSheet> createState() => _ImpactCardState();
}

class _ImpactCardState extends State<ImpactCardSheet> {
  int theme = 0;
  final GlobalKey boundary = GlobalKey();
  static const List<List<Color>> themes = [
    [kGreen, Color(0xFF075C33), Colors.white],
    [kYellow, Color(0xFFFF7A59), Color(0xFF2B1D00)],
    [Color(0xFF0B130E), Color(0xFF1E4D33), Colors.white],
    [Colors.white, Color(0xFFD8F0E3), Color(0xFF12231A)],
  ];
  static const names = ['Green', 'Sunrise', 'Night', 'Light'];

  Future<void> _image(String text) async {
    try {
      final b = boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      await Share.shareXFiles([XFile.fromData(data!.buffer.asUint8List(), mimeType: 'image/png', name: 'almajiripro-impact.png')], text: text);
    } catch (_) {
      if (mounted) context.toast('Couldn’t make the image on this device');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final t = themes[theme];
    final link = s.referralLink;
    final text = '${widget.text} $link';
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Share your impact', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          RepaintBoundary(
            key: boundary,
            child: AspectRatio(
              aspectRatio: 1,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [t[0], t[1]])),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Wordmark(size: 18, color: t[2]),
                  Text(widget.text, style: TextStyle(fontSize: 24, height: 1.2, fontWeight: FontWeight.w800, color: t[2])),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Pay a bill. Change someone’s day.', style: TextStyle(color: t[2])),
                    Text(link.replaceFirst('https://', ''), style: TextStyle(fontWeight: FontWeight.w800, color: t[2])),
                    Text('🔒 Requester details are always hidden.', style: TextStyle(fontSize: 12, color: t[2])),
                  ]),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < themes.length; i++)
              Padding(
                padding: const EdgeInsets.all(6),
                child: InkWell(
                  onTap: () => setState(() => theme = i),
                  customBorder: const CircleBorder(),
                  child: Semantics(
                    label: '${names[i]} theme',
                    child: Container(width: 48, height: 48, decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [themes[i][0], themes[i][1]]), border: Border.all(color: theme == i ? Theme.of(context).colorScheme.onSurface : Colors.transparent, width: 3))),
                  ),
                ),
              ),
          ]),
          ShareButtons(text),
          const SizedBox(height: 8),
          FilledButton(onPressed: () => _image(text), child: const Text('⬇️ Download as image')),
          const Padding(padding: EdgeInsets.only(top: 8), child: Text('🔒 Requester names and details are never shown on shared cards.', style: TextStyle(fontSize: 12))),
        ]),
      ),
    );
  }
}

/// Referral program: code, link, share buttons, tracker, badge rewards (no cash) and self-referral block.
class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key});
  @override
  State<ReferralScreen> createState() => _ReferralState();
}

class _ReferralState extends State<ReferralScreen> {
  final code = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final f = s.friends;
    final done = s.referralDone;
    final su = f.where((x) => x.status != 'invited').length;
    final next = firstWhereOrNull(AppStore.referralBadges, (b) => done < (b[2] as int));
    final text = 'I use AlmajiriPro to pay a stranger’s bill, straight to the biller. Join me: ${s.referralLink}';
    return Scaffold(
      appBar: AppBar(title: const Text('🎁 Invite friends')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Your referral code', style: TextStyle(color: Colors.grey)),
          Text(s.referralCode, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          Text(s.referralLink),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () { Clipboard.setData(ClipboardData(text: s.referralCode)); context.toast('Code copied'); }, child: const Text('Copy code'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton(onPressed: () { Clipboard.setData(ClipboardData(text: s.referralLink)); context.toast('Link copied'); }, child: const Text('Copy link'))),
          ]),
        ]))),
        ShareButtons(text),
        const Section('Your tracker'),
        Row(children: [for (final e in [['Invited', f.length], ['Signed up', su], ['First bill sponsored', done]]) Expanded(child: Card(child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [Text('${e[1]}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)), Text('${e[0]}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12))]))))]),
        for (final x in f) ListTile(title: Text(x.name, style: const TextStyle(fontWeight: FontWeight.w700)), trailing: Pill(x.status == 'done' ? 'First bill sponsored ✅' : (x.status == 'pending' ? 'Pending until first verified action' : 'Invited'), bg: x.status == 'done' ? kGreen : null, fg: x.status == 'done' ? Colors.white : null)),
        OutlinedButton(onPressed: s.simulateFriend, child: const Text('🧪 Simulate a friend’s progress (demo)')),
        const Section('Rewards'),
        Row(children: [for (final b in AppStore.referralBadges) Expanded(child: Opacity(opacity: done >= (b[2] as int) ? 1 : .4, child: Card(child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [Text('${b[0]}', style: const TextStyle(fontSize: 30)), Text('${b[1]}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)), Text('${b[2]} friend${(b[2] as int) > 1 ? 's' : ''}', style: const TextStyle(fontSize: 11))])))))]),
        if (next != null) ...[Text('Next: ${next[1]}  (${(next[2] as int) - done} to go)', style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 4), Bar(done / (next[2] as int))] else const Text('You’re an Ambassador 🌟', style: TextStyle(fontWeight: FontWeight.w800)),
        const Padding(padding: EdgeInsets.only(top: 6), child: Text('Rewards are badges and recognition only. No cash, so nobody gains from fake signups.', style: TextStyle(fontSize: 12))),
        const Section('Have a friend’s code?'),
        AppField(code, 'Friend’s code', hint: 'e.g. AP-TUNDE-1234'),
        const SizedBox(height: 8),
        FilledButton(onPressed: () => context.toast(s.applyCode(code.text)), child: const Text('Apply code')),
        const Padding(padding: EdgeInsets.only(top: 6), child: Text('Self-referrals are blocked. A referral counts after your friend’s first verified action.', style: TextStyle(fontSize: 12))),
      ]),
    );
  }
}
