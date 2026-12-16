
const sample = [];
for(let y=10;y<340;y+=20)for(let x=10;x<540;x+=20)sample.push([x,y]);
const layouts = [
  {points:[[144,168],[192,168],[264,288]],old:[336,168]},
  {points:[[72,48],[216,96],[288,216]],old:[336,144]}
];
const trials = [
  ['base','','','',false],
  ['wide','wide','','',false],
  ['memory','memory','','',false],
  ['mirror','mirror','','',false],
  ['center','','','',true],
  ['both','wide','','',true],
  ['edges','wide','mirror','memory',false],
  ['all','wide','mirror','memory',true],
  ['swap','wide','memory','mirror',true],
  ['rotate','memory','wide','mirror',true],
  ['reverse','memory','mirror','wide',true],
  ['forward','mirror','memory','wide',true],
  ['last','mirror','wide','memory',true],
];
function test(layout,volleys,slots,center){
  const found=new Set();
  for(let pair=0;pair<3;pair++){
    for(let i=0;i<sample.length;i++){
      if(found.has(i))continue;
      const result=WaveStudy.calculate({...layout,target:sample[i],pair,active:3,volleys,slots,center});
      if(result.hit)found.add(i);
    }
  }
  return found;
}
const study=[];
for(const [index,layout] of layouts.entries()){
  for(const volleys of [1,3]){
    const results={};
    let baseline;
    for(const [key,ab,bc,ca,center] of trials){
      const current=test(layout,volleys,[ab,bc,ca],center);
      if(!baseline)baseline=current;
      const gained=[...current].filter(id=>!baseline.has(id)).length;
      const lost=[...baseline].filter(id=>!current.has(id)).length;
      if(lost||key==='center'&&volleys===1&&gained)throw new Error('Проверить монотонность покрытия или возврат');
      results[key]={count:current.size,gained,lost};
    }
    study.push({index,layout,volleys,results,size:sample.length});
  }
}
process.stdout.write(JSON.stringify(study));
