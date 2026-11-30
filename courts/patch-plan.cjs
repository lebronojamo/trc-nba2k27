const fs=require('fs'),path=require('path');
const root=__dirname, inv=require('./artwork-inventory.json'),logos=require('./logo-inventory.json');
const plans=[];
function add(source,id,patches){const row=(source==='stock'?logos:inv).find(x=>x.id===id);if(!row)throw Error(id);plans.push({...row,patches,sourceDds:row.png.replace(/\.png$/,'.dds'),id:source+'-'+id});}
// These are visually reviewed, bounded logo regions, never whole court atlases.
const badge=(roi,extra={})=>({kind:'badge',roi,...extra});
for(const id of ['02','03','04','05','06','07','08','09','10','11','13','16','20'])add('stock',id,[badge(null,{gold:id==='10'})]);
add('stock','00',[badge([226,116,50,110],{exact:true,border:3})]);
add('stock','01',[badge([150,17,400,187],{rotate:90}),badge([50,290,151,322]),badge([50,696,151,326]),{kind:'word',roi:[217,290,373,324]},{kind:'word',roi:[217,696,373,326]}]);
add('stock','18',[badge([0,280,183,410])]);
add('stock','19',[badge([434,490,232,524],{exact:true,border:13})]);
add('stock','22',[badge([0,205,280,620])]);
add('stock','23',[badge([0,205,280,620])]);
add('stock','24',[badge([0,285,144,322])]);
add('art','073',[badge([1940,40,205,430],{gold:true})]);
add('art','155',[badge([4010,310,100,210])]);
add('art','219',[badge([4035,235,120,280])]);
add('art','316',[badge([3960,445,250,560])]);
add('art','332',[badge([4040,2160,145,285])]);
add('art','468',[badge([3925,1200,345,745])]);
add('art','143',[
 badge([4040,65,130,260]),badge([3190,1705,265,575]),
 badge([715,2460,250,120],{rotate:270}),badge([7240,1425,250,120],{rotate:90}),
 {kind:'star',roi:[3970,3700,280,260],exact:true}
]);
// Some names alias the same texture hash; replacements are matched by content hash.
fs.writeFileSync(root+'/patch-plan.json',JSON.stringify(plans,null,2));
console.log(plans.length+' textures, '+plans.reduce((n,p)=>n+p.patches.length,0)+' bounded patches');
