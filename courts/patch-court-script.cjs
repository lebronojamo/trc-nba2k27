const assert=require('assert/strict'),crypto=require('crypto');
const table=Array.from({length:256},(_,n)=>{for(let k=0;k<8;k++)n=(n>>>1)^((n&1)?0xedb88320:0);return n>>>0});
function crc(s){let c=0xffffffff;for(const v of Buffer.from(s))c=(c>>>8)^table[(c^v)&255];return(c^0xffffffff)>>>0;}
// These three native floor scripts assign centre-logo scales in their event
// branches. Scale only those numeric literals for the expanded texture canvas.
// Keep opcodes, variable hashes, offsets, branch lengths and all other bytes.
const layouts={
 'floor.95b36510df7cda0d.script':{Logo0ScaleX:[[75,6.5],[167,9.03]],Logo0ScaleY:[[89,6.5],[181,9.03]]},
 'floor.58d606f73989eded.script':{Logo0ScaleX:[[335,8.5]],Logo0ScaleY:[[349,8.5]]},
 'floor.86a708d76abee0b8.script':{Logo1ScaleX:[[136,4.985],[378,7.5]],Logo1ScaleY:[[122,4.985],[364,7.5]]}
};
module.exports=function patchCourtScript(name,before,ratio){
 assert.equal(ratio,.25);const layout=layouts[name];assert(layout,'Unreviewed floor script');
 const after=Buffer.from(before),patches=[];
 for(const [parameter,assignments]of Object.entries(layout))for(const [offset,value]of assignments){
  assert.equal(before[offset-1],15);assert.equal(before[offset+8],193);
  assert.equal(before.readUInt32LE(offset+9),crc(parameter));assert.equal(before.readDoubleLE(offset),value);
  after.writeDoubleLE(value*ratio,offset);patches.push({parameter,offset,before:value,after:value*ratio});
 }
 for(let i=0;i<before.length;i++)if(!patches.some(p=>i>=p.offset&&i<p.offset+8))assert.equal(after[i],before[i]);
 const sha256=crypto.createHash('sha256').update(after).digest('hex');
 return{after,sha256,binary:'floor.'+sha256.slice(0,16)+'.script',original:name,patches};
};
