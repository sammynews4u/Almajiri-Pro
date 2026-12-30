import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/util.dart';
import '../data/pilot_api.dart';
import '../data/store.dart';
import 'accessibility.dart';
import 'widgets.dart';

class PilotScreen extends StatefulWidget {
  const PilotScreen({super.key});
  @override
  State<PilotScreen> createState() => _PilotScreenState();
}

class _PilotScreenState extends State<PilotScreen> {
  int page = 0;
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Widget button(String label, VoidCallback action, {bool primary = false}) {
    final enabled = !context.st.syncing;
    final text = Text(label, textAlign: TextAlign.center);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: primary
          ? FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xff006537),
                foregroundColor: Colors.white,
              ),
              onPressed: enabled ? action : null,
              child: text,
            )
          : OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.onSurface,
              ),
              onPressed: enabled ? action : null,
              child: text,
            ),
    );
  }

  Future<PilotData?> send(String op, [Map<String, String>? fields]) async {
    final store = context.st;
    final result = await store.syncPilot(op, fields);
    if (!mounted) return null;
    if (store.remote == null) page = 0;
    if (scroll.hasClients &&
        (store.syncError != null || op == 'logout' || op == 'login')) {
      scroll.jumpTo(0);
    }
    if (result != null && !['login', 'logout', 'quote', 'state'].contains(op)) {
      context.toast(
        op == 'sponsor'
            ? 'Mock payment recorded. Refresh to check confirmation.'
            : 'Changes saved.',
      );
    }
    return result;
  }

  Future<void> form(
    String title,
    String operation,
    Map<String, String> labels, {
    Map<String, String> fixed = const {},
    Map<String, Map<String, String>> choices = const {},
    bool payment = false,
    String? details,
  }) async {
    if (context.st.syncing) return;
    final key = GlobalKey<FormState>();
    final values = {...fixed};
    bool tip = false;
    final submit = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, update) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Form(
            key: key,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (payment) paymentNotice(),
                if (details != null) Text(details),
                for (final entry in labels.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: choices.containsKey(entry.key)
                        ? DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: choices[entry.key]!.keys.first,
                            decoration: InputDecoration(labelText: entry.value),
                            items: [
                              for (final x in choices[entry.key]!.entries)
                                DropdownMenuItem(
                                  value: x.key,
                                  child: Text(
                                    x.value,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (_) {},
                            onSaved: (v) => values[entry.key] = v!,
                          )
                        : TextFormField(
                            decoration: InputDecoration(labelText: entry.value),
                            obscureText: entry.key == 'password',
                            enableSuggestions: false,
                            autocorrect: false,
                            keyboardType:
                                [
                                  'amount',
                                  'budget',
                                  'hours',
                                  'code',
                                ].contains(entry.key)
                                ? TextInputType.number
                                : TextInputType.text,
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Enter a value'
                                : null,
                            onSaved: (v) => values[entry.key] =
                                entry.key == 'password' ? v! : v!.trim(),
                          ),
                  ),
                if (operation == 'quote')
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Add a ₦200 tip'),
                    value: tip,
                    onChanged: (v) => update(() => tip = v ?? false),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Cancel'),
            ),
            button(title, () {
              if (!key.currentState!.validate()) return;
              key.currentState!.save();
              if (tip) values['tip'] = 'yes';
              Navigator.pop(d, true);
            }, primary: true),
          ],
        ),
      ),
    );
    if (submit != true || !mounted) return;
    final result = await send(operation, values);
    if (!mounted || result == null || operation != 'quote') return;
    final q = result['quote'] as PilotData;
    await form(
      'Confirm mock payment',
      'sponsor',
      {},
      fixed: {'token': q['token']},
      payment: true,
      details:
          '${q["circle"]} → ${q["destination"]}\nBill ${naira(q["amount"])}\nFee ${naira(q["fee"])}\nTip ${naira(q["tip"])}\nTotal ${naira(q["total"])}\nAvailable afterwards ${naira(q["after"])}',
    );
  }

  Widget card(List<Widget> children) => Card(
    margin: const EdgeInsets.symmetric(vertical: 8),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
  Widget heading(String s) =>
      Text(s, style: Theme.of(context).textTheme.titleLarge);
  Widget group(PilotData c) {
    final t = context.t;
    final id = c['id'] as String;
    return card([
      heading(c['name']),
      Text(
        '${t("Available")}  ${naira(c["available"])}',
        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
      ),
      for (final key in ['Budget', 'Reserved', 'Confirmed', 'Refunded'])
        Text('${t(key)}  ${naira(c[key.toLowerCase()])}'),
      const Divider(),
      Text('${t("Owner")} · ${c["owner"]}'),
      for (final m in c['members']) ...[
        Text('${m["handle"]} · ${t(m["spend"] ? "Can spend" : "View only")}'),
        if (c['owns']) ...[
          button(
            t(m['spend'] ? 'Stop spending' : 'Allow spending'),
            () => send('member', {
              'circle': id,
              'handle': m['handle'],
              'op': m['spend'] ? 'block' : 'allow',
            }),
          ),
          button(
            t('Remove'),
            () => form(
              'Remove member',
              'member',
              {},
              details: m['handle'],
              fixed: {'circle': id, 'op': 'remove', 'handle': m['handle']},
            ),
          ),
        ],
      ],
      if (c['owns']) ...[
        button(
          t('Add member'),
          () => form(
            t('Add member'),
            'member',
            {'handle': 'Member handle'},
            fixed: {'circle': id, 'op': 'add'},
          ),
        ),
        button(
          t('Change budget'),
          () => form(
            t('Change budget'),
            'budget',
            {'budget': t('Budget (₦)')},
            fixed: {'circle': id},
            payment: true,
          ),
        ),
      ],
      const Divider(),
      heading(t('Payment history')),
      if (c['payments'].isEmpty) Text(t('No payments yet')),
      for (final p in c['payments']) ...[
        Text('${p["biller"]} · ${naira(p["total"])}'),
        Text(
          t(p['state']),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        Text(p['id']),
        if (p['resolve'])
          for (final action in ['retry', 'refund'])
            button(
              t(action == 'retry' ? 'Retry confirmation' : 'Request refund'),
              () => form(
                t(action == 'retry' ? 'Retry confirmation' : 'Request refund'),
                'resolve',
                {},
                fixed: {'payment': p['id'], 'choice': action},
                payment: true,
                details: '${p["biller"]} · ${naira(p["total"])}',
              ),
            ),
        const Divider(),
      ],
    ]);
  }

  List<Widget> body(PilotData data) {
    final t = context.t;
    final choices = <String, String>{
      for (final c in data['circles'])
        if (c['canSpend']) c['id']: '${c["name"]} · ${naira(c["available"])}',
    };
    final billers = <String, String>{
      for (final b in data['billers']) b['id'].toString(): b['name'],
    };
    if (page == 1) {
      return [
        button(
          t('Create circle'),
          () => form(t('Create circle'), 'create', {
            'name': t('Circle name'),
            'budget': t('Budget (₦)'),
          }, payment: true),
          primary: true,
        ),
        if (data['circles'].isEmpty) Text(t('No circles yet')),
        for (final c in data['circles']) group(c),
      ];
    }
    if (page == 2) {
      return [
        if (billers.isNotEmpty)
          button(
            t('Post a Bill'),
            () => form(
              t('Post a Bill'),
              'post',
              {
                'biller': 'Biller',
                'reference': 'Mock reference',
                'amount': 'Amount in ₦',
                'hours': 'Hours until due',
                'reason': 'Priority',
              },
              choices: {
                'biller': billers,
                'reason': {
                  for (final reason in data['reasons']) reason: reason,
                },
              },
              details: 'Use made-up details. A moderator reviews each bill.',
            ),
            primary: true,
          ),
        if (data['mine'].isEmpty) const Text('No bills yet.'),
        for (final b in data['mine'])
          card([
            heading(b['biller']),
            Text(
              '${b["state"]} · ${naira(b["remaining"])} left of ${naira(b["amount"])}',
            ),
          ]),
      ];
    }
    return [
      if (choices.isEmpty)
        const Text('Create a circle or ask its owner for spending access.'),
      if (data['feed'].isEmpty) const Text('No approved bills available.'),
      for (final b in data['feed'])
        card([
          Text(b['priority']),
          heading(b['biller']),
          Text('${naira(b["remaining"])} left'),
          if (choices.isNotEmpty)
            button(
              t('Sponsor this bill'),
              () => form(
                'Review sponsorship',
                'quote',
                {'circle': t('Pay with'), 'amount': 'Amount in ₦'},
                fixed: {'bill': b['id']},
                choices: {'circle': choices},
                payment: true,
                details: '${b["biller"]} · ${naira(b["remaining"])} left',
              ),
              primary: true,
            ),
        ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final data = s.remote;
    final labels = [
      context.t('Discover'),
      context.t('Sponsor Circles'),
      context.t('My bills'),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Wordmark(),
        actions: [
          IconButton(
            tooltip: 'Read aloud',
            icon: const Icon(Icons.volume_up_outlined),
            onPressed: () => speak(
              context,
              '${labels[page]}. $billerNotice. ${data == null ? "Sign in" : (data["circles"] as List).map((c) => "${c['name']} has ${c['available']} naira available").join(". ")}',
            ),
          ),
          IconButton(
            tooltip: 'Accessibility',
            icon: const Icon(Icons.accessibility_new),
            onPressed: () =>
                showSheet<void>(context, (_) => const AccessibilitySheet()),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          controller: scroll,
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Private pilot · Coming soon',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            paymentNotice(),
            if (s.syncing)
              const LinearProgressIndicator(
                semanticsLabel: 'Contacting portal',
              ),
            if (s.syncError != null)
              Semantics(liveRegion: true, child: Text(s.syncError!)),
            if (data == null) ...[
              const Text(
                'Use your enrolled account and authenticator code. Staff access is on the web portal.',
              ),
              button(
                'Sign in',
                () => form('Sign in', 'login', {
                  'username': 'Account handle',
                  'password': 'Password',
                  'code': 'Authenticator code',
                }),
                primary: true,
              ),
            ] else ...[
              Text('Signed in as ${data["handle"]}'),
              Row(
                children: [
                  Expanded(child: button('Refresh', () => send('state'))),
                  const SizedBox(width: 8),
                  Expanded(child: button('Sign out', () => send('logout', {}))),
                ],
              ),
              if (s.simpleMode)
                for (var i = 0; i < labels.length; i++)
                  button(
                    labels[i],
                    () => setState(() => page = i),
                    primary: i == page,
                  )
              else
                Wrap(
                  spacing: 8,
                  children: [
                    for (var i = 0; i < labels.length; i++)
                      ChoiceChip(
                        label: Text(labels[i]),
                        selected: page == i,
                        onSelected: (_) => setState(() => page = i),
                      ),
                  ],
                ),
              ...body(data),
            ],
          ],
        ),
      ),
    );
  }
}
