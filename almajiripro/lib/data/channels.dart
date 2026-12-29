import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import '../models/models.dart';
import 'store.dart';

class ChatMsg {
  ChatMsg(this.text, {this.bot = true, this.quick = const []}) : ts = DateTime.now();
  final String text;
  final bool bot;
  final List<String> quick;
  final DateTime ts;
}

/// WhatsApp bot SIMULATOR. Real WhatsApp needs the WhatsApp Business API (Cloud API or a provider),
/// webhooks and approved message templates. The same state machine can run behind a webhook.
class WhatsAppBot extends ChangeNotifier {
  WhatsAppBot(this.s) {
    say('👋 Welcome to AlmajiriPro on WhatsApp. ${_t('Reply HELP for the menu.')}', ['HELP', 'POST', 'STATUS', 'EMERGENCY']);
  }
  final AppStore s;
  final List<ChatMsg> log = [];
  String state = '', flow = '';
  int idx = 0;
  DraftData d = DraftData();
  bool typing = false;

  String _t(String en) => tr(en, s.lang);
  void say(String t, [List<String> q = const []]) => log.add(ChatMsg(t, quick: q));
  List<String> get _steps => flow == 'EMERGENCY'
      ? ['cat', 'biller', 'ref', 'amt', 'due', 'pt', 'story', 'vp']
      : ['cat', 'biller', 'ref', 'amt', 'story', 'vp'];

  Future<void> send(String t) async {
    t = t.trim();
    if (t.isEmpty) return;
    log.add(ChatMsg(t, bot: false));
    typing = true;
    notifyListeners();
    await Future.delayed(const Duration(milliseconds: 550));
    typing = false;
    handle(t);
    notifyListeners();
  }

  void setLanguage(String code) {
    s.lang = code;
    s.touch();
    notifyListeners();
  }

  /// Handles one user message. Public so tests and a webhook can call it directly.
  void handle(String t) {
    final u = t.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9 ]'), '').trim();
    if (['HELP', 'MENU', 'HI', 'HELLO'].contains(u)) {
      state = '';
      say('Menu\n• POST: post a bill\n• EMERGENCY: fast-track bill\n• STATUS: see your bills\n• LANGUAGE: change language\n• STOP: pause notifications', ['POST', 'EMERGENCY', 'STATUS', 'LANGUAGE', 'STOP']);
      return;
    }
    if (u == 'STOP') {
      s.prefs.wa = false;
      state = '';
      s.touch();
      say('${_t('Notifications paused.')} Reply START to turn them on again.', ['START', 'HELP']);
      return;
    }
    if (u == 'START') {
      s.prefs.wa = true;
      s.touch();
      say('Notifications are on again. ✅', ['HELP', 'STATUS']);
      return;
    }
    if (u == 'CANCEL') {
      state = '';
      say('Cancelled. ${_t('Reply HELP for the menu.')}', ['HELP']);
      return;
    }
    if (u == 'LANGUAGE') {
      state = 'lang';
      say('${_t('Language')}?', kLangNames.values.toList());
      return;
    }
    if (state == 'lang') {
      final code = firstWhereOrNull(kLangNames.entries, (e) => e.value.toUpperCase() == u)?.key;
      if (code == null) {
        say('Please choose a language from the buttons.', kLangNames.values.toList());
        return;
      }
      state = '';
      setLanguage(code);
      say('✅ ${kLangNames[code]}', ['HELP']);
      return;
    }
    if (u == 'STATUS') {
      final l = s.myBills.take(5).toList();
      say(l.isEmpty
          ? 'You have no bills yet. Reply POST to start.'
          : l.map((b) {
              final p = (b.progress * 100).round(), f = (p / 10).round();
              return '${kCats[b.cat]} ${b.biller}\n${'▓' * f}${'░' * (10 - f)} $p% (${naira(b.got)} of ${naira(b.need)})\n${b.status}${b.source != null ? ' · via ${b.source}' : ''}${b.vouchBy != null ? ' · Vouched by ${b.vouchBy}' : ''}';
            }).join('\n\n'), ['POST', 'EMERGENCY', 'HELP']);
      return;
    }
    if (u == 'POST' || u == 'EMERGENCY') {
      state = 'q';
      flow = u;
      idx = 0;
      d = DraftData(level: u == 'EMERGENCY' ? 'Emergency' : 'Normal');
      _ask();
      return;
    }
    if (state == 'q') {
      _answer(t);
      return;
    }
    if (state == 'cf') {
      if (RegExp(r'CONFIRM|YES').hasMatch(u)) {
        state = '';
        final e = s.gate(d);
        if (e != null) {
          say('Sorry: $e', ['HELP']);
          return;
        }
        final b = s.createBill(d, 'WhatsApp');
        say('${_t('Your bill is posted!')} ${kCats[b.cat]} ${naira(b.need)} to ${b.biller}. Status: ${b.status == 'Live' ? 'Live ✅' : 'in review ⏳'}. Trust Score ${b.trust}.', ['STATUS', 'HELP']);
        return;
      }
      if (RegExp(r'CANCEL|NO').hasMatch(u)) {
        state = '';
        say('Cancelled. ${_t('Reply HELP for the menu.')}', ['HELP']);
        return;
      }
      say('Please tap Confirm or Cancel.', ['✅ Confirm', '❌ Cancel']);
      return;
    }
    say('Sorry, I didn’t understand. ${_t('Reply HELP for the menu.')}', ['HELP', 'POST', 'STATUS']);
  }

  void _ask() {
    final st = _steps[idx];
    switch (st) {
      case 'cat':
        say(_t('What kind of bill is it?'), flow == 'EMERGENCY' ? ['Hospital', 'Electricity', 'Rent', 'School Fees'] : kCats.keys.take(6).toList());
        break;
      case 'biller':
        say(_t('Which biller? Pick one or type the name.'), s.billers.where((b) => b.cat == d.cat && b.enabled).take(4).map((b) => b.name).toList());
        break;
      case 'ref':
        say(_t('Meter number or invoice reference?'));
        break;
      case 'amt':
        say('${_t('How much is the bill?')} (numbers only, e.g. 18000)');
        break;
      case 'due':
        say('When is the deadline?', ['Today', 'Tomorrow']);
        break;
      case 'pt':
        say('What proof do you have? You can upload it in the app later.', kProofs.take(4).toList());
        break;
      case 'story':
        say(_t('Tell me your story in one or two lines.'));
        break;
      default:
        say('Ask a community partner to vouch for you?', [...s.partners.where((p) => p.status == 'Active').take(3).map((p) => p.name), 'No thanks']);
    }
  }

  void _answer(String t) {
    final st = _steps[idx], u = t.trim();
    String? err;
    if (st == 'cat') {
      final k = firstWhereOrNull(kCats.keys, (x) => x.toLowerCase() == u.toLowerCase()) ??
          (u.length > 2 ? firstWhereOrNull(kCats.keys, (x) => x.toLowerCase().startsWith(u.toLowerCase())) : null);
      if (k == null) {
        err = 'Please pick a category from the buttons.';
      } else {
        d.cat = k;
      }
    } else if (st == 'biller') {
      if (u.length < 3) {
        err = 'Please send the biller’s name.';
      } else {
        d.biller = (s.findBiller(u)?.name) ?? u;
      }
    } else if (st == 'ref') {
      final r = u.replaceAll(RegExp(r'\s'), '');
      if (r.length < 6) {
        err = 'Please send at least 6 characters.';
      } else {
        d.ref = r;
      }
    } else if (st == 'amt') {
      final n = int.tryParse(u.replaceAll(RegExp(r'[,₦\s]'), '')) ?? 0;
      if (n < 500) {
        err = 'Please send the amount in numbers, at least 500.';
      } else {
        d.amount = n;
      }
    } else if (st == 'due') {
      d.due = DateTime.now().add(Duration(hours: RegExp('tom', caseSensitive: false).hasMatch(u) ? 30 : 6));
    } else if (st == 'pt') {
      d.proofType = firstWhereOrNull(kProofs, (x) => x.toLowerCase().startsWith(u.toLowerCase().substring(0, u.length < 6 ? u.length : 6))) ?? u;
      d.proof = true;
    } else if (st == 'story') {
      if (u.length < 10) {
        err = 'Please say a little more (at least 10 characters).';
      } else {
        d.story = u.length > 150 ? u.substring(0, 150) : u;
      }
    } else {
      final p = firstWhereOrNull(s.partners, (x) => x.name.toLowerCase() == u.toLowerCase() && x.status == 'Active');
      d.vouchPid = p?.id;
    }
    if (err != null) {
      say(err);
      _ask();
      return;
    }
    idx++;
    if (idx < _steps.length) {
      _ask();
      return;
    }
    final p = d.vouchPid == null ? null : s.partner(d.vouchPid!);
    state = 'cf';
    say('${_t('Here is your bill. Confirm?')}\n${kCats[d.cat]} ${d.cat}\n🏢 ${d.biller}\n🔢 ${d.ref}\n💰 ${naira(d.amount)}${d.level == 'Emergency' ? '\n🚨 Emergency (fast-track)' : ''}\n💬 ${d.story}${p != null ? '\n🤝 Vouch request: ${p.name}' : ''}', ['✅ Confirm', '❌ Cancel']);
  }
}

/// USSD SIMULATOR. Real USSD needs a telecom aggregator and a registered shortcode.
/// Menus are text-only with numeric input. Sessions time out after 45 seconds of silence.
class UssdEngine extends ChangeNotifier {
  UssdEngine(this.s);
  static const String code = '*123*45#';
  static const String menu = 'AlmajiriPro\n1. Post a Bill\n2. Check my bill status\n3. Sponsor a bill\n4. Emergency help\n5. Language\n0. Exit';
  final AppStore s;
  bool on = false;
  String input = '', screen = 'Dial $code to start.', st = '';
  DraftData d = DraftData();
  List<String> ids = [];
  int pay = 0;
  String billId = '';
  Timer? _to;
  UssdSession? _session;

  String _t(String en) => tr(en, s.lang);

  void key(String k) {
    input += k;
    notifyListeners();
  }

  void back() {
    if (input.isNotEmpty) input = input.substring(0, input.length - 1);
    notifyListeners();
  }

  void end(String msg, [String? result]) {
    _to?.cancel();
    if (_session != null && result != null) _session!.result = result;
    on = false;
    st = '';
    screen = msg;
    _session = null;
    notifyListeners();
  }

  void _arm() {
    _to?.cancel();
    _to = Timer(const Duration(seconds: 45), () {
      if (on) end('Session timed out. Please dial $code again.', 'Timed out');
    });
  }

  @override
  void dispose() {
    _to?.cancel();
    super.dispose();
  }

  void send() {
    final v = input.trim();
    input = '';
    if (!on) {
      if (v != code) {
        screen = 'Invalid USSD code.\nTry $code';
        notifyListeners();
        return;
      }
      on = true;
      st = 'm';
      _session = UssdSession(s.me.phone.isEmpty ? '0801•••5678' : s.me.phone, 'Started', DateTime.now());
      s.ussdSessions.insert(0, _session!);
      screen = _menu();
      _arm();
      notifyListeners();
      return;
    }
    _arm();
    _step(v);
    notifyListeners();
  }

  String _menu() => menu
      .replaceFirst('Post a Bill', _t('Post a Bill'))
      .replaceFirst('Check my bill status', _t('Check my bill status'))
      .replaceFirst('Sponsor a bill', _t('Sponsor a bill'))
      .replaceFirst('Emergency help', _t('Emergency help'))
      .replaceFirst('Language', _t('Language'))
      .replaceFirst('Exit', _t('Exit'));

  void _confirmScreen() {
    st = 'pk';
    screen = 'Confirm bill\n${d.cat}\n${d.biller}\nRef ${d.ref}\n${naira(d.amount)}\n1. Confirm\n2. Cancel';
  }

  void _step(String v) {
    final cats = kCats.keys.toList();
    final n = int.tryParse(v) ?? -1;
    List<String> bk(String c) => s.billers.where((b) => b.cat == c && b.enabled).take(4).map((b) => b.name).toList();
    const reasons = ['Cannot pay this week', 'Between jobs', 'Medical costs', 'School deadline'];
    switch (st) {
      case 'm':
        if (v == '1') {
          d = DraftData(level: 'Normal');
          st = 'pc';
          screen = 'Post a Bill\n${List.generate(5, (i) => '${i + 1}. ${cats[i]}').join('\n')}';
        } else if (v == '2') {
          final l = s.myBills.take(3).toList();
          end('${l.isEmpty ? 'You have no bills.' : l.asMap().entries.map((e) => '${e.key + 1}. ${e.value.cat} ${(e.value.progress * 100).round()}% ${e.value.status}').join('\n')}\nThank you.', 'Checked status');
        } else if (v == '3') {
          final l = s.feed().take(3).toList();
          if (l.isEmpty) {
            end('No bills need help now.', 'Browsed');
            return;
          }
          ids = l.map((b) => b.id).toList();
          st = 's1';
          screen = 'Sponsor a bill\n${l.asMap().entries.map((e) => '${e.key + 1}. ${s.levelOf(e.value) == 'Emergency' ? 'EMG ' : ''}${e.value.cat} ${naira(e.value.remaining)}').join('\n')}';
        } else if (v == '4') {
          d = DraftData(level: 'Emergency');
          st = 'ec';
          screen = 'Emergency help\n1. Hospital or drugs\n2. Electricity notice\n3. Eviction notice\n4. Exam deadline';
        } else if (v == '5') {
          st = 'lg';
          screen = '${_t('Language')}\n${kLangs.asMap().entries.map((e) => '${e.key + 1}. ${kLangNames[e.value]}').join('\n')}';
        } else if (v == '0') {
          end('Thank you for using AlmajiriPro. Goodbye.', 'Exited');
        } else {
          screen = 'Invalid choice.\n${_menu()}';
        }
        break;
      case 'pc':
        if (n < 1 || n > 5) {
          screen = 'Invalid choice. Pick 1 to 5.';
        } else {
          d.cat = cats[n - 1];
          st = 'pb';
          screen = 'Biller:\n${bk(d.cat).asMap().entries.map((e) => '${e.key + 1}. ${e.value}').join('\n')}';
        }
        break;
      case 'pb':
        final l = bk(d.cat);
        if (n < 1 || n > l.length) {
          screen = 'Invalid choice.';
        } else {
          d.biller = l[n - 1];
          st = 'pr';
          screen = 'Enter meter or invoice number (digits only):';
        }
        break;
      case 'pr':
        if (!RegExp(r'^\d{6,14}$').hasMatch(v)) {
          screen = 'Enter 6 to 14 digits.';
        } else {
          d.ref = v;
          st = 'pa';
          screen = 'Enter amount in naira:';
        }
        break;
      case 'pa':
        if (n < 500) {
          screen = 'Enter an amount of 500 or more.';
        } else {
          d.amount = n;
          if (d.level == 'Emergency') {
            d.story = 'Emergency help requested by USSD. Proof to follow.';
            d.proofType = 'Proof to follow';
            d.due = DateTime.now().add(const Duration(hours: 30));
            d.forceReview = true;
            _confirmScreen();
          } else {
            st = 'ps';
            screen = 'Reason:\n1. ${reasons[0]}\n2. ${reasons[1]}\n3. ${reasons[2]}\n4. ${reasons[3]}';
          }
        }
        break;
      case 'ps':
        if (n < 1 || n > 4) {
          screen = 'Invalid choice. Pick 1 to 4.';
        } else {
          d.story = '${reasons[n - 1]}. Posted by USSD.';
          _confirmScreen();
        }
        break;
      case 'pk':
        if (v == '1') {
          final e = s.gate(d);
          if (e != null) {
            end(e.length > 120 ? e.substring(0, 120) : e, 'Blocked');
            return;
          }
          final b = s.createBill(d, 'USSD');
          end('Bill posted. Status: ${b.status == 'Live' ? 'Live' : 'in review'}. Thank you.', d.level == 'Emergency' ? 'Emergency help' : 'Posted a bill');
        } else {
          end('Cancelled. Thank you.', 'Cancelled');
        }
        break;
      case 's1':
        if (n < 1 || n > ids.length) {
          screen = 'Invalid choice.';
        } else {
          billId = ids[n - 1];
          st = 's2';
          screen = 'Pay how much?\n1. Full\n2. Half';
        }
        break;
      case 's2':
        final b = s.bill(billId)!;
        if (v != '1' && v != '2') {
          screen = 'Invalid choice.';
        } else {
          pay = v == '1' ? b.remaining : (b.remaining / 2).ceil();
          st = 's3';
          screen = 'Pay ${naira(pay)} to ${b.biller}?\n1. Confirm\n2. Cancel';
        }
        break;
      case 's3':
        if (v == '1') {
          final b = s.bill(billId)!;
          final r = s.pay(b, pay, source: 'USSD');
          end(r == null ? 'Payment failed.' : 'Paid ${naira(r.amt)} directly to ${b.biller}. Ref ${r.id}', 'Sponsored a bill');
        } else {
          end('Cancelled. Thank you.', 'Cancelled');
        }
        break;
      case 'ec':
        const m = [['Hospital', 'Prescription or drug bill'], ['Electricity', 'Disconnection notice'], ['Rent', 'Eviction notice'], ['School Fees', 'Exam registration notice']];
        if (n < 1 || n > 4) {
          screen = 'Invalid choice.';
        } else {
          d.cat = m[n - 1][0];
          d.proofType = m[n - 1][1];
          final l = bk(d.cat);
          d.biller = l.isEmpty ? 'Other biller (not listed)' : l.first;
          st = 'pr';
          screen = 'Enter meter or invoice number (digits only):';
        }
        break;
      case 'lg':
        if (n < 1 || n > kLangs.length) {
          screen = 'Invalid choice.';
        } else {
          s.lang = kLangs[n - 1];
          s.touch();
          end('Language changed to ${kLangNames[s.lang]}.', 'Changed language');
        }
        break;
      default:
        screen = _menu();
    }
  }
}
