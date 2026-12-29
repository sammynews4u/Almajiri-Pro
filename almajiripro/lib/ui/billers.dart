import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../models/models.dart';
import 'widgets.dart';

String _initials(String n) {
  final w = n.replaceAll(RegExp(r'\(.*?\)'), '').split(RegExp(r'\s+')).where((x) => x.isNotEmpty && RegExp(r'^[A-Za-z0-9]').hasMatch(x)).take(2);
  return w.map((x) => x[0].toUpperCase()).join();
}

Color _color(String n) => HSLColor.fromAHSL(1, (n.codeUnits.fold<int>(7, (a, c) => a * 31 + c) % 360).toDouble(), .55, .4).toColor();

/// Searchable biller directory with category tabs, an A-Z row and a "Request a biller" form.
/// Biller names are examples for the prototype. Real integration needs each biller's or an
/// aggregator's API (Paystack, Flutterwave, VTpass, Baxi).
class BillerDirectoryScreen extends StatefulWidget {
  const BillerDirectoryScreen({super.key, this.pick = false, this.initialCat});
  final bool pick;
  final String? initialCat;
  @override
  State<BillerDirectoryScreen> createState() => _DirState();
}

class _DirState extends State<BillerDirectoryScreen> {
  String q = '', cat = 'All';
  final Map<String, GlobalKey> keys = {};
  final name = TextEditingController();
  String rcat = 'Other', rmethod = 'Invoice reference';

  @override
  void initState() {
    super.initState();
    if (widget.initialCat != null && widget.initialCat!.isNotEmpty) cat = widget.initialCat!;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final list = s.billers.where((b) => b.enabled && (cat == 'All' || b.cat == cat) && (q.isEmpty || b.name.toLowerCase().contains(q.toLowerCase()) || b.cat.toLowerCase().contains(q.toLowerCase()))).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final groups = <String, List<Biller>>{};
    for (final b in list) {
      groups.putIfAbsent(RegExp(r'^[A-Za-z]').hasMatch(b.name) ? b.name[0].toUpperCase() : '#', () => []).add(b);
    }
    final letters = groups.keys.toList()..sort();
    final featured = (q.isEmpty && cat == 'All') ? list.where((b) => b.featured).toList() : <Biller>[];
    for (final l in letters) {
      keys.putIfAbsent(l, () => GlobalKey());
    }
    Widget row(Biller b) => ListTile(
          leading: CircleAvatar(backgroundColor: _color(b.name), child: Text(_initials(b.name), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
          title: Text('${b.name}${b.featured ? ' ⭐' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('${kCats[b.cat]} ${b.cat} · ${b.method}${b.cat == 'Electricity' ? ' (prepaid or postpaid)' : ''}'),
          trailing: widget.pick ? const Chip(label: Text('Select')) : null,
          onTap: widget.pick ? () => Navigator.pop(context, b) : null,
        );
    return Scaffold(
      appBar: AppBar(title: const Text('📖 Biller directory')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search billers, e.g. DSTV or JAMB'), onChanged: (v) => setState(() => q = v)),
        const SizedBox(height: 8),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [for (final c in ['All', ...kCats.keys]) Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(c == 'All' ? 'All' : '${kCats[c]} $c'), selected: cat == c, onSelected: (_) => setState(() => cat = c)))])),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [for (final l in letters) TextButton(onPressed: () { final c = keys[l]?.currentContext; if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 250)); }, child: Text(l, style: const TextStyle(fontWeight: FontWeight.w800)))])),
        if (list.isEmpty) const EmptyState(icon: '🔎', title: 'No billers match', body: 'Request it below.'),
        if (featured.isNotEmpty) ...[const Section('⭐ Featured'), for (final b in featured) row(b)],
        for (final l in letters) ...[
          Padding(key: keys[l], padding: const EdgeInsets.fromLTRB(4, 12, 4, 4), child: Text(l, style: const TextStyle(fontWeight: FontWeight.w800, color: kGreen, fontSize: 16))),
          for (final b in groups[l]!) row(b),
        ],
        const Section('Can’t find your biller?'),
        AppField(name, 'Biller name', hint: 'e.g. Ogun State Water Corporation'),
        DropField('Category', rcat, kCats.keys.toList(), (v) => setState(() => rcat = v)),
        DropField('How can we verify it?', rmethod, kMethods, (v) => setState(() => rmethod = v)),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: () {
            final n = name.text.trim();
            if (n.length < 3) { context.toast('Please type the biller’s name'); return; }
            s.billerRequests.insert(0, BillerRequest(n, rcat, rmethod));
            s.log('Biller requested: $n');
            s.touch();
            name.clear();
            context.toast('Thanks! We’ll review “$n” soon 💚');
          },
          child: const Text('Request this biller'),
        ),
        const Padding(padding: EdgeInsets.all(12), child: Text('Biller names are examples for this prototype. Real integration needs each biller’s or an aggregator’s API (e.g. Paystack, Flutterwave, VTpass, Baxi).', style: TextStyle(fontSize: 12))),
      ]),
    );
  }
}
