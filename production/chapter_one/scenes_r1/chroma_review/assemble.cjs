
/* Deterministic sprite placement. Node + sharp. All colour pixels of the props
   come from the opaque *-key.png sheets. The reference scene is only opened
   after the two versioned PNGs of its assembly have been written. */
const fs=require('node:fs'),sharp=require('sharp'),assert=require('node:assert/strict');
process.chdir(__dirname);
const read=name=>JSON.parse(fs.readFileSync(name,'utf8'));
const plans=read('placement.json'),catalog=read('../layers.json');
const report={scenes:[]},raw=(width,height,channels=4)=>({raw:{width,height,channels}});
for(const d of ['raw','fitted','sprites','preview'])fs.mkdirSync(d,{recursive:true});
const clamp=x=>Math.max(0,Math.min(255,Math.round(x)));
async function extractKey(path){
 assert(/^..\/props\/[a-z-]+-key\.png$/.test(path));
 const {data:buf,info}=await sharp(path).toColourspace('srgb').raw().toBuffer({resolveWithObject:true});
 const {width:w,height:h}=info;assert.equal(info.channels,3);
 let x0=w,y0=h,x1=0,y1=0,clear=0;
 const rgba=Buffer.alloc(w*h*4);
 for(let i=0;i<w*h;i++){
  const r=buf[3*i],g=buf[3*i+1],b=buf[3*i+2];
  const spill=g-Math.max(r,b);
  if(spill>223){clear++;continue}
  const a=spill<18?1:1-spill/249;
  const j=4*i;
  rgba[j]=clamp(r/a);
  rgba[j+1]=clamp((g-255*(1-a))/a);
  rgba[j+2]=clamp(b/a);
  rgba[j+3]=clamp(a*255);
  if(a>.5){let x=i%w,y=Math.floor(i/w);x0=Math.min(x,x0);x1=Math.max(x,x1);y0=Math.min(y,y0);y1=Math.max(y,y1)}
 }
 assert(clear>0&&x1>x0&&y1>y0);
 const box={left:x0,top:y0,width:x1-x0+1,height:y1-y0+1};
 return {box,rgba:await sharp(rgba,raw(w,h)).extract(box).png().toBuffer()};
}
async function rope(key){
 // The two parts of the free end meet under the hand, at (644,902).
 // They are sampled from the same keyed RGBA. Rotate the trailing end
 // without changing the portion attached to the sailboat.
 const left=286,top=384,width=1050,height=640;
 const src=await sharp(key).resize(1085,595,{fit:'fill'}).raw().toBuffer();
 const out=Buffer.alloc(width*height*4);
 const rad=Math.PI*36/180;
 const cos=Math.cos(rad),sin=Math.sin(rad);
 for(let y=0;y<height;y++)for(let x=0;x<width;x++){
  const px=x+left,py=y+top, dx=px-644,dy=py-902;
  const a=px-247,b=py-405;
  let sx=a,sy=b;
  // Restrict the rotated part to the lower strand of the rope.
  if(py>=856 && dx*cos+dy*sin>=-9){
    const u=dx*cos+dy*sin+397,v=-dx*sin+dy*cos+497;
    if(v>420&&u>=388){sx=u;sy=v}
    else if(b>=452&&a>402)continue;
  }
  if(a>402&&b>450&&sy===b&&sx===a)continue;
  if(sx<0||sy<0||sx>=1084||sy>=594)continue;
  const ix=Math.floor(sx),iy=Math.floor(sy),fx=sx-ix,fy=sy-iy;
  const idx=4*(iy*1085+ix),dst=4*(y*width+x);
  for(let c=0;c<4;c++){
   const j=idx+c;
   out[dst+c]=clamp((src[j]*(1-fx)+src[j+4]*fx)*(1-fy)+(src[j+4340]*(1-fx)+src[j+4344]*fx)*fy)
  }
 }
 return {x:left,y:top,w:width,h:height,pixels:out};
}
async function spriteLayer(scene,plan,p){
 const [name,label,rect,hidden,shadow]=p;
 const id=scene.id+'-'+name,key='../'+catalog.props[id].key;
 const {rgba,box}=await extractKey(key);
 const [ox,oy]=plan.origin;
 let [x,y,w,h]=rect;x+=ox;y+=oy;
 let pixels;
 if(name==='hawser')({x,y,w,h,pixels}=await rope(rgba));
 else pixels=await sharp(rgba).resize(w,h,{fit:'fill'}).raw().toBuffer();
 const padding=shadow?12:1, left=Math.max(0,x-padding),top=Math.max(0,y-padding);
 const width=Math.min(scene.width,x+w+padding)-left,height=Math.min(scene.height,y+h+padding)-top;
 const layer=Buffer.alloc(width*height*4);
 for(let yy=0;yy<h;yy++){
  if(y+yy<top||y+yy>=top+height)continue;
  const row=4*((yy+y-top)*width+x-left);
  pixels.copy(layer,row,yy*w*4,(yy*w+Math.min(w,width-(x-left)))*4)
 }
 // Match the sprite's light to the location. The cleaned plate is never graded.
 for(let i=0;i<layer.length;i+=4)for(let c=0;c<3;c++)
    layer[i+c]=clamp(layer[i+c]*plan.light[c]);
 if(shadow){
  // A small contact shadow is generated only from the sprite's own alpha.
  const a=await sharp(layer,raw(width,height)).extractChannel('alpha').blur(3).raw().toBuffer();
  for(let yy=4;yy<height;yy++)for(let xx=1;xx<width;xx++){
   const i=yy*width+xx,j=4*i;
   const fade=name==='map'||name==='scroll'?1:Math.max(0,Math.min(1,(yy/h-.55)*4));
   const b=shadow*fade*(a[i-4*width-1]/255)*(1-layer[j+3]/255);
   if(b<.002)continue;
   const orig=layer[j+3]/255, sum=b+orig;
   for(let c=0;c<3;c++)layer[j+c]=clamp((layer[j+c]*orig+[38,24,21][c]*b)/sum);
   layer[j+3]=clamp(255*sum);
  }
 }
 const sprite='sprites/'+id+'.png';
 const masked=hidden.length?'sprites/'+id+'-visible.png':sprite;
 await sharp(layer,raw(width,height)).png().toFile(sprite);
 if(hidden.length){
  // Occlusion alpha only. No colour data is read from the reference.
  const shapes=hidden.map(points=>`<polygon points="${points}"/>`).join('');
  const doc=`<svg width="${width}" height="${height}" xmlns="http://www.w3.org/2000/svg"><g transform="translate(${ox-left},${oy-top})" fill="white">${shapes}</g></svg>`;
  const matte=await sharp(Buffer.from(doc)).blur(.62).extractChannel('alpha').raw().toBuffer();
  for(let i=0;i<matte.length;i++)layer[i*4+3]=clamp(layer[i*4+3]*(1-matte[i]/255));
  await sharp(layer,raw(width,height)).png().toFile(masked);
 }
 return {id,label,key,light:plan.light,sprite,masked,x:left,y:top,width,height,box,shadow};
}
async function jpeg(file,dest,rect){
 let im=sharp(file);
 if(rect){
  const [left,top,width,height]=rect;
  im=im.extract({left,top,width,height}).resize({width:Math.min(1280,width*2)});
 }else im=im.resize({width:1180,withoutEnlargement:true});
 for(let q=91;q>=26;q-=5){
  const jpg=await im.clone().jpeg({quality:q,chromaSubsampling:q>80?'4:4:4':'4:2:0',optimiseCoding:true}).toBuffer();
  if(jpg.length<183000){fs.writeFileSync(dest,jpg);return}
 }
 throw new Error(dest);
}
(async()=>{
 for(const plan of plans){
  const {id,number,name,disc,desc}=plan;
  const {master,png,width,height}=catalog.plates[id];
  const scene={id,number,name,disc,desc,width,height,master:'../'+master,plate:'../'+png,raw:'raw/'+id+'.png',fitted:'fitted/'+id+'.png',layers:[],focus:plan.more||[plan.focus]};
  for(const p of plan.layers)scene.layers.push(await spriteLayer(scene,plan,p));
  for(const [result,key] of [['raw','sprite'],['fitted','masked']]){
   const list=scene.layers.map(item=>({input:item[key],left:item.x,top:item.y}));
   await sharp(scene.plate).composite(list).png().toFile(scene[result]);
  }
  scene.hasMask=scene.layers.some(l=>l.sprite!==l.masked);
  if(!process.argv.includes('--no-preview')){
   for(const kind of ['master','fitted','plate','raw']){
    const base='preview/'+id+'-'+kind;
    await jpeg(scene[kind],base+'.jpg');
    for(const [index,crop] of scene.focus.entries())await jpeg(scene[kind],base+'-'+index+'.jpg',crop);
   }
  }
  console.log(scene.number,scene.id,scene.layers.map(x=>x.label).join(', '));
  report.scenes.push(scene);
 }
 fs.writeFileSync('review.json',JSON.stringify(report,null,2)+'\n');
})().catch(err=>{console.error(err);process.exitCode=1});
