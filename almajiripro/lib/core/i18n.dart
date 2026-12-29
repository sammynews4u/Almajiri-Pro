import 'circle_words.dart';

/// Translations for the main UI labels, key phrases, bot and USSD prompts.
/// DRAFT: have native speakers review before launch.
/// To add a phrase, append it to [_en] AND to every list in [_tr] (same index).
const List<String> kLangs = ['en', 'pcm', 'yo', 'ha', 'ig'];
const Map<String, String> kLangNames = {'en': 'English', 'pcm': 'Pidgin', 'yo': 'Yoruba', 'ha': 'Hausa', 'ig': 'Igbo'};

const List<String> _en = [
  'Help me pay a bill', 'I need help with a bill', 'Create my free account', 'You’re all caught up',
  'Sponsor this bill', 'Paid directly to', 'Welcome back', 'Notifications', 'Accessibility', 'Post a Bill',
  'Share impact', 'Read aloud', 'My Impact', 'Continue', 'Discover', 'Emergency', 'Settings', 'My bills',
  'Profile', 'Sign in', 'Urgent', 'Normal',
  'Reply HELP for the menu.', 'What kind of bill is it?', 'Which biller? Pick one or type the name.',
  'Meter number or invoice reference?', 'How much is the bill?', 'Tell me your story in one or two lines.',
  'Here is your bill. Confirm?', 'Your bill is posted!', 'Notifications paused.', 'Check my bill status',
  'Sponsor a bill', 'Emergency help', 'Language', 'Exit',
];

const Map<String, List<String>> _tr = {
  'pcm': [
    'Help me pay bill', 'I need help with my bill', 'Open my free account', 'You don finish everything',
    'Help pay this bill', 'We pay direct to', 'Welcome back', 'Alert dem', 'Make am easy', 'Post bill',
    'Share wetin I do', 'Read am for me', 'Wetin I don do', 'Continue', 'Find bill', 'Emergency', 'Settings',
    'My bills', 'My Profile', 'Enter', 'E dey rush', 'Normal',
    'Reply HELP make you see the menu.', 'Wetin be the bill?', 'Which biller? Pick one or type the name.',
    'Meter number or invoice reference?', 'How much be the bill?', 'Tell me your story for one or two lines.',
    'See your bill. You wan confirm?', 'We don post your bill!', 'We don pause your alerts.',
    'Check how my bill dey', 'Help pay person bill', 'Emergency help', 'Language', 'Comot',
  ],
  'yo': [
    'Ràn mí lọ́wọ́ láti san bíìlì', 'Mo nílò ìrànlọ́wọ́ pẹ̀lú bíìlì', 'Ṣí àkáǹtì ọ̀fẹ́ mi', 'O ti parí gbogbo rẹ̀',
    'Ran bíìlì yìí lọ́wọ́', 'A san án tààrà fún', 'Káàbọ̀ padà', 'Àwọn ìkìlọ̀', 'Ìrọ̀rùn lílò', 'Fi bíìlì sílẹ̀',
    'Pín ipa mi', 'Kà á sókè', 'Ipa mi', 'Tẹ̀síwájú', 'Ṣàwárí', 'Pàjáwìrì', 'Ètò', 'Àwọn bíìlì mi',
    'Àkọọ́lẹ̀ mi', 'Wọlé', 'Kánjúkánjú', 'Déédé',
    'Fèsì HELP láti rí àtòkọ.', 'Irú bíìlì wo ni?', 'Ilé-iṣẹ́ wo ni? Yan ọ̀kan tàbí kọ orúkọ rẹ̀.',
    'Nọ́mbà mítà tàbí nọ́mbà ìwé-owó?', 'Èló ni bíìlì náà?', 'Sọ ìtàn rẹ ní ìlà kan tàbí méjì.',
    'Èyí ni bíìlì rẹ. Ṣé o fọwọ́ sí i?', 'A ti fi bíìlì rẹ síta!', 'A ti dá àwọn ìkìlọ̀ dúró.',
    'Wo ipò bíìlì mi', 'Ran bíìlì lọ́wọ́', 'Ìrànlọ́wọ́ pàjáwìrì', 'Èdè', 'Jáde',
  ],
  'ha': [
    'Taimaka min in biya lissafi', 'Ina bukatar taimako da lissafi', 'Buɗe asusu na kyauta', 'Ka gama komai',
    'Taimaka da wannan lissafi', 'Ana biya kai tsaye ga', 'Barka da dawowa', 'Sanarwa', 'Sauƙin amfani', 'Saka lissafi',
    'Raba tasirina', 'Karanta da murya', 'Tasirina', 'Ci gaba', 'Bincika', 'Gaggawa', 'Saituna', 'Lissafina',
    'Bayanina', 'Shiga', 'Da sauri', 'Na yau da kullum',
    'Rubuta HELP don ganin jerin.', 'Wane irin lissafi ne?', 'Wane mai karɓa ne? Zaɓi ɗaya ko rubuta sunan.',
    'Lambar mita ko lambar takardar lissafi?', 'Nawa ne lissafin?', 'Gaya min labarinka cikin layi ɗaya ko biyu.',
    'Ga lissafinka. Ka tabbatar?', 'An saka lissafinka!', 'An dakatar da sanarwa.',
    'Duba halin lissafina', 'Taimaka a biya lissafi', 'Taimakon gaggawa', 'Harshe', 'Fita',
  ],
  'ig': [
    'Nyere m aka ịkwụ ụgwọ', 'Achọrọ m enyemaka na ụgwọ', 'Meghee akaụntụ m n’efu', 'Ị mechaala ihe niile',
    'Nyere ụgwọ a aka', 'A kwụrụ ozugbo nye', 'Nnọọ ọzọ', 'Ọkwa', 'Mfe iji', 'Debe ụgwọ',
    'Kekọrịta mmetụta m', 'Gụọ ya n’olu', 'Mmetụta m', 'Gaa n’ihu', 'Chọpụta', 'Ihe mberede', 'Ntọala', 'Ụgwọ m',
    'Profaịlụ m', 'Banye', 'Ngwa ngwa', 'Nkịtị',
    'Zaghachi HELP ka ịhụ menu.', 'Kedu ụdị ụgwọ ọ bụ?', 'Kedu onye ị ga-akwụ ụgwọ? Họrọ otu ma ọ bụ dee aha.',
    'Nọmba mita ma ọ bụ nọmba akwụkwọ ụgwọ?', 'Ego ole ka ụgwọ ahụ bụ?', 'Gwa m akụkọ gị n’ahịrị otu ma ọ bụ abụọ.',
    'Lee ụgwọ gị. Ị kwenyere?', 'E debere ụgwọ gị!', 'E kwụsịrị ọkwa.',
    'Lelee ọnọdụ ụgwọ m', 'Nyere ụgwọ aka', 'Enyemaka mberede', 'Asụsụ', 'Pụọ',
  ],
};

/// Translate an English phrase. Falls back to English when no translation exists.
String tr(String en, String lang) {
  if (lang == 'en') return en;
  final i = _en.indexOf(en);
  final l = _tr[lang];
  if (i < 0 || l == null || i >= l.length) return circleText(en, lang);
  return l[i];
}
