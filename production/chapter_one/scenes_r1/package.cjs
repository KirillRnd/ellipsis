
/* Packaging only. Supply sharp 0.35 via NODE_PATH or normal module resolution. */
const path=require("node:path"),fs=require("node:fs"),sharp=require("sharp"),assert=require("node:assert/strict");
process.chdir(__dirname);
const read=name=>JSON.parse(fs.readFileSync(name,'utf8'));
const write=(name,v)=>fs.writeFileSync(name,JSON.stringify(v,null,2)+'\n');
const cutlines=read("cuts.json"), manifest={concepts:{},plates:{},props:{}};
for (const name of ["concepts","before","plates","props","restore"]) fs.mkdirSync(name,{recursive:true});
const rgb=(width,height,channels=3)=>({raw:{width,height,channels}});
async function jpg(pic,name,extent=1280) {
  const sized=pic.clone().resize(extent,extent,{fit:'inside',withoutEnlargement:true});
  for(let quality=90; quality>=36; quality-=6) {
    const data=await sized.clone().jpeg({quality,mozjpeg:true}).toBuffer();
    if(data.length<=177500){fs.writeFileSync(name+'.jpg',data);return}
  }
  throw Error('JPEG size '+name);
}
async function split(src, id, rect){
 const [x,y,w,h]=rect, file='concepts/'+id;
 const piece=sharp(src).extract({left:x,top:y,width:w,height:h});
 await piece.clone().png().toFile(file+'.png');
 await jpg(piece,file);
 manifest.concepts[id]={source:src,crop:rect,png:file+'.png',jpg:file+'.jpg'};
}
async function plate(job){
 const master='../../../'+job.refs[0],id=job.frames[0],plate='plates/'+id;
 const src=sharp(master).removeAlpha().toColourspace('srgb');
 const {width:w,height:h}=await src.metadata();
 await jpg(src,'before/'+id);
 const original=await src.clone().raw().toBuffer(), ret=Buffer.from(original);
 const target=await sharp(job.source).resize(w,h,{fit:'fill'}).removeAlpha().toColourspace('srgb').raw().toBuffer();
 const [wide,...objects]=cutlines[id];
 const restores=[];
 for(const [name,title,...paths] of objects){
  // Selection paths are in the coordinates of the review JPEG, cropped to the master.
  const polygons=paths.map(points=>`<polygon points="${points}"/>`).join('');
  const selection=Buffer.from(`<svg width="${w}" height="${h}" xmlns="http://www.w3.org/2000/svg"><g transform="scale(${w/wide})" fill="white">${polygons}</g></svg>`);
  const mask=await sharp(selection).blur(3).extractChannel('alpha').raw().toBuffer();
  let x0=w,y0=h,x1=0,y1=0,n=0;
  const layer=Buffer.alloc(w*h*4);
  for(let i=0;i<w*h;i++){
   const a=mask[i]/255;
   if(!a)continue;
   let changed=false;
   for(let c=0;c<3;c++){
    const j=i*3+c;
    const v=Math.round(ret[j]*(1-a)+target[j]*a);
    if(v!==original[j])changed=true;
    ret[j]=v;
   }
   if(!changed)continue;
   const x=i%w,y=Math.floor(i/w);
   x0=Math.min(x,x0);x1=Math.max(x,x1);y0=Math.min(y,y0);y1=Math.max(y,y1);n++;
   for(let c=0;c<3;c++)layer[4*i+c]=original[3*i+c];
   layer[4*i+3]=255;
  }
  const png=`restore/${id}-${name}.png`;
  const width=x1-x0+1,height=y1-y0+1;
  await sharp(layer,rgb(w,h,4)).extract({left:x0,top:y0,width,height}).png().toFile(png);
  restores.push({name,title,png,x:x0,y:y0,width,height,pixels:n});
 }
 const out=sharp(ret,rgb(w,h));
 await out.clone().png().toFile(plate+'.png');
 await jpg(out,plate);
 const back=await sharp(plate+'.png').composite(restores.map(({png,x,y})=>({input:png,left:x,top:y}))).png().toBuffer();
 const rendered=await sharp(back).removeAlpha().raw().toBuffer();
 assert(rendered.equals(original),'restore '+id);
 const pct=Number((100*restores.reduce((s,r)=>s+r.pixels,0)/(w*h)).toFixed(2));
 console.log(id,w,h,pct+'%','verified');
 manifest.plates[id]={master,source:job.source,width:w,height:h,png:plate+'.png',jpg:plate+'.jpg',before:'before/'+id+'.jpg',changedPercent:pct,restores};
}

async function prop(job,id,rect){
 const [left,top,width,height]=rect;
 const buf=await sharp(job.source).extract({left,top,width,height}).removeAlpha().toColourspace('srgb').raw().toBuffer();
 const alpha=Buffer.alloc(width*height*4);
 const key=Buffer.alloc(width*height*3);
 let solid=0,border=0;
 for(let i=0;i<width*height;i++){
  const [r,g,b]=[buf[i*3],buf[i*3+1],buf[i*3+2]];
  const spill=g-Math.max(r,b);
  const a=spill<18?1:spill>212?0:Math.min(1,Math.max(0,1-spill/235));
  const color=a===0?[0,0,0]:[Math.min(255,r/a),Math.max(0,Math.min(255,(g-255*(1-a))/a)),Math.min(255,b/a)];
  alpha[i*4+3]=Math.round(255*a);
  for(let c=0;c<3;c++){
   alpha[i*4+c]=Math.round(color[c]);
   key[i*3+c]=Math.round(color[c]*a+(1-a)*(c===1?255:0));
  }
  if(a>.5){
   solid++;
   if(i%width===0||i%width===width-1||i<width||i>=width*(height-1))border++;
  }
 }
 const file='props/'+id;
 console.log(id,solid,'border',border);
 assert(solid>1000&&border===0,'edge '+id);
 await sharp(alpha,rgb(width,height,4)).png().toFile(file+'.png');
 const keyed=sharp(key,rgb(width,height));
 await keyed.clone().png().toFile(file+'-key.png');
 await jpg(keyed,file+'-key',760);
 await jpg(sharp(alpha,rgb(width,height,4)).flatten({background:'#eee9dc'}),file,760);
 manifest.props[id]={room:id.split('-')[0],source:job.source,crop:rect,png:file+'.png',key:file+'-key.png',jpg:file+'.jpg',keyjpg:file+'-key.jpg',solid};
}
(async()=>{
 for(const job of [...read('prompts.json'),...read('prompts_props.json')]){
  const {width:w,height:h}=await sharp(job.source).metadata();
  if(job.id.startsWith('clean-')){
   await plate(job);
  }else if(job.id.startsWith('props')){
   const x=Math.floor(w/2),y=job.id==='props2'?460:Math.floor(h/2);
   const rects=job.frames.length===1?[[0,0,w,h]]:[[0,0,x,y],[x,0,w-x,y],[0,y,x,h-y],[x,y,w-x,h-y]];
   for(const [i,name] of job.frames.entries())await prop(job,name,rects[i]);
  }else{
   const x=w/2,y=h/2;
   for(const [i,name] of job.frames.entries()) await split(job.source,name,[i%2*x+6,Math.floor(i/2)*y+4,x-12,y-8]);
  }
 }
 const gear=read('gear.json');
 for(const [i,name] of gear.frames.entries()){
  await prop(gear,name,[i%3*512,Math.floor(i/3)*512,512,512]);
 }
 manifest.gear=gear.location.map(([room,name,i])=>({...manifest.props[gear.frames[i]],room,name}));
 for (const name of gear.frames) delete manifest.props[name];
 write('layers.json',manifest);
})().catch(err=>{console.error(err);process.exitCode=1});
