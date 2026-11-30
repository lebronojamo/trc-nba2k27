const fs=require('fs'),assert=require('assert/strict');
function decode(b){assert.equal(b.readUInt32LE(0),0xe01ff891);const ptr=o=>{const r=Number(b.readBigInt64LE(o));return r?o+r-1:0};const str=o=>b.toString('utf8',o,b.indexOf(0,o));let count=0;
function value(o){assert.ok(o>=24&&o+32<=b.length);if(++count>1000000)throw Error('Cycle');const t=b.readUInt32LE(o+4)&0xff,n=b.readUInt32LE(o+12),p=ptr(o+16);switch(t){case 1:{const r={};for(let i=0;i<n;i++){const c=ptr(p+i*8)+8;r[str(ptr(c-8))]=value(c)}return r}case 2:return Array.from({length:n},(_,i)=>value(ptr(p+i*8)+8));case 3:return str(p);case 4:return b.readDoubleLE(o+16);case 5:return b.readDoubleLE(o+16);case 6:return Number(b.readBigInt64LE(o+16));case 7:return !!b.readUInt32LE(o+16);case 0:return null;default:throw Error('Unknown type '+t+' at '+o)}}
return value(24)}
module.exports=decode;
if(require.main===module){const [input,output]=process.argv.slice(2);const doc=decode(fs.readFileSync(input));fs.writeFileSync(output,JSON.stringify(doc,null,2));console.log('Decoded',input,'to',output)}

