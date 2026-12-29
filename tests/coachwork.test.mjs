import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
import {createHash} from 'node:crypto'
import {C,profile,byId,setup,refresh,apply} from '../server/domain.mjs'
import {current,start} from '../server/service.mjs'
import {makeRace,step} from '../server/race.mjs'
import {deviceAction} from '../ios/engine.mjs'
const stats=JSON.parse(readFileSync('skins/source/coachwork.json'))
const ids=Object.keys(C.cars)
const flags={motion:3,tour:1,series:1,chronicle:1,hull:1}
const make=id=>({...setup({...profile(),car:id}),...flags,era:'0'.repeat(16)})
function parse(id){
 const file=readFileSync('app/motors/cars/'+id+'.glb')
 assert.equal(file.readUInt32LE(0),0x46546c67)
 assert.equal(file.readUInt32LE(8),file.length)
 const stop=20+file.readUInt32LE(12),gltf=JSON.parse(file.subarray(20,stop))
 const nodes=Object.fromEntries(gltf.nodes.map(o=>[o.name,o]))
 function geometry(node){
  const mesh=gltf.meshes[nodes[node].mesh],hash=createHash('sha256'),bounds=[Infinity,-Infinity,Infinity,-Infinity]
  let count=0
  for(const prim of mesh.primitives){
   const attr=gltf.accessors[prim.attributes.POSITION]
   assert.equal(attr.type,'VEC3');assert.equal(attr.componentType,5126)
   const view=gltf.bufferViews[attr.bufferView]
   let bytes=stop+8+(view.byteOffset||0)+(attr.byteOffset||0)
   for(let i=0;i<attr.count;i++,bytes+=view.byteStride||12){
    const x=file.readFloatLE(bytes),y=file.readFloatLE(bytes+4),z=file.readFloatLE(bytes+8)
    assert(Number.isFinite(x+y+z)&&Math.abs(x)<=1.45&&y>-.01&&y<2.1&&Math.abs(z)<3.4,id+' '+node+' bad point '+[x,y,z])
    bounds[0]=Math.min(bounds[0],z);bounds[1]=Math.max(bounds[1],z)
    bounds[2]=Math.min(bounds[2],x);bounds[3]=Math.max(bounds[3],x)
    hash.update(file.subarray(bytes,bytes+12));count++
   }
  }
  return {hash:hash.digest('hex'),bounds,count}
 }
 return {nodes,geometry}
}
test('95 independent bare shells, distinct position buffers at both resolutions and matching axles',()=>{
 const hi=new Set(),lo=new Set(),forms=new Set()
 assert.equal(ids.length,95)
 assert.equal(readdirSync('app/motors/cars').filter(f=>f.endsWith('.glb')).length,95)
 for(const id of ids){
  const {nodes,geometry}=parse(id),c=C.cars[id],plan=stats.cars[id]
  assert.equal(c.body,id)
  assert.equal(c.shell.base,plan.base)
  forms.add([plan.shape,plan.head,plan.lamps].join('/'))
  const a=geometry('Coachwork'),b=geometry('RoadBody')
  hi.add(a.hash);lo.add(b.hash)
  assert(a.count>b.count&&b.count>500,id)
  for(let j=0;j<4;j++)assert(Math.abs(a.bounds[j]-b.bounds[j])<.08,id+' detail bounds')
  for(const key of ['Plate','Number','Canopy','Trunk','Door','Bonnet','LampL','LampR','JetL','JetR'])assert(nodes[key]?.translation,id+key)
  for(const key of ['FrontL','FrontR','RearL','RearR']){
   const xyz=nodes[key].translation
   assert(Math.abs(xyz[1]-.355)<.001&&Math.abs(Math.abs(xyz[2])-plan.base/200)<.001,id+' axle')
   assert(Math.abs(xyz[0])<plan.width/200&&Math.abs(xyz[0])>.60,id+' hub')
  }
  assert((a.bounds[1]-a.bounds[0])*100>=c.shell.length,id+' length')
  assert.equal(['barchetta','targa'].includes(plan.shape),!!nodes.Driver)
 }
 assert.equal(hi.size,95);assert.equal(lo.size,95);assert.equal(forms.size,95)
})
test('each car has an exclusive full-colour print, including all 79 non-legend cars',()=>{
 const inks=new Set(), names=new Set(), sheets=new Set()
 for(const id of ids){
  const c=C.cars[id],{panel,row,name,focus}=c.livery
  assert(c.shell.hood>25&&c.shell.belt>55)
  assert(Number.isInteger(panel)&&Number.isInteger(row)&&row>=0&&row<=3)
  assert(panel>=0&&panel<=24&&panel!==4)
  assert.equal(panel<4,c.source==='legend')
  if(panel<4)assert.equal(panel*4+row,c.owner)
  assert(focus.every(x=>x>0&&x<1))
  const original=JSON.parse(readFileSync('skins/source/panel'+panel+'.json'))
  assert.deepEqual(original.strips[row],{id,name,focus})
  assert(!inks.has(panel+'/'+row),id+' reuses another print')
  inks.add(panel+'/'+row)
  names.add(name[0])
 }
 assert.equal(inks.size,95)
 assert.equal(names.size,95)
 for(let panel=0;panel<=24;panel++){
  const data=readFileSync('app/art/lacquer/panel'+panel+'.png')
  assert.equal(data.subarray(1,4).toString(),'PNG')
  assert(data.readUInt32BE(16)>=1200&&data.readUInt32BE(20)>=1200)
  sheets.add(createHash('sha256').update(data).digest('hex'))
  const settings=readFileSync('app/art/lacquer/panel'+panel+'.png.import','utf8')
  assert.match(settings,/mipmaps\/generate=true/)
 }
 assert.equal(sheets.size,25)
})
test('saved wraps respect unlock state, add small cosmetic bonus within 5% cap, and legacy saves still work',()=>{
 let data=''
 const p0=profile(),starter=p0.car
 // New player only has basic wraps unlocked; locked wraps are rejected.
 for(const i of C.bonuses.basicWraps){
  const x=deviceAction(data,{op:'bodykit',id:starter,kit:[0,2,1,0,2],film:i},'v',Date.now())
  assert(!x.error);data=x.data
  assert(x.payload.setup.pi>=setup(p0).pi)
  const t=deviceAction(data,{op:'start',id:'play0',...flags},'drive',Date.now())
  assert.equal(t.payload.out.spec.film||0,i)
  assert.deepEqual(t.payload.p.cars,[starter])
 }
 const locked=deviceAction(data,{op:'bodykit',id:starter,kit:[0,0,0,0,0],film:3},'v',Date.now())
 assert.equal(locked.error,'locked')
 const p=JSON.parse(data)
 for(const i of [-1,'1',3.1,6])assert.throws(()=>apply(p,{op:'bodykit',id:starter,film:i,kit:[0,0,0,0,0]},current(Date.now()),Date.now()))
 assert.throws(()=>apply(p,{op:'bodykit',id:'legend01',film:5,kit:[0,0,0,0,0]},current(Date.now()),Date.now()))
})
test('new contact geometry follows front/rear reach without changing prior grids',()=>{
 const race=id=>makeRace(byId.play1,[make(id),make(id)],C.npc,12)
 for(const id of ids){
  const s=race(id),[a,b]=s.cars
  assert(Math.abs((a.nose+b.tail)*100-C.cars[id].shell.length-17)<.001)
  assert.equal(a.half,C.cars[id].shell.width/200)
 }
 const contact=id=>{
  const r=race(id),[a,b]=r.cars
  Object.assign(a,{d:40,v:50,x:0});Object.assign(b,{d:45.4,v:40,x:0})
  step(r,[{},{}]);return a.hits
 }
 assert.equal(contact('legend15'),1);assert.equal(contact('c11'),0)
 const old=make('c01');delete old.hull
 assert.throws(()=>makeRace(byId.play1,[make('c01'),old],C.npc,0),/mixed body/)
 assert.equal(makeRace(byId.play1,[old,old],C.npc,0).cars[0].nose,undefined)
})

test('machined wheels preserve tyre size and hardware exists at both detail levels',()=>{
 const counts=[]
 for(const suffix of ['','_run']){
  const binary=readFileSync('app/motors/running_gear'+suffix+'.glb')
  const doc=JSON.parse(binary.subarray(20,20+binary.readUInt32LE(12)))
  const mesh=id=>doc.meshes[doc.nodes.find(n=>n.name===id).mesh]
  const parts=id=>mesh(id).primitives.map(p=>doc.materials[p.material].name)
  const designs=new Set()
  for(let i=0;i<8;i++){
   const m=mesh('Rim'+i)
   assert(parts('Rim'+i).includes('rim'))
   const positions=m.primitives.map(p=>doc.accessors[p.attributes.POSITION].bufferView).map(j=>doc.bufferViews[j])
   const start=28+binary.readUInt32LE(12)
   const data=positions.map(v=>binary.subarray(start+(v.byteOffset||0),start+(v.byteOffset||0)+v.byteLength))
   designs.add(createHash('sha256').update(Buffer.concat(data)).digest('hex'))
  }
  assert.equal(designs.size,8)
  assert(parts('Caliper').includes('caliper'))
  for(const hub of ['FrontL','FrontR','RearL','RearR']){
   const names=parts(hub)
   const a=doc.accessors[mesh(hub).primitives[names.indexOf('tire')].attributes.POSITION]
   assert(Math.abs(a.max[1]-.355)<.0001&&Math.abs(a.min[1]+.355)<.0001)
   assert(names.includes('disc')&&names.includes('barrel')&&names.includes('rim'))
   assert.equal(names.includes('emboss'),!suffix)
  }
  counts.push(doc.meshes.reduce((v,m)=>v+m.primitives.reduce((k,p)=>k+doc.accessors[p.indices].count/3,0),0))
 }
 assert(counts[1]<counts[0]*.45)
})
