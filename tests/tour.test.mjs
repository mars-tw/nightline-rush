import test from 'node:test'
import assert from 'node:assert/strict'
import {C,byId,setup,profile,finish,refresh,unlocked,draw,passed} from '../server/domain.mjs'
import {perform,current} from '../server/service.mjs'
import {scoreStep,makeRace,replay,frame,step,decode} from '../server/race.mjs'
import {deviceAction,start,advance} from '../ios/engine.mjs'
import {drive} from './arcade-pilot.mjs'
import {readFileSync} from 'node:fs'
import {runInNewContext} from 'node:vm'
import {buildSync} from 'esbuild'
const epoch=Date.UTC(2026,11,20),c=current(epoch)
const spec={...setup(profile()),motion:3,tour:1}
test('12 route presets and three new arcs have exact map previews, geometry and reachable markers',()=>{
 assert.equal(C.places.length,12);assert.equal(C.missions.length,447);assert.equal(Object.keys(C.cars).length,68)
 const layouts=new Set()
 for(const district of C.tour){
  assert.equal(C.cars[district.car].source,'tour')
  for(const suffix of ['','_run']){
   const mesh=readFileSync('app/motors/'+district.car+suffix+'.glb')
   assert.equal(mesh.readUInt32LE(8),mesh.length)
   const header=JSON.parse(mesh.subarray(20,20+mesh.readUInt32LE(12)).toString())
   for(const name of ['FrontL','FrontR','RearL','RearR','Coachwork'])assert(header.nodes.some(x=>x.name===name))
  }
  layouts.add(JSON.stringify(district.bends.slice(0,4)))
  for(const id of district.ids){
   const m=byId[id],s=makeRace(m,[spec],C.npc),q=m.challenge
   assert.equal(s.grid.length,6)
   assert.deepEqual(s.cfg.bends,district.bends.slice(0,s.cfg.bends.length))
   assert(q.marks.every(([d],i)=>d>0&&d<m.length&&(!i||q.marks[i-1][0]<d)))
   assert(frame(s).cars.every(k=>k.length===29))
   if(q.goal!=='zone')assert(q.target<=q.marks.length)
  }
 }
 assert.equal(layouts.size,3)
})
test('line crossing interpolates position and velocity, misses cannot be farmed, zone clips both boundaries',()=>{
 let k={d:101,x:4,v:60,drift:0,score:0,checkpoint:0,feedback:0}
 const q={goal:'gate',radius:.1,marks:[[100,3],[110,-2]]}
 scoreStep(q,k,99,2,58,0);assert.equal(k.score,1)
 scoreStep(q,k,99,2,58,0);assert.equal(k.score,1)
 k.d=112;scoreStep(q,k,108,3,60,0);assert.equal(k.lastCheck,-1);assert.equal(k.checkpoint,2)
 k={...k,score:0,checkpoint:0,d:103}
 scoreStep({goal:'speed',speed:190,marks:[[100,0]]},k,99,2,48,0);assert.equal(k.score,0)
 k={...k,checkpoint:0,d:106,drift:13}
 scoreStep({goal:'zone',marks:[[100,104]]},k,96,2,48,3)
 assert.equal(k.score,4);assert.equal(k.checkpoint,1)
 assert(!passed(byId.tour34,{score:8,place:3}))
 assert(!passed(byId.tour34,{score:4,place:1}))
})
test('both branch orders, saved progress, 36 stars, duplicate replay, no ad and no entry fee',()=>{
 let state='',now=epoch
 const run=a=>{
  const response=deviceAction(state,a,'key-'+now,now)
  if(response.data!=null)state=response.data
  return response
 }
 assert.equal(run({op:'start',id:'tour14',motion:3}).error,'locked')
 assert.equal(run({op:'profile'}).payload.p.wallet[0],100)
 function complete(id){
  const m=byId[id],a=run({op:'start',id,motion:3,loan:true,tour:1}).payload.out
  assert.equal(a.transport,'solo');assert.equal(a.track,m.ch)
  const driveData=drive(m,{spec:a.spec})
  const packet=start({mid:id,track:a.track,grid:[{spec:a.spec}]})
  assert.equal(packet.players,1)
  let end
  for(const [bits,n] of driveData.inputs)for(let i=0;i<n;i++)end=advance([bits])
  assert(end.end)
  assert.deepEqual(replay(makeRace(m,[a.spec],C.npc),end.inputs),driveData.res)
  now+=90000
  const body={op:'finish',key:a.key,inputs:end.inputs,score:99999}
  const z=run(body).payload
  assert(z.out.ok,id)
  assert.equal(z.out.score,driveData.res.score)
  assert.equal(run(body).error,'expired')
  return z
 }
 for(const [i,area] of C.tour.entries()){
  const [a,b,d,final]=area.ids
  const after=complete(a)
  assert(after.allowed.includes(b)&&after.allowed.includes(d)&&!after.allowed.includes(final))
  complete(i%2?b:d)
  assert.equal(run({op:'start',id:final,motion:3}).error,'locked')
  const open=complete(i%2?d:b)
  assert(open.allowed.includes(final))
  const win=complete(final)
  assert.equal(win.out.unlock,area.car)
  assert(win.p.cars.includes(area.car))
  const repeat=complete(final)
  assert.equal(repeat.out.unlock,'');assert.equal(repeat.out.bonus,0);assert.equal(repeat.out.starGain,0)
  assert.equal(repeat.p.cars.filter(x=>x===area.car).length,1)
  const equip=run({op:'drive',id:area.car})
  assert.equal(equip.payload.p.car,area.car)
 }
 const saved=run({op:'profile'}).payload.p
 assert.equal(Object.values(saved.tour).reduce((n,v)=>n+v.stars,0),36)
 assert.equal(saved.parts.length,9)
 assert(saved.parts.every(o=>o.src==='tour'))
 assert.equal(saved.ads.n,0)
 assert.deepEqual(saved.wallet,[100,3,5,0])
 assert.equal(saved.cursor,1)
 const part=saved.parts[0]
 assert.equal(run({op:'tune',id:part.id,mode:'equip'}).payload.p.equip[part.slot],part.id)
 assert.equal(run({op:'delete'}).data,'')
 assert.equal(run({op:'profile'}).payload.p.car,'c01')
})
test('old profiles migrate without loss, failure records remain separate, tour cars are excluded from draws',()=>{
 const p=profile();p.version=1;delete p.tour;p.gold=7421
 refresh(p,c)
 assert.deepEqual(p.tour,{});assert.equal(p.gold,7421)
 const m=byId.tour11
 const res={place:6,time:18,score:0,hits:19,track:9,car:'c01',drift:0,boost:0}
 assert.equal(finish(p,m,res,c).ok,false)
 assert.equal(p.tour.tour11.fastest,0)
 assert.equal(unlocked(p,byId.tour12,c),false)
 assert.equal(p.parts.length,0)
 assert.equal(finish(p,m,{...res,time:26,score:2},c).earned,1)
 assert.equal(p.tour.tour11.fastest,26)
 assert.equal(finish(p,m,{...res,time:27,score:4,hits:2},c).starGain,2)
 assert.equal(p.tour.tour11.fastest,26)
 assert.equal(p.parts.length,1)
 assert.equal(finish(p,m,res,c).earned,0)
 assert.equal(p.tour.tour11.stars,3)
 for(let j=0;j<200;j++){
  p.wallet[1]=10
  draw(p,{pool:1,count:10},c,Math.random)
 }
 assert(!p.cars.some(id=>id.startsWith('r0')))
 assert(C.weeks.every(w=>w.fleet.every(id=>C.cars[id].source==='weekly')))
})
test('app runtime with no Node globals supports offline draw, story, items and restored saves but rejects live credit',()=>{
 const js=buildSync({entryPoints:['ios/engine.mjs'],bundle:true,write:false,globalName:'NL',format:'iife',target:'safari16'}).outputFiles[0].text
 const boot=()=>runInNewContext(js+';NL',{}, {timeout:5000})
 let state=boot().deviceAction('',{op:'draw',pool:0,count:100},'a',epoch)
 assert.equal(state.payload.p.draws,100)
 let isolated=boot()
 assert.equal(isolated.deviceAction(state.data,{op:'profile'},'b',epoch).payload.p.wallet[0],0)
 for(const op of ['previewAd','adIntent','demoReward','identity'])assert.equal(isolated.deviceAction(state.data,{op},'b',epoch).error,'online')
 for(const id of ['play1','play2'])assert.equal(isolated.deviceAction(state.data,{op:'start',id},'b',epoch).error,'online')
 assert.equal(isolated.deviceAction('{invalid',{op:'profile'},'b',epoch).error,'save')
 assert.equal(isolated.deviceAction(state.data,{op:'start',id:'m01',motion:3},'b',epoch).payload.out.mid,'m01')
 for(let track=0;track<12;track++){
  const x=isolated.deviceAction(state.data,{op:'start',id:'play3',track,motion:3},'b',epoch)
  assert.equal(x.payload.out.track,track)
  assert(isolated.start({mid:'play3',track,grid:[{spec:x.payload.out.spec}]}).cfg.items)
 }
})
test('six human clients keep common order on the new item circuit',()=>{
 const s=makeRace(byId.play3,Array.from({length:6},()=>spec),C.npc,11)
 const original=start({mid:'play3',track:11,grid:Array.from({length:6},()=>({spec}))})
 assert.equal(original.players,6)
 for(let i=0;i<237;i++){
  const bits=[65,194,16,9,32,i%6]
  step(s,bits.map(decode))
  assert.deepEqual(advance(bits).state,frame(s))
 }
})

