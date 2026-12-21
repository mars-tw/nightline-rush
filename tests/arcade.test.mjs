import test from 'node:test'
import assert from 'node:assert/strict'
import {drive} from './arcade-pilot.mjs'
import {profile,byId,C,setup} from '../server/domain.mjs'
import {curvature} from '../server/arcade.mjs'
import {makeRace,replay,step,frame,decode} from '../server/race.mjs'
import {transact} from '../server/service.mjs'
import * as ios from '../ios/engine.mjs'

const spec=setup(profile()),player={...spec,motion:2}
const race=(m=byId.play0)=>makeRace(m,[player],C.npc)

test('v4 retains its frame format, steering and replay path, with separate matchmaking',()=>{
 const start=motion=>transact(null,{op:'start',id:'play0',motion},Date.now()).p.run.spec
 const old=start(undefined),arcade=start(2)
 assert.equal(old.motion,undefined)
 assert.equal(arcade.motion,2)
 assert.equal(frame(makeRace(byId.play0,[old],C.npc)).cars[0].length,14)
 assert.equal(frame(race()).cars[0].length,25)
 assert.throws(()=>makeRace(byId.play0,[old,arcade],C.npc),/mixed motion/)
})
test('510 timed objectives reachable with loan or required car, no ad or upgrade stats',()=>{
 const list=C.missions.filter(m=>m.kind!=='open'&&m.goal!=='choice')
 assert.equal(list.length,510)
 for(const m of list){
  const spec=m.kind==='chronicle'?{...setup(profile()),series:1,era:'0'.repeat(16)}:m.kind==='car'?setup({...profile(),car:m.car}):undefined
  assert([-4.55,-5.2,4.75,0].some(lane=>drive(m,{lane,spec}).ok),m.id)
 }
})
test('unattended starter loses both openers, control inputs win reproducibly',()=>{
 for(const m of [byId.m01,byId.play0]){
  const unattended=drive(m,{coast:true,spec})
  const run=drive(m,{lane:-5.2,spec})
  assert.equal(unattended.res.place,6)
  assert.equal(run.res.place,1)
  assert(run.res.time<unattended.res.time&&run.res.hits<unattended.res.hits)
  assert.deepEqual(replay(race(m),run.inputs),run.res)
 }
})
test('drift builds progressively only in a matching turn, countersteer recovers and clean exit boosts',()=>{
 const s=race(),k=s.cars[0]
 for(const other of s.cars.slice(1))other.d=-120
 k.d=124;k.v=48;k.x=-2
 assert(curvature(s.cfg,k.d)>.002)
 step(s,[decode(10)])
 const first=k.slip
 assert(first>0&&first<.3)
 for(let i=0;i<13;i++)step(s,[decode(10)])
 assert(k.slip>.5&&k.charge>.5&&k.drift>10)
 const peak=k.slip
 step(s,[decode(9)])
 assert(k.slip<peak)
 step(s,[decode(0)])
 // Lifting doesn't snap the rear into grip. Boost starts on recovery, within 250 ms.
 assert(k.slip>.26&&k.exit===0)
 for(let i=0;i<4&&!k.exit;i++)step(s,[decode(0)])
 assert(k.slip<=.26&&k.exit>0&&k.gas>0)
 for(let i=0;i<23;i++)step(s,[decode(0)])
 assert.equal(k.slip,0);assert.equal(k.exit,0)
 const parked=race()
 for(let i=0;i<8;i++)step(parked,[decode(6)])
 assert.equal(parked.cars[0].v,0);assert.equal(parked.cars[0].x,-2)
})
test('6-way packed inputs in the bundled JS engine equal full server replay, independent of ad history',()=>{
 const specs=Array.from({length:6},()=>({spec:player}))
 const pkt=ios.start({mid:'play2',track:1,grid:specs})
 assert.equal(pkt.cfg.arcade,2)
 let tick
 for(let i=0;i<6000;i++){
  tick=ios.advance([0,2,16,1,8,10])
  if(tick.finished.includes(0))break
 }
 const s=makeRace(byId.play2,specs.map(o=>o.spec),C.npc,1)
 replay(s,tick.inputs)
 assert.deepEqual(frame(s),tick.state)
 const collector={...profile(),ads:100000,wallet:[5000,5000,5000,5000]}
 assert.deepEqual(makeRace(byId.play0,[{...setup(collector),motion:2}],C.npc),race())
})

test('motion 3 analog steering round-trips through high 48-bit six-player replays',()=>{
 const analog={...player,motion:3}
 const specs=Array.from({length:6},()=>({spec:analog}))
 const pkt=ios.start({mid:'play2',track:0,grid:specs})
 assert.equal(pkt.cfg.arcade,3)
 assert.equal(ios.car().motion,3)
 assert.deepEqual([2,66,130,194,193,129,65,1].map(x=>decode(x).steer),[1,.75,.5,.25,-.25,-.5,-.75,-1])
 let tick
 for(let i=0;i<6000;i++){
  tick=ios.advance([0,66,129,82,201,194])
  if(tick.finished.includes(0))break
 }
 assert(tick.inputs[0][0]>2**47)
 const s=makeRace(byId.play2,specs.map(o=>o.spec),C.npc,0)
 replay(s,tick.inputs)
 assert.deepEqual(frame(s),tick.state)
 assert.throws(()=>replay(s,[[256**6,1]]),/replay/)
 assert.throws(()=>makeRace(byId.play2,[player,analog],C.npc),/mixed motion/)
})

