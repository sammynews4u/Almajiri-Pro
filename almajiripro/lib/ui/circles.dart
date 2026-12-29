import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/util.dart';
import '../data/store.dart';
import 'widgets.dart';

int parseBudget(String value) {
  final text = value.trim();
  return RegExp(r'^(?:[0-9]+|[0-9]{1,3}(?:,[0-9]{3})+)$').hasMatch(text)
      ? int.tryParse(text.replaceAll(',', '')) ?? 0
      : 0;
}

Widget _primary(String text, VoidCallback onTap) => FilledButton(
  style: FilledButton.styleFrom(
    backgroundColor: const Color(0xff006537),
    foregroundColor: Colors.white,
    minimumSize: const Size.fromHeight(52),
  ),
  onPressed: onTap,
  child: Text(text, textAlign: TextAlign.center),
);

Widget _action(String label, VoidCallback onTap) => OutlinedButton(
  style: OutlinedButton.styleFrom(
    foregroundColor: null,
    minimumSize: const Size.fromHeight(50),
  ),
  onPressed: onTap,
  child: Builder(
    builder: (c) => Text(
      label,
      textAlign: TextAlign.center,
      style: TextStyle(color: Theme.of(c).colorScheme.onSurface),
    ),
  ),
);

class CirclesScreen extends StatelessWidget {
  const CirclesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Sponsor Circles'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          paymentNotice(),
          const SizedBox(height: 12),
          const Text(
            'Pool a mock budget with friends, a church or a company. Only accounts on this device can join.',
          ),
          const SizedBox(height: 16),
          _primary(context.t('Create circle'), () => _edit(context)),
          if (s.circles.isEmpty)
            EmptyState(
              icon: '👥',
              title: context.t('No circles yet'),
              body: 'Create one to sponsor bills together.',
            ),
          for (final c in s.circles)
            Card(
              margin: const EdgeInsets.only(top: 12),
              child: ListTile(
                contentPadding: const EdgeInsets.all(14),
                title: Text(
                  c.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  '${context.t("Available")}  ${naira(c.available)}\n${context.t("Members")}  ${c.members.length + 1}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => CircleDetail(c.id)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> _edit(
  BuildContext context, {
  SponsorCircle? circle,
  bool add = false,
}) async {
  final store = context.st;
  final title = context.t(
    add
        ? 'Add member'
        : circle == null
        ? 'Create circle'
        : 'Change budget',
  );
  final form = GlobalKey<FormState>();
  String name = '', budget = circle?.budget.toString() ?? '', error = '';
  String? created;
  await showDialog<void>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (add)
                const Text(
                  'Use a local account. Try member@almajiripro.ng for the demo. New members can only view.',
                ),
              if (circle == null || add)
                TextFormField(
                  maxLength: add ? 120 : 48,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: add ? 'Email or phone' : c.t('Circle name'),
                  ),
                  onSaved: (v) => name = v ?? '',
                ),
              if (!add)
                TextFormField(
                  initialValue: budget,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: c.t('Budget (₦)')),
                  onSaved: (v) => budget = v ?? '',
                ),
              if (error.isNotEmpty)
                Semantics(liveRegion: true, child: Text(error)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Cancel'),
          ),
          _primary(title, () {
            form.currentState!.save();
            try {
              if (add) {
                store.addCircleMember(circle!.id, name);
              } else if (circle != null) {
                store.setCircleBudget(circle.id, parseBudget(budget));
              } else {
                created = store.createCircle(name, parseBudget(budget)).id;
              }
              Navigator.pop(d);
            } on CircleError catch (e) {
              set(() => error = e.message);
            }
          }),
        ],
      ),
    ),
  );
  if (context.mounted && created != null) {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => CircleDetail(created!)),
    );
  }
}

class CircleDetail extends StatelessWidget {
  const CircleDetail(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final c = s.circle(id);
    if (c == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Circle unavailable.')),
      );
    }
    final owner = s.ownsCircle(id);
    final t = context.t;
    void run(VoidCallback fn) {
      try {
        fn();
      } on CircleError catch (e) {
        context.toast(e.message);
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(t('Sponsor Circles')),
        actions: [
          IconButton(
            tooltip: t('Read aloud'),
            onPressed: () => speak(
              context,
              '${c.name}. ${t("Available")} ${c.available} naira. ${t("Reserved")} ${c.reserved} naira. $billerNotice',
            ),
            icon: const Icon(Icons.volume_up_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(c.name, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xff064329),
              borderRadius: BorderRadius.circular(20),
            ),
            child: DefaultTextStyle(
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                height: 1.5,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('Available')),
                  Text(
                    naira(c.available),
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Bar(1 - c.available / c.budget, color: kYellow),
                  const SizedBox(height: 10),
                  for (final pair in {
                    'Budget': c.budget,
                    'Reserved': c.reserved,
                    'Confirmed': c.spent,
                    'Refunded': c.refunded,
                  }.entries)
                    Text('${t(pair.key)}  ${naira(pair.value)}'),
                ],
              ),
            ),
          ),
          paymentNotice(),
          if (c.payments.isNotEmpty)
            Semantics(
              liveRegion: true,
              child: Text(
                'Latest · ${t(c.payments.first.status.label)} · ${c.payments.first.biller} · ${naira(c.payments.first.total)}',
              ),
            ),
          if (s.canSpendCircle(id)) ...[
            const SizedBox(height: 12),
            _primary(t('Choose a bill'), () {
              s.tabIndex = 0;
              s.mode = 'sponsor';
              s.showSimpleHome = false;
              s.touch();
              Navigator.of(context).popUntil((route) => route.isFirst);
              context.toast('Select the circle under “Pay with” at checkout.');
            }),
            const Text('Select this circle under “Pay with” at checkout.'),
          ] else
            Text(t('View only')),
          if (owner)
            _action(t('Change budget'), () => _edit(context, circle: c)),
          Section(t('Payment history')),
          if (c.payments.isEmpty) Text(t('No payments yet')),
          for (final p in c.payments) CircleReceipt(id, p),
          Section(t('Members')),
          Text('${s.circleMemberName(id, c.owner)} · ${t("Owner")}'),
          if (owner)
            _action(
              t('Add member'),
              () => _edit(context, circle: c, add: true),
            ),
          for (final member in c.members.entries)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s.circleMemberName(id, member.key)} · ${t(member.value ? "Can spend" : "View only")}',
                    ),
                    if (owner) ...[
                      _action(
                        t(member.value ? 'Stop spending' : 'Allow spending'),
                        () => run(
                          () => s.updateCircleMember(
                            id,
                            member.key,
                            member.value ? 'block' : 'allow',
                          ),
                        ),
                      ),
                      _action(
                        t('Remove'),
                        () => run(
                          () => s.updateCircleMember(id, member.key, 'remove'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class CircleReceipt extends StatelessWidget {
  const CircleReceipt(this.id, this.payment, {super.key});
  final String id;
  final CirclePayment payment;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final p = payment;
    if (!(s.circle(id)?.payments.contains(p) ?? false)) {
      return const SizedBox.shrink();
    }
    void resolve(bool refund) {
      try {
        s.resolveCirclePayment(id, p.id, refund: refund);
      } on CircleError catch (e) {
        context.toast(e.message);
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(p.biller, style: const TextStyle(fontWeight: FontWeight.bold)),
            Semantics(
              liveRegion: true,
              child: Text(
                context.t(p.status.label),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            Text(p.id),
            Text(
              'Bill ${naira(p.amount)} · Fee ${naira(p.fee)} · Tip ${naira(p.tip)}',
            ),
            Text('Total ${naira(p.total)}'),
            if (p.status == CircleStatus.unconfirmed)
              const Text('Sent for review. The amount stays reserved.'),
            if (s.canResolveCircle(id, p)) ...[
              _action(context.t('Retry confirmation'), () => resolve(false)),
              _action(context.t('Request refund'), () => resolve(true)),
            ],
          ],
        ),
      ),
    );
  }
}
