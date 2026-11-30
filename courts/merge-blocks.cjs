const fs=require('fs'),path=require('path'),assert=require('assert/strict'),crypto=require('crypto');
const root=__dirname,hash=b=>crypto.createHash('sha256').update(b).digest('hex');fs.mkdirSync(root+'/encoded',{recursive:true});
const report=[],art=[];
for(const row of require('./patch-build.json')){
 const original=fs.readFileSync(row.sourceDds),candidate=fs.readFileSync(root+'/encoded-candidates/'+row.id+'.dds'),out=Buffer.from(original);
 const w=original.readUInt32LE(16),h=original.readUInt32LE(12),mips=original.readUInt32LE(28),format=original.readUInt32LE(128),bs=format===71?8:16;
 assert.equal(candidate.length,original.length);for(const o of [12,16,28,128])assert.equal(candidate.readUInt32LE(o),original.readUInt32LE(o));
 let offset=148,mw=w,mh=h,changed=0,preserved=0;const levels=[];
 for(let m=0;m<mips;m++){
  const nx=Math.max(1,Math.ceil(mw/4)),ny=Math.max(1,Math.ceil(mh/4));
  const rects=row.regions.map(r=>({l:Math.max(0,Math.floor((r.x/2**m-2)/4)),t:Math.max(0,Math.floor((r.y/2**m-2)/4)),r:Math.min(nx,Math.ceil(((r.x+r.w)/2**m+2)/4)),b:Math.min(ny,Math.ceil(((r.y+r.h)/2**m+2)/4))}));
  let c=0,p=0;
  for(let y=0;y<ny;y++)for(let x=0;x<nx;x++){
   const off=offset+(y*nx+x)*bs,allowed=rects.some(r=>x>=r.l&&x<r.r&&y>=r.t&&y<r.b);
   if(allowed){candidate.copy(out,off,off,off+bs);if(!out.subarray(off,off+bs).equals(original.subarray(off,off+bs)))c++;}
   else{assert(out.subarray(off,off+bs).equals(original.subarray(off,off+bs)));p++;}
  }
  changed+=c;preserved+=p;levels.push({mip:m,width:mw,height:mh,changed:c,untouched:p});offset+=nx*ny*bs;mw=Math.max(1,mw>>1);mh=Math.max(1,mh>>1);
 }
 assert.equal(offset,out.length);assert(changed>0);fs.writeFileSync(root+'/encoded/'+row.id+'.dds',out);
 report.push({id:row.id,original:row.binary,regions:row.regions,changedBlocks:changed,preservedBlocks:preserved,outsideRegionsByteIdentical:true,sha256:hash(out),levels});
 art.push({id:row.id,w,h,mips,format,hash:row.binary.split('.').at(-2),sourceDds:row.sourceDds});
}
fs.writeFileSync(root+'/texture-validation.json',JSON.stringify(report,null,2));fs.writeFileSync(root+'/art-plan.json',JSON.stringify(art,null,2));
const source=require('./sources.json'),byHash=new Map(art.map(a=>[a.hash,a]));
const variants=source.map(s=>{const scene=JSON.parse(fs.readFileSync(s.source+'.json','utf8'));return {source:s.path,team:s.path.match(/(?:arena|floor)_(\d{3})/)[1],style:'authentic',replacements:Object.entries(scene.Texture||{}).filter(([key,t])=>byHash.has(t.Binary?.split('.').at(-2))).map(([key,t])=>({key,original:t.Binary,art:byHash.get(t.Binary.split('.').at(-2)).id}))};});
assert.equal(variants.length,110);for(const v of variants)assert(v.replacements.length>0,'No league logos replaced in '+v.source);
fs.writeFileSync(root+'/variant-plan.json',JSON.stringify(variants,null,2));
fs.writeFileSync(root+'/styles.json',JSON.stringify([{id:'authentic',name:'Original NBA courts — TRC logos'}],null,2));
console.log({textures:report.length,courts:variants.length,changedBlocks:report.reduce((n,x)=>n+x.changedBlocks,0),untouchedBlocks:report.reduce((n,x)=>n+x.preservedBlocks,0)});
