import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/util.dart';
import '../data/store.dart';
import 'widgets.dart';

/// Public landing page: the problem, why we exist, how it works, trust, fun facts, FAQ and About us.
class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});
  @override
  State<LandingScreen> createState() => _LandingState();
}

class _LandingState extends State<LandingScreen> {
  int fact = 0;
  static const facts = [
    'Swipe right to pay, swipe left to skip. Same swipe as the dating apps, but this one ends with someone’s light staying on. 💡',
    'Ten friends chipping in ₦1,000 each clears a ₦10,000 bill. Small naira, big joy. 🙌',
    'You don’t have to pay the whole bill. Half is fine. Even ₦500 helps. 💚',
    'Pidgin corner: “Wetin we dey do?” We dey help person pay light bill, school fees and hospital money, straight to the biller. 😄',
    'Our 2% service fee is the only thing we take. Tips are optional. Everything else goes to the biller. 🏦',
    'No smartphone wahala: you can join with just your phone number. No email needed. 📱',
  ];
  static const faq = [
    ['Is AlmajiriPro free?', 'Joining is free. We add a small 2% service fee when you pay, and you see it before you confirm. Tips are optional.'],
    ['Does the money go to the person who posted the bill?', 'No. We pay the biller directly, for example EKEDC, MTN, a school or a hospital. We never send money to individuals.'],
    ['How do you know a bill is real?', 'Every bill is checked: the meter or invoice number, the biller, the amount and duplicates. Each bill gets a Trust Score, and suspicious ones go to a human reviewer.'],
    ['What do I need to register?', 'Your phone number or email, a password, your name, date of birth and address, a valid ID, a selfie, and your NIN and BVN. A next of kin helps protect your account.'],
    ['I don’t have an email. Can I still join?', 'Yes. Your phone number is enough.'],
    ['I forgot my password. What do I do?', 'Tap “Forgot password” on the sign-in page. We send a code to your phone or email so you can choose a new password.'],
    ['Can I pay only part of a bill?', 'Yes. Choose full, half or any amount you like. The progress bar updates as people help.'],
    ['What if a payment fails?', 'You are refunded automatically. You will see “Refund in progress” and then a refund receipt.'],
    ['Is my information safe?', 'We only ask for what is needed to protect everyone. Your documents are used to verify you and are never shown to other users. Requesters can stay anonymous.'],
  ];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    Widget h(String t) => Padding(padding: const EdgeInsets.fromLTRB(0, 26, 0, 8), child: Text(t, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)));
    Widget card(String icon, String title, String body) => Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('$icon $title', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)), const SizedBox(height: 4), Text(body)])),
        );
    return Scaffold(
      appBar: AppBar(
        title: const Wordmark(),
        actions: [
          IconButton(tooltip: 'Text size', onPressed: () { s.textLevel = (s.textLevel + 1) % 3; s.touch(); }, icon: const Icon(Icons.text_fields)),
          TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SignInScreen())), child: Text(context.t('Sign in'))),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Coming soon • Mock demo only. Use made-up details.', textAlign: TextAlign.center),
        const Text('Post it. Swipe it. Paid directly to the biller.', textAlign: TextAlign.center, style: TextStyle(color: kGreen, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        const Text('Help someone clear a bill. Paid straight to the biller.', textAlign: TextAlign.center, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, height: 1.15)),
        const SizedBox(height: 10),
        const Text('AlmajiriPro connects Nigerians who can’t pay a bill right now with kind people who want to help. Your money goes to the light company, the school or the hospital. Never to a person.', textAlign: TextAlign.center),
        const SizedBox(height: 16),
        FilledButton(onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const RegisterScreen())), child: Text(context.t('Create my free account'))),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SignInScreen())), child: const Text('I already have an account')),
        TextButton(onPressed: s.signInDemo, child: const Text('Just looking? Try the demo')),
        Wrap(alignment: WrapAlignment.center, spacing: 8, children: const [Chip(label: Text('✔ Every bill verified')), Chip(label: Text('✔ Paid directly to billers')), Chip(label: Text('✔ Free to join'))]),
        h('The problem we are solving'),
        card('💡', 'Small bills, big stress', 'A missed electricity token, a school fee deadline or a hospital deposit can upset a whole family’s week.'),
        card('🕳️', 'Help gets lost on the way', 'Cash sent through middlemen can go missing. People who want to help worry it will not reach the right place.'),
        card('🧾', 'Scams made kindness risky', 'Fake stories and fake bills make people afraid to help, even when the need is real.'),
        h('Why we exist'),
        const Text('Most people who ask for help do not need cash. They need a bill paid. And most people who want to help just want to know it worked.\n\nSo we took out the guesswork. Every bill is checked, and every naira goes straight to the biller, with a receipt to prove it. Nobody has to beg, and nobody has to wonder where their money went.'),
        h('How it works'),
        card('🙋', 'If you need help', '1. Post your bill with a photo and a short story.\n2. We verify it with the biller.\n3. Kind people pay the biller directly.'),
        card('💚', 'If you want to help', '1. Browse verified bills.\n2. Swipe right to pay all or part.\n3. Get a receipt and a biller confirmation token.'),
        h('Why you can trust us'),
        card('🏦', 'Paid directly to billers', 'Your money goes to the biller’s account, never to a person.'),
        card('🛡️', 'Trust Score on every bill', 'A score from 0 to 100 shows how well the bill passed our checks.'),
        card('🪪', 'ID-checked members', 'Tiers 1 to 3 use phone, ID and selfie, then BVN and NIN.'),
        card('⚑', 'Report button', 'Three reports pause a bill until a human reviews it.'),
        card('↩️', 'Refund protection', 'If a payment fails, your money comes back.'),
        h('Fun corner 🎉'),
        Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: kYellow, borderRadius: BorderRadius.circular(18)), child: Text(facts[fact], style: const TextStyle(color: Color(0xFF3A2D00), fontWeight: FontWeight.w700))),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () => setState(() => fact = (fact + 1) % facts.length), child: const Text('Show me another')),
        h('Questions people ask'),
        for (final q in faq) Card(margin: const EdgeInsets.only(bottom: 8), child: ExpansionTile(title: Text(q[0], style: const TextStyle(fontWeight: FontWeight.w800)), childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14), expandedCrossAxisAlignment: CrossAxisAlignment.start, children: [Text(q[1])])),
        h('About us'),
        const Text('AlmajiriPro is a Nigerian platform, built in Lagos, for everyday people who want to help each other without fear of fraud.'),
        const SizedBox(height: 10),
        card('🤝', 'Dignity', 'Nobody should have to beg to keep the lights on.'),
        card('🔍', 'Transparency', 'You can see where every naira goes.'),
        card('🔒', 'Safety first', 'We verify before we trust.'),
        card('🧓', 'Made for everyone', 'Simple enough for your grandparents, and for you.'),
        const SizedBox(height: 16),
        FilledButton(onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const RegisterScreen())), child: Text(context.t('Create my free account'))),
        const Padding(padding: EdgeInsets.all(16), child: Text('© 2026 AlmajiriPro · Built in Lagos 🇳🇬', textAlign: TextAlign.center, style: TextStyle(fontSize: 12))),
      ]),
    );
  }
}

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, this.notice});
  final String? notice;
  @override
  State<SignInScreen> createState() => _SignInState();
}

class _SignInState extends State<SignInScreen> {
  bool phone = true;
  final id = TextEditingController(), pw = TextEditingController();
  String? err;

  void _go() {
    final e = context.read<AppStore>().signIn(id.text, pw.text, phone);
    if (e != null) {
      setState(() => err = e);
    } else {
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Wordmark()),
        body: ListView(padding: const EdgeInsets.all(18), children: [
          Text('${context.t('Welcome back')} 👋', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const Text('Sign in with your phone number or your email.'),
          if (widget.notice != null) infoBox('✅ ${widget.notice}', color: kGreen),
          const SizedBox(height: 12),
          seg(const {'phone': '📱 Phone number', 'email': '✉️ Email'}, phone ? 'phone' : 'email', (v) => setState(() { phone = v == 'phone'; id.clear(); })),
          AppField(id, phone ? 'Phone number' : 'Email address', type: phone ? TextInputType.phone : TextInputType.emailAddress, hint: phone ? '0803 123 4567' : 'name@email.com'),
          PasswordField(pw, 'Password', hint: 'Type your password'),
          errBox(err),
          const SizedBox(height: 16),
          FilledButton(onPressed: _go, child: Text(context.t('Sign in'))),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ForgotScreen())), child: const Text('Forgot password?')),
            TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const RegisterScreen())), child: const Text('Create an account')),
          ]),
          infoBox('Demo login: phone 08012345678 or email demo@almajiripro.ng, password Demo1234.'),
          TextButton(onPressed: () => setState(() { id.text = phone ? '08012345678' : 'demo@almajiripro.ng'; pw.text = 'Demo1234'; }), child: const Text('Fill it in for me')),
        ]),
      );
}

/// Six-step registration. Phone or email only (no social login).
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterState();
}

class _RegisterState extends State<RegisterScreen> {
  int step = 0;
  bool phoneVia = true, idf = false, selfie = false, poa = false, agree = false;
  String sex = '', job = '', state = '', nkr = '', idt = '', sent = '';
  DateTime? dob;
  String? err;
  final c = {for (final k in ['phone', 'email', 'pw', 'pw2', 'code', 'sur', 'first', 'other', 'addr', 'city', 'lga', 'nk', 'nkp', 'idn', 'nin', 'bvn']) k: TextEditingController()};
  static const titles = ['Your login', 'Confirm your code', 'About you', 'Where you live', 'Prove who you are', 'Check and finish'];

  String t(String k) => c[k]!.text.trim();

  String? _validate(AppStore s) {
    switch (step) {
      case 0:
        if (phoneVia && !validPhone(t('phone'))) return 'Please enter a valid phone number, like 0803 123 4567.';
        if (!phoneVia && !validEmail(t('email'))) return 'Please enter a valid email, like name@email.com.';
        if (t('phone').isNotEmpty && !validPhone(t('phone'))) return 'That phone number does not look right.';
        if (t('email').isNotEmpty && !validEmail(t('email'))) return 'That email does not look right. Leave it empty if you don’t have one.';
        if ((t('phone').isNotEmpty && s.findAccount(t('phone')) != null) || (t('email').isNotEmpty && s.findAccount(t('email')) != null)) return 'An account with these details already exists. Please sign in instead.';
        if (!validPassword(c['pw']!.text)) return 'Your password needs at least 6 characters, with letters and numbers.';
        if (c['pw']!.text != c['pw2']!.text) return 'The two passwords are not the same.';
        sent = s.otp.send(phoneVia ? t('phone') : t('email'));
        return null;
      case 1:
        return s.otp.verify(phoneVia ? t('phone') : t('email'), c['code']!.text) ? null : 'That code is not right. Check it and try again.';
      case 2:
        if (t('sur').isEmpty || t('first').isEmpty) return 'Please enter your surname and first name, as written on your ID.';
        if (dob == null) return 'Please choose your date of birth.';
        if (ageOf(dob!) < 18) return 'You must be 18 or older to join.';
        if (sex.isEmpty) return 'Please choose Male or Female.';
        if (job.isEmpty) return 'Please tell us what you do.';
        return null;
      case 3:
        if (t('addr').isEmpty || t('city').isEmpty || state.isEmpty) return 'Please fill in your address, town and state.';
        if (t('nk').isEmpty || !validPhone(t('nkp')) || nkr.isEmpty) return 'Please add your next of kin: name, a valid phone number, and who they are to you.';
        return null;
      case 4:
        if (idt.isEmpty || t('idn').isEmpty) return 'Please choose your ID type and enter the ID number.';
        if (!idf || !selfie) return 'Please add a photo of your ID and a selfie.';
        if (!RegExp(r'^\d{11}$').hasMatch(t('nin'))) return 'Your NIN has 11 digits.';
        if (!RegExp(r'^\d{11}$').hasMatch(t('bvn'))) return 'Your BVN has 11 digits.';
        return null;
      default:
        return agree ? null : 'Please tick the box to continue.';
    }
  }

  void _next() {
    final s = context.read<AppStore>();
    final e = _validate(s);
    setState(() => err = e);
    if (e != null) return;
    if (step == 5) {
      final a = s.register({
        'phone': t('phone'), 'email': t('email'), 'pw': c['pw']!.text, 'sur': t('sur'), 'first': t('first'), 'other': t('other'),
        'dob': dob!.toIso8601String(), 'sex': sex, 'job': job, 'addr': t('addr'), 'city': t('city'), 'lga': t('lga'), 'state': state,
        'nk': t('nk'), 'nkp': t('nkp'), 'nkr': nkr, 'idType': idt, 'idNumber': t('idn'), 'nin': t('nin'), 'bvn': t('bvn'),
      });
      Navigator.of(context).popUntil((r) => r.isFirst);
      context.toast('Welcome, ${a.first}! Your account is ready (Tier ${a.tier}).');
      return;
    }
    setState(() => step++);
  }

  Widget _upload(String label, String done, bool value, ValueChanged<bool> on) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: OutlinedButton(onPressed: () => setState(() => on(!value)), child: Text(value ? '✅ $done' : label)),
      );

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    Widget body;
    switch (step) {
      case 0:
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Join with your phone number or your email. A phone number is enough.'),
          const SizedBox(height: 10),
          seg(const {'phone': '📱 Phone number', 'email': '✉️ Email'}, phoneVia ? 'phone' : 'email', (v) => setState(() => phoneVia = v == 'phone')),
          if (phoneVia) ...[AppField(c['phone']!, 'Phone number', type: TextInputType.phone, hint: '0803 123 4567'), AppField(c['email']!, 'Email (optional)', type: TextInputType.emailAddress)] else ...[AppField(c['email']!, 'Email address', type: TextInputType.emailAddress), AppField(c['phone']!, 'Phone number (optional)', type: TextInputType.phone)],
          PasswordField(c['pw']!, 'Choose a password', hint: 'At least 6 letters and numbers'),
          PasswordField(c['pw2']!, 'Type the password again'),
          const Padding(padding: EdgeInsets.only(top: 10), child: Text('Tip: a family member can sit with you, but never share your password or code with anyone.', style: TextStyle(fontSize: 12))),
        ]);
        break;
      case 1:
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('We sent a 6-digit code to your ${phoneVia ? 'phone' : 'email'}.'),
          infoBox('Demo only: your code is $sent'),
          AppField(c['code']!, 'Enter the 6-digit code', type: TextInputType.number, maxLength: 6),
          TextButton(onPressed: () => setState(() => sent = s.otp.send(phoneVia ? t('phone') : t('email'))), child: const Text('Send a new code')),
        ]);
        break;
      case 2:
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppField(c['sur']!, 'Surname (family name)', hint: 'As written on your ID'),
          AppField(c['first']!, 'First name'),
          AppField(c['other']!, 'Other names (optional)'),
          const Padding(padding: EdgeInsets.only(top: 12), child: Text('Date of birth', style: TextStyle(fontWeight: FontWeight.w700))),
          const SizedBox(height: 6),
          OutlinedButton(
            onPressed: () async {
              final d = await showDatePicker(context: context, initialDate: dob ?? DateTime(1980), firstDate: DateTime(1920), lastDate: DateTime.now().subtract(const Duration(days: 365 * 18)));
              if (d != null) setState(() => dob = d);
            },
            child: Text(dob == null ? 'Choose date (you must be 18 or older)' : '${dob!.day}/${dob!.month}/${dob!.year}'),
          ),
          const Padding(padding: EdgeInsets.only(top: 12), child: Text('Gender', style: TextStyle(fontWeight: FontWeight.w700))),
          const SizedBox(height: 6),
          seg(const {'Male': 'Male', 'Female': 'Female'}, sex, (v) => setState(() => sex = v)),
          DropField('What do you do?', job, kJobs, (v) => setState(() => job = v)),
        ]);
        break;
      case 3:
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppField(c['addr']!, 'House number and street', hint: 'e.g. 12 Adeola Odeku Street'),
          AppField(c['city']!, 'Town or city'),
          AppField(c['lga']!, 'Local Government Area (LGA)'),
          DropField('State', state, kStates, (v) => setState(() => state = v)),
          const Section('Next of kin'),
          const Text('Someone we can reach if we cannot reach you.'),
          AppField(c['nk']!, 'Their full name'),
          AppField(c['nkp']!, 'Their phone number', type: TextInputType.phone, hint: '0803 123 4567'),
          DropField('Who are they to you?', nkr, const ['Spouse', 'Child', 'Sibling', 'Parent', 'Friend', 'Other'], (v) => setState(() => nkr = v)),
        ]);
        break;
      case 4:
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Mock verification only. Use made-up details. Never enter a real NIN, BVN or ID.'),
          DropField('Type of ID', idt, kIdTypes, (v) => setState(() => idt = v)),
          AppField(c['idn']!, 'ID number'),
          _upload('📷 Add a photo of my ID', 'ID photo added', idf, (v) => idf = v),
          _upload('🤳 Take a selfie', 'Selfie added', selfie, (v) => selfie = v),
          AppField(c['nin']!, 'NIN (11 digits)', type: TextInputType.number, maxLength: 11, helper: 'Use 11 made-up digits.'),
          AppField(c['bvn']!, 'BVN (11 digits)', type: TextInputType.number, maxLength: 11, helper: 'Use 11 made-up digits.'),
          _upload('🏠 Add proof of address (optional)', 'Proof of address added', poa, (v) => poa = v),
        ]);
        break;
      default:
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
            kv('Name', '${t('first')} ${t('sur')}'), kv('Phone', t('phone').isEmpty ? 'Not given' : t('phone')), kv('Email', t('email').isEmpty ? 'Not given' : t('email')),
            kv('Date of birth', dob == null ? '' : '${dob!.day}/${dob!.month}/${dob!.year}'), kv('Address', '${t('addr')}, ${t('city')}, $state'),
            kv('ID', '$idt ${mask(t('idn'))}'), kv('NIN', mask(t('nin'))), kv('BVN', mask(t('bvn'))), kv('Next of kin', '${t('nk')} ($nkr)'),
          ]))),
          CheckboxListTile(value: agree, onChanged: (v) => setState(() => agree = v ?? false), controlAffinity: ListTileControlAffinity.leading, title: const Text('I confirm my details are true. I agree to the Terms and Privacy Policy.')),
        ]);
    }
    return Scaffold(
      appBar: AppBar(title: const Wordmark()),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        Text('Step ${step + 1} of 6', style: const TextStyle(color: Colors.grey)),
        const SizedBox(height: 6),
        Bar((step + 1) / 6),
        const SizedBox(height: 10),
        Text(titles[step], style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        body,
        errBox(err),
        const SizedBox(height: 16),
        FilledButton(onPressed: _next, child: Text(step == 5 ? 'Create my account' : context.t('Continue'))),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () { if (step == 0) { Navigator.pop(context); } else { setState(() { err = null; step--; }); } }, child: Text(step == 0 ? 'I already have an account' : '← Back')),
      ]),
    );
  }
}

/// Forgot password: find the account, enter the code, choose a new password.
class ForgotScreen extends StatefulWidget {
  const ForgotScreen({super.key});
  @override
  State<ForgotScreen> createState() => _ForgotState();
}

class _ForgotState extends State<ForgotScreen> {
  int step = 0;
  bool phone = true;
  String sent = '';
  String? err;
  final id = TextEditingController(), code = TextEditingController(), pw = TextEditingController(), pw2 = TextEditingController();

  void _next() {
    final s = context.read<AppStore>();
    String? e;
    final v = id.text.trim();
    if (step == 0) {
      if (phone && !validPhone(v)) {
        e = 'Please enter a valid phone number, like 0803 123 4567.';
      } else if (!phone && !validEmail(v)) {
        e = 'Please enter a valid email, like name@email.com.';
      } else if (s.findAccount(v) == null) {
        e = 'We can’t find an account with those details. Check them, or create a new account.';
      } else {
        sent = s.otp.send(v);
      }
    } else if (step == 1) {
      if (!s.otp.verify(v, code.text)) e = 'That code is not right. Check it and try again.';
    } else {
      if (!validPassword(pw.text)) {
        e = 'Your password needs at least 6 characters, with letters and numbers.';
      } else if (pw.text != pw2.text) {
        e = 'The two passwords are not the same.';
      }
    }
    setState(() => err = e);
    if (e != null) return;
    if (step == 2) {
      s.resetPassword(v, pw.text);
      Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => const SignInScreen(notice: 'Your password has been changed. Please sign in.')));
      return;
    }
    setState(() => step++);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Wordmark()),
        body: ListView(padding: const EdgeInsets.all(18), children: [
          const Text('Forgot your password?', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Bar((step + 1) / 3),
          const SizedBox(height: 12),
          if (step == 0) ...[
            const Text('No wahala. Tell us your phone number or email and we will send you a code.'),
            const SizedBox(height: 10),
            seg(const {'phone': '📱 Phone number', 'email': '✉️ Email'}, phone ? 'phone' : 'email', (v) => setState(() { phone = v == 'phone'; id.clear(); })),
            AppField(id, phone ? 'Phone number' : 'Email address', type: phone ? TextInputType.phone : TextInputType.emailAddress),
          ] else if (step == 1) ...[
            Text('We sent a 6-digit code to ${id.text.trim()}.'),
            infoBox('Demo only: your code is $sent'),
            AppField(code, 'Enter the 6-digit code', type: TextInputType.number, maxLength: 6),
          ] else ...[
            const Text('Choose a new password you can remember.'),
            PasswordField(pw, 'New password', hint: 'At least 6 letters and numbers'),
            PasswordField(pw2, 'Type it again'),
          ],
          errBox(err),
          const SizedBox(height: 16),
          FilledButton(onPressed: _next, child: Text(const ['Send my code', 'Check code', 'Save new password'][step])),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () { if (step == 0) { Navigator.pop(context); } else { setState(() { err = null; step--; }); } }, child: Text(step == 0 ? 'Back to sign in' : '← Back')),
        ]),
      );
}
