
'use strict';
const $=s=>document.querySelector(s), set=(s,v)=>{$(s).innerHTML=v}, esc=v=>String(v??'').replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;');
const data=JSON.parse($('#data').textContent), pic=JSON.parse($('#pictures').textContent);
const {rooms:R,goals:G,inventory:I,dialogs:D,hud:H,rules:K,pairs:P}=data;
const rooms=Object.values(R), points=rooms.flatMap(r=>r.items), targets=Object.fromEntries(points.map(t=>[t.id,t]));
const goals=Object.values(G), byDisc={violet:'Фиолетовый',indigo:'Сине-фиолетовый',blue:'Синий'}, paths={gold:'Золотой',grey:'Серый',other:'Другой'};
const tabs={play:'Экраны',matrix:'Матрица действий',items:'Предметы',edges:'Переходы'};
const marks={L:'←',R:'→',T:'↑',B:'↓',TL:'↖',TR:'↗',BL:'↙',BR:'↘',Z:'⊕',back:'↩'};
const blue1='Первый Синий Резонатор',blue2='Второй Синий Резонатор',order='Распоряжение для караула', diary='Журнал', letter='Запечатанное письмо', center='Вставка Варна';
let r=R.bank,t=null,tab='play',show='pins',note='',reply='',mode='',armed='',ball=[],ghost=null,anim=0,timer=0,over='',sample=false;
const initial=()=>({bag:new Set(),collected:new Set(),seen:new Set(),done:new Set(),saw:new Set(),history:[],results:{},talk:0,tri:['Ф','Ф','Ф'],amp:['','','',''],fifo:0,mixes:new Set(),turn:0});
let s=initial(),checkpoint=null;
const taken=n=>s.collected.has(n), has=n=>s.bag.has(n), did=id=>s.done.has(id), saw=id=>s.saw.has(id), win=n=>s.results[G[n].start]===n;
const done=(...ids)=>ids.forEach(x=>s.done.add(x)), blue=()=>Number(has(blue1))+Number(has(blue2));
const targetRoom=id=>id.split('.')[0], pos=([x,y])=>`left:${x}px;top:${y}px`, box=([x,y,w,h])=>`${pos([x,y])};width:${w}px;height:${h}px`;
const button=(key,value,label,cls='button',extra='')=>`<button class="${cls}" data-${key}="${esc(value)}" ${extra}>${label}</button>`;
const chip=(key,val,label,extra='')=>button(key,val,label,'chip'+extra);
const title=k=>R[k].code+' · '+R[k].name;
const jump=(key,label)=>button('jump',key,esc(label||title(targetRoom(key))),'link');
const img=(key,cls='')=>pic[key]?`<img alt="" class="${cls}" src="${pic[key]}">`:'';
const option=(v,label,sel=false)=>`<option value="${esc(v)}" ${sel?'selected':''}>${esc(label)}</option>`;
const say=lines=>(lines||[]).map(([a,b])=>`<p><b>${esc(a)}</b> ${esc(b)}</p>`).join('');
const choice=g=>D[g.sid].choices.find(c=>c.number===g.number);
const total=(key)=>points.filter(x=>x[key]).length;
const links=Object.entries(I), countUses=links.reduce((a,[n,g])=>a+g.targets.length,0);
const namesOf=(n)=>P.filter(p=>p.a===n||p.b===n);
const sources=n=>R[I[n].room].items.find(o=>o.name===n)?.id||I[n].room;
const ref=n=>jump(sources(n),n);
const picKey=n=>n==='Журнал'?'@book':'i:'+n;
const label=n=>n==='Журнал'?'Личное':n.startsWith('Вставка')?n===center?'Центр':'Ребро':n.endsWith('Резонатор')?'Инструмент':n===order?'Выдача':'Предмет';
const price=n=>I[n].room;
const describe=n=>[I[n].inspect,I[n].keep].join(' ');
const pairKey=pair=>pair.a+'|'+pair.b;
const normal=p=>p.split('+').sort().join('+');
const active=g=>s.results[g.start];
function allowed(gate){
 if(!gate)return true;
 const [key,which]=gate.split('/'), n=s.results[key];
 switch(key){
  case 'moored':return !s.results.song||did('landed');
  case 'slab':return did('slab');
  case 'withdraw':return !s.results.line&&!did('race_start');
  case 'bridge':return did('bridge');
  case 'notstarted':return !did('race_start');
  case 'cat':return !!s.results.cat&&s.seen.has('vault');
  case 'sea':return did('sea.01')&&did('reflector');
  case 'race_start':case 'rescue':return did(key);
  default:return !!n&&(!which||which.split(',').includes(G[n].path));
 }
}
const anchor=Object.fromEntries(goals.map(g=>[g.number,g.target]));
const needGoal=()=>{
 const lines=did('song.01')&&did('port.03')&&did('song.07'), course=did('stores.04')&&(did('float')||saw('song.06'))&&did('song.07');
 const both=has('Дело')&&has('Печать'), signs=has('Бронзовая накладка')&&did('war.02')&&did('war.03');
 return {
 '03':[did('lit'),'Совместите волны Ф+Ф на блоке.'],
 '04':[did('brake'),'Поднимите собачку тормоза Ковырялкой.'],
 '05':[s.talk>=2,'Дважды спросите Рахна про обход.'],
 '07':[has('Серебро'),'Серебро осталось в пасти.'],
 '08':[did('weigh')&&did('lev.02')&&saw('stores.01'),'Сверьте груз на весах склада с гирькой, затем проверьте чаши у купца и запасы на пристани.'],
 '09':[did('lev.05')&&!has('Серебро'),'Нужна запись из книги купца. Серебро должно остаться в пасти.'],
 '11':[lines&&did('song.04'),'Услышьте запев, ответ грузчиков и слова с лодки. Сведите строки в Журнале.'],
 '12':[course&&did('song.04'),'Сверьте створ на складе, зарубки под лавкой или поплавок у тумбы и ветер со слов кормчего с лодки. Откройте запись.'],
 '13':[true,''],
 '14':[has(letter),'Заберите запечатанное письмо у Рахна в лагере.'],
 '15':[has(letter),'Заберите запечатанное письмо у Рахна в лагере.'],
 '16':[has(letter),'Возьмите письмо со стола.'],
 '17':[both&&did('court.01'),'Поговорите с Орумом. Возьмите дело и печать со стола.'],
 '18':[both&&did('court.02'),'Поговорите с чиновниками. Возьмите дело и печать.'],
 '19':[true,''],
 '24':[did('sluiceOpen'),'Откройте доступ к управлению парой С+С или вручную у затворов.'],
 '25':[did('sluiceOpen'),'Подойдите к управлению через маяки или затворы.'],
 '26':[did('sluiceOpen'),'Освободите рабочий затвор, прежде чем давать полный ход.'],
 '28':[signs&&did('war.01'),'Выслушайте обе семьи. Сопоставьте накладку с реликвиями, затем сведите записи.'],
 '29':[signs,'Найдите накладку у переправы, осмотрите обороты реликвий и сопоставьте клейма.'],
 '30':[did('leverWar'),'Примените Ковырялку к обеим реликвиям.'],
 '31':[did('arch')&&did('wedge')&&did('plumb'),'Нужны профиль по мерке на сколе, клин в гнезде и отвес над пазом.'],
 '32':[did('measure'),'Приложите мерку к пролёту.'],
 '33':[did('ties')||did('cat.04')&&did('vault.02'),'Проверьте крепление во дворе и вязку наверху или освободите вязку Ковырялкой.'],
 '21':[did('battle.03')&&did('post'),'Выставьте рейку первого поста и зафиксируйте вторую тягу.'],
 '22':[did('battle.01'),'Сначала подайте сигнал людям у затвора.'],
 '23':[did('track')&&did('lastLight'),'Пройдите маршрут до последнего маяка и пошлите на него волну.']
 };
};
function problem(x,verb,n=''){
 const i=x.id, a=verb==='do'||verb==='take'||verb==='pry', use=verb==='use', pry=verb==='pry';
 if(verb==='look')return '';
 if(use&&(!has(n)||!x.use[n]))return x.fail;
 if(pry&&!x.pry)return x.fail;
 if(x.group==='2.2'&&taken(x.name)&&!use)return x.revisit;
 if(i==='ferry.03'&&pry&&s.results.ferry)return 'Переправа уже закончена.';
 if(i==='camp.02'&&s.results.camp)return 'Письмо уже передано.';
 if(i==='zoom-03.01'&&win('09'))return 'Доля уже оформлена. Серебро остаётся в пасти.';
 if(i==='song.02'&&s.results.song&&!use)return 'Судно уже ушло.';
 if(i==='war.02'&&s.results.war&&pry)return 'Рассказы домов уже записаны.';
 const locks={
 'vh.04':did('vh.01'),'secret.02':did('niche'),'lev.06':did('lev.01'),'stores.02':win('09'),'stores.05':did('lev.05')&&!has('Серебро'),
 'zoom-03.01':did('slide')&&did('hold')&&did('shutter'),'zoom-03.05':did('slide'),
 'song.05':did('song.01'),'gates.02':has(letter),'siege.02':did('bridge'),'zoom-04.04':did('drum'),'zoom-04.06':did('siege.02'),
 'court.05':!!s.results.court,'hub.03':did('hub.02'),'zoom-06.03':saw('district.01'),
 'river.04':did('river.01'),'river.05':did('river.01'),'sluice.03':did('sluiceOpen'),'war.04':did('war.01'),'war.05':did('war.01'),
 'zoom-08.02':did('wax'),'cat.03':did('cat.01'),'cat.05':did('cat.01'),'varn.02':did('varnWon'),
 'battle.04':did('battle.03'),'race.02':did('track')&&did('lastLight'),'after.02':win('23')};
 if(i==='battle.01'&&pry&&!did(i))return 'Сначала подайте людям знак выйти из горловины.';
 if(i==='zoom-08.04'&&n==='Восковая лепёшка'&&!did(i))return 'Сначала разверните доску знаком вверх.';
 if(i==='zoom-01.03'&&(pry||use)&&!did('glass'))return x.need;
 if(i==='zoom-04.06'&&!did('siege.02'))return x.need;
 if(i==='zoom-01.04'&&use&&!did('fixed'))return x.need;
 if(i==='zoom-10.05'&&use&&(!did('panel')||!did('light')))return x.need;
 if(i==='zoom-06.04'&&['wave','pry'].includes(verb)&&!did('tongue'))return x.need;
 if(i==='zoom-06.05'&&pry&&!has('Зубчатый сектор'))return 'Зажать нечего. Сектор остался под крышкой затвора.';
 if(i==='zoom-07.03'&&n==='Зубчатый сектор'&&!did('straight'))return x.need;
 if(i==='river.06'&&n==='Латунный язычок'&&(!did('calibrated')||s.results.river))return x.need;
 if(i==='district.04'&&(!did('meter')||!s.results.river))return x.need;
 if(i==='war.02'&&n==='Футляр от стекла'&&!did('case'))return 'В футляре нет защищённого слепка. Приложите к реликвиям бронзовую накладку.';
 if(i==='cat.01'&&n==='Мерка'&&!s.results.cat)return 'Мерка ещё нужна на лесах. Верну её при спуске.';
 if(i==='zoom-03.01'&&win('07'))return 'Серебро уже у купца.';
 if(i==='war.07'&&!win('30'))return x.need;
 if(i==='town.05'&&verb==='pair'&&!did('cascade'))return x.need;
 if(i==='zoom-09.04'&&n==='Отвес без шнура'&&!did('loop')&&!has('Короткая цепочка'))return 'Нужна короткая цепочка или петля из вязки.';
 if(i==='zoom-09.05'&&pry&&!did('wedge'))return 'Сначала подведите клин.';
 if(n===diary&&!did('song.04'))return 'Сначала сведите записи у причала.';
 if(locks[i]===false&&(a||use))return x.need||x.fail;
 return '';
}
function log(m){s.history.push({room:r.id,id:t?.id||'',m});}
function remove(n){s.bag.delete(n)}
function give(n){
 s.bag.add(n);s.collected.add(n);
 if(n===blue1||n===blue2){s.tri[3-blue()]='С';clearBoard()}
}
function bind(x,v,n){
 const i=x.id,w=v==='pair'||v==='wave',force=v==='pry'||v==='use';
 if(v==='look')return;
 done(i);
 if(x.group==='2.2'&&(v==='take'||v==='pry'||v==='do'))give(x.name);
 if(['vh.05','zoom-01.05'].includes(i)&&n==='Вставка Крона'&&!s.amp.includes(n)){
  const edge=s.amp.indexOf('');if(edge>=0&&edge<3)s.amp[edge]=n;
 }
 if(i==='ferry.01')s.talk=Math.min(2,s.talk+1);
 if(i==='battle.04'&&force)done('post');
 if(i==='zoom-06.04'&&n==='Латунный язычок')done('tongue');
 if(i==='zoom-06.04'&&(w||v==='pry'))done('calibrated');
 if((i==='zoom-06.05'&&force)||(i==='zoom-07.01'&&v==='pry'))done('straight');
 if(i==='zoom-10.04'&&(w||v==='pry'))done('light');
 if(i==='district.01'&&(w||v==='pry'))done('meter');
 if(i==='sea.02'&&w)done('reflector');
 if(i==='cat.01'&&n==='Мерка')remove(n);
 if(i==='zoom-07.03'&&n==='Пучок льна')remove(n);
 if(i==='zoom-08.02'&&has('Слепок второго клейма')&&n==='Футляр от стекла')done('case');
 if(i==='zoom-08.02'&&n==='Футляр от стекла'&&!has('Слепок второго клейма')){give(x.name);done('case')}
 if(i==='gates.06'&&n===letter)done('tray');
 if(i==='race.01'&&v==='do')done('track');
 if(i==='line.05'&&v==='do')done('race_start');
 if(i==='fight.01'&&did('cover'))done('rescue');
 if(['fight.02','fight.03','fight.04'].includes(i)&&(i!=='fight.04'||force||w))done('cover');
 if(i==='court.05')give(order);
 if(i==='zoom-02.03'&&n==='Гирька с ладьёй')done('weigh');
 if(['song.02','stores.04'].includes(i)&&n==='Пробковый поплавок')done('float');
 if(i==='zoom-08.04'&&n==='Восковая лепёшка')done('wax');
 if(i==='zoom-09.04'&&n==='Отвес без шнура')done('plumb');
 if(i==='zoom-09.04'&&v==='pry')done('loop');
 if(i==='zoom-09.01'&&n==='Мерка')done('arch');
 if(i==='vault.01'&&n==='Мерка')done('measure');
 if(i==='zoom-09.05'&&n==='Каменный клин')done('wedge');
 if(i==='zoom-10.03'&&(force||did('vh.03')))done('panel');
 if(w||force){
  let key={'ferry.02':'lit','ferry.03':'brake','vh.05':'glass','zoom-01.05':'glass','zoom-01.03':'fixed','secret.01':'niche',
  'zoom-03.04':'slide','zoom-03.05':'hold','zoom-03.06':'shutter','zoom-04.03':'drum','zoom-04.04':'bridge',
  'iout.02':'slab','town.02':'cascade','sluice.02':'sluiceOpen'}[i];
  if(key)done(key);
  if(v==='pry'&&i==='sluice.01')done('sluiceOpen');
  if(v==='pry'&&i==='war.02')done('leverWar');
  if(v==='pry'&&i==='vault.02')done('ties');
  if(v==='wave'&&i==='race.01')done('lastLight');
 }
}
function commit(n){
 const g=G[n],c=choice(g);if(!g||active(g)||t?.id!==anchor[n])return;
 const [ok,why]=needGoal()[n];if(!ok)return tell(why);
 if(n==='07')remove('Серебро');
 if(g.start==='camp')remove(letter);
 if(g.start==='court')give(order);
 if(n==='09')give('Расписка на долю');
 s.results[g.start]=n;armed='';mode='';
 reply=say(c.lines)+say(c.after);
 note=c.action||g.action;
 log(note);render();
 if(n==='05')go('shore',false,note);
}
function interact(verb,name=''){
 if(!t)return;
 const x=t,old=did(x.id),wrong=problem(x,verb,name);
 armed='';mode='';reply='';
 if(wrong)return tell(wrong);
 note=({look:x.look,pry:x.pry,do:x.do,take:x.do||'Предмет убран.',use:x.use[name],pair:x.pairText,wave:x.waveText,again:x.revisit})[verb]||x.fail;
 if(verb!=='again'){
  if(x.id==='ferry.01'&&verb==='do'&&s.talk<2&&!s.results.ferry){
   const c=D['story03-ferry'].choices[2+s.talk];note=c.label;reply=say(c.lines);
  }else if(x.id==='ferry.01'&&verb==='do'&&s.talk===2&&!s.results.ferry)return commit('05');
  if(verb==='look'&&old&&x.group==='2.2'&&has(x.name))note=x.revisit;
  bind(x,verb,name);s.saw.add(x.id);
  if(x.id==='fight.01'&&!did('rescue')&&verb==='do')note='Крон ещё далеко. Укройтесь за заслонкой, затем окликните его.';
  if(x.id==='line.05'&&did('race_start'))note='Заезд начался. Путь лежит через трассу.';
  if(x.id==='gates.06'&&name===letter){t=targets['gates.01'];note='Письмо у прорези. Дозор ждёт, как огласить условия.'}
  if(x.id==='song.04'&&verb==='do')note+=' '+(['11','12'].filter(n=>needGoal()[n][0]).map(n=>choice(G[n]).label).join(' · ')||'Записи ещё неполны.');
  if(x.group==='2.2'&&has(x.name)&&!old)note='Взято · '+x.name+'. '+I[x.name].keep;
  log(note);
 }
 const auto={'ferry.02':verb==='pair'?'03':'','ferry.03':verb==='pry'?'04':'','song.02':verb==='pry'?'13':'','lev.01':name==='Серебро'?'07':'','camp.01':name===letter?'16':''}[x.id];
 if(auto&&!active(G[auto]))return commit(auto);
 render();
}


const board=()=>r.kind==='arena'?H.ARENA:H.ADVENTURE_PLACEMENT;
const inside=([x,y],[a,b,w,h])=>x>=a&&x<=a+w&&y>=b&&y<=b+h;
const dist=(a,b)=>Math.hypot(a[0]-b[0],a[1]-b[1]);
const stagePoint=e=>{let b=$('#stage').getBoundingClientRect();return [Math.round((e.clientX-b.left)*1280/b.width),Math.round((e.clientY-b.top)*720/b.height)]};
function clearBoard(){
 cancelAnimationFrame(anim);clearTimeout(timer);anim=timer=0;set('#waves','');ball=[];ghost=null;s.fifo=0;
}
function place(p){
 if(!inside(p,board()))return tell('Здесь установка недоступна. Рабочая область отмечена в режиме «Зоны».');
 const i=s.fifo;
 if(ball.some((b,j)=>j!==i&&dist(p,b.p)<K.snap))return tell('Поставьте прибор дальше от соседнего.');
 if(ball[i]&&s.amp.some((n,k)=>n==='Вставка из галереи'&&[k,(k+1)%3].includes(i)))ghost=ball[i];
 ball[i]={p,c:s.tri[i],i};s.fifo=(i+1)%3;mode='';armed='';tell('Установлен '+s.tri[i]+' · следующая вершина '+(s.fifo+1)+'. ЛКМ на свободном поле даёт залп.');
}
function ready(kind){
 if(!t)return;
 if(t.id==='town.05'&&kind==='pair'){
  if(!blue())return tell('Для второго огня нужен хотя бы один Синий.');
  clearBoard();s.tri=['Ф','Ф','С'];
  // Ф+Ф встречаются на верхней пластине. Один из этих фронтов ниже встречается с С.
  const [x,y]=targets['town.02'].target, [u,v]=t.target;
  const left=[x-K.step,y], radius=dist(left,t.target);
  ball=[left,[x,y-K.step],[Math.round(u+radius),v]].map((p,i)=>({i,p,c:s.tri[i]}));
  return tell('Один залп на два приёмника. Первая пара Ф+Ф, следом Ф+С.');
 }
 const list=(kind==='pair'?t.pair:(t.wave==='любая'?'Ф':t.wave)).split('+');
 if(list.filter(x=>x==='С').length>blue())return tell(blue()?'Здесь нужны оба Синих. Один в лагере, второй у Тиу.':'Синий можно взять у белого флага или на стойке Тиу.');
 let fixed=[];
 for(let a=0;a<16;a++){
  let b=a*Math.PI/8,q=t.target,p=[Math.round(q[0]+Math.cos(b)*K.step),Math.round(q[1]+Math.sin(b)*K.step)];
  if(inside(p,board())&&fixed.every(z=>dist(z,p)>55))fixed.push(p);
 }
 if(fixed.length<list.length)return tell('Разместите приборы вручную.');
 clearBoard();s.tri=[...list,...Array(3-list.length).fill('Ф')];
 ball=list.map((c,i)=>({i,p:fixed[i],c}));s.fifo=ball.length%3;
 note='Поставлены '+list.join(' + ')+'. Теперь дайте залп. Подсказка меняет порядок вершин в Чертеже.';reply='';armed=mode='';render();
}
function fire(){
 if(anim)return;
 s.done.delete('cascade');
 if(!ball.length)return tell('Сначала поставьте Резонатор правой кнопкой мыши на поле.');
 const ticks=60000/K.bpm,speed=K.step/ticks, start=performance.now(), sources=ball.concat(ghost?[ghost]:[]);
 const b=board(), back=s.amp[3]===center, reflect='Вставка из ниши';
 const rays=sources.map(z=>({...z,clip:false}));
 sources.forEach(z=>{
  if(!s.amp.some((n,i)=>n===reflect&&[i,(i+1)%3].includes(z.i)))return;
  const [x,y]=z.p;
  for(let p of [[2*b[0]-x,y],[2*(b[0]+b[2])-x,y],[x,2*b[1]-y],[x,2*(b[1]+b[3])-y]])rays.push({...z,p,clip:true});
 });
 const hits=[];
 for(const x of r.items.filter(u=>u.wave||u.pair)){
  const arrivals=rays.map(z=>({...z,d:dist(z.p,x.target)})).filter(z=>z.d<=K.range);
  if(back)arrivals.push(...arrivals.map(z=>({...z,d:2*K.range-z.d})));
  arrivals.sort((a,b)=>a.d-b.d);
  let single=arrivals.find(z=>x.wave&&(x.wave==='любая'||z.c===x.wave)),pair=null;
  if(x.pair)for(const a of arrivals)for(const b of arrivals){
   if(a.i===b.i||normal(a.c+'+'+b.c)!==normal(x.pair))continue;
   const edge=[0,1,2].find(i=>[a.i,b.i].every(q=>q===i||q===(i+1)%3));
   const width=K.snap*(s.amp[edge]==='Вставка Крона'?1.5:1);
   if(Math.abs(a.d-b.d)<=width&&(!pair||Math.max(a.d,b.d)<pair.d))pair={d:Math.max(a.d,b.d)};
  }
  if(pair||single)hits.push({x,d:(pair||single).d,v:pair?'pair':'wave'});
 }
 hits.sort((a,b)=>a.d-b.d);
 let any=false,main=t,results=[];ghost=null;armed=mode='';
 note='Залп · '+sources.map(z=>z.c).join(' + ');reply='';render();
 const draw=now=>{
  let d=(now-start)*speed,u=d<=K.range?d:Math.max(0,2*K.range-d);
  set('#waves',`<defs><clipPath id="window"><rect x="${b[0]}" y="${b[1]}" width="${b[2]}" height="${b[3]}"/></clipPath></defs><g clip-path="url(#window)">`+rays.map(z=>`<circle cx="${z.p[0]}" cy="${z.p[1]}" r="${u}" fill="none" stroke="${z.c==='С'?'#65dfff':'#eaafff'}" stroke-width="4"/>`).join('')+'</g>');
  while(hits.length&&hits[0].d<=d){
   let {x,v}=hits.shift();
   if(x.id==='ferry.02'&&s.results.ferry)continue;
   const msg=problem(x,v);
   if(msg){results.push(msg);continue}
   any=true;t=x;bind(x,v);s.saw.add(x.id);
   let effect=x[v+'Text'];results.push(x.name+' · '+effect);log(effect);
   if(x.id==='ferry.02')commit('03');
   else {note=results.join(' ');render()}
  }
  if(d<K.range*(back?2:1)){anim=requestAnimationFrame(draw);return}
  anim=0;set('#waves','');
  if(!any)tell(results[0]||((main?.wave||main?.pair)?main.fail:'Волна прошла. Ни один приёмник не сработал.'));
 };
 anim=requestAnimationFrame(draw);
}
function glyph(x){
 const i=x.id.split('.')[1];return (taken(x.name)&&x.group==='2.2')?'✓':i;
}
const imgMode=()=>r.id;
function hud(){
 const ui=(k,cls,body)=>`<div class="hudbox ${cls}" style="${box(H[k])}">${body}</div>`;
 const doc=(k,key,n,title)=>button('modal',n,img('@'+key)+title,'hudDoc',`style="${box(k)}"`);
 const slot=(k,cmd,key,inside,txt,on)=>button('cmd',cmd,`<div class="ico ${cmd==='fire'?'waveico':''}">${inside}</div>${img('@'+key,'keycap')}${txt}`,'slot'+(on?' on':''),`style="${box(H[k])}"`);
 const dock=`<svg width="150" height="164"><path d="M75 30L33 110H118Z" fill="none" stroke="#ba996f" stroke-width="2"/></svg>`+
 [[75,40],[33,118],[118,118]].map(([x,y],i)=>button('modal','plan',img('@'+s.tri[i])+`<span>${i+1}</span>`,`socket ${s.fifo===i?'next':''} ${ball[i]?'used':''}`,`title="Вершина ${i+1} · ${s.tri[i]} · изменить в Чертеже" style="${pos([x-27,y-27])}"`)).join('')+
 `<div class="fifo" style="top:166px;width:100%">Далее · ${s.fifo+1} / 3</div>`+
 slot('ACTION_CROSSBAR','pry','E',img('@pry'),'Ковырялка',mode==='pry')+
 slot('ACTION_VOLLEY','fire','LMB','◎','Залп',false)+
 slot('ACTION_PLACE','place','RMB',img('@'+s.tri[s.fifo]),'Поставить',mode==='place');
 set('#hud',ui('SCENE_ID','sceneTitle',esc(r.name))+ui('PLAYER_HEALTH','hp','БЕСЦВЕТНЫЙ　 30 / 30')+
 (has(diary)?doc([858,8,84,64],'book','book',diary):'')+doc(H.MAP_BUTTON,'map','map','Карта')+doc(H.BLUEPRINT_BUTTON,'plan','plan','Чертёж')+
 button('modal','menu','Меню','gameMenu',`style="${box(H.MENU_BUTTON)}"`)+ui('ACTION_DOCK','hudpanel',dock)+ui('CONTEXT','readout',''));
 context();
}
function context(text){
 const node=$('.readout');if(!node)return;
 node.textContent=text||(mode==='pry'?'Ковырялка · укажите цель':mode==='place'?'Укажите место для прибора':armed?armed+' · укажите цель':note||t?.name||'Осмотритесь. Выберите предмет или направление.');
 node.title=node.textContent;
}
function scene(){
 const [x,y]=r.bounds,[ax,ay,w,h]=r.art;
 const key=imgMode();
 if($('#picture').dataset.art!==key){
  $('#picture').dataset.art=key;
  $('#view').style.cssText=box(r.bounds);
  $('#picture').style.cssText=box([ax-x,ay-y,w,h]);
  $('#wall').style.backgroundImage=$('#picture').style.backgroundImage=`url("${pic[key]}")`;
 }
 set('#picture',(r.placement||[]).filter(z=>taken(z.name)).map(z=>{
  const l=z.x/z.backgroundWidth*100,u=z.y/z.backgroundHeight*100,dx=z.width/z.backgroundWidth*100,dy=z.height/z.backgroundHeight*100;
  return `<div style="position:absolute;inset:0;background-size:100% 100%;background-image:url(${pic[r.id+':empty']});clip-path:inset(${u-1.6}% ${100-l-dx-1.6}% ${100-u-dy-1.6}% ${l-1.6}%)"></div>`;
 }).join(''));
 const clean=show==='clean',zones=show==='zones';
 const corners=zones?`<div class="guide" style="${box(board())}">Установка приборов</div><div class="guide g2" style="${box(r.bounds)}"></div>`:'';
 set('#aid',corners+r.items.map(o=>zones?`<div class="zone" style="${box(o.hit)}"></div>`:'').join(''));
 let html=r.items.slice().sort((a,b)=>b.hit[2]*b.hit[3]-a.hit[2]*a.hit[3]).map(x=>button('point',x.id,'','hot'+(t===x&&!clean?' highlight':''),`aria-label="${esc(x.name)}" style="${box(x.hit)}"`)).join('');
 for(let x of r.items){
  if(clean)continue;
  const [u,v]=x.pin,[a,b]=x.target;
  if(dist(x.pin,x.target)>18)html+=`<div class="stem" style="${pos([u,v])};width:${dist(x.pin,x.target)}px;transform:rotate(${Math.atan2(b-v,a-u)}rad)"></div>`;
  html+=button('point',x.id,`<span>${glyph(x)}</span>`,`pin${x.draft?' draft':''}${t===x?' selected':''}${taken(x.name)&&x.group==='2.2'?' picked':''}`,`title="${esc(x.name)}" data-cat="${x.group}" style="${pos(x.pin)}"`);
 }
 set('#clues',html);
 set('#exits',r.routes.map(e=>{
  const label=title(e.to)+' · '+e.landmark;
  const mask=e.polygon.map(([x,y])=>`${x}% ${y}%`).join(',');
  const tint=`<svg aria-hidden="true" viewBox="0 0 100 100" preserveAspectRatio="none"><polygon points="${e.polygon.map(p=>p.join(',')).join(' ')}" vector-effect="non-scaling-stroke"/></svg>`;
  return button('go',e.to,tint+`<span class="door-icon">${marks[e.side]}</span>`,
   `door${allowed(e.gate)?'':' locked'}${e.side==='Z'?' zoom':''}${clean?' bare':''}${zones?' shown':''}`,
   `aria-label="${esc(label)}" style="${box(e.hit)};clip-path:polygon(${mask})"`);
 }).join(''));
 set('#devices',ball.concat(ghost?[ghost]:[]).map(z=>`<img class="device ${z===ghost?'preview':''}" src="${pic['@'+z.c]}" style="${pos(z.p)}" alt="${z.c}">`).join(''));
 hud();
}


const aimChoices=x=>goals.filter(g=>anchor[g.number]===x.id);
function how(x){
 return [x.do&&[x.group==='2.3'?'Разговор':x.group==='2.2'?'Подбор':'Действие',x.do],x.pry&&['Ковырялка',x.pry],x.wave&&[x.wave==='любая'?'Любая волна':'Волна '+x.wave,x.waveText],x.pair&&['Пара '+x.pair,x.pairText],...Object.entries(x.use)].filter(Boolean).map(([a,b])=>`<div><b>${I[a]?ref(a):esc(a)}</b> ${esc(b)}</div>`).join('');
}
function actionLabel(x){
 if(x.id==='ferry.01'&&!s.results.ferry)return ['Можно обойти?','Пойдём берегом','Я всё-таки пойду'][s.talk];
 return {'line.05':'Запустить заезд','fight.01':'Окликнуть Крона','race.01':'Пройти круг до маяка','war.03':'Сопоставить клейма','song.04':'Свести записи','battle.01':'Подать знак отходить','ferry.04':'Раскрыть Журнал','court.05':'Забрать распоряжение','zoom-08.04':'Повернуть доску'}[x.id]||({'2.2':'Взять','2.3':'Поговорить','gear':'Сверить','wave':'Изучить устройство'})[x.group]||'Действовать';
}
function actions(x){
 const held=x.group==='2.2'&&taken(x.name),opts=aimChoices(x),tools=Object.keys(x.use);
 let html=`<div class="line">${button('verb','look','Осмотреть')}`;
 if(x.do&&!held&&!['song.02','stores.05','race.02'].includes(x.id)&&!(x.id==='line.05'&&did('race_start')))html+=button('verb',x.group==='2.2'?'take':'do',actionLabel(x),'button primary');
 if(x.pry&&!held)html+=button('verb','pry','Ковырялка');
 if(x.id==='varn.01'&&did(x.id)&&!did('varnWon'))html+=button('cmd','varn','Засчитать победу в Arena','button primary');
 if(x.wave)html+=button('setup','wave','Поставить · '+(x.wave==='любая'?'один':x.wave));
 if(x.pair)html+=button('setup','pair','Поставить · '+x.pair,'button primary');
 if(x.wave||x.pair)html+=button('cmd','fire','Залп');
 html+='</div>';
 if(x.id==='town.05')html+='<p class="note">Подсказка расставит сразу три прибора для одного каскада.</p>';
 if(held)html+='<p class="note">'+(has(x.name)?'Уже взято. '+esc(x.revisit):'Предмет передан или установлен.')+'</p>';
 if(tools.length)html+=`<div class="line">${tools.map(n=>has(n)?button('use',n,'Применить · '+esc(n),'button'):button('find',n,'Где взять · '+esc(n),'chip')).join('')}</div>`;
 if(!held&&x.need)html+=`<p class="note">${esc(x.need)}</p>`;
 if(opts.length&&!active(opts[0])){
  for(const g of opts){
   if(['03','04','05'].includes(g.number))continue;
   const [ok,why]=needGoal()[g.number];
   html+=`<div class="result">${button('decide',g.number,esc(choice(g).label),ok?'button primary':'chip blocked')}${!ok?`<p class="note">${esc(why)}</p>`:''}</div>`;
  }
 }else if(opts.length)html+=`<div class="trace">Уже решено · ${esc(choice(G[active(opts[0])]).label)}</div>`;
 return html;
}
function intro(){
 const fallback={'arena':'Пройдите испытание. Осмотрите механизмы у края поля.','zoom':'На крупном плане доступны отдельные предметы. Стрелка возвращает к общему виду.'};
 return ({
 bank:'За поворотом скрипит канат. На парапете остались мокрые нити.',
 ferry:'На дальнем берегу стоит пустой паром. Рахн вручает Бесцветному Журнал. Привод удерживает тормоз.',
 shore:'От причального столба к мастерским ведут ступени.',
 vh:'На верстаке Крона можно проверить вставку и рассмотреть стенд вблизи.',
 secret:'В стене видны две борозды. Сюда можно вернуться со стороны городского выхода.',
 song:'Старый кормчий знает запев. Остальные строки звучат на пристани и с лодки.',
 camp:'У белого флага Рахн ждёт ответа от тех, кто за воротами.',
 port:'С лестницы доносится обрывок песни. Под пальмой пахнет зерном, а из окна красильщика тянет мокрой шерстью.',
 town:'Писец закрыл ставню. Из тронного зала всё ещё слышны голоса. Городские ворота открыты.',
 iout:s.results.camp||s.results.court?null:'За воротами виден акведук. В галерее на гвозде остался чей-то медальон.',
 district:'На углу мастерской под синей пластиной стучит поплавок. От канала доносится шум воды, а со стороны собора — стук молотков.',
 line:'Крон и Рыцарь держат рубеж. Рядом отсчитывает интервалы старт отменённой гонки.',
 fight:'Продержитесь за укрытием до вмешательства Крона и отойдите по сигналу.',
 race:'Пройдите круг, отметьтесь волной у последнего маяка и пересеките створ.',
 battle:'Можно осмотреть оба поста, подойти к затвору или уйти обратно к старту.',
 sea:'Проверьте положение буя и уведите корабль от камней.',
 siege:'Настил разорван. Вороток управляет мостком. После ремонта можно свернуть в галерею.',
 exit:'Здесь заканчивается макет главы. Записи о решениях остались в Журнале.'
 })[r.id]||r.notes?.[0]?.[1]||fallback[r.kind]||r.items[0].look;
}
function inspect(){
 let out=`<div class="inner"><div class="over">${t?esc(t.id)+' · '+t.label+(t.draft?' · эскиз зоны':''):esc(r.code)+' · '+(r.parent?'Крупный план':r.kind==='arena'?'Арена':r.kind==='story'?'Сюжетная сцена':r.role)}</div>`;
 if(t){
  out+=`<h2>${esc(t.name)}</h2><p class="action-text">${esc(t.look)}</p>`;
 }else out+=`<h2>${r.id==='exit'?'Дальше по дороге':'На экране'}</h2><p>${esc(intro())}</p>`;
 if(note&&note!==t?.look)out+=`<div class="notice" role="status">${esc(note)}${reply}</div>`;
 if(t){
  out+=actions(t);
  out+=`<details><summary>Все действия и ответы</summary>${how(t)}<div><b>Не подходит</b> ${esc(t.fail)}</div><div><b>При возвращении</b> ${esc(t.revisit)}</div><div class="tiny">Цель ${t.target.join(' × ')} · зона ${t.hit.join(', ')} px</div></details>`;
  out+=`<div class="line">${button('cmd','back','Весь экран','link')} ${button('matrix',t.id,'Строка матрицы','link')}</div>`;
 }
 if(!t&&r.dialogue.length)out+=button('modal','lines','Реплики сцены · '+r.dialogue.length,'link');
 out+='</div>';
 out+=`<div class="heading">Точки на экране <span>${r.items.length}</span></div><div class="rows">`;
 out+=r.items.map(x=>button('point',x.id,`<b style="${x.draft?'border:1px dashed #7b776e':''}">${glyph(x)}</b><span>${esc(x.name)}</span><small>${x.label}</small>`,'objrow'+(x===t?' on':''))).join('');
 out+='</div>';
 if(r.routes.length)out+=`<div class="heading">Куда идти <span>${r.routes.length}</span></div><div class="rows">${r.routes.map(e=>button('go',e.to,`<b>${marks[e.side]}</b><span>${esc(R[e.to].name)}</span><small>${allowed(e.gate)?R[e.to].code:'закрыто'}</small>`,'navrow')).join('')}</div>`;
 set('#side',out);$('#side').scrollTop=0;
}
function report(){
 const current=goals.filter(g=>g.room===r.id||g.start===r.id||g.witness===r.id);
 const witness=current.filter(g=>g.witness===r.id&&win(g.number));
 let h=witness.map(g=>`<div class="notice"><b>${esc(title(g.start))} · №${g.number}</b> ${esc(g.effect)} ${say(choice(g).after)}</div>`).join('');
 if(current.length)h+=`<details><summary>Решения и последствия · ${current.length}</summary><div class="rowgrid">${current.map(g=>`<div class="card ${win(g.number)?'focus':''}"><div class="over">№${g.number} · ${paths[g.path]}${win(g.number)?' · выбрано':''}</div><h3>${jump(anchor[g.number],choice(g).label)}</h3><p>${esc(g.action)}</p><p class="note">${esc(choice(g).when)}</p><hr>${jump(g.witness)}<p>${esc(g.effect)}</p></div>`).join('')}</div></details>`;
 if(r.notes.length)h+=`<details><summary>Заметки к постановке</summary>${r.notes.map(([a,b])=>`<div><b>${esc(a)}</b> ${esc(b)}</div>`).join('')}</details>`;
 set('#below',h);
}
function render(){
 document.body.dataset.disc=r.disc;
 set('#disc',`${byDisc[r.disc]} диск　 /　 ${esc(r.code)}　 /　 ${r.index} из ${rooms.length}`);
 $('#room').textContent=r.name;
 $('#prev').disabled=r.index===1;$('#next').disabled=r.index===rooms.length;
 set('#show',[['pins','Разметка'],['zones','Зоны'],['clean','Чисто']].map(([a,b])=>button('show',a,b,'',`aria-pressed="${a===show}"`)).join(''));
 scene();inspect();report();
 const exits=r.routes.map(e=>chip('go',e.to,marks[e.side]+' '+esc(R[e.to].name),allowed(e.gate)?'':' blocked')).join('');
 const pending=r.items.filter(o=>o.draft).length;
 set('#bottom',`<div class="barline"><div class="line">${exits||button('modal','book','Итоги маршрута')}</div><small>${r.bounds[2]} × ${r.bounds[3]} px</small></div>
 <div class="tips tiny"><span>● Осмотр и механизм</span><span style="color:#956419">■ Подбор</span><span style="color:#813e70">● Персонаж</span><span style="color:#14678a">◆ Приёмник</span>${pending?`<span>┄ Место без готового арта · ${pending}</span>`:''}${r.sub.length?'<span>⊕ Крупный план</span>':''}</div>`);
 set('#toolrow',button('modal','bag','Вещи · '+[...s.bag].filter(n=>label(n)==='Предмет'||n===order).length,'button')+
 button('cmd','pry','E · Ковырялка',mode==='pry'?'chip on':'chip')+button('cmd','place','ПКМ · Установка',mode==='place'?'chip on':'chip')+button('cmd','fire','ЛКМ · Залп','chip')+
 button('cmd','clear','Убрать приборы','link')+(armed?chip('cmd','clearArm',esc(armed)+' ×',' on'):'')+button('modal','book','Ход проверки','link')+button('cmd','mark',checkpoint?'Запомнить здесь':'Запомнить место','link')+(checkpoint?button('cmd','restore','К отметке · '+esc(R[checkpoint.id].code),'link'):'')+
 (sample?'<span class="tiny">Просмотр из каталога</span>':''));
}
function tell(m){note=m;reply='';render()}
function go(id,preview=false,msg=''){
 if(!R[id])return;
 clearBoard();t=null;r=R[id];armed=mode='';reply='';sample=preview;
 let first=!s.seen.has(id);
 if(!preview){s.seen.add(id);if(id==='vout'&&s.results.song)done('landed')}
 if(id==='ferry'&&!has(diary)){
  give(diary);done('ferry.04');msg='Рахн передал Журнал. Первая запись — доставить карту Астарима Пеме Норбу в Таши-Ло.';
  log(msg);
 }
 let effects=goals.filter(g=>g.witness===id&&win(g.number));
 if(effects.length)msg=effects.map(g=>g.effect).join(' ');
 if(!first&&!preview&&!msg)msg='Вы вернулись. '+(r.items.find(x=>x.group==='2.2'&&has(x.name))?.revisit||'');
 note=msg;render();window.scrollTo(0,0);
}
function move(id){
 const e=r.routes.find(x=>x.to===id);if(!e)return;
 if(!allowed(e.gate))return tell(e.why);
 log('Переход → '+title(id));go(id);
}
function select(id,inspectOnly=false){
 if(!targets[id]||targetRoom(id)!==r.id)return;
 t=targets[id];note='';reply='';
 if(inspectOnly){mode=armed='';render();return}
 if(mode==='pry')return interact('pry');
 if(armed)return interact('use',armed);
 if(t.group==='2.1'||t.id==='stores.01')return interact('look');
 if(t.group==='2.2'&&taken(t.name))note='';
 render();
}
function jumpTo(id){
 closeModal();view('play');go(targetRoom(id),true);
 if(targets[id])select(id,true);
}


const modal=$('#modal');
function closeModal(){if(modal.open)modal.close()}
const heldNames=()=>[...s.bag].filter(n=>label(n)==='Предмет'||n===order||n===diary||n.startsWith('Вставка'));
function sheet(head,html){
 $('#modalTitle').textContent=head;set('#sheet',html);if(!modal.open)modal.showModal();modal.scrollTop=0;
}
function mapView(){
 sheet('Все экраны · прямой просмотр',`<p class="note">Здесь можно открыть любой кадр. Для проверки маршрута используйте стрелки на сцене. Просмотр не открывает запертый проход.</p><div class="mapgrid">${Object.entries(byDisc).map(([k,n])=>`<div class="${k}"><h3>${n}</h3>${rooms.filter(v=>v.disc===k).map(v=>button('jump',v.id,`<b class="badge">${esc(v.code)}</b><span>${esc(v.name)}</span><small>${s.seen.has(v.id)?'✓ ':''}${v.items.length}</small>`,'navrow'+(v===r?' current':''))).join('')}</div>`).join('')}</div>`);
}
function plan(){
 const amps=[...s.bag].filter(n=>n.startsWith('Вставка'));
 const tri=s.tri.map((c,i)=>`<div class="card"><div class="over">Вершина ${i+1}</div>${img('@'+c,'piece')}<p><b>${c==='С'?'Синий':'Фиолетовый'}</b></p>${button('socket',i,c==='С'?'Заменить на Ф':'Заменить на С','button',c==='Ф'&&s.tri.filter(x=>x==='С').length>=blue()?'disabled':'')}</div>`).join('');
 const edge=s.amp.map((n,i)=>`<div class="card"><div class="over">${['Ребро 1–2','Ребро 2–3','Ребро 3–1','Центр'][i]}</div><p><select aria-label="Гнездо ${i+1}" data-edge="${i}">${option('','Пусто')+amps.filter(a=>(a===center)===(i===3)).map(a=>option(a,a,a===n)).join('')}</select></p><p>${esc(I[n]?.keep)}</p></div>`).join('');
 sheet('Чертёж',`<p>В распоряжении три Фиолетовых и ${blue()} Синих. На поле работают три вершины. После смены прибора очередь начинается с первой вершины.</p><div class="docgrid">${tri}</div><h3>Усилители</h3><div class="docgrid">${edge}</div>
 <p class="note">В макете ширина касания со вставкой Крона увеличена в полтора раза. Отражение, прежняя точка и возврат волны используют один темп. Это пробные параметры для проверки постановки.</p>
 <p>${button('filter','Вставка','Показать, где лежат вставки','link')}</p>`);
}
function bag(){
 const list=heldNames();
 const a=list.map(n=>`<div class="card">${img(picKey(n),'piece')}<div class="over">${label(n)}</div><h3>${esc(n)}</h3><p>${esc(I[n].inspect)}</p><div class="line">${button('arm',n,t?'На выбранную цель':'Выбрать','button primary')}${button('find',n,'Подробнее','link')}</div></div>`).join('');
 const pairs=P.filter(p=>has(p.a)&&has(p.b));
 sheet('Вещи и сочетания',`<p class="note">Выберите вещь, затем укажите место на рисунке. Если цель уже выбрана, предмет применяется сразу. Кнопка Esc снимает выбор.</p><div class="docgrid">${a||'<p>Сумка пока пуста.</p>'}</div><h3>Можно соединить</h3>${pairs.map(p=>`<div class="result">${button('mix',P.indexOf(p),esc(p.a+' + '+p.b))} ${esc(p.when)}${s.mixes.has(pairKey(p))?`<p>${esc(p.effect)}</p>`:''}</div>`).join('')||'<p class="note">Обе части должны быть при себе.</p>'}<p>${button('view','items','Каталог вещей и сочетаний','link')}</p>`);
}
function mix(i){
 const p=P[i];if(!p||!has(p.a)||!has(p.b))return;
 if(p.a===blue1){clearBoard();s.tri=['Ф','С','С']}
 if(p.b==='Слепок второго клейма'&&p.a==='Футляр от стекла'&&r.id!=='zoom-08'){
  closeModal();tell('До дороги обернуть слепок можно у опоры на КП-08. Здесь кромку уже не поправить.');return;
 }
 if(p.a==='Короткая цепочка')done('loop');
 if(p.a==='Футляр от стекла')done('case');
 s.mixes.add(pairKey(p));log(p.effect);closeModal();tell(p.effect);
}
function detailsItem(n){
 let g=I[n];if(!g)return;
 sheet(n,`<div class="card">${img(picKey(n),'piece')}<div class="over">${label(n)} · ${has(n)?'при себе':'где взять'}</div>${jump(sources(n),title(g.room))}<p>${esc(describe(n))}</p><p class="note">Если пропустить · ${esc(g.skip)}</p>${has(n)?button('arm',n,t?'На выбранную цель':'Выбрать','button primary'):''}</div><h3>Применение</h3>${itemUses(n)}${mixes(n)}`);
}
function openModal(id){
 if(id==='map')return mapView();
 if(id==='plan')return plan();
 if(id==='bag')return bag();
 if(id==='book'){
 const g=Object.values(s.results).map(n=>G[n]);
 sheet(has(diary)?'Журнал · ход проверки':'Ход проверки',`<p>${has(diary)?'Доставить карту Астарима Пеме Норбу в Таши-Ло.': 'Рахн передаст Журнал при встрече у парома.'}</p>${has(diary)?`<details><summary>Как Рахн передаёт Журнал</summary>${say(D['ferry-journal'].lines)}</details>`:''}<h3>Решения · ${g.length} из 9</h3><div class="docgrid">${g.map(x=>`<div class="card"><div class="over">${esc(R[x.start].name)} · №${x.number}</div><p>${esc(choice(x).label)}</p><p>${s.seen.has(x.witness)?esc(x.effect):'Последствие ещё впереди.'}</p>${jump(x.witness)}</div>`).join('')}</div>
 <h3>Последние действия</h3>${s.history.slice().reverse().map(v=>`<div class="log"><b>${esc(R[v.room].name)}</b>${esc(v.m)}</div>`).join('')||'<p>Пока записей нет.</p>'}`);return;
 }
 if(id==='lines')return sheet(r.name+' · реплики',r.dialogue.map(k=>D[k]).map(d=>`<div class="card"><h3>${esc(d.title)}</h3><p class="note">${esc(d.when)}</p>${say(d.lines)}${d.choices.map(c=>`<details><summary>${esc(c.label)}</summary><p>${esc(c.when)}</p>${say(c.lines)}<p class="notice">${esc(c.action)}</p>${say(c.after)}</details>`).join('')}</div>`).join(''));
 if(id==='reset')return sheet('Начать заново?',`<p>Будут очищены решения, предметы и записи этой проверки. Исходные материалы останутся на месте.</p>${button('cmd','reset','Начать с берега','button primary')} ${button('cmd','close','Отмена')}`);
 if(id==='menu')return sheet('Меню',`<div class="line">${button('modal','bag','Вещи')}${button('modal','map','Все экраны')}${button('modal','plan','Чертёж')}${button('modal','book','Ход проверки')}${button('modal','guide','Управление')}${button('modal','reset','Сначала')}</div>`);
 sheet('Как проверять экран',`<div class="docgrid"><div class="card"><h3>Маршрут</h3><p>Наведите на дорогу, дверь или строку перехода. Подсветка показывает, куда можно нажать. Стрелки ведут по графу. Пунктирная стрелка объяснит, что мешает пройти. ⊕ открывает крупный план, ↩ возвращает к общему виду.</p><p>«Все экраны», ссылки и стрелки возле заголовка позволяют посмотреть любой кадр без прохождения. Взятые вещи и решения сохраняются до сброса или перезагрузки страницы. «Запомнить место» позволяет вернуться к одной и той же ситуации и проверить другой способ.</p></div>
 <div class="card"><h3>Предметы и люди</h3><p>Выберите зону или строку справа. Вещи можно взять, совместить в сумке и применить. Клавиша E выбирает Ковырялку. Esc отменяет выбор.</p><p>Пунктир у номера означает, что объект требует дорисовки. В режиме «Чисто» остаются активные области. В режиме «Зоны» видно их границы.</p></div>
 <div class="card"><h3>Резонаторы</h3><p>ПКМ ставит очередной прибор. ЛКМ на свободном месте даёт залп. Четвёртая установка заменяет первую. Кнопка «Поставить» у приёмника помогает подобрать позиции, залп остаётся за игроком.</p><p>${K.bpm} ударов в минуту, ${K.step} px за удар, радиус ${K.range} px. Для парной проверки используются разные вершины и допуск ${K.snap} px.</p></div>
 <div class="card"><h3>Границы проверки</h3><p>Макет использует размеры игрового поля и панели Godot. Журнал и управление вещами здесь показаны в рабочем варианте. Карта открывает каталог.</p><p>Здоровье условно. Бой, гонка и морской путь сведены к ключевым действиям. Победу над Варном отмечает проверяющий. Последствия показаны текстом. На крупных планах подобранные вещи убираются с фона, на общих видах отмечаются галочкой.</p></div></div>`);
}
const mixes=n=>namesOf(n).map(p=>`<div class="trace"><b>В паре с предметом ${ref(p.a===n?p.b:p.a)}</b><p>${esc(p.effect)}</p>${jump(p.room)}</div>`).join('');
function itemUses(n){
 const g=I[n];
 let pre='';
 if(n.endsWith('Резонатор'))pre=points.filter(o=>o.wave==='С'||o.wave==='любая'||o.pair?.includes('С')).map(o=>`<div>${jump(o.id,R[targetRoom(o.id)].name+' · '+o.name)} · ${esc(o.pair||o.wave)}</div>`).join('');
 if(n.startsWith('Вставка'))pre=`<div>${button('modal','plan','Установка в Чертеже','link')} · ${esc(g.keep)}</div>`;
 if(n==='Лента победителя')pre='<p>Награда за круг. Остаётся у Бесцветного.</p>';
 if(n===order)pre='<p>Выдаётся после любого из трёх решений во дворце.</p>';
 return pre+g.targets.map(v=>`<div>${jump(v.id,R[v.room].name+' · '+v.target)}<br>${esc(v.effect)}</div>`).join('');
}
const rowData=()=>{
 if(tab==='matrix')return points.map(x=>({k:targetRoom(x.id),x,group:x.label,txt:JSON.stringify(x)}));
 if(tab==='edges')return rooms.flatMap(v=>v.routes.map(e=>({k:v.id,x:e,group:e.side==='Z'?'Крупный план':v.parent?'Возврат с плана':e.gate?'С условием':'Свободно',txt:title(e.to)+' '+e.to+' '+e.landmark+' '+e.why})));
 return links.map(([n,x])=>({k:x.room,n,x,group:label(n),txt:n+JSON.stringify(x)+JSON.stringify(namesOf(n))}));
};
function view(key,q=''){
 closeModal();tab=key;$('#lab').hidden=tab!=='play';$('#ledger').hidden=tab==='play';
 set('#views',Object.entries(tabs).map(([a,b])=>button('view',a,b,'',`aria-pressed="${a===key}"`)).join(''));
 if(tab==='play'){render();scaleStage();return}
 let list=rowData(),matrix=tab==='matrix',items=tab==='items';
 $('#ledgerTitle').textContent=tabs[tab];
 $('#eyebrow').textContent=matrix?`${points.length} точек · ${countUses} применений · ${total('pry')} ответов на Ковырялку`:items?`44 находки · 2 выдачи · ${P.length} сочетаний`:`${list.length} направлений · 10 крупных планов`;
 set('#ledgerTools',button('view','play','← К экрану')+(items?button('cmd','pairs','Все сочетания'):matrix?button('cmd','branches','Все решения'):button('modal','map','Все экраны')));
 const choiceList=(id,ph,values)=>`<select id="${id}" aria-label="${ph}">${option('',ph)}${values.map(v=>Array.isArray(v)?option(...v):option(v,v)).join('')}</select>`;
 set('#filters',`<input type="search" aria-label="Поиск" placeholder="Поиск по названию, действию, номеру…" value="${esc(q)}">`+choiceList('dFilter','Все диски',Object.entries(byDisc))+choiceList('rFilter','Все экраны',rooms.map(v=>[v.id,title(v.id)]))+choiceList('group','Все типы',[...new Set(list.map(a=>a.group))])+
 (matrix?choiceList('verb','Любое действие',[['pry','Ковырялка'],['wave','Одна волна'],['pair','Пара волн'],['use','Применение вещи'],['draft','Нужен арт'],['decision','Решение']]):'')+button('view',tab,'Сбросить','link')+'<b id="count"></b>');
 displayRows();window.scrollTo(0,0);
}
function displayRows(){
 if(tab==='play')return;
 const term=$('#filters input').value.trim().toLowerCase(),disc=$('#dFilter').value,room=$('#rFilter').value,cat=$('#group').value,verb=$('#verb')?.value;
 const all=rowData(),rows=all.filter(({k,x,group,txt})=>(!disc||disc===R[k].disc)&&(!room||room===k)&&(!cat||cat===group)&&(!verb||(verb==='use'?Object.keys(x.use).length:verb==='decision'?aimChoices(x).length:x[verb]))&&(!term||[k,title(k),txt,group,tab==='matrix'?aimChoices(x).map(g=>'№'+g.number+' '+g.action).join(' '):''].join(' ').toLowerCase().includes(term)));
 const h=tab==='matrix'?['Экран и точка','Осмотр и условие','Действие и результат','Неверный ход и возврат']:tab==='items'?['Находка','Свойство','Где применить','Если пропустить и с чем соединить']:['Откуда','Куда','Условие','Состояние'];
 $('#count').textContent=rows.length+' из '+all.length;
 const body=rows.map(({k,n,x,group})=>{
  const head=`<div class="over">${esc(R[k].code)} · ${esc(group)}</div>`;
  const cells=tab==='matrix'?[head+jump(x.id,x.name)+`<small>${esc(R[k].name)}<br>${x.id}${x.draft?' · нужен арт':''}</small>`,esc(x.look)+(x.need?`<div class="alt">${esc(x.need)}</div>`:''),how(x)+aimChoices(x).map(g=>`<div>${jump(x.id,'№'+g.number+' · '+choice(g).label)}<br>${esc(g.effect)}</div>`).join('')||'Только осмотр',`<div>${esc(x.fail)}</div><div class="alt">${esc(x.revisit)}</div>`]:
  tab==='items'?[head+img(picKey(n))+jump(sources(n),n)+`<small>${esc(R[k].name)}</small>`,esc(describe(n)),itemUses(n),esc(x.skip)+mixes(n)]:
  [head+jump(k),marks[x.side]+' '+jump(x.to)+`<small>${esc(x.landmark)}</small>`,esc(x.why||'Проход открыт.'),allowed(x.gate)?'Открыто':'Закрыто до действия'];
  return `<tr class="${R[k].disc}">${cells.map((v,i)=>`<td data-label="${h[i]}">${v}</td>`).join('')}</tr>`;
 }).join('');
 set('#records',rows.length?`<div class="table"><table><thead><tr>${h.map(k=>`<th>${k}</th>`).join('')}</tr></thead><tbody>${body}</tbody></table></div>`:'<p class="notice">Подходящих строк нет. Выберите другой фильтр.</p>');
}


function command(key){
 if(key==='close')return closeModal();
 if(key==='mark'){
  checkpoint=structuredClone({s,id:r.id,sample,ball,ghost});
  return tell('Место проверки запомнено. После пробы можно восстановить этот экран, предметы и решения.');
 }
 if(key==='restore'&&checkpoint){
  const keep=structuredClone(checkpoint);s=keep.s;
  const fifo=s.fifo;go(keep.id,keep.sample,'Вернулись к месту проверки.');s.fifo=fifo;ball=keep.ball;ghost=keep.ghost;render();return;
 }
 if(key==='reset'){closeModal();checkpoint=null;s=initial();go('bank');view('play');return}
 if(key==='pairs')return sheet('Сочетания · '+P.length,`<div class="cards">${P.map(p=>`<div class="card"><div class="over">${esc(R[p.room].code)}</div><h3>${ref(p.a)} + ${ref(p.b)}</h3><p>${esc(p.effect)}</p><p class="note">${esc(p.when)}</p>${jump(p.room)}</div>`).join('')}</div>`);
 if(key==='branches')return sheet('Девять развилок · 27 решений',rooms.filter(v=>v.kind==='story').map(v=>`<h3>${esc(title(v.id))}</h3><div class="cards">${goals.filter(g=>g.start===v.id).sort((a,b)=>a.number-b.number).map(g=>`<div class="card"><div class="over">№${g.number} · ${paths[g.path]}</div>${jump(anchor[g.number],choice(g).label)}<p>${esc(g.action)}</p><p class="note">${esc(g.effect)}</p>${jump(g.witness)}</div>`).join('')}</div>`).join(''));
 if(key==='varn'){done('varnWon');log('Засчитана проверочная победа над Варном.');return tell('Победа в Arena отмечена вручную. Центральную вставку можно забрать.')}
 if(key==='clear'){clearBoard();armed=mode='';return tell('Приборы вернулись в очередь.')}
 if(key==='fire')return fire();
 if(key==='back'){t=null;mode=armed='';return tell('')}
 mode=mode===key||key==='clearArm'?'':key;armed='';tell(mode==='pry'?'Укажите цель для Ковырялки.':mode==='place'?'Нажмите в свободной точке поля.':'');
}
function scaleStage(){$('#stage').style.transform='scale('+($('#viewport').clientWidth/1280)+')'}
new ResizeObserver(scaleStage).observe($('#viewport'));
$('#close').onclick=closeModal;
$('#prev').onclick=()=>jumpTo(rooms[r.index-2].id);
$('#next').onclick=()=>jumpTo(rooms[r.index].id);
$('#full').onclick=()=>{const big=$('#work').classList.toggle('big');$('#full').textContent=big?'Свернуть ↙':'На весь экран ↗';scaleStage();if(big)$('#viewport').scrollIntoView({block:'start'})};
$('#filters').oninput=displayRows;
document.addEventListener('change',e=>{
 const i=e.target.dataset.edge;if(i===undefined)return;const n=e.target.value;
 s.amp=s.amp.map(a=>a===n?'':a);s.amp[i]=n;clearBoard();render();plan();
});
document.addEventListener('click',e=>{
 const b=e.target.closest('button');
 if(e.target===modal){const a=modal.getBoundingClientRect();if(e.clientX<a.left||e.clientX>a.right||e.clientY<a.top||e.clientY>a.bottom)closeModal();return}
 if(e.target.closest('#stage')&&!e.target.closest('#hud')){
  const p=stagePoint(e);
  if(mode==='place'){place(p);return}
  if(!b&&inside(p,r.bounds)){if(mode||armed)command('clearArm');else fire();return}
 }
 if(!b)return;
 const d=b.dataset;
 if(d.view)view(d.view);
 else if(d.modal)openModal(d.modal);
 else if(d.show){show=d.show;render()}
 else if(d.cmd)command(d.cmd);
 else if(d.go)move(d.go);
 else if(d.jump)jumpTo(d.jump);
 else if(d.point)select(d.point);
 else if(d.matrix)view('matrix',d.matrix);
 else if(d.filter)view('items',d.filter);
 else if(d.find)detailsItem(d.find);
 else if(d.verb){
  if(t?.id==='ferry.04'&&d.verb==='do')openModal('book');
  else interact(d.verb);
 }
 else if(d.setup)ready(d.setup);
 else if(d.use)interact('use',d.use);
 else if(d.decide)commit(d.decide);
 else if(d.arm){closeModal();if(tab!=='play')view('play');mode='';if(t)interact('use',d.arm);else{armed=d.arm;tell(armed+' · укажите цель.')}}
 else if(d.mix!==undefined)mix(+d.mix);
 else if(d.socket!==undefined){
  const i=+d.socket;s.tri[i]=s.tri[i]==='Ф'?'С':'Ф';clearBoard();render();plan()
 }
});
$('#stage').addEventListener('contextmenu',e=>{e.preventDefault();if(!e.target.closest('#hud'))place(stagePoint(e))});
$('#stage').addEventListener('pointerover',e=>{
 const b=e.target.closest('button'),x=b?.dataset.point,id=b?.dataset.go;
 if(x)context(targets[x].name+(targets[x].draft&&show!=='clean'?' · эскиз зоны':''));
 else if(id)context(b.getAttribute('aria-label')||title(id));
 else context();
});
// A hover or keyboard focus in the exit list previews the same place in the picture.
function previewDoor(el,on){
 const b=el?.closest?.('[data-go]');if(!b||b.closest('#stage'))return;
 const id=b.dataset.go;
 const dest=$(`#exits [data-go="${id}"]`);
 if(!dest)return;
 dest.classList.toggle('linked',on);
 context(on?dest.getAttribute('aria-label'):'');
}
for(const type of ['pointerover','pointerout','focusin','focusout']){
 $('#work').addEventListener(type,e=>{
  if(e.target.closest('[data-go]')===e.relatedTarget?.closest?.('[data-go]'))return;
  previewDoor(e.target,type==='pointerover'||type==='focusin');
 });
}
document.addEventListener('keydown',e=>{
 if(e.ctrlKey||e.altKey||e.metaKey||e.repeat||modal.open||tab!=='play'||/SELECT|INPUT|TEXTAREA/.test(e.target.tagName))return;
 if(e.code==='KeyE'){e.preventDefault();command('pry')}
 if(e.key==='Escape'){
  if($('#work').classList.contains('big'))$('#full').click();
  else command(armed||mode?'clearArm':'back')
 }
});
function openRoomPreview(){
 const id=location.hash.slice(1);
 if(!Object.hasOwn(R,id))return;
 show='clean';jumpTo(id);
}
go('bank');view('play');
openRoomPreview();
window.addEventListener('hashchange',openRoomPreview);
