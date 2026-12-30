'use strict';
const byId=id=>document.getElementById(id);
const root=document.documentElement;
byId('settings').onclick=()=>{
  byId('panel').hidden=!byId('panel').hidden;
  byId('settings').setAttribute('aria-expanded',String(!byId('panel').hidden));
};
for(const id of ['size','palette','simple','contrast']){
  const el=byId(id);
  const apply=()=>{
    if(id==='size')root.style.fontSize=el.value;
    else if(id==='palette')root.dataset.palette=el.value;
    else root.classList.toggle(id,el.checked);
  };
  try {
    const val=localStorage.getItem('reading-'+id);
    if(val!==null){
      if(el.type==='checkbox')el.checked=val==='true';
      else if([...el.options].some(o=>o.value===val))el.value=val;
    }
  } catch {}
  apply();
  el.onchange=()=>{
    apply();
    try{localStorage.setItem('reading-'+id,el.type==='checkbox'?el.checked:el.value)}catch{}
  };
}
byId('read').onclick=()=>{
  if(!window.speechSynthesis){byId('read').textContent='Read aloud unavailable';return}
  speechSynthesis.cancel();
  const message=new SpeechSynthesisUtterance(byId('content').innerText);
  message.lang=root.lang;
  speechSynthesis.speak(message);
};
byId('stop').onclick=()=>window.speechSynthesis?.cancel();
window.addEventListener('pagehide',()=>window.speechSynthesis?.cancel());
window.addEventListener('pageshow',e=>{if(e.persisted)location.reload()});
// Draft navigation and payment vocabulary. Only translate fixed interface labels.
const langs=['en','pcm','yo','ha','ig'];
const words={
  'User dashboard':['My page','Ojú ìṣàkóso mi','Shafina','Ibe m'],
  'Moderator dashboard':['Page to check bills','Ojú àyẹ̀wò owó','Shafin mai dubawa','Ibe onye nyocha'],
  'Admin dashboard':['Admin page','Ojú alábòójútó','Shafin mai gudanarwa','Ibe onye nchịkwa'],
  'Super admin dashboard':['Main admin page','Ojú olórí àbójútó','Shafin babban mai gudanarwa','Ibe onye isi nchịkwa'],
  'Sign in':['Enter','Wọlé','Shiga','Banye'],
  'Sign out':['Comot','Jáde','Fita','Pụọ'],
  'Sponsor a bill':['Help pay bill','San owó fún ẹlòmíì','Biya wa wani','Kwụọ ụgwọ'],
  'My bills':['My bills','Àwọn owó mi','Kuɗaɗena','Ụgwọ m'],
  'My circles':['My groups','Àwọn ẹgbẹ́ mi','Ƙungiyoyina','Otu m'],
  'Create a circle':['Create group','Dá ẹgbẹ́ sílẹ̀','Ƙirƙiri ƙungiya','Mepụta otu'],
  'Create circle':['Create group','Dá ẹgbẹ́ sílẹ̀','Ƙirƙiri ƙungiya','Mepụta otu'],
  'Post a bill':['Post bill','Fi owó sílẹ̀','Saka biyan kuɗi','Tinye ụgwọ'],
  'Submit for review':['Send for check','Firanṣẹ́ fún àyẹ̀wò','Aika don dubawa','Ziga maka nyocha'],
  'Review bills':['Check bills','Ṣàyẹ̀wò àwọn owó','Duba kuɗaɗe','Nyochaa ụgwọ'],
  'Payment issues':['Payment wahala','Ìṣòro ìsanwó','Matsalar biyan kuɗi','Nsogbu ịkwụ ụgwọ'],
  'Accounts':['Accounts','Àwọn àkọọ́lẹ̀','Asusu','Akaụntụ'],
  'Billers':['Billers','Àwọn olùgba owó','Masu karɓar kuɗi','Ndị nata ụgwọ'],
  'Audit log':['Record of actions','Àkọsílẹ̀ iṣẹ́','Tarihin ayyuka','Ndekọ ọrụ'],
  'Review sponsorship':['Check payment','Ṣàyẹ̀wò ìsanwó','Duba biyan kuɗi','Nyochaa ịkwụ ụgwọ'],
  'Refresh':['Check again','Tún un ṣe','Sabunta','Megharịa'],
  'Available':['Wetin remain','Owó tó kù','Ragowa','Ego fọdụrụ'],
  'Budget':['Budget','Ètò owó','Kasafi','Ego e debere'],
  'Reserved':['Money we hold','Owó tá a dì','An riƙe','Ego e jidere'],
  'Confirmed':['Dem confirm am','A ti fìdí rẹ̀ múlẹ̀','An tabbatar','Ekwenyere'],
  'Refunded':['Money don return','A ti dá owó padà','An mayar','Eweghachiri'],
  'Payment history':['Past payments','Ìtàn ìsanwó','Tarihin biyan kuɗi','Akụkọ ịkwụ ụgwọ'],
  'Request refund':['Ask for refund','Béèrè fún ìdápadà','Nemi a mayar da kuɗi','Rịọ ka eweghachi ego'],
  'Cancel':['Leave am','Fagilé','Soke','Kagbuo']
};
const language=byId('language');
const labels=[...document.querySelectorAll('h1,h2,nav a,button,summary,dt,form a')].filter(el=>el.children.length===0 && Object.hasOwn(words,el.textContent) && !(el.tagName==='H3' && el.textContent!=='Payment history')).map(el=>[el,el.textContent]);
function translate(){
  const index=langs.indexOf(language.value);
  root.lang=index>0?language.value+'-NG':'en-NG';
  for(const [el,key] of labels)el.textContent=index>0?words[key][index-1]:key;
}
try{const lang=localStorage.getItem('reading-language');if(langs.includes(lang))language.value=lang}catch{}
language.onchange=()=>{translate();try{localStorage.setItem('reading-language',language.value)}catch{}};
translate();

if ('serviceWorker' in navigator) navigator.serviceWorker.register('/pilot-worker.js').catch(()=>{});
