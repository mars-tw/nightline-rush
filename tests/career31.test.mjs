// SPDX-License-Identifier: AGPL-3.0-only
import test from 'node:test'
import assert from 'node:assert/strict'
import {C,byId,finish,profile,racePay,refresh,setup} from '../server/domain.mjs'
import {act21,init21,settle21} from '../server/black21.mjs'
import {current} from '../server/service.mjs'
import {deviceAction} from '../ios/engine.mjs'
import {chase} from './arcade-pilot.mjs'

const now=Date.UTC(2026,11,26), c=current(now)
function sample(p,id,time,extra={}){
 const m=byId[id]
 return finish(p,m,{time,track:m.ch,place:1,hits:0,boost:1,drift:350,...extra},c)
}
test('v30 wins, stars, balances and records survive migration and a backup round trip',()=>{
 const old=profile()
 delete old.intro31
 delete old.introTuned
 delete old.races31
 init21(old,now).stars[0]=2
 old.season={id:c.season,points:30,cup:45.4}
 old.bests={m01:35.51,tour11:22.13,play0:28.043}
 old.wins={m01:1,tour11:1}
 old.tour.tour11={stars:3,score:5,tries:4,fastest:24.08}
 old.cursor=2
 const migrated=deviceAction(JSON.stringify(old),{op:'profile'},'open',now)
 assert.ifError(migrated.error)
 const p=JSON.parse(migrated.data)
 assert.equal(p.intro31,4)
 for(const key of ['wins','cursor','gold','metal','wallet','cars'])assert.deepEqual(p[key],old[key])
 assert.deepEqual(p.campaign21.stars,old.campaign21.stars)
 assert.deepEqual(p.legacy31.bests,old.bests)
 assert.deepEqual(p.legacy31.tour.tour11,{score:5,tries:4,fastest:24.08})
 assert.equal(p.legacy31.cup,old.season.cup)
 assert.equal(p.season.cup,undefined)
 assert.equal(p.season.points,30)
 assert.deepEqual(p.bests,{})
 assert.deepEqual(p.tour.tour11,{stars:3,score:0,tries:0,fastest:0})
 const z=sample(p,'tour11',158.7,{score:byId.tour11.challenge.target+1})
 assert.equal(z.first,false)
 assert.equal(z.bonus,0)
 assert.equal(z.starGain,0)
 assert.equal(z.record,true)
 assert.equal(p.parts.length,0)
 const backup=deviceAction(JSON.stringify(p),{op:'export'},'export',now).payload.save
 const imported=deviceAction('',{op:'import',save:backup},'import',now)
 assert.ifError(imported.error)
 const save=JSON.parse(imported.data)
 assert.deepEqual(save.legacy31,p.legacy31)
 assert.equal(save.bests.tour11,158.7)
 assert.equal(save.tour.tour11.fastest,158.7)
 assert.equal(save.tour.tour11.stars,3)
 console.log('tour11',JSON.stringify({legacy:save.legacy31.tour.tour11,current:save.tour.tour11,stars:save.campaign21.stars,firstAward:z.bonus}))
})
test('time-scaled payouts protect the v30 rate, DNF pays nothing and saves no record',()=>{
 const p=profile()
 refresh(p,c)
 const before={gold:p.gold,metal:p.metal,xp:p.xp}
 p.nextBoost=1
 const timed=finish(p,byId.m01,{time:240,place:1,dnf:true},c,1,false,undefined,true)
 assert.ok(!timed.ok&&!timed.gold&&!p.bests.m01&&!p.wins.m01)
 assert.equal(p.nextBoost,1)
 assert.equal(p.daily.n,0)
 const seconds=49.86
 const done=finish(p,byId.m01,{time:seconds,place:1,drift:250,hits:1},c,1,false,undefined,true)
 assert.ok(done.ok&&done.boosted)
 assert.equal(p.nextBoost,0)
 assert.equal(done.gold,p.gold-before.gold)
 const floor=byId.m01.oldLength/130
 assert.equal(done.taskGold,3000)
 assert.equal(done.gold-done.taskGold,2*Math.ceil(1400*seconds/floor))
 assert.ok((p.metal-before.metal)/seconds>=4/floor)
 assert.ok((p.xp-before.xp)/seconds>=100/floor)
 const races=C.missions.filter(m=>m.goal!=='choice'&&m.id!=='play6')
 for(const m of races){
  assert.ok(m.oldLength>0,m.id)
  if(m.story31)assert.ok(m.length>=3000&&m.length<=4500,m.id)
  else {
   assert.equal(m.length,C.roads.lengths[m.ch],m.id)
   assert.equal(m.seconds,C.roads.routes[m.ch].seconds,m.id)
   assert.ok([60,120,180].includes(m.seconds),m.id)
  }
  for(const amount of [4,100,1400])assert.ok(racePay(amount,seconds,m.oldLength)*m.oldLength>=amount*seconds*130-1e-6,m.id)
 }
 console.log('m01',JSON.stringify({seconds,oldMeters:byId.m01.oldLength,priorMaxGoldPerMin:1400*60/floor,newGoldPerMin:(done.gold-done.taskGold)*30/seconds,boosted:done.gold-done.taskGold,taskGold:done.taskGold,metal:p.metal-before.metal,xp:p.xp-before.xp,checked:races.length}))
})
test('Black Apex time limits and three-heat settlement use the actual routes and pay once',()=>{
 const p=profile();refresh(p,c)
 const d=init21(p,now)
 d.stars[18]=3;d.choice[1]=1
 const start=index=>act21(p,{type:'start',index},c,now,'key',setup)
 const before=p.gold
 let totalSeconds=0,priorLength=0
 for(let stage=0;stage<3;stage++){
  const run=start(19),b=run.spec.bp
  assert.equal(b.length,C.roads.lengths[b.track])
  assert.ok(b.limit>=C.roads.routes[b.track].seconds&&b.limit<=240)
  assert.equal(b.stage,stage)
  const time=C.roads.routes[b.track].seconds+stage*5
  totalSeconds+=time;priorLength+=b.oldLength
  const out=settle21(p,run,{track:b.track,time,hits:1,bp:{ok:true,i:b.i,stage}},now)
  if(stage<2){assert.equal(out.next,stage+1);assert.equal(p.gold,before)}
  else{
   assert.equal(out.gold,racePay(975,totalSeconds,priorLength)+racePay(1400,totalSeconds,priorLength))
   assert.equal(p.gold,before+out.gold)
   assert.equal(d.stars[19],3)
   assert.deepEqual(d.seriesTimes,{})
   console.log('Black Apex',JSON.stringify({totalSeconds,priorLength,gold:out.gold,stars:out.stars}))
  }
 }
})
test('solo sprint uses the native bridge, a selected route and a separate best',()=>{
 const spec={op:'start',id:'play6',motion:3,tour:1,series:1,chronicle:1,hull:1,handling:20,track:12}
 const start=deviceAction('',spec,'sprint',now)
 assert.ifError(start.error)
 const run=start.payload.out
 assert.equal(run.mid,'play6')
 assert.equal(run.track,12)
 assert.equal(run.transport,'solo')
 const {inputs,res}=chase(byId.play6,run.spec,run.track)
 const reply=deviceAction(start.data,{op:'finish',inputs,key:run.key},'finish',now+Math.ceil(res.time*1000))
 assert.ifError(reply.error)
 const {p,out}=reply.payload
 assert.ok(out.ok&&out.time>=35&&out.time<=59,out.time)
 assert.equal(out.time,res.time)
 assert.equal(p.bests.play6,res.time)
 assert.equal(p.trackBests.play6[12],res.time)
 assert.equal(p.bests.play0,undefined)
 assert.equal(p.cursor,1)
 console.log('Sprint',JSON.stringify({car:run.spec.id,track:run.track,meters:byId.play6.length,seconds:out.time,gold:out.gold,story:p.cursor}))
})
