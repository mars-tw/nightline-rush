// SPDX-License-Identifier: AGPL-3.0-only
// Each finish below is a fixture. No race clock, full playthrough, or frequency simulation.
import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {C,apply,clock,decalTaskProgress,draw,finish,profile,refresh,restore,setup} from '../server/domain.mjs'
import {makeRace,result} from '../server/race.mjs'
import {start} from '../server/service.mjs'

const now=Date.UTC(2026,11,14),week=clock(now,now)
const launch={motion:3,handling:20,hull:1,series:1,tour:1,chronicle:1}
const events=C.missions.filter(m=>m.kind==='event')
const pool=C.gachaDecal
const fresh=()=>{const p=profile();refresh(p,week);return p}
test('Single pulls share the rare floor across saves and the starter keeps solid paint on track',()=>{
 let p=fresh()
 assert.equal(start(p,{op:'start',id:'m01',...launch},week,now,false,()=>'test').spec.film,5)
 p.run=null
 p.wallet[2]=10
 const one={pool:5,count:1,ticketSlot:2}
 for(let n=0;n<9;n++)assert.equal(draw(p,one,week,()=>0)[0].rarity,0)
 p=restore(JSON.stringify(p))
 assert.equal(p.commonRun,9)
 assert.equal(draw(p,one,week,()=>0)[0].rarity,1)
 assert.equal(p.commonRun,0)
 p.commonRun=9;p.decalPity=59;p.wallet[2]=1
 assert.equal(draw(p,one,week,()=>0)[0].rarity,3)
 assert.equal(p.commonRun,0)
})
const pick=(ids,id)=>{
 const index=ids.indexOf(id)
 assert.notEqual(index,-1,id)
 return (index+.5)/ids.length
}

test('d73–d132: ten sets, six distinct tiles each, 24 tasks and 36 draw rewards',()=>{
 const ids=Array.from({length:60},(_,i)=>'d'+(73+i))
 const allocation=[0,0,0,0],kinds=new Set()
 const buckets=[[],pool.rare,pool.epic,pool.legendary]
 assert.deepEqual(pool.rates,[70,22,7,1])
 assert.ok(pool.common.length>0&&pool.common.every(v=>v.name[0]&&v.name[1]&&v.art))
 assert.equal(new Set(ids.map(id=>C.decals[id].name[0])).size,60)
 assert.equal(new Set(ids.map(id=>C.decals[id].name[1])).size,60)
 for(const [i,id] of ids.entries()){
  const d=C.decals[id]
  assert.equal(d.sheet,1+Math.floor(i/6),id)
  assert.equal(d.tile,i%6,id)
  assert.equal(!!d.fullWrap,d.tile===5,id)
  assert.equal(d.rarity===3,d.tile===5,id)
  assert.ok(d.pct>0&&d.pct<=.02&&Number.isInteger(d.stat)&&d.stat>=0&&d.stat<6,id)
  const inDraw=buckets.flat().filter(v=>v===id).length
  if(d.via==='task'){
   assert.equal(inDraw,0,id)
   assert.ok(d.task.target>0&&d.task.label.every(s=>s.length>0))
   kinds.add(d.task.kind)
   allocation[0]++
  }else{
   assert.equal(d.via,'gacha')
   assert.equal(inDraw,1,id)
   assert.ok(buckets[d.rarity].includes(id),id)
   allocation[d.rarity]++
  }
 }
 assert.deepEqual(kinds,new Set(['chapter','streak','trust','weekly','drift']))
 assert.deepEqual(allocation,[24,16,10,10])
 console.log(JSON.stringify({allocation,taskKinds:[...kinds],rates:pool.rates,common:pool.common.length}))
})

test('New rewards: fixed draws, duplicate shards, ten / sixty guarantees, redemption, equipped save',()=>{
 const p=fresh()
 assert.equal(p.decals.length,0)
 p.wallet[2]=12;p.wallet[3]=1
 const single={pool:5,count:1,ticketSlot:2}
 const drawRare=()=>{
  const sequence=[.75,pick(pool.rare,'d74')]
  return draw(p,single,week,()=>sequence.shift())[0]
 }
 const got=drawRare(),dup=drawRare()
 assert.equal(got.id,'d74')
 assert.equal(got.dup,false)
 assert.equal(dup.id,got.id)
 assert.ok(dup.dup&&dup.shards===10&&p.shards===10)
 assert.deepEqual(p.decals,['d74'])
 const seq=[...Array(18).fill(0),0,pick(pool.rare,'d80')]
 const ten=draw(p,{...single,count:10},week,()=>seq.shift())
 assert.ok(ten.slice(0,9).every(v=>v.rarity===0))
 assert.equal(ten[9].id,'d80')
 assert.equal(ten[9].rarity,1)
 p.decalPity=59
 const [pity]=draw(p,{...single,ticketSlot:3},week,()=>pick(pool.legendary,'d132'))
 assert.equal(pity.id,'d132')
 assert.equal(pity.rarity,3)
 assert.equal(p.decalPity,0)
 assert.equal(p.pity[5],0)
 assert.deepEqual(p.wallet.slice(2),[0,0])
 const exchange=()=>apply(p,{op:'exchange_decal',id:'d84'},week,now)
 p.shards=149
 assert.throws(exchange,/funds/)
 p.shards++
 assert.deepEqual(exchange(),{decal:'d84',shardsLeft:0})
 assert.throws(exchange,/invalid/)
 const paint={op:'paint',position:1,x:0,scale:1,angle:0,slot:2,decal:pity.id,alpha:1}
 assert.throws(()=>apply(p,{...paint,decal:'d73'},week,now),/invalid/)
 apply(p,paint,week,now)
 const save=restore(JSON.stringify(p))
 assert.deepEqual(save.paint[p.car],p.paint[p.car])
 assert.equal(save.paint[p.car].active,2)
 assert.deepEqual(save.decals,p.decals)
 const run=start(save,{...launch,id:'play0',track:0},week,now)
 assert.equal(run.spec.paint.decal,pity.id)
 assert.equal(setup(save).breakdown.adPct,2)
 console.log(JSON.stringify({single:got.id,dup:dup.shards,tenth:ten[9].id,sixtieth:pity.id,exchange:'d84',reloaded:run.spec.paint.decal}))
})

test('Twelve guests: one reserved grid slot, matching wrap, three expressions and dialogue in both languages',()=>{
 assert.equal(C.guests.length,12)
 assert.equal(events.length,96)
 assert.equal(new Set(C.guests.map(g=>g.car)).size,12)
 const spec={...setup(fresh()),...launch}
 const samples=[]
 for(let id=0;id<12;id++){
  const guest=C.guests[id]
  assert.equal(guest.sheet,id+1)
  const weekEvents=events.filter(m=>m.week===id+1)
  assert.equal(new Set(weekEvents.map(m=>m.guest)).size,8)
  const mission=weekEvents.find(m=>m.stage===7)
  assert.equal(mission.guest,id)
  // The first seven rounds keep five opponents. The headliner is a duel.
  for(const event of weekEvents){
   const {grid}=makeRace(event,[spec],C.npc,event.ch)
   assert.equal(grid.length,event.stage===7?2:6,event.id)
   assert.deepEqual(grid.filter(o=>o.guest!==undefined).map(o=>o.slot),[1])
   const rival=grid[1],featured=C.guests[event.guest]
   assert.equal(rival.guest,event.guest)
   assert.equal(rival.id,featured.car)
   assert.equal(rival.alias,featured.name[1])
   assert.deepEqual(rival.kit,featured.kit)
   assert.equal(rival.film,5)
  }
  for(const lang of [0,1]){
   const lines=[guest.before[lang],guest.ahead[lang],guest.beaten[lang]]
   assert.ok(lines.every(s=>s.trim().length>0))
   assert.equal(new Set(lines).size,3)
  }
  samples.push([mission.id,guest.name[0],guest.car,guest.sheet])
 }
 const encounter=readFileSync('app/paddock.gd','utf8')
 const world=readFileSync('app/world.gd','utf8')
 assert.match(world,/entry\.guest=info\.guest/)
 assert.match(world,/apply_wrap\(root,c,int\(library\.guests\[guest\]\.sheet\)/)
 assert.match(encounter,/tile\(int\(rival\.sheet\),pose\)/)
 assert.match(encounter,/guestPlace",6\)\)<int\(result\.get\("place",1\)\)/)
 assert.match(encounter,/\["before","ahead","beaten"\]\[pose\]/)
 console.log(JSON.stringify({events:events.length,finals:samples}))
})

test('Weekly finish fixtures: guest rank independent of win condition, first clear +10 only, task d73 once',()=>{
 const p=fresh(),m=events.find(v=>v.week===week.w&&v.goal==='finish')
 const {spec}=start(p,{...launch,id:m.id},week,now)
 const race=makeRace(m,[spec],C.npc,m.ch)
 const claim=()=>apply(p,{op:'claim_decal',id:'d73'},week,now)
 assert.throws(claim,/locked/)
 assert.deepEqual(decalTaskProgress(p,'d73'),[0,1])
 // A third driver wins. The guest finishes second, then falls behind on the repeat clear.
 race.cars[2].t=36
 race.cars[1].t=37
 race.cars[0].t=38
 const first=finish(p,m,result(race,0),week)
 assert.deepEqual([first.ok,first.first,first.place,first.guestPlace],[true,true,3,2])
 assert.equal(p.season.points,10)
 assert.deepEqual(decalTaskProgress(p,'d73'),[1,1])
 assert.deepEqual(claim(),{decal:'d73'})
 assert.throws(claim,/locked/)
 race.cars[0].t=35
 const again=finish(p,m,result(race,0),week)
 assert.deepEqual([again.ok,again.first,again.place,again.guestPlace],[true,false,1,3])
 assert.equal(p.season.points,10)
 assert.deepEqual(p.weekly.done,[m.id])
 assert.deepEqual(p.decals,['d73'])
 console.log(JSON.stringify({mission:m.id,rankPairs:[[first.place,first.guestPlace],[again.place,again.guestPlace]],points:p.season.points,task:p.decals}))
})
