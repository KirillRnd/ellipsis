
const fs = require('node:fs'),sharp = require('sharp'),crypto = require('node:crypto'),assert=require('node:assert/strict');
process.chdir(__dirname);
const {scenes}=JSON.parse(fs.readFileSync('review.json','utf8'));
const pictures={};
async function add(key,bytes){
 const v=await sharp(bytes).metadata();
 assert(v.format==='jpeg' && Math.max(v.width,v.height)<=1280 && bytes.length<=200*1024,key);
 pictures[key]='data:image/jpeg;base64,'+bytes.toString('base64');
}
(async()=>{
 for(const scene of scenes){
  for(const name of ['master','fitted','plate','raw']){
   if(name==='raw'&&!scene.hasMask)continue;
   for(let i=-1;i<scene.focus.length;i++){
    const key=scene.id+'-'+name+(i<0?'':'-'+i);
    await add(key,fs.readFileSync('preview/'+key+'.jpg'))
   }
  }
  for(const l of scene.layers){
   const key=await sharp(l.key).resize(680,500,{fit:'inside',withoutEnlargement:true}).jpeg({quality:85,chromaSubsampling:'4:4:4'}).toBuffer();
   await add(l.id,key);
   const item=await sharp(l.sprite).flatten({background:'#eee9dc'}).resize(180,108,{fit:'inside',withoutEnlargement:false}).jpeg({quality:90}).toBuffer();
   await add(l.id+'-cut',item);
  }
 }
 const html=fs.readFileSync('page.html.in','utf8').replace('__DATA__',()=>JSON.stringify({scenes,pictures}).replaceAll('</','<\\/'));
 fs.writeFileSync('index.html',html);
 console.log('Pictures',Object.keys(pictures).length,'length',Buffer.byteLength(html),crypto.createHash('sha256').update(html).digest('hex'));
})().catch(err=>{console.error(err);process.exitCode=1});
