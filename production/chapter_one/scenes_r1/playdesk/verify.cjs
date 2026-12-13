const {chromium}=require('playwright');
const path=require('path'),os=require('os');
let addr;
(async()=>{

const http=require('node:http'), fs=require('node:fs'),crypto=require('node:crypto'),assert=require('node:assert/strict');
const root=__dirname;
const files=new Map();
for(const name of ['index.html']){
 if(!name.match(/\.jpg$/i)&&name!=='index.html')continue;
 files.set('/'+name.replaceAll('\\','/'),fs.readFileSync(path.join(root,name)));
}
const server=http.createServer((req,res)=>{
 if(!files.has(req.url)||req.headers.host!==new URL(addr).host){res.writeHead(404);res.end();return}
 res.writeHead(200,{'Content-Type':req.url.endsWith('.jpg')?'image/jpeg':'text/html; charset=utf-8','Cache-Control':'no-store'});res.end(files.get(req.url))
});
await new Promise((ok,fail)=>server.on('error',fail).listen(0,'127.0.0.1',ok));
server.unref();
addr='http://127.0.0.1:'+server.address().port+'/index.html';
console.log(addr,crypto.createHash('sha256').update(files.get('/index.html')).digest('hex'));
const browser=await chromium.launch({executablePath:process.env.CHROME_PATH||'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true});
try{
const page=await browser.newPage({viewport:{width:1280,height:820}});
page.setDefaultTimeout(6500);
const errors=[];
page.on('pageerror',err=>{errors.push(err.message);console.log(String(err.stack).slice(0,400))});
const shot=async n=>{let src=path.join(os.tmpdir(),'ellatlas-'+n+'.jpg');let img=await page.screenshot({path:src,type:'jpeg',quality:60});assert.ok(img.length<=204800);console.log(src,img.length)};
await page.goto(addr);

{
 // Percentage coordinates picked from the drawings, independently of passages.json.
 const landmarks={
  vh:[['shore',19,56],['port',84,50],['secret',56,47],['zoom-01',50,66]],
  port:[['vh',9,46],['stores',27,57],['song',53,47],['vout',89,58]],
  stores:[['port',12,57],['lev',69,43],['treasure',86,61],['zoom-02',53,61]],
  town:[['siege',7,57],['court',26,48],['iout',92,55]],
  iout:[['town',14,60],['hub',75,61],['secret',31,80]],
  district:[['hub',9,59],['river',49,53],['war',66,42],['cat',88,41],['traces',72,87]],
  cat:[['district',13,69],['vault',40,60],['road',92,68]]
 };
 for(const [k,links] of Object.entries(landmarks)){
  await page.goto(addr+'#'+k);
  await page.waitForFunction(k=>r.id===k&&show==='clean'&&document.querySelector('#picture').dataset.art===k,k);
  await page.mouse.move(4,4);
  assert.equal(await page.locator('#clues .pin').count(),0);
  assert.equal(await page.locator('#exits .door').count(),links.length);
  assert.ok(await page.locator('#exits .door').evaluateAll(nodes=>nodes.every(el=>getComputedStyle(el).opacity==='0')));
  await shot('paths-'+k);
  // Check other likely clicks along the same paths, and nearby objects in clean mode.
  const approach={
   vh:[[19,58,'shore'],[78,54,'port']],
   port:[[32,47,'stores'],[94,42,'vout']],
   stores:[[91,80,'treasure'],[92,34,'treasure'],[63,42,'lev']],
   town:[[26,37,'court'],[93,62,'iout']],
   iout:[[75,59,'hub']],
   district:[[43,44,'river'],[92,26,'cat'],[75,94,'traces']],
   cat:[[36,47,'vault'],[45,77,'vault']]
  };
  const misses=await page.evaluate(points=>{
   const b=document.querySelector('#view').getBoundingClientRect();
   const hit=(x,y)=>document.elementFromPoint(b.x+x*b.width/100,b.y+y*b.height/100)?.closest('button')?.dataset;
   const bad=[];
   for(const [x,y,dest] of points)if(hit(x,y)?.go!==dest)bad.push([r.id,x,y,dest]);
   for(const t of r.items)if(hit(t.x,t.y)?.point!==t.id)bad.push([t.id,t.x,t.y]);
   return bad;
  },approach[k]);
  assert.deepEqual(misses,[]);
  for(const [dest,x,y] of links){
   const b=await page.locator('#view').boundingBox();
   const xy=[b.x+b.width*x/100,b.y+b.height*y/100];
   const id=await page.evaluate(([x,y])=>document.elementFromPoint(x,y)?.closest('[data-go]')?.dataset.go,xy);
   assert.equal(id,dest,k+' at '+x+','+y);
   const locked=(k==='iout'&&dest!=='town')||(k==='cat'&&dest==='road');
   await page.mouse.click(...xy);
   assert.equal(await page.evaluate(()=>r.id),locked?k:dest,k+' -> '+dest);
   if(!locked){
    await page.locator('.toolbar [data-modal=map]').click();
    await page.locator(`#sheet [data-jump="${k}"]`).click();
   }
  }
  await page.locator('[data-show=zones]').click();
  await page.mouse.move(4,4);await shot('zones-'+k);
 }
 await page.goto(addr);await page.reload();
 console.log('Checked 26 links on seven clean views, including two close-ups and three locked exits.');
}
{
await page.goto(addr+'#hub');
await page.waitForFunction(()=>r.id==='hub'&&show==='clean');
await page.mouse.move(4,4);
await page.waitForFunction(()=>document.querySelector('#picture').dataset.art==='hub');
assert.equal(await page.locator('#clues .pin').count(),0);
assert.ok(await page.evaluate(()=>[...document.querySelectorAll('#exits .door')].every(e=>getComputedStyle(e).opacity==='0')));
await shot('hub-clean');
const clickLandmark=async (x,y)=>{
 const p=await page.locator('#view').boundingBox();
 await page.mouse.click(p.x+x*p.width/100,p.y+y*p.height/100);
};
for(const [id,x,y] of [['iout',15,50],['district',63,48],['road',90,46],['varn',67,81],['zoom-06',36,53]]){
 await clickLandmark(x,y);
 assert.equal(await page.evaluate(()=>r.id),id);
 await page.locator('.toolbar [data-modal=map]').click();
 await page.locator('#sheet [data-jump=hub]').click();
}
for(const [index,x,y] of [[1,5,50],[2,44,41],[3,28,52],[4,26,42],[4,38,42],[5,31,23]]){
 await clickLandmark(x,y);assert.equal(await page.evaluate(()=>t?.id),'hub.0'+index);
}
await page.locator('#side [data-cmd=back]').click();
await page.locator('[data-show=zones]').click();await page.mouse.move(5,5);
await shot('hub-zones');
await page.locator('[data-show=pins]').click();await page.mouse.move(5,5);
await shot('hub-pins');
console.log('Hub: four directions, workbench, all five interactions, both beacons OK');
await page.goto(addr);await page.reload();
}
{

const click=sel=>page.locator(sel).first().click();
const map=async k=>{await click('.toolbar [data-modal=map]');await click(`#sheet [data-jump="${k}"]`)};
const coord=async(x,y)=>{const a=await page.locator('#view').boundingBox();return [a.x+a.width*x/100,a.y+a.height*y/100]};
const hover=async (x,y)=>page.mouse.move(...await coord(x,y));
const over=async(x,y)=>page.evaluate(([x,y])=>document.elementFromPoint(x,y)?.closest('[data-go]')?.dataset.go,await coord(x,y));
await click('[data-show=clean]');
assert.equal(await over(97.5,50),undefined);
await hover(46,78);assert.equal(await over(46,78),'ferry');
assert.equal((await page.locator('#exits .door').textContent()).trim(),'↑');
assert.equal(await page.locator('#exits svg').evaluate(e=>getComputedStyle(e).opacity),'1');
await shot('nav-bank');
await page.mouse.click(...await coord(46,78));
assert.equal(await page.evaluate(()=>r.id),'ferry');
await hover(72,41);assert.equal(await over(72,41),'shore');
await click('[data-show=pins]');
for(let [k,d,x,y] of [['shore','vh',35,40],['camp','gates',74,57],['district','cat',88,41],['hub','district',62,49],['zoom-07','sluice',36,95],['river','sluice',62,44],['line','battle',8,36],['line','race',87,34],['after','recogn',69,61],['recogn','fight',28,55],['vout','camp',51,48]]){
 await map(k);await hover(x,y);
 assert.equal(await over(x,y),d,k+'->'+d);
 if(['shore','camp','district','line','vout','hub','zoom-07'].includes(k))await shot('nav-'+k);
}
await page.locator('#side [data-go=camp]').hover();
assert.ok(await page.locator('#exits [data-go=camp]').evaluate(el=>el.classList.contains('linked')));
const misses=await page.evaluate(()=>{
 let miss=[];
 for(const v of rooms){
  jumpTo(v.id);
  for(const el of document.querySelectorAll('#stage .pin,#stage .door')){
   const b=el.getBoundingClientRect(),target=document.elementFromPoint(b.left+b.width/2,b.top+b.height/2);
   if(target?.closest('button')!==el)miss.push([v.id,el.textContent]);
  }
 }
 return miss;
});
console.log('unreachable centres',misses);assert.deepEqual(misses,[]);assert.deepEqual(errors,[]);
}
await page.reload();

{

const click=sel=>page.locator(sel).first().click();
await page.waitForTimeout(200);await shot('desk1');
await click('#exits [data-go=ferry]');await click('.pin[data-point="ferry.02"]');
await shot('desk2');
await click('[data-setup=pair]');await click('#side [data-cmd=fire]');
await page.waitForTimeout(1100);console.log(await page.evaluate(()=>[s.results,note]));
await click('[data-go=shore]');await click('[data-view=matrix]');await shot('desk3');
await click('[data-view=items]');await shot('desk4');
await click('[data-view=edges]');console.log(await page.locator('#count').textContent());
await click('#ledger [data-modal=map]');console.log(await page.locator('#sheet [data-jump]').count());

}
await page.reload();
{

const click=sel=>page.locator(sel).first().click();
await click('.toolbar [data-modal=map]');await click('#sheet [data-jump="zoom-03"]');await click('[data-show=zones]');await shot('deskZ');
await click('.pin[data-point="zoom-03.03"]');await click('[data-verb=take]');await click('[data-show=pins]');await shot('deskT');
await click('[data-go=treasure]');await click('.toolbar [data-modal=map]');await click('#sheet [data-jump="line"]');await shot('deskL');
await page.setViewportSize({width:390,height:844});await shot('deskM');
for(let tab of ['play','matrix','items','edges']){
 await click(`nav [data-view=${tab}]`);
 console.log(tab,await page.evaluate(()=>[innerWidth,document.documentElement.scrollWidth]));
}
await page.setViewportSize({width:1280,height:820});await click('nav [data-view=play]');
const inventory=await page.evaluate(async()=>{
 let report={n:0,pts:0,img:0,nav:0,miss:[]};
 for(let [key,src] of Object.entries(pic)){
  let i=new Image();i.src=src;await i.decode();report.img++;
 }
 for(const v of rooms){
  jumpTo(v.id);report.n++;
  for(let el of document.querySelectorAll('#stage .pin,#stage .door')){
   let rect=el.getBoundingClientRect(),target=document.elementFromPoint(rect.left+rect.width/2,rect.top+rect.height/2);
   if(target?.closest('button')!==el)report.miss.push([v.id,el.textContent]);
   if(el.classList.contains('door'))report.nav++;else report.pts++;
  }
  for(const x of v.items){
   select(x.id,true);if(!document.querySelector('#side h2').textContent.includes(x.name))report.miss.push(x.id);
  }
  if(v.dialogue.length)openModal('lines');closeModal();
 }
 return report;
});
console.log(inventory);assert.deepEqual(inventory,{n:46,pts:185,img:110,nav:90,miss:[]});
assert.equal(errors.length,0);

}
await page.reload();
{

const click=sel=>page.locator(sel+':visible').first().click();
const map=async k=>{await click('.toolbar [data-modal=map]');await click(`#sheet [data-jump="${k}"]`)};
const selectP=async k=>click(`.pin[data-point="${k}"]`);
const command=async k=>click(`#toolrow [data-cmd=${k}]`);
const choose=async k=>click(`#side [data-verb=${k}]`);
await click('#exits [data-go=ferry]');await command('mark');
await click('#exits [data-go=shore]');assert.equal(await page.evaluate(()=>r.id),'ferry');
await page.keyboard.press('e');await selectP('ferry.03');assert.equal(await page.evaluate(()=>s.results.ferry),'04');
await command('restore');assert.equal(await page.evaluate(()=>Object.keys(s.results).length),0);
await click('#hud [data-modal=book]');await click('#close');
const surface=await page.locator('#stage').boundingBox();
const at=(x,y)=>page.mouse.click(surface.x+x*surface.width/1280,surface.y+y*surface.height/720,{button:'right'});
await at(500,350);await at(600,150);await at(400,200);await at(200,300);assert.ok(await page.evaluate(()=>s.fifo===1&&ball.length===3&&dist(ball[0].p,[200,300])<2.1));
await command('restore');
await map('secret');await click('#exits [data-go=iout]');assert.equal(await page.evaluate(()=>r.id),'secret');
await map('iout');await selectP('iout.02');await choose('pry');
await click('#exits [data-go=secret]');assert.equal(await page.evaluate(()=>r.id),'secret');
await click('#exits [data-go=iout]');assert.equal(await page.evaluate(()=>r.id),'iout');
await map('traces');await click('#exits [data-go=war]');assert.equal(await page.evaluate(()=>r.id),'traces');
await map('camp');await selectP('camp.03');await choose('take');
await map('town');await selectP('town.05');await click('#side [data-setup=pair]');await click('#side [data-cmd=fire]');
await page.waitForFunction(()=>did('town.05'));console.log('cascade',await page.evaluate(()=>s.history.slice(-2).map(h=>h.id)));
await map('zoom-01');await selectP('zoom-01.02');await choose('take');
await map('port');await selectP('port.02');await click('#side [data-use="Пустая шпуля"]');await choose('take');
await click('#toolrow [data-modal=bag]');await click('#sheet [data-mix="0"]');assert.equal(await page.evaluate(()=>s.mixes.size),1);
await map('line');await selectP('line.05');await choose('pry');await click('#exits [data-go=race]');assert.equal(await page.evaluate(()=>r.id),'line');
await click('#exits [data-go=battle]');await click('#exits [data-go=line]');await selectP('line.05');await choose('do');
await click('#exits [data-go=battle]');assert.equal(await page.evaluate(()=>r.id),'line');
await click('#exits [data-go=race]');assert.equal(await page.evaluate(()=>r.id),'race');
await click('nav [data-view=matrix]');
for(let [k,n] of Object.entries({pry:61,wave:12,pair:10,draft:57,use:59})){
 await page.selectOption('#verb',k);assert.equal(await page.locator('tbody tr').count(),n)
}
await page.selectOption('#verb','');await page.locator('#filters input').fill('ferry.02');
assert.equal(await page.locator('tbody tr').count(),1);
await click('[data-cmd=branches]');assert.equal(await page.locator('#sheet .card').count(),27);
await click('#close');await click('nav [data-view=items]');await click('[data-cmd=pairs]');assert.equal(await page.locator('#sheet .card').count(),11);await click('#close');
await click('nav [data-view=play]');await click('#hud [data-modal=plan]');await click('#close');
await click('[data-show=clean]');assert.equal(await page.locator('.pin').count(),0);
console.log('gestures, filters, plans OK');assert.equal(errors.length,0);

}
await page.reload();
{

const routes=[
`ferry z2 shore vh a1 t4 zoom-01 t1 t2 vh port stores lev treasure zoom-03 p4 p5 w6 t1 zoom-03>treasure lev 1#07 stores port a3 song a1 a7 a4 3#11 vout camp t2 t3 gates 1#14 siege zoom-04 t1 t2 3:Железный_палец 4:Петля_от_щита siege a2 zoom-04 t6 siege town court a1 zoom-05 t1 t2 3#17 court iout p2 secret z1 t2 iout hub iout hub road hub district hub a2 t3 varn a1 boss t2 hub district river sluice z2 3#24 river district war a1 district traces zoom-08 t1 traces district war a2 a3 3#28 district cat a1 t3 vault zoom-09 1:Мерка t2 t3 p4 4:Отвес_без_шнура 5:Каменный_клин vault 1#31 cat road line battle a3 p4 4#21 after recogn fight p3 a1 return exit`,
`ferry p3 shore vh port stores lev a1 t6 stores zoom-02 3:Гирька_с_ладьёй stores lev a2 stores l1 1#08 a4 port song a7 l6 a4 3#12 vout camp t2 gates 1#15 siege zoom-04 p3 p4 siege town court a2 zoom-05 t1 t2 3#18 court iout hub district river sluice p1 3#25 river district traces zoom-08 t1 traces district war a2 a3 3#29 district cat a1 t3 vault 1:Мерка 1#32 cat road line battle a1 1#22 after recogn fight a2 a1 return exit`,
`ferry a1 a1 a1 vh port stores lev a5 stores 5#09 port song 2#13 sea w2 a1 vout camp t2 1#16 gates siege zoom-04 p3 p4 siege town court 4#19 iout hub district river sluice p1 3#26 river district war p2 2#30 traces district cat vault p2 2#33 cat road line battle line p5 a5 race a1 w1 2#23 after t2 recogn fight a2 a1 return exit`,
`ferry p3 shore vh port vout camp t2 1#16 gates siege zoom-04 p3 p4 siege town iout hub road line battle a1 1#22 after recogn fight a2 a1 return exit`
].map(v=>v.replace('zoom-03>','').split(' '));
for(let [idx,steps] of routes.entries()){
const report=await page.evaluate(async({idx,steps})=>{
 const err=m=>{throw Error('маршрут '+idx+' '+r.id+' / '+(t?.id||'-')+' / '+m+' / '+note)};
 const click=sel=>{let b=document.querySelector(sel);if(!b)err(sel);b.click()};
 const wait=async test=>{for(let i=0;i<100&&!test();i++)await new Promise(ok=>setTimeout(ok,35));if(!test())err('timeout')};
 command('reset');
 for(let step of steps){
  if(step==='boss'){click('[data-cmd=varn]');continue}
  if(R[step]){click('#exits [data-go="'+step+'"]');if(r.id!==step)err('переход '+step);continue}
  let m=step.match(/^([aptlwz]?)(\d)(?:([:#])(.+))?$/);if(!m)err(step);
  const [,verb,num,custom,value]=m,x=r.items[Number(num)-1];
  click(`.pin[data-point="${x.id}"]`);
  if(verb==='z'||verb==='w'){
   click(`#side [data-setup="${verb==='z'?'pair':'wave'}"]`);
   click('#side [data-cmd=fire]');
   await wait(()=>did(x.id)&&(!anim||x.id==='ferry.02'&&win('03')));continue;
  }
  if(custom==='#'){click(`[data-decide="${value}"]`);if(!win(value))err('исход '+step);continue}
  if(custom===':'){click(`[data-use="${value.replaceAll('_',' ')}"]`);continue}
  click(`#side [data-verb="${({p:'pry',a:'do',t:'take',l:'look'})[verb]}"]`);
  if(verb==='t'&&!has(x.name))err('подбор '+step);
 }
 return [Object.values(s.results),s.seen.size,s.history.length,[...s.bag].filter(n=>n.startsWith('Вставка')).length];
},{idx,steps});
console.log(idx,report);assert.deepEqual(report[0],[['03','07','11','14','17','24','28','31','21'],['04','08','12','15','18','25','29','32','22'],['05','09','13','16','19','26','30','33','23'],['04','16','22']][idx]);assert.equal(report[0].length,idx===3?3:9);if(idx===0)assert.equal(report[3],4);
}

}
assert.deepEqual(errors,[]);
console.log('errors:',errors)}finally{await browser.close();server.close()}})().catch(e=>{console.error(e);process.exitCode=1})
