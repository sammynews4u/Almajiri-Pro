import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:provider/provider.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../models/models.dart';

extension Ctx on BuildContext {
  AppStore get st => read<AppStore>();
  String t(String en) => tr(en, read<AppStore>().lang);
  void toast(String m) {
    ScaffoldMessenger.of(this).showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));
  }
}

Future<T?> showSheet<T>(BuildContext c, WidgetBuilder b) =>
    showModalBottomSheet<T>(context: c, isScrollControlled: true, useSafeArea: true, showDragHandle: true, builder: b);

final FlutterTts _tts = FlutterTts();

/// Read aloud with the device text-to-speech engine. Falls back to a message if unavailable.
Future<void> speak(BuildContext context, String text) async {
  final lang = context.st.lang;
  try {
    await _tts.setLanguage({'yo': 'yo-NG', 'ha': 'ha-NG', 'ig': 'ig-NG'}[lang] ?? 'en-NG');
    await _tts.setSpeechRate(.45);
    await _tts.speak(text);
    if (context.mounted) context.toast('🔊 Reading aloud');
  } catch (_) {
    if (context.mounted) context.toast('Read aloud isn’t available on this device');
  }
}

const billerNotice = 'We pay the biller directly. We never send money to individuals.';

Widget paymentNotice() => infoBox('Mock payment • No real money moves.\n$billerNotice', color: kGreen);

class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 20, this.color});
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) => FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [
        CustomPaint(size: Size(size * 1.3, size * 1.3), painter: _LogoPainter()),
        SizedBox(width: size * .4),
        Text('AlmajiriPro', style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, letterSpacing: -.3, color: color)),
      ]));
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(s.width * .28)), Paint()..color = kGreen);
    final p = Path()
      ..moveTo(s.width * .25, s.height * .53)
      ..lineTo(s.width * .41, s.height * .69)
      ..lineTo(s.width * .75, s.height * .31);
    c.drawPath(p, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = s.width * .106..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
    c.drawCircle(Offset(s.width * .78, s.height * .25), s.width * .1, Paint()..color = kYellow);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.bg, this.fg});
  final String text;
  final Color? bg, fg;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: bg ?? c.outline.withValues(alpha: .15), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg ?? c.onSurface)),
    );
  }
}

class TrustRing extends StatelessWidget {
  const TrustRing(this.score, {super.key, this.size = 32});
  final int score;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          SizedBox(width: size, height: size, child: CircularProgressIndicator(value: score / 100, strokeWidth: 4, color: trustColor(score), backgroundColor: Colors.grey.withValues(alpha: .25))),
          Text('$score', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
        ]),
      );
}

class Bar extends StatelessWidget {
  const Bar(this.value, {super.key, this.color = kGreen});
  final double value;
  final Color color;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(value: value.clamp(0, 1).toDouble(), minHeight: 10, color: color, backgroundColor: Colors.grey.withValues(alpha: .25)),
      );
}

class Section extends StatelessWidget {
  const Section(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 20, 0, 8),
        child: Row(children: [Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))), if (trailing != null) trailing!]),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.body = '', this.action, this.onAction});
  final String icon, title, body;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(icon, style: const TextStyle(fontSize: 52)),
          const SizedBox(height: 8),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          if (body.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(body, textAlign: TextAlign.center)),
          if (action != null) Padding(padding: const EdgeInsets.only(top: 16), child: FilledButton(onPressed: onAction, child: Text(action!))),
        ]),
      );
}

class Countdown extends StatefulWidget {
  const Countdown(this.due, {super.key, this.style});
  final DateTime due;
  final TextStyle? style;
  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Text(countdownText(widget.due), style: widget.style ?? const TextStyle(fontWeight: FontWeight.w700, fontSize: 13));
}

/// Biller callback timeline: Payment sent, Biller processing, Confirmed by biller.
class PaymentTimeline extends StatelessWidget {
  const PaymentTimeline(this.r, {super.key, this.allowRefund = true});
  final Receipt r;
  final bool allowRefund;
  @override
  Widget build(BuildContext context) {
    const steps = ['Payment sent', 'Biller processing', 'Confirmed by biller'];
    final at = {'sent': 0, 'proc': 1, 'conf': 2, 'unconf': 1}[r.conf] ?? 2;
    final bad = r.conf == 'unconf';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < 3; i++)
          Expanded(
            child: Column(children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: (bad && i == 2) ? kRed : (i <= at ? kGreen : Colors.grey.shade400),
                child: Text((bad && i == 2) ? '!' : (i <= at ? '✓' : '${i + 1}'), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 4),
              Text((bad && i == 2) ? 'Not confirmed' : steps[i], textAlign: TextAlign.center, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: (bad && i == 2) ? kRed : (i <= at ? kGreen : Colors.grey))),
            ]),
          ),
      ]),
      const SizedBox(height: 8),
      if (r.conf == 'conf' && r.token != null)
        kv('Confirmation token', r.token!, bold: true),
      if (bad)
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: tint(kRed), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Payment not confirmed. The biller has not confirmed it, so we escalated it to our team.', style: TextStyle(color: kRed, fontWeight: FontWeight.w700)),
            if (r.status == 'Refunded') const Text('Refunded.') else if (r.status == 'Refund in progress') const Text('Refund in progress.') else if (allowRefund)
              TextButton(onPressed: () => context.st.refundRequest(r), child: const Text('Request refund')),
          ]),
        ),
      if (!bad && r.conf != 'conf' && r.conf != 'none') const Text('Waiting for the biller to confirm. This usually takes a few seconds.', style: TextStyle(fontSize: 12)),
    ]);
  }
}

class AppField extends StatelessWidget {
  const AppField(this.c, this.label, {super.key, this.type, this.hint, this.helper, this.maxLength, this.maxLines = 1, this.onChanged, this.enabled = true});
  final TextEditingController c;
  final String label;
  final TextInputType? type;
  final String? hint, helper;
  final int? maxLength;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          TextField(controller: c, keyboardType: type, maxLength: maxLength, maxLines: maxLines, onChanged: onChanged, enabled: enabled, decoration: InputDecoration(hintText: hint, helperText: helper)),
        ]),
      );
}

/// Password field with a Show / Hide eye button.
class PasswordField extends StatefulWidget {
  const PasswordField(this.c, this.label, {super.key, this.hint});
  final TextEditingController c;
  final String label;
  final String? hint;
  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool hide = true;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.label, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          TextField(
            controller: widget.c,
            obscureText: hide,
            decoration: InputDecoration(hintText: widget.hint, suffixIcon: TextButton(onPressed: () => setState(() => hide = !hide), child: Text(hide ? '👁 Show' : '🙈 Hide'))),
          ),
        ]),
      );
}

class DropField extends StatelessWidget {
  const DropField(this.label, this.value, this.items, this.onChanged, {super.key, this.hint = 'Choose one'});
  final String label, value, hint;
  final List<String> items;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: items.contains(value) ? value : null,
            isExpanded: true,
            hint: Text(hint),
            items: [for (final i in items) DropdownMenuItem<String>(value: i, child: Text(i, overflow: TextOverflow.ellipsis))],
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ]),
      );
}

Widget seg(Map<String, String> opts, String value, ValueChanged<String> onChanged) => SegmentedButton<String>(
      segments: [for (final e in opts.entries) ButtonSegment<String>(value: e.key, label: Text(e.value, textAlign: TextAlign.center))],
      selected: {value},
      showSelectedIcon: false,
      onSelectionChanged: (s) => onChanged(s.first),
    );

Widget errBox(String? e) => e == null
    ? const SizedBox.shrink()
    : Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: tint(kRed), borderRadius: BorderRadius.circular(12)),
        child: Text(e, style: const TextStyle(color: kRed, fontWeight: FontWeight.w700)),
      );

Widget infoBox(String text, {Color color = kYellow}) => Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: tint(color, .25), borderRadius: BorderRadius.circular(12)),
      child: Text(text),
    );

Widget kv(String k, String v, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Flexible(child: Text(k, style: const TextStyle(color: Colors.grey))),
        const SizedBox(width: 12),
        Flexible(child: Text(v, textAlign: TextAlign.right, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600))),
      ]),
    );

Widget settingRow(BuildContext context, String icon, String title, VoidCallback onTap, {String? trailing}) => Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Text(icon, style: const TextStyle(fontSize: 22)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        trailing: trailing != null ? Text(trailing) : const Icon(Icons.chevron_right),
        onTap: onTap,
        minVerticalPadding: 12,
      ),
    );
