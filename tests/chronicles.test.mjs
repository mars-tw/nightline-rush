import test from 'node:test'
import assert from 'node:assert/strict'
import {C,byId,profile,unlocked,setup,storyProgress,refresh,finish,apply} from '../server/domain.mjs'
import {current,start,perform} from '../server/service.mjs'
import {makeRace,step,frame,replay} from '../server/race.mjs'
import {pilot} from '../server/arcade.mjs'
import {drive} from './arcade-pilot.mjs'
import {deviceAction} from '../ios/engine.mjs'

const flags={series:1,tour:1,motion:3,chronicle:1,hull:1}
const now=Date.UTC(2026,11,21)
const clock=current(now)
const fresh=()=>{const p=profile();refresh(p,clock);return p}
const roster=C.stories.roster
const episodes=C.missions.filter(m=>m.kind==='chronicle')
const player={...setup(fresh()),series:1,motion:3,tour:1,era:'0'.repeat(16)}
test('sixteen coherent sequences, independent signatures and four distinct hardware stages',()=>{
 assert.equal(roster.length,16)
 assert.equal(episodes.length,64)
 assert.equal(new Set(roster.map(x=>x.key)).size,16)
 assert.equal(new Set(roster.map(x=>x.style[0])).size,16)
 for(const locale of [0,1])for(const k of ['story','title','radio']){
  assert.equal(new Set(episodes.map(m=>m[k][locale])).size,64)
  assert(episodes.every(m=>m[k][locale].trim().length>=3))
 }
 for(const r of roster){
  const car=C.cars[r.key],driver=C.npc[r.person],steps=driver.career.forms
  assert.equal(car.source,'legend')
  assert.equal(car.owner,r.person)
  assert(!C.weeks.some(w=>w.fleet.includes(r.key)))
  assert.equal(new Set(steps.map(f=>f.kit.join('/'))).size,4)
  for(const [idx,id] of r.ids.entries()){
   const m=byId[id],spec=steps[idx]
   assert.equal(m.stage,idx)
   assert.equal(m.rivals[0],r.person)
   assert.equal(m.requires,r.ids[idx-1]||null)
   assert.equal(m.prize,idx===3?r.key:null)
   assert(spec.kit.every((n,i)=>Number.isInteger(n)&&n>=0&&n<C.league.slots[i]))
   assert(!idx||spec.pi>steps[idx-1].pi&&spec.stats.every((v,i)=>v>steps[idx-1].stats[i]))
   const s=makeRace(m,[player],C.npc)
   assert.deepEqual(s.grid[1].stats,spec.stats)
   assert.deepEqual(s.grid[1].kit,spec.kit)
   assert.equal(s.grid[1].pi,spec.pi)
   assert.equal(s.grid[0].pi,spec.pi)
  }
  assert.deepEqual(car.kit,steps[3].kit)
  assert.deepEqual(car.stats,steps[3].stats)
  assert.equal(car.pi,steps[3].pi)
 }
})
test('chapter gates, lost races, duplicate claims, replay and old save migration',()=>{
 const p=fresh()
 p.cars.push('ace01');p.car='ace01';p.bodykits.c01=[6,1,3,2,2];p.wins.s002=1
 assert.equal(episodes.filter(m=>unlocked(p,m,clock)).length,4)
 assert.throws(()=>start(p,{...flags,id:'d154'},clock,now),/locked/)
 assert.throws(()=>start(p,{...flags,id:'d001',loan:true},clock,now))
 assert.throws(()=>apply(p,{op:'drive',id:'legend00'},clock,now))
 assert.throws(()=>start(p,{...flags,id:'d001',chronicle:0},clock,now))
 for(const r of roster){
  for(const [j,id]of r.ids.entries()){
   const m=byId[id],run=start(p,{...flags,id},clock,now)
   assert.equal(run.spec.era[r.person],String(j))
   assert.throws(()=>perform(p,{op:'finish',key:run.key,place:1,score:999,inputs:[[1,1]]},clock,now+60000))
   if(j===3){
    const miss=finish(p,m,{track:m.ch,time:60,place:2,drift:0,hits:0},clock)
    assert(!miss.ok&&!miss.unlock&&!p.cars.includes(r.key))
    assert.equal(storyProgress(p)[r.person],3)
   }
   let tape
   for(const lane of [-4.55,4.7,0,-3.7]){
    tape=drive(m,{spec:run.spec,lane})
    if(tape.ok)break
   }
   const res=perform(p,{op:'finish',key:run.key,inputs:tape.inputs},clock,now+75000)
   assert(res.ok&&res.first,id)
   assert.equal(res.unlock,j===3?r.key:'')
   assert.equal(res.bonus,m.bonus)
   assert.throws(()=>perform(p,{op:'finish',key:run.key,inputs:tape.inputs},clock,now+75000),/expired/)
   const rerun=start(p,{...flags,id},clock,now)
   const second=perform(p,{op:'finish',key:rerun.key,inputs:tape.inputs},clock,now+75000)
   assert(second.ok&&!second.first&&!second.unlock&&!second.bonus)
   assert.equal(storyProgress(p)[r.person],j+1)
  }
 }
 assert.equal(p.cars.length,18)
 assert.equal(p.badges.filter(x=>x==='full-grid').length,1)
 assert.equal(p.wins.s002,1)
 assert.deepEqual(p.bodykits.c01,[6,1,3,2,2])
 assert.equal(p.draws,0)
 assert.equal(p.ads.n,0)
 const reloaded=deviceAction(JSON.stringify(p),{op:'drive',id:'legend15'},'x',now)
 assert.equal(reloaded.payload.p.car,'legend15')
 assert.equal(reloaded.payload.setup.base,C.cars.legend15.pi)
})
test('gates honor previous career achievements and the three witness stories',()=>{
 const p=fresh()
 for(let i=1;i<=10;i++)for(const id of roster[i].ids)p.wins[id]=1
 assert(!unlocked(p,byId.d151,clock))
 for(const person of [0,13,14])for(const id of roster[person].ids)p.wins[id]=1
 assert(unlocked(p,byId.d151,clock))
 const old=fresh()
 old.cursor=82;old.ex=10
 assert.equal(episodes.filter(m=>unlocked(old,m,clock)).length,16)
})
test('sixteen control traces differ at the same PI and course; no ads or collection-based difficulty',()=>{
 const traces=new Set()
 for(const r of roster){
  const s=makeRace({...byId.play1,rivals:[r.person]},[player],C.npc,13)
  const k=s.cars[1],o=s.grid[1],trace=[]
  for(let i=0;i<110;i++){
   s.tick=i+10;k.d=i*17;k.v=58;k.x=0;k.side=0;k.n=75
   s.cars[0].d=k.d+17
   const v=pilot(s,k,o)
   trace.push([Math.round(v.steer*100),v.brake,v.nitro,v.drift])
  }
  traces.add(JSON.stringify(trace))
  assert(!drive(byId[r.ids[3]],{spec:player,coast:true}).ok)
 }
 assert.equal(traces.size,16)
 const poor=fresh(),rich=fresh()
 rich.ads.n=5;rich.draws=2000;rich.cars.push('zero');rich.car='zero'
 for(const id of ['d001','m01']){
  const grid=p=>makeRace(byId[id],[start(p,{...flags,id},clock,now).spec],C.npc).grid.slice(1)
  assert.deepEqual(grid(poor),grid(rich))
 }
})
test('main story opponent builds follow the chapter; cross-version peers never share a simulation',()=>{
 const p=fresh(),seen=[]
 for(const idx of [1,21,41,61]){
  p.team=0;p.cursor=idx
  const m=C.missions.find(x=>x.kind==='main'&&unlocked(p,x,clock))
  const a=start(p,{id:m.id,...flags},clock,now)
  const s=makeRace(m,[a.spec],C.npc)
  seen.push(s.grid[1].evolution)
 }
 assert.deepEqual(seen,[0,1,2,3])
 const prev={...player};delete prev.era
 assert.throws(()=>makeRace(byId.play2,[prev,player],C.npc,0),/mixed/)
 const grid=Array.from({length:6},()=>({...player}))
 const s=makeRace(byId.play2,grid,C.npc,0),again=makeRace(byId.play2,grid,C.npc,0)
 for(let j=0;j<180;j++){
  const inputs=[{}, {steer:1}, {steer:-1}, {nitro:true}, {brake:j<8},{}]
  step(s,inputs);step(again,inputs)
 }
 assert.deepEqual(frame(s),frame(again))
 const tape=drive(byId.d154,{spec:player})
 assert.deepEqual(replay(makeRace(byId.d154,[player],C.npc),tape.inputs),tape.res)
})
