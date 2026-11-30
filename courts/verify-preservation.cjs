const fs=require('fs'),assert=require('assert/strict'),crypto=require('crypto'),decode=require('../decode-binary-json.cjs');
const root=__dirname,hash=b=>crypto.createHash('sha256').update(b).digest('hex');
const patches=require('./patch-build.json'),scenes=require('./scene-build.json');
let unchangedBlocks=0,changedBlocks=0,untouchedTextures=0;
for(const p of patches){
 const before=fs.readFileSync(p.sourceDds),after=fs.readFileSync(root+'/encoded/'+p.id+'.dds');
 assert.equal(before.length,after.length);assert.deepEqual(before.subarray(0,148),after.subarray(0,148));
 let w=before.readUInt32LE(16),h=before.readUInt32LE(12),off=148;const n=before.readUInt32LE(28),bs=before.readUInt32LE(128)===71?8:16;
 for(let mip=0;mip<n;mip++){
  const nx=Math.max(1,Math.ceil(w/4)),ny=Math.max(1,Math.ceil(h/4));
  for(let y=0;y<ny;y++)for(let x=0;x<nx;x++){
   const pos=off+(y*nx+x)*bs;if(before.subarray(pos,pos+bs).equals(after.subarray(pos,pos+bs))){unchangedBlocks++;continue;}
   const scale=2**mip;
   assert(p.regions.some(r=>(x+1)*4>r.x/scale-2&&x*4<(r.x+r.w)/scale+2&&(y+1)*4>r.y/scale-2&&y*4<(r.y+r.h)/scale+2),'Changed block outside logo allowance: '+p.id+' mip '+mip+' '+x+','+y);
   changedBlocks++;
  }
  off+=nx*ny*bs;w=Math.max(1,w>>1);h=Math.max(1,h>>1);
 }
 assert.equal(off,after.length);
}
const permitted=new Set(['Binary','CompressionMethod','Segments']);
for(const s of scenes){
 const before=decode(fs.readFileSync(s.source+'.SCNE')),after=decode(fs.readFileSync(s.scene));
 for(const key of Object.keys(before).filter(k=>k!=='Texture'))assert.deepEqual(after[key],before[key],s.path+' '+key);
 assert.deepEqual(Object.keys(after.Texture),Object.keys(before.Texture));
 const replacements=new Map(s.textures.map(t=>[t.original,t]));
 for(const [key,t] of Object.entries(before.Texture)){
  const replacement=replacements.get(t.Binary),next=after.Texture[key];
  if(!replacement){assert.deepEqual(next,t,s.path+' untouched '+key);untouchedTextures++;continue;}
  assert.equal(next.Binary,replacement.binary);
  for(const field of Object.keys(t).filter(k=>!permitted.has(k)))assert.deepEqual(next[field],t[field]);
 }
}
const result={status:'PASS',courts:scenes.length,textureReferences:patches.length,allNonTextureSceneFieldsIdentical:true,allMaterialsIdentical:true,untouchedTextureDescriptors:untouchedTextures,unchangedBlocks,changedBlocks,changedBlocksBoundedToReviewedLogoRegions:true,sceneSetSHA256:hash(Buffer.from(scenes.map(s=>hash(fs.readFileSync(s.scene))).join('\n')))};
fs.writeFileSync(root+'/preservation-validation.json',JSON.stringify(result,null,2));console.log(result);
