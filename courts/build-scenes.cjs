const fs=require('fs'),path=require('path'),crypto=require('crypto'),assert=require('assert/strict'),decode=require('../decode-binary-json.cjs');
const root=__dirname, game='C:/Program Files (x86)/Steam/steamapps/common/NBA 2K27',sources=new Map(require('./sources.json').map(x=>[x.path,x]));
const styles=new Map(require('./styles.json').map(x=>[x.id,x])),art=new Map(require('./art-plan.json').map(x=>[x.id,x]));
const manifest=new Map(fs.readFileSync(game+'/manifest','utf8').trim().split(/\r?\n/).map(l=>{const[n,c,o,s]=l.split(',');return[path.basename(n),{n,c,o:+o,s:+s}]}));
for(const dir of ['scenes','tld','shared'])fs.mkdirSync(root+'/'+dir,{recursive:true});
const sha=b=>crypto.createHash('sha256').update(b).digest('hex');
function originalTexture(name){const local=root+'/shared/'+name;if(fs.existsSync(local))return fs.readFileSync(local);const r=manifest.get(name);assert(r,'Missing stock texture '+name);const fd=fs.openSync(game+'/'+r.c,'r'),b=Buffer.alloc(r.s);try{assert.equal(fs.readSync(fd,b,0,b.length,r.o),b.length)}finally{fs.closeSync(fd)}fs.writeFileSync(local,b);return b;}
function records(b){const ptr=o=>{const r=Number(b.readBigInt64LE(o));return r?o+r-1:0},str=o=>b.toString('utf8',o,b.indexOf(0,o)),map=new Map();
 function walk(o,p){const t=b.readUInt32LE(o+4)&255,n=b.readUInt32LE(o+12),q=ptr(o+16);map.set(JSON.stringify(p),{o,t,q});if(t===1)for(let i=0;i<n;i++){const c=ptr(q+i*8)+8;walk(c,[...p,str(ptr(c-8))])}if(t===2)for(let i=0;i<n;i++)walk(ptr(q+i*8)+8,[...p,i]);}walk(24,[]);return map;}
const report=[];let i=0;
for(const plan of require('./variant-plan.json')){
 const source=sources.get(plan.source),before=fs.readFileSync(source.source+'.SCNE'),b=Buffer.from(before),old=decode(before),expected=structuredClone(old),map=records(b),changes=[];
 function set(p,v){const r=map.get(JSON.stringify(p));assert(r,'Missing field '+JSON.stringify(p));let ref=expected;for(const k of p.slice(0,-1))ref=ref[k];const was=ref[p.at(-1)];if(was===v)return;
  if(r.t===6)b.writeBigInt64LE(BigInt(v),r.o+16);else if([4,5].includes(r.t))b.writeDoubleLE(v,r.o+16);else if(r.t===3){assert.equal(Buffer.byteLength(was),Buffer.byteLength(v),'String must retain layout');assert.equal(b.toString('utf8',r.q,b.indexOf(0,r.q)),was,'Interned string unexpectedly modified');b.write(v,r.q,'utf8');}else throw Error('Unsupported scalar');ref[p.at(-1)]=v;changes.push({path:p,before:was,after:v});
 }
 const textures=[];
 for(const replace of plan.replacements){const a=art.get(replace.art),dds=fs.readFileSync(root+'/encoded/'+a.id+'.dds'),orig=originalTexture(replace.original),t=old.Texture[replace.key];
  assert.equal(dds.toString('ascii',0,4),'DDS ');assert.equal(dds.readUInt32LE(16),t.Width);assert.equal(dds.readUInt32LE(12),t.Height);assert.equal(dds.readUInt32LE(28),t.Mips);assert.equal(dds.readUInt32LE(128),a.format);
  let pixels=Buffer.from(dds.subarray(148));assert.equal(pixels.length,t.PixelDataSize);assert.equal(pixels.length,orig.readUInt32LE(24));
  if((orig[8]&1)&&a.format===71){let off=0,w=a.w,h=a.h;for(let m=0;m<a.mips;m++){const n=Math.max(1,Math.ceil(w/4))*Math.max(1,Math.ceil(h/4)),src=Buffer.from(pixels.subarray(off,off+n*8));for(let x=0;x<n;x++){src.copy(pixels,off+x*4,x*8,x*8+4);src.copy(pixels,off+n*4+x*4,x*8+4,x*8+8);}off+=n*8;w=Math.max(1,w>>1);h=Math.max(1,h>>1)}assert.equal(off,pixels.length);}
  const header=Buffer.from(orig.subarray(0,32));header[8]=0x44|(orig[8]&3);header[9]=0;header.writeUInt32LE(pixels.length,24);header.writeUInt32LE(pixels.length,28);const tld=Buffer.concat([header,pixels]),hash=sha(tld).slice(0,16),binary=replace.original.replace(/\.[a-f0-9]{16}\.tld$/,'.'+hash+'.tld');assert.notEqual(binary,replace.original);
  const output=root+'/tld/'+sha(tld)+'.tld';if(!fs.existsSync(output))fs.writeFileSync(output,tld);
  const base=['Texture',replace.key];set([...base,'Binary'],binary);if('CompressionMethod'in t)set([...base,'CompressionMethod'],0);
  for(let n=0;n<(t.Segments||[]).length;n++){const seg=t.Segments[n];set([...base,'Segments',n,'FileOffset'],32+(seg.MemoryOffset||0));set([...base,'Segments',n,'FileSize'],seg.MemorySize);if('InflatedSize'in seg)set([...base,'Segments',n,'InflatedSize'],0);}
  // Texture channel ranges and every material value stay exactly stock.
  textures.push({binary,source:output,sha256:sha(tld),original:replace.original,art:replace.art});
 }
 assert.equal(before.length,b.length);assert.deepEqual(decode(b),expected,'Unexpected shared-string or scalar mutation');
 for(const key of Object.keys(old).filter(k=>k!=='Texture'))assert.deepEqual(expected[key],old[key],key+' changed');
 for(const c of changes)assert(c.path[0]==='Texture'&&['Binary','CompressionMethod','Segments'].includes(c.path[2]),'Unexpected non-storage change');
 const out=root+'/scenes/'+plan.style+'__'+path.basename(plan.source)+'.SCNE';fs.writeFileSync(out,b);
 report.push({path:plan.source,team:plan.team,style:plan.style,source:source.source,scene:out,textures,changes,geometryUnchanged:true,shadersUnchanged:true,allMaterialsUnchanged:true,lineMaterialsUnchanged:true});
 if(++i%100===0)console.log('Built scenes',i);
}
fs.writeFileSync(root+'/scene-build.json',JSON.stringify(report,null,2));console.log('Built and structurally verified '+report.length+' court scenes');
