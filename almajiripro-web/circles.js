// Local mock only. The same Dart circle ledger runs in Flutter and here.
function seedCircleMember(){
  if(!S.accts.some(a=>a.email==='member@almajiripro.ng'||a.id==='demo-member')){
    S.accts.push({id:'demo-member',name:'Tunde Ade',phone:'',email:'member@almajiripro.ng',
      pw:'Demo1234',u:{n:'Tunde A. (you)',st:'Active',role:'Both',tier:1,trust:80}});
  }
}
function circleCurrent(){
  const stored=JSON.parse(localStorage.getItem('ap4')||'{}');
  return (stored.circleVersion||0)===(S.circleVersion||0);
}
function circleCall(op,args={}){
  const actor=S.signed && cur().id===S.cur && ME().st==='Active'?String(S.cur):'';
  const result=JSON.parse(circleDispatch(JSON.stringify({...args,op,actor,now:Date.now(),lang:S.lang,rows:S.circles||[]})));
  if(result.rows){
    // Write progress and ledger together. Never silently drop a failed write.
    const previous=new Map();
    try{
      if(!circleCurrent())return {error:'Another tab changed the circle. Reload this page.'};
      for(const {bill,delta} of result.changes){
        const records=[...S.bills,...S.mine,...Object.values(S.pd).flatMap(d=>d.mine||[])];
        for(const b of new Set(records.filter(b=>String(b.id)===bill))){
          previous.set(b,b.got);
          b.got=Math.max(0,b.got+delta);
        }
      }
      const circleVersion=(S.circleVersion||0)+1;
      localStorage.setItem('ap4',JSON.stringify({...S,circles:result.rows,circleVersion}));
      S.circles=result.rows;
      S.circleVersion=circleVersion;
    }catch(_){
      for(const [b,got] of previous)b.got=got;
      return {error:'Cannot save this change. Check browser storage.'};
    }
  }
  return result;
}
function circlePicker(){
  const {groups,words}=circleCall('read');
  const choices=groups.filter(c=>c.canSpend);
  if(!choices.length && !PS.circle)return '';
  return `<label>${words['Pay with']}<select class="in" id="circlePicker" onchange="PS.circle=this.value;sum()">
    <option value="">${words.Personal}</option>
    ${choices.map(c=>`<option value="${esc(c.id)}" ${PS.circle===c.id?'selected':''}>${esc(c.name)} · ${N(c.available)}</option>`).join('')}
    ${PS.circle&&!choices.some(c=>c.id===PS.circle)?'<option disabled selected>Circle unavailable</option>':''}
    </select></label><div id="circleWarning" role="status"></div>`;
}
function circleCheckout(op){
  const b=bill();
  const exact=d=>d.on&&d.n===b.biller&&d.cat===b.cat&&d.max>=b.need;
  const valid=canSponsor(b)&&String(b.num||'').trim()
    &&BILL().some(exact)&&S.billers.some(exact);
  const amount=PS.m==='custom'?(/^\d+$/.test(PS.c)?Number(PS.c):0):payAmt(b);
  return circleCall(op,{bill:String(PS.id),category:b?.cat,target:valid?b.biller:null,remaining:valid?b.need-b.got:0,
    id:PS.circle,amount,tip:PS.tip,key:PS.key,timeout:!!PS.nf,fail:!!PS.fail});
}
function circlePay(){
  if(PS.busy)return;
  PS.busy=true;
  const {error}=circleCheckout('pay');
  if(error){
    PS.busy=false;
    $('#circleWarning').textContent=error;
    return;
  }
  closeSheet();
  render();
  openCircles(PS.circle);
}
function circleReview(){
  const {groups}=circleCall('read');
  return groups.flatMap(c=>c.payments.filter(p=>p.status==='unconfirmed').map(p=>
    `<p>Circle review · ${esc(p.id)} · ${esc(p.biller)} · ${N(p.total)}</p><button class="circleBtn" onclick="openCircles()">Sponsor Circles</button>`)).join('');
}
function openCircles(id='',keep=false){
  const dialog=$('#circleDialog'),scroll=dialog.scrollTop;
  const {groups,words}=circleCall('read');
  const t=k=>words[k]||k;
  const name=uid=>uid===String(S.cur)?'You':esc(S.accts.find(a=>String(a.id)===uid)?.name.split(' ')[0]||'Member');
  const c=groups.find(g=>g.id===id);
  const btn=(label,action,i='',primary=false)=>`<button type="button" class="${primary?'main':''}" data-action="${action}" data-idx="${i}">${label}</button>`;
  const budget=`<label>${t('Budget (₦)')}<input required name="budget" inputmode="numeric" value="${c?c.budget:''}" maxlength="11"></label>`;
  const form=(action,fields,submit)=>`<form data-form="${action}">${fields}<button class="main">${t(submit)}</button><div role="alert"></div></form>`;
  const members=c?Object.entries(c.members):[];
  const balances=c?`<section class="balance"><div>${t('Available')}</div><strong>${N(c.available)}</strong>
   <progress aria-label="Budget used" value="${c.budget-c.available}" max="${c.budget}"></progress>
   ${[['Budget',c.budget],['Reserved',c.reserved],['Confirmed',c.spent],['Refunded',c.refunded]].map(([k,v])=>`<div>${t(k)} <b>${N(v)}</b></div>`).join('')}</section>`:'';
  const history=c?c.payments.map((p,i)=>`<section class="receipt"><b>${esc(p.biller)}</b>
    <div role="status">${t(p.label)}</div><small>${esc(p.id)}</small><p>Bill ${N(p.amount)} · Fee ${N(p.fee)} · Tip ${N(p.tip)}</p><b>Total ${N(p.total)}</b>
    ${p.status==='unconfirmed'?'<p>Sent for review. The amount stays reserved.</p>':''}
    ${p.canResolve?btn(t('Retry confirmation'),'retry',i)+btn(t('Request refund'),'refund',i):''}</section>`).join(''):'';
  const content=c?`${balances}
    ${c.payments.length?`<p role="status">Latest · <b>${t(c.payments[0].label)}</b><br>${esc(c.payments[0].biller)} · ${N(c.payments[0].total)}</p>`:''}
    ${c.canSpend?btn(t('Choose a bill'),'choose','',true)+'<p>Select this circle under “Pay with” at checkout.</p>':t('View only')}
    <h3>${t('Payment history')}</h3>${history||t('No payments yet')}
    <h3>${t('Members')}</h3><p>${name(c.owner)} · ${t('Owner')}</p>
    ${members.map(([uid,ok],i)=>`<section>${name(uid)} · ${t(ok?'Can spend':'View only')}
      ${c.owns?btn(t(ok?'Stop spending':'Allow spending'),ok?'block':'allow',i)+btn(t('Remove'),'remove',i):''}</section>`).join('')}
    ${c.owns?form('member','<p>Use a local account. New members can only view.</p><label>Email or phone<input required maxlength="120" name="contact" placeholder="member@almajiripro.ng"></label>','Add member')+form('budget',budget,'Change budget'):''}`:
    `<p>Pool a mock budget with friends, a church or a company on this device.</p>
    ${groups.map((g,i)=>btn(esc(g.name)+' · '+t('Available')+' '+N(g.available),'open',i)).join('')||t('No circles yet')}
    ${form('create',`<label>${t('Circle name')}<input required name="name" maxlength="48"></label>`+budget,'Create circle')}`;
  const active=dialog.contains(document.activeElement)?document.activeElement:null;
  const draft=keep&&active?.form?[active.name,active.value]:null;
  dialog.dataset.id=id;
  dialog.innerHTML=`<div class="xs"><div class="circleTop">${c?btn('← Back','back'):''}${btn('Read aloud','read')}${btn('Done','close')}</div>
    <h2 id="circleTitle" tabindex="-1">${c?esc(c.name):t('Sponsor Circles')}</h2>${paymentNotice}
    <div role="alert" id="circleError"></div>${content}</div>`;
  dialog.onsubmit=e=>{
    e.preventDefault();
    const data=new FormData(e.target),op=e.target.dataset.form;
    const raw=String(data.get('budget')).trim();
    const budget=/^(?:[0-9]+|[0-9]{1,3}(?:,[0-9]{3})+)$/.test(raw)?Number(raw.replaceAll(',','')):0;
    const contact=String(data.get('contact')||'').trim().toLowerCase();
    const a=contact&&S.accts.find(a=>a.email?.toLowerCase()===contact||(okP(contact)&&normP(a.phone)===normP(contact)));
    const result=op==='member'&&(!a||(a.id===S.cur?ME():S.pd[a.id]?.u||a.u)?.st!=='Active')?
      {error:'Use an active account on this device.'}:circleCall(op,{id,name:data.get('name'),budget,action:'add',account:a?String(a.id):''});
    if(result.error)e.target.querySelector('[role=alert]').textContent=result.error;
    else openCircles(result.id||id,op==='member');
  };
  dialog.onclick=e=>{
    const b=e.target.closest('button[data-action]');
    if(!b)return;
    const {action,idx}=b.dataset;
    if(action==='close')return dialog.close();
    if(action==='back')return openCircles();
    if(action==='read')return say(dialog.innerText);
    if(action==='open')return openCircles(groups[idx].id);
    if(action==='choose'){
      dialog.close(); S.mode='sponsor';S.view='app';go('disc');toast('Select your circle under “Pay with”.');return;
    }
    const result=['retry','refund'].includes(action)?
      circleCall('resolve',{id,ref:c.payments[idx].id,refund:action==='refund'}):
      circleCall('member',{id,account:members[idx][0],action});
    if(result.error)$('#circleError').textContent=result.error;
    else openCircles(id,true);
  };
  dialog.onclose=()=>{dialog.replaceChildren();dialog.onclick=dialog.onsubmit=null};
  if(!dialog.open)dialog.showModal();
  if(draft&&draft[0]){
    const input=dialog.querySelector('input[name="'+draft[0]+'"]');
    if(input){input.value=draft[1];input.focus()}
  }else $('#circleTitle').focus({preventScroll:true});
  dialog.scrollTop=keep?scroll:0;
}
function circleTick(){
  if(!S.circles?.some(g=>g.payments.some(p=>['sent','processing','refundPending'].includes(p.status))))return;
  const result=circleCall('tick');
  if(!result.rows)return;
  const dialog=$('#circleDialog');
  if(dialog.open)openCircles(dialog.dataset.id,true);
  if(S.signed&&(S.view==='adm'||S.tab==='disc'))render();
}
