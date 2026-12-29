// SPDX-License-Identifier: AGPL-3.0-only
import assert from 'node:assert/strict'
import test from 'node:test'
import {C,profile,setup,apply,byId} from '../server/domain.mjs'
import {deviceAction} from '../ios/engine.mjs'
import {current,perform,transact} from '../server/service.mjs'
import {init21,act21,settle21,total,trueEnding} from '../server/black21.mjs'
import {drive21} from './black21-pilot.mjs'
const now=Date.UTC(2026,11,22,9),c=current(now)
const start=(p,i,elite=false,other={})=>act21(p,{op:'bp',type:'start',index:i,elite,...other},c,now,'play',setup)
const newPlayer=()=>({...profile(),offline:true})
test('80 distinct scenes, 480 lines in both locales, 8 cars, 24 relics isolated from every pool',()=>{
 const {acts,stages,parts}=C.black21
 assert.equal(acts.length,8);assert.equal(stages.length,80)
 assert.equal(new Set(stages.map(m=>m.title[0])).size,80)
 const lines=stages.flatMap(m=>m.lines)
 assert.equal(lines.length,480)
 assert(lines.every(x=>x.length===2&&x.every(Boolean)))
 assert.equal(new Set(lines.map(x=>x[0])).size,480)
 assert.equal(parts.length,24);assert.equal(new Set(parts.map(x=>x.slot)).size,9)
 for(const a of acts){
  assert.equal(C.cars[a.car].source,'black21')
  assert(C.weeks.every(w=>!w.fleet.includes(a.car)))
 }
})
test('all 80 plus 24 elite races and multi-stage checkpoints are reachable via free loan; recorded replay settles once',()=>{
 const p=newPlayer(),d=init21(p,now)
 const runCard=(i,elite)=>{
  let out
  for(let leg=0;leg<3;leg++){
   const run=start(p,i,elite)
   const scene=run.spec.bp
   const tries=[]
   let best
   for(const lane of [-3.3,3.8,0,1.8,-4.8,4.8,-1.4]){
    const attempt=drive21(run,lane)
    const r=attempt.res
    tries.push([r.bp.reason,r.hits,r.place,r.time,r.bp.integrity,r.bp.breach])
    if(r.bp.ok&&(!scene.proof||elite||r.bp.proof)){best=attempt;break}
   }
   assert(best,'Blocked '+i+' elite='+elite+' leg='+leg+' '+JSON.stringify(tries))
   const finish={op:'finish',inputs:best.inputs,key:run.key}
   out=perform(p,finish,c,now+290000,false,{rand:()=>.01})
   assert(out.ok)
   assert.throws(()=>perform(p,finish,c,now+290000,false,{}),/expired/)
   if(!out.next)break
   assert.equal(out.next,leg+1)
  }
  assert.equal(out.next,undefined)
 }
 for(let i=0;i<80;i++){
  runCard(i,false)
  if(i%10===4)act21(p,{type:'choice',index:i,option:i%20?2:1},c,now)
  if(i%10===9){
   act21(p,{type:'build',index:i},c,now)
   assert.throws(()=>act21(p,{type:'build',index:i},c,now))
   for(const z of [i-6,i-2,i])runCard(z,true)
  }
 }
 assert.equal(d.evidence.length,8);assert.equal(d.built.length,8)
 assert.equal(d.collection.length,24)
 console.log('Loan stars on first clear',total(d))
 assert(trueEnding(d))
 for(const x of [0,1,2])act21(p,{type:'ending',option:x},c,now)
 assert.deepEqual(d.endings,[0,1,2])
 assert(d.imperator)
 assert.deepEqual(p.wallet,[100,3,5,0])
})
test('old saves, daily rollover, offline actions, locked routes and one-use drops',()=>{
 const p=newPlayer();p.gold=18130;p.wins.m01=1
 const legacy=JSON.stringify(p)
 const migrated=deviceAction(legacy,{op:'profile'},'id',now)
 assert.equal(migrated.payload.p.gold,p.gold)
 assert.deepEqual(migrated.payload.p.wins,p.wins)
 const d=init21(p,now);assert.equal(d.daily.jobs.length,3)
 assert.equal(new Set(d.daily.jobs.map(x=>x.track)).size,3)
 assert.deepEqual(init21(p,now+10000).daily,migrated.payload.p.campaign21.daily)
 const j=d.daily.jobs[0]
 const run=start(p,j.level,false,{job:0})
 assert.throws(()=>start(p,79))
 assert.throws(()=>start(p,3,true))
 assert.throws(()=>act21(p,{type:'ending',option:2},c,now))
 assert.throws(()=>transact(null,{op:'bp',type:'start',index:0},now))
 const r=drive21(run)
 assert.throws(()=>settle21(p,run,{...r.res,bp:{...r.res.bp,ok:true}},now+86400000),/rotation/)
 assert.equal(Object.keys(d.stars).length,0)
 for(let i=0;i<10;i++)d.stars[i]=2
 const e=start(p,3,true)
 const y={hits:1,time:49,track:e.track,bp:{i:3,stage:0,ok:true}}
 for(let n=0;n<3;n++){assert(!settle21(p,e,y,now,()=>.9).part);assert.equal(d.pity[3],n+1)}
 assert(settle21(p,e,y,now,()=>.9).part)
 assert(settle21(p,e,y,now,()=>0).duplicate)
 assert.equal(p.parts.length,1)
 const part=p.parts[0]
 assert.throws(()=>apply(p,{op:'tune',mode:'scrap',id:part.id},c))
 assert.throws(()=>apply(p,{op:'tune',mode:'roll',id:part.id},c))
 assert.equal(deviceAction(legacy,{op:'bp',type:'start',index:0},'u',now).payload.out.transport,'solo')
})
