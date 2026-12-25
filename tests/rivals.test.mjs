import test from 'node:test'
import assert from 'node:assert/strict'
import {C,profile,byId,setup,unlocked,finish,refresh,apply,draw} from '../server/domain.mjs'
import {current,perform,start} from '../server/service.mjs'
import {drive} from './arcade-pilot.mjs'
import {makeRace,step,frame,replay} from '../server/race.mjs'
import {deviceAction} from '../ios/engine.mjs'
import {readFileSync} from 'node:fs'

const now=Date.UTC(2026,11,21),c=current(now),modes={series:1,tour:1,motion:3}
const make=()=>{const p=profile();refresh(p,c);return p}
const spec={...setup(make()),...modes}
test('exclusive keys: six races, first win only, no draws, replay determines the result',()=>{
 const p=make()
 for(const a of C.league.classes){
  const final=a.ids[1]
  assert.throws(()=>start(p,{...modes,id:final},c,now),/locked/)
  assert.throws(()=>apply(p,{op:'drive',id:a.car},c,now))
  assert(!C.weeks.some(w=>w.fleet.includes(a.car)))
  assert(!unlocked(p,byId[final],c))
  for(const id of a.ids){
   const m=byId[id]
   const run=start(p,{...modes,id,track:0},c,now)
   assert.equal(run.track,a.ch)
   assert.throws(()=>perform(p,{op:'finish',key:run.key,place:1,inputs:[[2,1]]},c,now+80000))
   const failed=finish(p,m,{place:4,track:a.ch,time:50,hits:0,drift:0},c)
   assert(!failed.ok&&!p.cars.includes(a.car))
   const tape=drive(m,{spec:run.spec,film:true,lane:0})
   assert.equal(tape.grid[1].id,a.car)
   assert.deepEqual(tape.grid[1].kit,C.cars[a.car].kit)
   assert.equal(tape.grid[0].pi,600)
   assert.equal(tape.grid.length,6)
   const out=perform(p,{op:'finish',key:run.key,inputs:tape.inputs},c,now+80000)
   assert(out.ok&&out.first&&out.bonus>0)
   assert.equal(out.unlock,m.prize||'')
   assert.throws(()=>perform(p,{op:'finish',key:run.key,inputs:tape.inputs},c,now+80000),/expired/)
   const second=finish(p,m,tape.res,c)
   assert(second.ok&&!second.first&&!second.unlock&&second.bonus===0)
  }
  assert.equal(p.cars.filter(id=>id===a.car).length,1)
 }
 assert.equal(p.draws,0);assert.deepEqual(p.wallet,[100,3,5,0])
 const pulls=draw(p,{pool:0,count:100},c,()=>.05)
 assert(!pulls.some(id=>C.cars[id]?.source==='signature'))
})
test('all slots survive device save and load per car with real bodykit bonuses and isolated cars',()=>{
 let p=make();delete p.bodykits
 const starter=p.car
 p.cars.push('c02')
 const a={op:'bodykit',id:starter,kit:[8,3,2,1,2]}
 const first=deviceAction(JSON.stringify(p),a,'k',now)
 assert(!first.error)
 const saved=deviceAction(first.data,{op:'profile'},'reload',now)
 assert.deepEqual(saved.payload.p.bodykits[starter],a.kit)
 assert(saved.payload.setup.pi>=setup(p).pi)
 assert(saved.payload.setup.breakdown.kitPct>0&&saved.payload.setup.breakdown.kitSetPct>0)
 assert.deepEqual(saved.payload.p.equip,p.equip)
 assert.deepEqual(saved.payload.p.paint,p.paint)
 assert(!saved.payload.p.bodykits.c02)
 for(const kit of [null,'blue',[1,1],[-1,0,0,1,1],[2,4,1,0,1],[2,3,0,3,1],[0,0,1.5,0,0],[1,1,1,1,9]]){
  assert(deviceAction(saved.data,{...a,kit},'bad',now).error)
 }
 assert(deviceAction(saved.data,{...a,id:'ace02'},'bad',now).error)
 const packet=deviceAction(saved.data,{op:'start',...modes,track:14,id:'play2'},'bad',now)
 assert.equal(packet.error,'invalid')
 const solo=deviceAction(saved.data,{op:'start',...modes,track:14,id:'play0'},'solo',now)
 assert.deepEqual(solo.payload.out.spec.kit,a.kit)
})
test('rear impact, rubbing, shielding, wall strikes and separating before a second hit',()=>{
 const pair=()=>makeRace(byId.play1,[spec,spec],C.npc,12)
 const s=pair(),[a,b]=s.cars
 Object.assign(a,{d:20,x:0,v:68});Object.assign(b,{d:24.5,x:0,v:34})
 step(s,[{},{}])
 assert(a.v<58&&b.v>35&&b.d-a.d>=4.3599)
 assert.equal(a.bump,-1);assert.equal(b.bump,1)
 assert.equal(a.hits,1);assert.equal(b.hits,0)
 for(let j=0;j<16;j++)step(s,[{},{}])
 assert.equal(a.hits,1)
 const side=pair(),[l,r]=side.cars
 for(let i=1;i<=2;i++){
  Object.assign(l,{d:200,x:-1.1,v:50,side:10});Object.assign(r,{d:200,x:1.1,v:50,side:-10})
  for(let j=0;j<12;j++)step(side,[{steer:1},{steer:-1}])
  assert.equal(l.hits,i);assert.equal(r.hits,i)
  assert(r.x-l.x>=1.959&&l.v>38)
  l.x=-4;r.x=4;step(side,[{},{}])
 }
 const walls=pair()
 Object.assign(walls.cars[0],{v:48,x:6.41,side:10,shield:4})
 Object.assign(walls.cars[1],{v:48,x:-6.41,side:-10})
 step(walls,[{steer:1},{steer:-1}])
 assert.equal(walls.cars[0].hits,0);assert.equal(walls.cars[1].hits,1)
 assert(walls.cars.every(k=>Math.abs(k.x)<=6.42))
})
test('all 16 named drivers have their own builds and all routes replay without mixing revisions',()=>{
 assert.equal(C.npc.length,16)
 assert.equal(new Set(C.npc.map(x=>x.kit.join('/'))).size,16)
 const old={...spec};delete old.series
 assert.throws(()=>makeRace(byId.play1,[spec,old],C.npc,1),/mixed series/)
 assert.equal(frame(makeRace(byId.play0,[old],C.npc,8)).cars[0].length,25)
 assert.throws(()=>start(make(),{...old,id:'play0',track:13},c,now))
 for(let track=0;track<C.places.length;track++){
  const m=byId.play5
  const s=makeRace(m,[spec],C.npc,track)
  assert.equal(frame(s).cars[0].length,26)
  assert.equal(new Set(s.grid.slice(1).map(o=>o.kit.join('/'))).size,5)
  const run=drive(m,{spec,track,film:true,lane:0})
  assert.deepEqual(replay(s,run.inputs),run.res)
  assert(s.cars.every(k=>Number.isFinite(k.v)&&Math.abs(k.x)<=6.42))
 }
 for(const a of C.league.classes)assert.deepEqual(a.bends,JSON.parse(JSON.stringify(makeRace({...byId.play0,length:5200},[spec],C.npc,a.ch).cfg.bends)))
})
test('every chassis keeps its swappable hardware across both levels of detail',()=>{
 function pieces(name){
  const mesh=readFileSync('app/motors/'+name+'.glb')
  return JSON.parse(mesh.subarray(20,20+mesh.readUInt32LE(12)).toString()).nodes.map(x=>x.name)
 }
 for(const id of Object.keys(C.cars)){
  const names=pieces('cars/'+id)
  for(const name of ['Coachwork','RoadBody','FrontL','FrontR','RearL','RearR','Wing0','Wing1','Wing2','Wing3','Aero1','Aero2','Stripe1','Stripe2','Stripe3'])assert(names.includes(name),id+name)
 }
 for(const suffix of ['','_run']){
  const names=pieces('running_gear'+suffix)
  for(const name of ['FrontL','FrontR','RearL','RearR','Rim0','Rim1','Rim2','Rim3'])assert(names.includes(name))
 }
})
