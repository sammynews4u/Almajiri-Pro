import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import '../data/channels.dart';
import '../data/store.dart';
import 'widgets.dart';

/// WhatsApp bot simulator screen. Real WhatsApp needs the WhatsApp Business API.
class WhatsAppScreen extends StatelessWidget {
  const WhatsAppScreen({super.key});
  @override
  Widget build(BuildContext context) =>
      ChangeNotifierProvider<WhatsAppBot>(create: (c) => WhatsAppBot(c.read<AppStore>()), child: const _WaBody());
}

class _WaBody extends StatefulWidget {
  const _WaBody();
  @override
  State<_WaBody> createState() => _WaBodyState();
}

class _WaBodyState extends State<_WaBody> {
  final input = TextEditingController();
  final scroll = ScrollController();

  void _send(String t) {
    context.read<WhatsAppBot>().send(t);
    input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final bot = context.watch<WhatsAppBot>();
    final s = context.watch<AppStore>();
    final last = bot.log.isEmpty ? null : bot.log.last;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
    });
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF075E54),
        foregroundColor: Colors.white,
        titleSpacing: 0,
        title: Row(children: [
          const CircleAvatar(backgroundColor: Color(0xFF25D366), child: Text('A', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('AlmajiriPro', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)), Text(bot.typing ? 'typing…' : 'online', style: const TextStyle(fontSize: 12))])),
        ]),
        actions: [
          Theme(
            data: Theme.of(context).copyWith(canvasColor: const Color(0xFF128C7E)),
            child: DropdownButton<String>(
              value: s.lang,
              underline: const SizedBox.shrink(),
              iconEnabledColor: Colors.white,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              items: [for (final e in kLangNames.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (v) { if (v != null) bot.setLanguage(v); },
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ListView(controller: scroll, padding: const EdgeInsets.all(10), children: [
            Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: tint(kYellow, .25), borderRadius: BorderRadius.circular(10)), child: const Text('ℹ️ Simulator. Real WhatsApp needs the WhatsApp Business API.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12))),
            for (final m in bot.log)
              Align(
                alignment: m.bot ? Alignment.centerLeft : Alignment.centerRight,
                child: Container(
                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .82),
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                  decoration: BoxDecoration(color: m.bot ? Theme.of(context).colorScheme.surface : const Color(0xFFDCF8C6), borderRadius: BorderRadius.circular(12)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Align(alignment: Alignment.centerLeft, child: Text(m.text, style: TextStyle(color: m.bot ? null : Colors.black87))),
                    Text('${m.ts.hour.toString().padLeft(2, '0')}:${m.ts.minute.toString().padLeft(2, '0')}', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                  ]),
                ),
              ),
            if (bot.typing) const Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.all(8), child: Text('…'))),
          ]),
        ),
        if (last != null && last.bot && last.quick.isNotEmpty && !bot.typing)
          Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Wrap(spacing: 6, runSpacing: 6, children: [for (final q in last.quick) ActionChip(label: Text(q, style: const TextStyle(color: Color(0xFF128C7E), fontWeight: FontWeight.w700)), onPressed: () => _send(q))])),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Expanded(child: TextField(controller: input, onSubmitted: _send, decoration: const InputDecoration(hintText: 'Type a message'))),
              const SizedBox(width: 6),
              IconButton.filled(style: IconButton.styleFrom(backgroundColor: const Color(0xFF128C7E), minimumSize: const Size(48, 48)), onPressed: () => _send(input.text), icon: const Icon(Icons.send), tooltip: 'Send'),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// USSD simulator screen (dial *123*45#). Real USSD needs a telecom aggregator and a registered shortcode.
class UssdScreen extends StatelessWidget {
  const UssdScreen({super.key});
  @override
  Widget build(BuildContext context) =>
      ChangeNotifierProvider<UssdEngine>(create: (c) => UssdEngine(c.read<AppStore>()), child: const _UssdBody());
}

class _UssdBody extends StatelessWidget {
  const _UssdBody();
  @override
  Widget build(BuildContext context) {
    final u = context.watch<UssdEngine>();
    Widget key(String k) => Padding(padding: const EdgeInsets.all(4), child: FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2A2A2A), foregroundColor: Colors.white, minimumSize: const Size(0, 52)), onPressed: () => u.key(k), child: Text(k, style: const TextStyle(fontSize: 20))));
    return Scaffold(
      appBar: AppBar(title: const Text('📟 USSD simulator')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        paymentNotice(),
        Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 340),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: const Color(0xFF111111), borderRadius: BorderRadius.circular(34)),
            child: Column(children: [
              Container(width: double.infinity, constraints: const BoxConstraints(minHeight: 210), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFD9EAD3), borderRadius: BorderRadius.circular(12)), child: Text(u.screen, style: const TextStyle(fontFamily: 'monospace', color: Colors.black, fontSize: 14))),
              const SizedBox(height: 8),
              Container(width: double.infinity, padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)), child: Text(u.input.isEmpty ? ' ' : u.input, style: const TextStyle(fontFamily: 'monospace', color: Colors.black, fontSize: 18, letterSpacing: 1))),
              const SizedBox(height: 6),
              GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 3, childAspectRatio: 1.7, children: [
                for (final k in ['1', '2', '3', '4', '5', '6', '7', '8', '9', '*', '0', '#']) key(k),
                Padding(padding: const EdgeInsets.all(4), child: FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC0392B)), onPressed: u.back, child: const Icon(Icons.backspace_outlined))),
                Padding(padding: const EdgeInsets.all(4), child: FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1E9E4B)), onPressed: u.send, child: Text(u.on ? 'Send' : '📞'))),
                Padding(padding: const EdgeInsets.all(4), child: FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2A2A2A)), onPressed: () => u.end('Session cancelled.', 'Cancelled'), child: const Text('End'))),
              ]),
            ]),
          ),
        ),
        const Padding(padding: EdgeInsets.all(12), child: Text('Simulator. Real USSD needs a telecom aggregator and a registered shortcode. Sessions end after 45 seconds of no activity. Dial *123*45# to start.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12))),
      ]),
    );
  }
}
