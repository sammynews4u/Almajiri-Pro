import 'dart:math';
import 'package:material_ui/material_ui.dart';

const Color kGreen = Color(0xFF0F9D58);
const Color kYellow = Color(0xFFFFC83D);
const Color kRed = Color(0xFFE5484D);
const Color kOrange = Color(0xFFFF8A3D);

/// Bill categories. They double as the biller-directory categories.
const Map<String, String> kCats = {
  'Electricity': '⚡', 'Data': '📶', 'School Fees': '🎓', 'Rent': '🏠', 'Hospital': '🏥',
  'Cable TV': '📺', 'Water': '💧', 'Government': '🏛️', 'Transport': '🚌', 'Insurance': '🛡️', 'Other': '🧾',
};

const List<String> kStates = [
  'Abia', 'Adamawa', 'Akwa Ibom', 'Anambra', 'Bauchi', 'Bayelsa', 'Benue', 'Borno', 'Cross River', 'Delta',
  'Ebonyi', 'Edo', 'Ekiti', 'Enugu', 'FCT Abuja', 'Gombe', 'Imo', 'Jigawa', 'Kaduna', 'Kano', 'Katsina',
  'Kebbi', 'Kogi', 'Kwara', 'Lagos', 'Nasarawa', 'Niger', 'Ogun', 'Ondo', 'Osun', 'Oyo', 'Plateau',
  'Rivers', 'Sokoto', 'Taraba', 'Yobe', 'Zamfara',
];

const List<String> kMethods = [
  'Meter number', 'Smartcard number', 'Invoice reference', 'Student ID', 'Phone number',
  'Account ID', 'Policy number', 'Candidate reference', 'Ticket or card number',
];

const List<String> kProofs = [
  'Hospital invoice', 'Prescription or drug bill', 'Disconnection notice',
  'Eviction notice', 'Exam registration notice', 'Bill due within 48 hours',
];

const List<String> kJobs = [
  'Trader', 'Civil servant', 'Teacher', 'Farmer', 'Artisan or tradesperson', 'Driver',
  'Student', 'Business owner', 'Retired', 'Not working', 'Other',
];

const List<String> kIdTypes = [
  'NIN slip or National ID card', 'Voter’s card (PVC)', 'International passport', 'Driver’s licence',
];

const List<String> kPartnerTypes = ['Church', 'Mosque', 'NGO', 'School', 'Community leader', 'Market association'];

/// Formats a number as Naira, for example 12500 becomes ₦12,500.
String naira(num n) {
  final s = n.round().abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '${n < 0 ? '-' : ''}₦$b';
}

String ago(DateTime? t) {
  if (t == null) return 'Earlier';
  final m = DateTime.now().difference(t).inMinutes;
  if (m < 1) return 'Just now';
  if (m < 60) return '$m min ago';
  if (m < 1440) return '${m ~/ 60} h ago';
  return '${m ~/ 1440} d ago';
}

/// Live countdown text. Under 48 hours it shows HH:MM:SS.
String countdownText(DateTime due) {
  final d = due.difference(DateTime.now());
  if (d.isNegative || d.inSeconds == 0) return '⏳ Overdue';
  if (d.inHours >= 48) return '⏳ ${d.inDays}d ${d.inHours % 24}h';
  String z(int n) => n.toString().padLeft(2, '0');
  return '⏳ ${z(d.inHours)}:${z(d.inMinutes % 60)}:${z(d.inSeconds % 60)}';
}

final Random _rng = Random();

String rid([int n = 6]) {
  const c = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  return List.generate(n, (_) => c[_rng.nextInt(c.length)]).join();
}

/// Mock biller confirmation token. Electricity gets a 16-digit token.
String confirmToken(String cat) {
  if (cat == 'Electricity') {
    return List.generate(4, (_) => (1000 + _rng.nextInt(9000)).toString()).join('-');
  }
  return 'CONF-${rid(8)}';
}

String normPhone(String p) {
  var s = p.replaceAll(RegExp(r'[\s\-()]'), '');
  if (RegExp(r'^\+?234').hasMatch(s)) s = '0${s.replaceFirst(RegExp(r'^\+?234'), '')}';
  return s;
}

bool validPhone(String p) => RegExp(r'^0[789][01]\d{8}$').hasMatch(normPhone(p));
bool validEmail(String e) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(e.trim());
bool validPassword(String p) => p.length >= 6 && RegExp(r'\d').hasMatch(p) && RegExp(r'[A-Za-z]').hasMatch(p);

int ageOf(DateTime dob) {
  final n = DateTime.now();
  var a = n.year - dob.year;
  if (n.isBefore(DateTime(n.year, dob.month, dob.day))) a--;
  return a;
}

T? firstWhereOrNull<T>(Iterable<T> it, bool Function(T) test) {
  for (final e in it) {
    if (test(e)) return e;
  }
  return null;
}

Color trustColor(int t) => t >= 80 ? kGreen : (t >= 60 ? const Color(0xFFE6A700) : kRed);
Color tint(Color c, [double o = .13]) => c.withValues(alpha: o);
String mask(String x) => '•••• ${x.length > 4 ? x.substring(x.length - 4) : x}';
