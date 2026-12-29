import '../core/util.dart';
import '../models/models.dart';

/// Mock seed data. Replace each method with an API call when you add a backend.
class Seed {
  static List<Account> accounts() => [
        Account(id: 'demo', name: 'Amaka Okafor', email: 'demo@almajiripro.ng', phone: '08012345678', password: 'Demo1234'),
        Account(id: 'demo-member', name: 'Tunde Ade', email: 'member@almajiripro.ng', password: 'Demo1234'),
      ];

  /// About 100 example billers. Real integration needs each biller's or an aggregator's API.
  static List<Biller> billers() {
    const feat = {
      'Eko Electricity (EKEDC)', 'Ikeja Electric (IKEDC)', 'MTN', 'Airtel', 'DSTV',
      'JAMB (UTME and Direct Entry)', 'Lagos University Teaching Hospital (LUTH)', 'University of Lagos (UNILAG)',
    };
    const max = {
      'Electricity': 50000, 'Data': 20000, 'School Fees': 300000, 'Rent': 500000, 'Hospital': 500000,
      'Cable TV': 30000, 'Water': 30000, 'Government': 200000, 'Transport': 200000, 'Insurance': 300000, 'Other': 500000,
    };
    const groups = <List<String>>[
      ['Electricity', 'Meter number', 'Eko Electricity (EKEDC)', 'Ikeja Electric (IKEDC)', 'Abuja Electricity (AEDC)', 'Ibadan Electricity (IBEDC)', 'Enugu Electricity (EEDC)', 'Port Harcourt Electricity (PHED)', 'Kano Electricity (KEDCO)', 'Kaduna Electricity (KAEDCO)', 'Jos Electricity (JED)', 'Yola Electricity (YEDC)', 'Benin Electricity (BEDC)', 'Aba Power'],
      ['Data', 'Phone number', 'MTN', 'Airtel', 'Glo', '9mobile'],
      ['Data', 'Account ID', 'Smile', 'Spectranet', 'FiberOne', 'ipNX', 'Starlink Nigeria'],
      ['Cable TV', 'Smartcard number', 'DSTV', 'GOtv', 'StarTimes'],
      ['Cable TV', 'Account ID', 'Showmax'],
      ['Water', 'Account ID', 'Lagos Water Corporation', 'FCT Water Board (Abuja)', 'Ogun State Water Corporation', 'Oyo State Water Corporation', 'Rivers State Water Board', 'Kaduna State Water Corporation', 'Enugu State Water Corporation', 'Kano State Water Board'],
      ['School Fees', 'Candidate reference', 'JAMB (UTME and Direct Entry)', 'WAEC (WASSCE registration)', 'NECO (SSCE registration)', 'NABTEB (registration)', 'Post-UTME fees (school portal)'],
      ['School Fees', 'Student ID', 'University of Lagos (UNILAG)', 'University of Ibadan (UI)', 'Obafemi Awolowo University (OAU)', 'University of Nigeria, Nsukka (UNN)', 'Ahmadu Bello University (ABU)', 'University of Benin (UNIBEN)', 'Lagos State University (LASU)', 'Covenant University', 'Yaba College of Technology', 'Federal Polytechnic Ilaro', 'Lagos State Polytechnic (LASPOTECH)', 'University fees (other)', 'Polytechnic fees (other)', 'Secondary school fees', 'Primary school fees'],
      ['Hospital', 'Invoice reference', 'Hospital bill (any hospital)', 'Lagos University Teaching Hospital (LUTH)', 'University College Hospital (UCH), Ibadan', 'Lagos Island General Hospital', 'Reddington Hospital, Victoria Island', 'Aminu Kano Teaching Hospital', 'Ahmadu Bello University Teaching Hospital (ABUTH)', 'Federal Medical Centre (any)', 'Pharmacy bill (any pharmacy)', 'MedPlus Pharmacy', 'HealthPlus Pharmacy'],
      ['Hospital', 'Policy number', 'Hygeia HMO', 'AXA Mansard Health', 'Leadway Health', 'Reliance HMO'],
      ['Government', 'Invoice reference', 'LASG fees and levies', 'Land Use Charge (Lagos)', 'FIRS (federal tax)', 'LIRS (Lagos tax)', 'FRSC vehicle licence', 'FRSC driver’s licence', 'Local government levy', 'Nigeria Immigration passport fee'],
      ['Transport', 'Ticket or card number', 'LAGBUS (BRT card)', 'LAGFERRY', 'Lekki toll (LCC)', 'Ride-hailing card (Bolt or Uber)', 'Air Peace', 'Ibom Air', 'NRC train ticket'],
      ['Rent', 'Invoice reference', 'Landlord invoice (rent)', 'Agent invoice (rent)', 'Service charge (facility manager)', 'Estate dues (residents’ association)', 'Ajah Estate Management Ltd', 'Surulere Realty Partners', 'Rivers Property Managers'],
      ['Insurance', 'Policy number', 'Leadway Assurance', 'AIICO Insurance', 'NEM Insurance', 'Cornerstone Insurance', 'AXA Mansard Insurance', 'Motor insurance (third party)'],
      ['Other', 'Invoice reference', 'Loan repayment (any lender)', 'Cooperative society dues', 'Other biller (not listed)'],
    ];
    final out = <Biller>[];
    for (final g in groups) {
      for (final n in g.skip(2)) {
        out.add(Biller(n, g[0], g[1], max: max[g[0]] ?? 500000, featured: feat.contains(n)));
      }
    }
    return out;
  }

  static Bill _b(int id, String cat, String biller, int need, int got, String story,
      {String loc = 'Lagos', String status = 'Live', int? trust, List<String> why = const [], String? level,
      double hours = 100, String reason = '', int? ageMin, String? source, bool review = false, bool mine = false}) {
    final lv = level ?? ((cat == 'Hospital' || hours <= 48) ? 'Emergency' : (hours <= 168 ? 'Urgent' : 'Normal'));
    return Bill(
      id: '$id', cat: cat, biller: biller, need: need, got: got, story: story, loc: loc, status: status,
      trust: trust ?? (62 + (id * 13) % 37), tier: 1 + id % 3, level: lv,
      due: DateTime.now().add(Duration(minutes: (hours * 60).round())),
      created: DateTime.now().subtract(Duration(minutes: ageMin ?? 90)),
      reason: reason, mine: mine, source: source, reviewPending: review, refNum: 'REF${40000 + id * 137}',
      why: why, contributors: need >= 100000 ? 7 + id : 0, proof: reason.isEmpty ? '' : '${reason.toLowerCase().replaceAll(' ', '_')}.pdf',
    );
  }

  static List<Bill> bills() {
    final l = <Bill>[
      _b(1, 'Electricity', 'Eko Electricity (EKEDC)', 12500, 4000, 'Prepaid meter went off mid-week. Need ₦12,500 so my kids can study at night.', hours: 70),
      _b(2, 'Data', 'MTN', 2000, 0, 'Freelance designer in Yaba. A ₦2,000 bundle gets my client project delivered on Friday.', hours: 100),
      _b(3, 'School Fees', 'University of Lagos (UNILAG)', 18000, 6000, 'Final-year student. Need ₦18,000 to clear my exam fees.', hours: 150),
      _b(4, 'Rent', 'Ajah Estate Management Ltd', 150000, 60000, 'Annual rent is due and I am ₦90,000 short. Steady job, delayed salary month.', hours: 400),
      _b(5, 'Hospital', 'Lagos Island General Hospital', 45000, 15000, 'Mum’s surgery is booked for Monday. Need ₦45,000 to complete the deposit.', hours: 20),
      _b(6, 'Electricity', 'Ikeja Electric (IKEDC)', 8000, 2500, 'Small shop owner in Ikeja. A token keeps my freezer and my stock running.', hours: 90),
      _b(7, 'Data', 'Airtel', 5000, 1000, 'Teaching JSS3 classes online. ₦5,000 of data covers me for the rest of the term.', hours: 300),
      _b(8, 'School Fees', 'Yaba College of Technology', 32000, 12000, 'Second-year HND student. ₦32,000 left before I can sit my exams.', hours: 250),
      _b(9, 'Rent', 'Surulere Realty Partners', 85000, 25000, 'New job starts in two weeks. Need ₦85,000 to cover rent until first salary.', hours: 320),
      _b(10, 'Hospital', 'Reddington Hospital, Victoria Island', 120000, 40000, 'Our newborn needs a few days in the incubator. We have covered part of the ₦120,000.', hours: 30),
      _b(11, 'Electricity', 'Abuja Electricity (AEDC)', 15000, 0, 'Single mum in Gwarinpa. Need ₦15,000 so the lights stay on for my twins’ homework.', loc: 'FCT Abuja', hours: 120),
      _b(12, 'Hospital', 'Aminu Kano Teaching Hospital', 60000, 20000, 'Dad’s dialysis sessions this month. Need ₦60,000 to complete the payment.', loc: 'Kano', hours: 26),
      _b(13, 'Rent', 'Rivers Property Managers', 70000, 0, 'Corps member in Port Harcourt. ₦70,000 short for my room until my allowance arrives.', loc: 'Rivers', status: 'Needs Review', trust: 44, why: ['Amount mismatch', 'New account'], hours: 500),
      _b(14, 'Data', 'Glo', 3000, 0, 'URGENT send money to my account now God bless you', loc: 'Oyo', status: 'Needs Review', trust: 31, why: ['Story asks for payment to a person', 'Reference format invalid'], hours: 100),
      _b(15, 'Hospital', 'Lagos University Teaching Hospital (LUTH)', 120000, 35000, 'Emergency appendix surgery tomorrow morning. Need ₦120,000 for the theatre deposit.', level: 'Emergency', hours: 14, reason: 'Hospital invoice', ageMin: 12, review: true),
      _b(16, 'Hospital', 'MedPlus Pharmacy', 28000, 0, 'Dad needs insulin and test strips this week. ₦28,000 clears the prescription.', level: 'Emergency', hours: 20, reason: 'Prescription bill'),
      _b(17, 'Electricity', 'Ikeja Electric (IKEDC)', 35000, 5000, 'Final disconnection notice on my shop meter. Need ₦35,000 before Friday.', level: 'Emergency', hours: 30, reason: 'Disconnection notice'),
      _b(18, 'Rent', 'Ajah Estate Management Ltd', 90000, 20000, '7-day eviction notice from my landlord. ₦90,000 clears the arrears.', level: 'Emergency', hours: 40, reason: 'Eviction notice'),
      _b(19, 'School Fees', 'WAEC (WASSCE registration)', 28000, 8000, 'WAEC registration closes tomorrow. I need ₦28,000 to sit my exams.', loc: 'Ogun', level: 'Emergency', hours: 22, reason: 'Exam deadline', ageMin: 41, review: true),
      _b(20, 'Hospital', 'Ahmadu Bello University Teaching Hospital (ABUTH)', 45000, 10000, 'Dialysis session due tonight. Need ₦45,000 to keep my treatment on schedule.', loc: 'Kaduna', level: 'Emergency', hours: 8, reason: 'Hospital invoice'),
      _b(21, 'Data', 'MTN', 6000, 1000, 'Online exam portal opens Monday. ₦6,000 of data gets me through the week.', level: 'Urgent', hours: 80),
      _b(22, 'Electricity', 'Ibadan Electricity (IBEDC)', 20000, 4000, 'Prepaid meter has been off for two days. Need ₦20,000 to restore light for my family.', loc: 'Oyo', level: 'Urgent', hours: 100),
      _b(23, 'School Fees', 'Federal Polytechnic Ilaro', 40000, 12000, 'Second-semester fees are due next week. Need ₦40,000 to stay in class.', loc: 'Ogun', level: 'Urgent', hours: 120),
      _b(24, 'Cable TV', 'DSTV', 24500, 0, 'My elderly mother’s DSTV expires Friday. She follows church services on it.', level: 'Urgent', hours: 110),
      _b(25, 'Water', 'Lagos Water Corporation', 15000, 3000, 'Water bill arrears of ₦15,000. Our estate tap may be cut next week.', level: 'Urgent', hours: 130),
      _b(26, 'Government', 'FRSC vehicle licence', 20000, 0, 'Need ₦20,000 to renew my commercial vehicle licence so I can keep driving.', level: 'Urgent', hours: 150),
      _b(27, 'Transport', 'LAGBUS (BRT card)', 5000, 0, 'Weekly BRT card top-up so I can get to my apprenticeship every day.', level: 'Normal', hours: 400),
      _b(28, 'Insurance', 'Leadway Assurance', 30000, 5000, 'Third-party insurance renewal for my work van. ₦30,000 keeps me legal on the road.', level: 'Normal', hours: 500),
      _b(29, 'Hospital', 'Hygeia HMO', 18000, 0, 'HMO premium for my diabetic father is due next month. Need ₦18,000.', level: 'Normal', hours: 500),
      _b(30, 'Rent', 'Service charge (facility manager)', 25000, 5000, 'Estate service charge for the quarter. Need ₦25,000 to avoid late fees.', level: 'Normal', hours: 350),
      _b(31, 'School Fees', 'JAMB (UTME and Direct Entry)', 8500, 0, 'Registering for next year’s UTME. Need ₦8,500 for the registration fee.', loc: 'Kano', level: 'Normal', hours: 600),
      _b(32, 'Other', 'Loan repayment (any lender)', 12000, 2000, 'One missed loan repayment away from penalties. Need ₦12,000 to catch up.', level: 'Urgent', hours: 160),
      _b(33, 'Electricity', 'Eko Electricity (EKEDC)', 9000, 2000, 'Prepaid meter off since Monday. Need ₦9,000 for a token.', level: 'Urgent', hours: 60, source: 'WhatsApp', review: true),
      _b(34, 'School Fees', 'Yaba College of Technology', 15000, 0, 'Exam fee deadline this Friday. Need ₦15,000.', level: 'Urgent', hours: 80, source: 'WhatsApp', status: 'Needs Review', trust: 52, why: ['Reference format unusual'], review: true),
      _b(35, 'Hospital', 'Lagos Island General Hospital', 22000, 4000, 'Child needs urgent medication. Need ₦22,000.', level: 'Emergency', hours: 10, source: 'WhatsApp', reason: 'Prescription bill', ageMin: 18, review: true),
      _b(36, 'Rent', 'Surulere Realty Partners', 40000, 0, 'Rent shortfall for November. Need ₦40,000.', level: 'Normal', hours: 300, source: 'USSD', review: true),
      _b(101, 'School Fees', 'Lagos State University (LASU)', 25000, 25000, 'Fees cleared. Thank you, kind strangers.', level: 'Normal', hours: 600, mine: true),
      _b(102, 'Electricity', 'Eko Electricity (EKEDC)', 10000, 3500, 'Prepaid token for the month.', level: 'Normal', hours: 700, mine: true),
    ];
    return l;
  }

  static List<Partner> partners() => [
        Partner(id: 1, name: 'Grace Chapel, Lekki', type: 'Church', trust: 92, vouches: 14, members: ['Mrs Bello', 'Deacon Ade', 'Pastor Tunde']),
        Partner(id: 2, name: 'Central Mosque, Surulere', type: 'Mosque', trust: 95, vouches: 22, revoked: 1, members: ['Alhaji Musa', 'Imam Sadiq', 'Hajia Zainab']),
        Partner(id: 3, name: 'Hope Foundation', type: 'NGO', trust: 90, vouches: 9, members: ['Chioma E.', 'Ibrahim K.']),
        Partner(id: 4, name: 'Greenfield Secondary School', type: 'School', trust: 93, vouches: 17, members: ['Mr Okon', 'Mrs Ajayi']),
        Partner(id: 5, name: 'Baale Adebayo (Ajah)', type: 'Community leader', trust: 78, vouches: 6, revoked: 1, members: ['Elder Femi', 'Mama Sade']),
        Partner(id: 6, name: 'Balogun Market Traders Association', type: 'Market association', trust: 74, vouches: 12, revoked: 2, members: ['Iya Alaje', 'Chief Eze']),
        Partner(id: 7, name: 'Al-Noor Community Aid', type: 'NGO', status: 'Pending', trust: 70),
        Partner(id: 8, name: 'Mama Nkechi Women’s Group', type: 'Community leader', status: 'Suspended', trust: 31, vouches: 8, revoked: 3, members: ['Mama Nkechi']),
      ];

  static List<VouchReq> vouches() {
    final n = DateTime.now();
    VouchReq v(String id, String bill, int p, String st, String note, int hoursAgo) =>
        VouchReq(id: id, billId: bill, partnerId: p, status: st, note: note, ts: n.subtract(Duration(hours: hoursAgo)));
    return [
      v('v0', '3', 4, 'Vouched', 'Known student', 30), v('v1', '8', 4, 'Vouched', '', 20),
      v('v2', '4', 5, 'Vouched', 'Long-time resident', 50), v('v3', '9', 2, 'Vouched', '', 8),
      v('v4', '12', 6, 'Revoked', 'Bill did not match records', 70), v('v5', '2', 1, 'Pending', '', 2),
      v('v6', '6', 1, 'Pending', '', 5), v('v7', '7', 2, 'Pending', '', 3),
    ];
  }

  static void applyVouches(List<Bill> bills, List<Partner> partners) {
    for (final e in {'3': 4, '8': 4, '4': 5, '9': 2}.entries) {
      final b = firstWhereOrNull(bills, (x) => x.id == e.key);
      final p = firstWhereOrNull(partners, (x) => x.id == e.value);
      if (b == null || p == null) continue;
      b.vouchBy = p.name;
      b.vouchPid = p.id;
      b.vouchBoost = 8;
      b.trust = (b.trust + 8).clamp(0, 100).toInt();
    }
  }

  static List<MatchFund> funds() => [
        MatchFund(id: 1, company: 'Zenith Logistics', cat: 'School Fees', perDonation: 10000, budget: 50000, used: 12000),
        MatchFund(id: 2, company: 'Kora Telecom', cat: 'Data', perDonation: 5000, budget: 30000, used: 5000),
        MatchFund(id: 3, company: 'GreenGrid Energy', cat: 'Electricity', perDonation: 10000, budget: 40000, used: 40000),
        MatchFund(id: 4, company: 'Harvest Insurance', cat: 'Hospital', perDonation: 20000, budget: 80000, used: 15000, on: false),
      ];

  static List<MatchRecord> matchRecords() => [
        MatchRecord(1, '3', 6000, 'Zenith Logistics', 'School Fees', false),
        MatchRecord(1, '8', 6000, 'Zenith Logistics', 'School Fees', false),
        MatchRecord(2, '2', 5000, 'Kora Telecom', 'Data', true),
        MatchRecord(3, '1', 10000, 'GreenGrid Energy', 'Electricity', true),
      ];

  static List<Plan> plans() => [
        Plan(id: 'p1', who: 'You', amount: 3000, freq: 'weekly', cats: ['Electricity', 'Data'], cap: 12000, start: '2026-11-02', status: 'Paused'),
        Plan(id: 'p2', who: 'Sponsor #2481', amount: 5000, freq: 'weekly', cats: ['School Fees'], cap: 20000, spent: 10000, start: '2026-10-05'),
        Plan(id: 'p3', who: 'Sponsor #3307', amount: 10000, freq: 'monthly', cats: ['Hospital'], cap: 30000, spent: 10000, start: '2026-09-15'),
        Plan(id: 'p4', who: 'Chidi N.', amount: 2000, freq: 'weekly', emergencyFirst: false, cap: 8000, spent: 8000, start: '2026-09-01', status: 'Paused'),
      ];

  static List<Scheduled> scheduled() {
    final n = DateTime.now();
    return [
      Scheduled(id: 'sc1', planId: 'p2', billId: '3', amount: 5000, when: n.add(const Duration(hours: 14)), biller: 'University of Lagos (UNILAG)', cat: 'School Fees', who: 'Sponsor #2481'),
      Scheduled(id: 'sc2', planId: 'p3', billId: '5', amount: 10000, when: n.add(const Duration(hours: 20)), biller: 'Lagos Island General Hospital', cat: 'Hospital', who: 'Sponsor #3307'),
    ];
  }

  static List<Friend> friends() => [
        Friend('Chidi N.', 'done'), Friend('Bisi A.', 'pending'), Friend('Emeka O.', 'invited'),
        Friend('Zainab M.', 'pending'), Friend('Tolu B.', 'done'), Friend('Ngozi E.', 'invited'),
      ];

  static List<ReportRow> reports() => [
        ReportRow(billId: '4', reason: 'Wrong amount', severity: 'Medium'),
        ReportRow(billId: '10', reason: 'Scam story', severity: 'High', status: 'Investigating', note: 'Asked the hospital to confirm the balance'),
        ReportRow(billId: '6', reason: 'Duplicate', severity: 'Low', status: 'Resolved', note: 'Same meter, different month'),
        ReportRow(billId: '3', reason: 'Fake bill', severity: 'High'),
      ];

  static List<UserRow> users() => [
        UserRow('Amaka Okafor (you)', 'Both', 1, 90, 'Active'), UserRow('Tunde A.', 'Requester', 2, 84, 'Active'),
        UserRow('Ngozi E.', 'Requester', 1, 72, 'Active'), UserRow('Sponsor #2481', 'Sponsor', 3, 97, 'Active'),
        UserRow('Ibrahim S.', 'Requester', 1, 38, 'Suspended'), UserRow('Chidi N.', 'Sponsor', 2, 88, 'Active'),
        UserRow('Bola K.', 'Requester', 2, 61, 'Active'), UserRow('Sponsor #3307', 'Sponsor', 1, 80, 'Active'),
        UserRow('Fake Promise', 'Requester', 1, 12, 'Blacklisted'),
      ];

  static List<AuditEntry> audit() => [
        'Approved bill Ikeja Electric (₦8,000)', 'Rejected a bill (duplicate meter)', 'Trust threshold set to 60',
        'Suspended user Ibrahim S.', 'Blacklisted user Fake Promise', 'Refunded payment AP-2VB6HM',
      ].map((t) => AuditEntry(t)).toList();

  static List<UssdSession> ussd() {
    final n = DateTime.now();
    UssdSession u(String p, String r, int h) => UssdSession(p, r, n.subtract(Duration(hours: h)));
    return [u('0803•••4521', 'Posted a bill', 3), u('0816•••9090', 'Checked status', 5), u('0907•••1180', 'Sponsored a bill', 7), u('0701•••2233', 'Emergency help', 11), u('0812•••6600', 'Timed out', 14), u('0805•••7741', 'Posted a bill', 20)];
  }

  static List<Story> stories() => const [
        Story('The exam fees are cleared and I can sit my papers. Thank you, stranger. 💚', 'Student, Lagos'),
        Story('Light is back at home. My kids can read at night again.', 'Parent, Ikeja'),
        Story('Mum’s surgery went well. We are so grateful.', 'Family, Lagos Island'),
        Story('Data sorted and the project was delivered on time. God bless you.', 'Designer, Yaba'),
      ];

  static List<AppNotification> notifications() {
    final n = DateTime.now();
    AppNotification a(String id, String k, String ic, String t, int min, bool r) =>
        AppNotification(id: id, text: t, kind: k, icon: ic, ts: n.subtract(Duration(minutes: min)), read: r);
    return [
      a('n1', 'emg', '🚨', 'New emergency near your interests: Hospital bill at LUTH needs ₦85,000', 5, false),
      a('n2', 'pay', '💸', 'Someone paid ₦3,500 to your Eko Electricity bill', 120, false),
      a('n3', 'bill', '🎉', 'Your LASU school fees bill is fully funded', 1440, false),
      a('n4', 'bill', '✅', 'Your bill was verified and is Live', 2880, true),
      a('n5', 'sys', '🏅', 'Badge earned: Bronze Sponsor', 4320, true),
      a('n6', 'sys', '🎁', 'Referral reward: Tolu B. sponsored their first bill', 5760, true),
      a('n7', 'sys', '🔐', 'Security alert: new login from Lagos on this device', 7200, true),
      a('n8', 'bill', '⛔', 'Your bill was rejected: duplicate meter number', 8640, true),
      a('n9', 'pay', '🏦', 'Paid to biller: ₦10,000 reached University of Lagos (UNILAG)', 11520, true),
      a('n10', 'bill', '🧾', 'Your bill was submitted and is being checked', 14400, true),
    ];
  }

  static List<Receipt> receipts() {
    final n = DateTime.now();
    Receipt r(String id, String bill, String biller, String cat, int amt, int fee, int tip, int days, bool emg, bool cleared) => Receipt(
        id: id, billId: bill, biller: biller, cat: cat, amt: amt, fee: fee, tip: tip, token: confirmToken(cat),
        t0: n.subtract(Duration(days: days)), date: n.subtract(Duration(days: days)), emergency: emg, cleared: cleared);
    return [
      r('AP-1M8XTP', '3', 'University of Lagos (UNILAG)', 'School Fees', 10000, 200, 0, 8, true, true),
      r('AP-7QW3ZD', '6', 'Ikeja Electric (IKEDC)', 'Electricity', 5000, 100, 200, 13, true, false),
      r('AP-4F9K2A', '2', 'MTN', 'Data', 2000, 40, 0, 16, false, true),
    ];
  }

  /// Payments made to the signed-in user's own bills (requester side).
  static List<Receipt> incoming() => [
        Receipt(id: 'AP-INC001', billId: '102', biller: 'Eko Electricity (EKEDC)', cat: 'Electricity', amt: 3500, token: '1234-5678-9012-3456'),
        Receipt(id: 'AP-INC002', billId: '101', biller: 'Lagos State University (LASU)', cat: 'School Fees', amt: 25000, token: 'CONF-8KD2LQ'),
      ];

  static List<PayRow> ledger() {
    final n = DateTime.now();
    PayRow p(String id, String b, int amt, int fee, String st, {int min = 0, bool uc = false, String conf = ''}) =>
        PayRow(id: id, biller: b, amt: amt, fee: fee, status: st, since: n.subtract(Duration(minutes: min)), everUnconfirmed: uc, conf: conf);
    return [
      p('AP-1M8XTP', 'University of Lagos (UNILAG)', 10000, 200, 'Success'), p('AP-7QW3ZD', 'Ikeja Electric (IKEDC)', 5000, 100, 'Success'),
      p('AP-4F9K2A', 'MTN', 2000, 40, 'Success'), p('AP-9T2LQ8', 'Lagos Island General Hospital', 15000, 300, 'Success'),
      p('AP-3KD7ZP', 'Airtel', 1000, 20, 'Failed'), p('AP-8NX4RC', 'Eko Electricity (EKEDC)', 4000, 80, 'Pending', conf: 'proc'),
      p('AP-2VB6HM', 'Yaba College of Technology', 12000, 240, 'Refunded', uc: true), p('AP-6PQ1WD', 'Reddington Hospital, Victoria Island', 40000, 800, 'Success'),
      p('AP-7HD3KQ', 'Ikeja Electric (IKEDC)', 8000, 160, 'Unconfirmed', min: 40, uc: true, conf: 'unconf'),
      p('AP-2MZ8LC', 'DSTV', 6000, 120, 'Unconfirmed', min: 95, uc: true, conf: 'unconf'),
      p('AP-5JT1VR', 'Airtel', 2500, 50, 'Success'), p('AP-3QY6DE', 'LASG fees and levies', 12000, 240, 'Success'),
      p('AP-8LB2MP', 'Lagos Water Corporation', 4500, 90, 'Success'), p('AP-6CN7XH', 'Leadway Assurance', 15000, 300, 'Success'),
    ];
  }
}
