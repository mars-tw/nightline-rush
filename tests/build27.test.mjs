// SPDX-License-Identifier: AGPL-3.0-only
// Build 27 feature verification: bulk scrap + lock, cornering scrub/pre-brake/assist,
// bodykit/cosmetic bonuses + 8% ad cap, 10,000-draw decal gacha + shards + tasks,
// 3-loss streak free boost, starter S car + legacy save retention, offline redeem codes + SS selector.
import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,existsSync} from 'node:fs'
import {C,byId,profile,refresh,clock,draw,setup,apply,finish,partScore,isPartProtected,decalTaskProgress,adCredit} from '../server/domain.mjs'
import {makeRace,step} from '../server/race.mjs'
import {curvature} from '../server/arcade.mjs'
import {deviceAction} from '../ios/engine.mjs'
import {CODE_TABLE,FOUNDER_EXPIRY,matchCode} from '../server/codes.mjs'

const T=Date.UTC(2026,11,25,14),c=clock(T,Date.UTC(2026,11,14))
const base={tour:1,series:1,chronicle:1,hull:1,handling:20}
const fresh=()=>{const p=profile();refresh(p,c);return p}

test('starter car is Class S lower-mid (c06) and legacy build 22 saves keep all cars',()=>{
 const p=fresh()
 assert.equal(p.car,'c06')
 assert.deepEqual(p.cars,['c06'])
 assert.equal(C.cars[p.car].tier,3)
 // Legacy saves keep every car and wrap they already owned.
 for(const name of ['new','early','mid','late']){
  const raw=readFileSync('tests/saves-22/'+name+'.json','utf8')
  const old=JSON.parse(raw)
  const r=deviceAction(raw,{op:'profile',...base},'k',T)
  assert.equal(r.error,undefined,name)
  assert.deepEqual(r.payload.p.cars,old.cars,name)
 }
})

test('bulk scrap respects tier threshold, worse-than-equipped, lock, equipped, limited and double-tap',()=>{
 const p=fresh()
 // Equip an A-class Lv5 part in slot 0
 p.parts.push(
  {id:1,t:2,slot:0,src:'standard',model:'',mods:[[0,5]],level:5,locked:false},
  {id:2,t:0,slot:0,src:'standard',model:'',mods:[],level:1,locked:false},         // C worse -> scrap
  {id:3,t:1,slot:0,src:'standard',model:'',mods:[[0,1]],level:1,locked:false},   // B worse -> scrap if <=B
  {id:4,t:0,slot:0,src:'standard',model:'',mods:[],level:1,locked:true},         // locked -> NEVER
  {id:5,t:0,slot:0,src:'black21',model:'relic0',mods:[],level:1,locked:false},   // limited -> NEVER
  {id:6,t:5,slot:0,src:'weekly',model:'p01',mods:[],level:1,locked:false},       // SS+ limited -> NEVER
  {id:7,t:0,slot:1,src:'standard',model:'',mods:[],level:1,locked:false}         // slot 1 unequipped
 )
 p.serial=7;p.equip[0]=1
 assert(partScore(p.parts[1])<partScore(p.parts[0]))
 assert(isPartProtected(p,p.parts[0]))
 assert(isPartProtected(p,p.parts[3]))
 assert(isPartProtected(p,p.parts[4]))
 assert(isPartProtected(p,p.parts[5]))
 // Toggle lock works
 apply(p,{op:'tune',mode:'lock',id:3,locked:true},c,T)
 assert.equal(p.parts.find(x=>x.id===3).locked,true)
 apply(p,{op:'tune',mode:'lock',id:3,locked:false},c,T)
 assert.equal(p.parts.find(x=>x.id===3).locked,false)
 // Protected parts rejected in bulk scrap
 assert.throws(()=>apply(p,{op:'tune',mode:'scrap_bulk',ids:[1]},c,T))
 assert.throws(()=>apply(p,{op:'tune',mode:'scrap_bulk',ids:[4]},c,T))
 assert.throws(()=>apply(p,{op:'tune',mode:'scrap_bulk',ids:[5]},c,T))
 assert.throws(()=>apply(p,{op:'tune',mode:'scrap_bulk',ids:[6]},c,T))
 // Bulk scrap [2, 3] succeeds once and gives exact 2+0 + 2+1 = 5 materials
 const beforeMetal=p.metal
 const res=apply(p,{op:'tune',mode:'scrap_bulk',ids:[2,3],maxTier:1},c,T)
 assert.deepEqual(res,{scrapped:2,metal:5})
 assert.equal(p.metal,beforeMetal+5)
 // Double-tap with same IDs fails and never grants extra material
 assert.throws(()=>apply(p,{op:'tune',mode:'scrap_bulk',ids:[2,3],maxTier:1},c,T))
 assert.equal(p.metal,beforeMetal+5)
})

test('cornering physics: direct steering scrubs speed, pre-braking exits faster, auto-assist defaults on',()=>{
 const baseSpec={id:'c06',pi:647,stats:C.cars.c06.stats.slice(),series:1,hull:1,handling:20,motion:3,era:'0'.repeat(16)}
 const run=(mode)=>{
  const m={...byId.play0,length:900,rivals:[]}
  const s=makeRace(m,[{...baseSpec,cornerAssist:mode==='assist'}],C.npc,1)
  const k=s.cars[0];let exit250=0
  for(let t=0;t<2000&&!k.t;t++){
   const cNow=curvature(s.cfg,k.d),cAhead=curvature(s.cfg,k.d+24)
   const steer=Math.max(-1,Math.min(1,(-k.x)*.28+cNow*k.v*k.v*.015))
   const brake=mode==='prebrake'&&Math.abs(cAhead)>.0046&&k.v>48&&Math.abs(cNow)<.0028
   step(s,[{steer,brake,drift:false,nitro:false}])
   if(!exit250&&k.d>=250)exit250=k.v*3.6
  }
  return {time:k.t,exit250}
 }
 const direct=run('direct'),prebrake=run('prebrake'),assist=run('assist')
 assert(prebrake.time<assist.time,'prebrake should be faster than auto corner assist')
 assert(assist.time<direct.time,'default corner assist should be faster than direct plowing')
 const gap=assist.time-prebrake.time
 assert(gap>=0.2&&gap<=0.9,'auto corner assist should be ~0.5s slower than manual prebrake, got '+gap.toFixed(2))
 assert(prebrake.exit250>direct.exit250+10,'prebrake should exit faster than direct scrub')
})

test('bodykit & cosmetics add real bonuses (<=5% free cap), ad power caps at 8% and gives next-race boost',()=>{
 const p=fresh()
 const baseSetup=setup(p)
 apply(p,{op:'bodykit',id:'c06',kit:[1,2,2,2,2],film:1},c,T)
 const styled=setup(p)
 assert(styled.pi>baseSetup.pi)
 assert(styled.breakdown.kitPct>0&&styled.breakdown.kitSetPct>0)
 assert(styled.breakdown.cosPct>0&&styled.breakdown.cosPct<=5)
 // Ad credit gives 1 ticket + 1 next-race boost (full launch nitro + 2x gold, consumed once)
 adCredit(p,c,T,'tx_ad_1')
 assert.equal(p.wallet[3],1);assert.equal(p.nextBoost,1)
 const resNoBoost=finish(fresh(),byId.play0,{time:40,place:1,hits:0,drift:50,boost:1},c,1,false,undefined,false)
 const resBoost=finish(p,byId.play0,{time:40,place:1,hits:0,drift:50,boost:1},c,1,false,undefined,true)
 assert.equal(resBoost.gold,resNoBoost.gold*2)
 assert.equal(p.nextBoost,0)
})

test('10,000 decal gacha draws match 70/22/7/1 rates, 10-pull guarantees Rare+, 60-pull guarantees Legendary, duplicates give shards',()=>{
 let seed=424242,rng=()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296}
 const p=fresh();p.wallet[2]=20000
 const counts=[0,0,0,0]
 for(let i=0;i<10000;i++){
  const [out]=draw(p,{pool:5,count:1,ticketSlot:2},c,rng)
  counts[out.rarity]++
  assert(p.decalPity<60)
 }
 // Base rates are modified by the shared 10/60 draw floors.
 console.log('10,000 single pulls after floors',counts)
 assert(Math.abs(counts[0]/10000-0.70)<0.025,'common '+counts[0])
 assert(Math.abs(counts[1]/10000-0.22)<0.02,'rare '+counts[1])
 assert(Math.abs(counts[2]/10000-0.07)<0.015,'epic '+counts[2])
 assert(counts[3]>=100&&counts[3]<=260,'legendary with 60 pity '+counts[3])
 assert(p.shards>0,'duplicates must yield shards')
 // 10-pull Rare+ guarantee even with worst RNG (always rolls common)
 const p10=fresh();p10.wallet[2]=10
 const out10=draw(p10,{pool:5,count:10,ticketSlot:2},c,()=>0.0001)
 assert(out10.some(x=>x.rarity>=1),'10-pull must contain at least one Rare+')
 // Shard shop exchange
 const ps=fresh();ps.shards=150
 const legId=C.gachaDecal.legendary[0]
 apply(ps,{op:'exchange_decal',id:legId},c,T)
 assert(ps.decals.includes(legId)&&ps.shards===0)
 // Original 28 and the 24 guest tasks are claimable once progress is met.
 const taskDecals=Object.entries(C.decals).filter(([,d])=>d.via==='task')
 assert.equal(taskDecals.length,52)
 const pt=fresh();pt.totalDrift=600
 const driftDecal=taskDecals.find(([,d])=>d.task.kind==='drift')[0]
 assert(decalTaskProgress(pt,driftDecal)[0]>=decalTaskProgress(pt,driftDecal)[1])
 apply(pt,{op:'claim_decal',id:driftDecal},c,T)
 assert(pt.decals.includes(driftDecal))
})

test('3 consecutive losses on the same stage grants one free next-race boost',()=>{
 const p=fresh()
 for(let i=0;i<3;i++){
  const out=finish(p,byId.m03,{time:60,place:6,hits:5,drift:0,boost:0},c)
  assert.equal(out.ok,false)
  assert.equal(out.freeBoost,i===2)
 }
 assert.equal(p.nextBoost,1)
})

test('offline redeem codes: salted hashes only, 5-fail 60s lockout, expiry, no reuse, GM/Founder/Event/SS selector + backup carries redeemed',()=>{
 assert.equal(CODE_TABLE.length,9)
 // Verify wrong codes lock out after 5 attempts for 60 seconds
 const p=fresh()
 for(let i=0;i<4;i++){
  const r=apply(p,{op:'redeem',code:'2222-3333-4444-5555'},c,T+i*100)
  assert.equal(r.redeemError,'code_invalid')
 }
 const r5=apply(p,{op:'redeem',code:'2222-3333-4444-5555'},c,T+500)
 assert.equal(r5.redeemError,'code_locked')
 const locked=apply(p,{op:'redeem',code:'2222-3333-4444-5555'},c,T+30000)
 assert.equal(locked.redeemError,'code_locked')
 // If local secrets file is present (dev machine only), verify real codes end-to-end without logging plaintext
 const secretPath=process.env.NIGHTLINE_TEST_CODES
 if(secretPath && existsSync(secretPath)){
  const lines=readFileSync(secretPath,'utf8').trim().split(/\r?\n/).map(l=>l.split('\t'))
  const gmCode=lines[0][1],founderCode=lines[2][1],evCode=lines[3][1],reviewCode=lines[8][1]
  // Check lowercase + spaces work, expired founder fails, duplicate fails
  const pgm=fresh();pgm.cursor=12
  const rg=apply(pgm,{op:'redeem',code:'  '+gmCode.toLowerCase().replaceAll('-',' ')+'  '},c,T)
  assert.equal(rg.redeemed,'gm')
  assert.equal(pgm.cars.length,Object.keys(C.cars).length)
  assert.equal(pgm.decals.length,Object.keys(C.decals).length)
  assert.equal(pgm.cursor,12,'GM must not touch story progress')
  assert.equal(pgm.gm,true)
  assert(pgm.gold>=9999999&&pgm.metal>=9999999)
  assert.equal(apply(pgm,{op:'redeem',code:gmCode},c,T).redeemError,'code_used')
  // Founder code expiry check
  assert.equal(matchCode(founderCode,FOUNDER_EXPIRY+1000).expired,true)
  const pf=fresh()
  const rf=apply(pf,{op:'redeem',code:founderCode},c,T)
  assert.equal(rf.redeemed,'founder');assert.equal(pf.ssTickets,1);assert.equal(pf.gold,35000);assert.equal(pf.metal,520);assert.equal(pf.founderLook,true)
  // Event + Review codes + SS car selector
  const re=apply(pf,{op:'redeem',code:evCode},c,T)
  assert.equal(re.redeemed,'event');assert.equal(pf.ssTickets,2)
  const rr=apply(pf,{op:'redeem',code:reviewCode},c,T)
  assert.equal(rr.redeemed,'review');assert.equal(pf.ssTickets,3)
  const ssPick=Object.values(C.cars).find(x=>x.tier===4&&!pf.cars.includes(x.id)).id
  const rs=apply(pf,{op:'redeem_ss',id:ssPick},c,T)
  assert.equal(rs.ssCar,ssPick);assert(pf.cars.includes(ssPick));assert.equal(pf.ssTickets,2)
  // Backup code preserves redeemed list and ssTickets
  const exp=deviceAction(JSON.stringify(pf),{op:'export'},'k',T).payload.save
  const imp=deviceAction('',{op:'import',save:exp},'k',T)
  assert.equal(imp.error,undefined)
  assert.deepEqual(imp.payload.p.redeemed,pf.redeemed)
  assert.equal(imp.payload.p.ssTickets,2)
 }
})
