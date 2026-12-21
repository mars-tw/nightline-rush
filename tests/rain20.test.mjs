// SPDX-License-Identifier: AGPL-3.0-only
import test from 'node:test'
import assert from 'node:assert/strict'
import {C,profile,setup,byId,refresh} from '../server/domain.mjs'
import {current,start} from '../server/service.mjs'
import {makeRace,replay,step,decode,frame} from '../server/race.mjs'
import {wetness,curvature} from '../server/arcade.mjs'
import {drive} from './arcade-pilot.mjs'
const now=Date.UTC(2026,11,21),c=current(now)
const spec={...setup(profile()),motion:3,series:1,tour:1,hull:1,handling:20,era:'0'.repeat(16)}
test('Rain 20: 3 six-car layouts, storm onset / clearance and deterministic replay',()=>{
 const lines=new Set()
 for(let track=15;track<18;track++){
  const m=byId.play0,grid=makeRace(m,[spec],C.npc,track),q=grid.cfg
  assert.equal(grid.cars.length,6)
  lines.add(JSON.stringify(q.bends))
  assert.equal(q.handling,20)
  const [a,r,h,f]=q.storm
  assert.equal(wetness(q,a),.09)
  assert.equal(wetness(q,a+r),1)
  assert.equal(wetness(q,a+r+h+f),.09)
  for(let d=0;d<q.length;d++)assert(Math.abs(wetness(q,d)-wetness(q,d+1))<.02)
  const run=drive(m,{track,spec,film:true,lane:0})
  assert.deepEqual(replay(grid,run.inputs),run.res)
  assert(run.res.drift>0)
  assert(Number.isFinite(run.res.time))
 }
 assert.equal(lines.size,3)
 assert.throws(()=>makeRace(byId.play0,[spec],C.npc,18))
 assert.throws(()=>makeRace(byId.play0,[spec,{...spec,handling:19}],C.npc,14),/mixed handling/)
})
test('Rain 20: practice receives revised handling without changing the old queue protocol',()=>{
 for(const id of ['play0','play5','play1','play2']){
  const p=profile()
  refresh(p,c)
  const q=start(p,{id,track:7,series:1,tour:1,handling:20,hull:1,motion:3,chronicle:1},c,now)
  assert.equal(q.spec.handling,['play0','play5'].includes(id)?20:undefined)
 }
})
test('Rain 20: ad receipt is one-use and rejecting an invalid target preserves the ticket',async()=>{
 const api=await import('../ios/engine.mjs?rain20')
 const start=api.betaGarage()
 assert.equal(start.tickets,0)
 assert.equal(api.betaCredit('ad-A').tickets,1)
 assert.equal(api.betaCredit('ad-A').tickets,1)
 assert.equal(api.betaDraw('not-a-target').tickets,1)
 const first=api.betaDraw(start.targets[0])
 assert(first.result)
 assert.equal(first.tickets,0)
 assert.equal(api.betaCredit('ad-A').tickets,0)
 assert.equal(api.betaDraw(start.targets[0]).result,'')
 assert.equal(api.betaCredit('ad-B').tickets,1)
})
test('Rain 20: six drivers simulate identically through all three weather profiles',()=>{
 for(const track of [15,16,17]){
  const grid=Array.from({length:6},(_,i)=>({...spec,alias:'r'+i}))
  const a=makeRace(byId.play2,grid,C.npc,track),b=makeRace(byId.play2,grid,C.npc,track)
  for(let tick=0;tick<480;tick++){
   const keys=a.cars.map(k=>decode((curvature(a.cfg,k.d)>0?2:1)|(tick%37<18?8:16)))
   step(a,keys);step(b,keys)
   assert.deepEqual(frame(a),frame(b))
   assert(a.cars.every(x=>Number.isFinite(x.v)&&Math.abs(x.x)<=6.42))
  }
 }
})
