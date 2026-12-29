/// Draft circle vocabulary, in Pidgin, Yoruba, Hausa and Igbo order.
const circleWords = {
  'Sponsor Circles': [
    'Sponsor groups',
    'Àwọn ẹgbẹ́ olùrànlọ́wọ́',
    'Ƙungiyoyin tallafi',
    'Otu ndị nkwado',
  ],
  'Create circle': [
    'Create group',
    'Dá ẹgbẹ́ sílẹ̀',
    'Ƙirƙiri ƙungiya',
    'Mepụta otu',
  ],
  'Circle name': ['Group name', 'Orúkọ ẹgbẹ́', 'Sunan ƙungiya', 'Aha otu'],
  'Budget (₦)': ['Budget (₦)', 'Ètò owó (₦)', 'Kasafi (₦)', 'Ego e debere (₦)'],
  'Available': ['Wetin remain', 'Owó tó kù', 'Ragowa', 'Ego fọdụrụ'],
  'Budget': ['Budget', 'Ètò owó', 'Kasafi', 'Ego e debere'],
  'Reserved': ['Money we hold', 'Owó tá a dì', 'An riƙe', 'Ego e jidere'],
  'Confirmed': [
    'Dem confirm am',
    'A ti fìdí rẹ̀ múlẹ̀',
    'An tabbatar',
    'Ekwenyere',
  ],
  'Refunded': [
    'Money don return',
    'A ti dá owó padà',
    'An mayar',
    'Eweghachiri ego',
  ],
  'Members': ['Members', 'Àwọn ọmọ ẹgbẹ́', 'Mambobi', 'Ndị otu'],
  'Owner': ['Owner', 'Olùdásílẹ̀', 'Mai ƙungiya', 'Onye nwe otu'],
  'View only': ['Fit only look', 'Wò ó nìkan', 'Duba kawai', 'Naanị lelee'],
  'Can spend': ['Fit pay', 'Ó lè sanwó', 'Zai iya biya', 'Nwere ike ịkwụ'],
  'Allow spending': [
    'Allow payment',
    'Fàyè gba sísanwó',
    'Ba da izinin biya',
    'Nye ikike ịkwụ',
  ],
  'Stop spending': [
    'Stop payment',
    'Dá sísanwó dúró',
    'Hana biya',
    'Kwụsị ikike ịkwụ',
  ],
  'Remove': ['Comot', 'Yọ kúrò', 'Cire', 'Wepụ'],
  'Add member': [
    'Add person',
    'Fi ọmọ ẹgbẹ́ kún un',
    'Ƙara mamba',
    'Tinye onye otu',
  ],
  'Change budget': [
    'Change budget',
    'Yí ètò owó padà',
    'Canja kasafi',
    'Gbanwee ego',
  ],
  'Payment history': [
    'Payments we don make',
    'Ìtàn ìsanwó',
    'Tarihin biyan kuɗi',
    'Akụkọ ịkwụ ụgwọ',
  ],
  'Choose a bill': [
    'Pick bill',
    'Yan owó láti san',
    'Zaɓi takarda',
    'Họrọ ụgwọ',
  ],
  'Pay with': ['Use pay', 'Fi sanwó', 'Biya da', 'Jiri kwụọ'],
  'Personal': ['My own', 'Ti ara mi', 'Na kaina', 'Nke m'],
  'Request refund': [
    'Ask for refund',
    'Béèrè ìdápadà',
    'Nemi a mayar da kuɗi',
    'Rịọ nkwụghachi',
  ],
  'Retry confirmation': [
    'Check am again',
    'Ṣàyẹ̀wò lẹ́ẹ̀kan sí i',
    'Sake tabbatarwa',
    'Kwenye ọzọ',
  ],
  'Payment sent': [
    'Dem don send payment',
    'A ti fi owó ránṣẹ́',
    'An aika kuɗi',
    'Ezipụla ego',
  ],
  'Processing': [
    'Dem dey process am',
    'À ń ṣiṣẹ́ lórí rẹ̀',
    'Ana aiki',
    'A na-ahazi',
  ],
  'Unconfirmed': [
    'Dem never confirm am',
    'A kò tíì jẹ́rìí',
    'Ba a tabbatar ba',
    'Ekwenyeghị',
  ],
  'Confirmed by biller': [
    'Biller don confirm',
    'Olùgbà ti jẹ́rìí',
    'Mai karɓa ya tabbatar',
    'Onye nnata ekwenyela',
  ],
  'Refund pending': [
    'Refund dey come',
    'A ń dá owó padà',
    'Ana jiran maidawa',
    'A na-echere nkwụghachi',
  ],
  'Failed': ['E no work', 'Kò ṣeé ṣe', 'An kasa', 'Ọ dara'],
  'No payments yet': [
    'No payment yet',
    'Kò sí ìsanwó síbẹ̀',
    'Babu biyan kuɗi tukuna',
    'Enweghị ụgwọ a kwụrụ',
  ],
  'No circles yet': [
    'No group yet',
    'Kò sí ẹgbẹ́ síbẹ̀',
    'Babu ƙungiya tukuna',
    'Enweghị otu ugbu a',
  ],
};
String circleText(String key, String lang) {
  final index = const ['pcm', 'yo', 'ha', 'ig'].indexOf(lang);
  return index < 0 ? key : circleWords[key]?[index] ?? key;
}
