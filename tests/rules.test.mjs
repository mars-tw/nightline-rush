import test from 'node:test'
import assert from 'node:assert/strict'
import {C,byId,profile,refresh,clock,draw,setup,rotation,unlocked,adCredit,apply,finish} from '../server/domain.mjs'
import {start,perform,settle,transact} from '../server/service.mjs'
import {Room} from '../server/room.mjs'
import {makeRace,result,frame,step,replay} from '../server/race.mjs'
import {open,sign} from '../server/identity.mjs'
import {testDrive} from './pilot.mjs'
import * as ios from '../ios/engine.mjs'
const epoch=Date.UTC(2026,11,14),day=86400000
const c=clock(epoch,epoch),late=clock(epoch+7*day,epoch)
function player(){const p=profile();refresh(p,c);return p}
const worst=()=>.999999
const good=()=>0
test('catalog IDs, routes, names, ownership and schedules',()=>{
 assert.equal(Object.keys(byId).length,C.missions.length)
 for(const [kind,n] of Object.entries({main:160,apex:12,side:48,car:81,tech:27,event:96,open:6}))
  assert.equal(C.missions.filter(m=>m.kind===kind).length,n)
 for(const t of [0,1,2])assert.equal(C.missions.filter(m=>m.kind==='main'&&[t,-1].includes(m.team)).length,80)
 for(const m of C.missions){
  assert(m.title.length===2&&m.story.length===2&&m.story.every(Boolean))
  for(const n of m.rivals)assert(C.cars[C.npc[n].car])
 }
 assert.equal(Object.keys(C.decals).length,132)
 assert.equal(C.weeks.length,12)
 assert.equal(new Set(C.weeks.flatMap(w=>w.fleet)).size,24)
 assert.equal(Object.values(C.cars).filter(v=>v.retired).length,2)
})
test('beginner guarantee, no resets or duplicate reward',()=>{
 const p=player()
 for(let i=1;i<=100;i++){
  draw(p,{pool:0,count:1},c,worst)
  if(i<30) assert.equal(p.cars.length,1)
  else assert(p.cars.includes('n3'))
 }
 assert.throws(()=>draw(p,{pool:0,count:1},c,good))
 assert(!p.cars.some(x=>x.startsWith('w')))
 const {payload}=transact(p,{op:'profile'},epoch,epoch)
 assert.equal(payload.p.wallet[0],0)
 assert.throws(()=>apply(p,{op:'rookie',id:'n2'},c,epoch))
})
test('limited banner pity carries between weeks but never crosses pools or revives retired cars',()=>{
 const p=player();p.wallet[3]=200
 for(const [pool,n] of [[3,8],[4,4]]){
  const a={pool,count:1,week:0,target:['w01','p01'][pool-3]}
  for(let j=1;j<n;j++)draw(p,a,c,worst)
  assert.equal(p.pity[pool],n-1)
  assert.throws(()=>draw(p,a,late,worst))
  draw(p,{...a,week:1,target:['w03','p03'][pool-3]},late,worst)
  assert.equal(p.pity[pool],0)
 }
 assert(p.cars.includes('w03')&&p.parts.some(x=>x.model==='p03'))
 assert.throws(()=>draw(p,{count:1,pool:3,target:'n1',week:0},c))
 const w8=clock(epoch+49*day,epoch),repeat=clock(epoch+19*7*day,epoch)
 assert.equal(rotation(w8).fleet.length,2);assert.deepEqual(rotation(repeat).fleet,['w16'])
 draw(p,{count:1,pool:3,target:'w15',week:7},w8,good)
 assert(unlocked(p,byId.vw150,repeat));assert.throws(()=>draw(p,{count:1,pool:3,target:'w15',week:19},repeat))
})
test('one million target draws, including hard pity',()=>{
 let seed=13579,random=()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296}
 const p=player();p.wallet[3]=1e6;let raw=0,rolls=0,hits=0
 for(let i=0;i<1e6;i++){
  const out=draw(p,{pool:3,target:'w01',count:1,week:0},c,()=>{const v=random();if(v<.12)raw++;rolls++;return v})
  if(out[0]==='w01')hits++
  assert(p.pity[3]<8)
 }
 assert(Math.abs(raw/rolls-.12)<.002);assert(Math.abs(hits/1e6-.12/(1-.88**8))<.002)
 assert.equal(p.wallet[3],0)
})
test('ordinary car and part pity, affix rerolls, no bonus on top of the rating cap',()=>{
 const p=player();p.wallet=[0,60,30,100]
 for(const [pool,n] of [[1,6],[2,3]])for(let i=0;i<n;i++)draw(p,{pool,count:10},c,worst)
 assert.equal(C.cars[p.cars.at(-1)].tier,4)
 assert.equal(p.parts.at(-1).t,4)
 for(let j=0;j<5;j++){
  const wc=clock(epoch+j*7*day,epoch)
  for(const v of rotation(wc).parts){
   const [part]=draw(p,{pool:4,target:v.id,count:1,week:j},wc,good)
   apply(p,{op:'tune',mode:'equip',id:part.id},wc,epoch)
   part.level=10
  }
 }
 const item=p.parts.at(-1),first=item.mods[0]
 apply(p,{op:'tune',mode:'roll',id:item.id,lock:0},c,epoch,worst)
 assert.deepEqual(item.mods[0],first);assert.notDeepEqual(item.mods[1],first)
 const st=setup(p)
 assert(st.delta>0&&st.pi<=Math.floor(st.base*1.08)&&st.breakdown.adPct<=8)
 assert.deepEqual(st,setup(p,true))
 assert.throws(()=>apply(p,{op:'tune',mode:'scrap',id:item.id},c,epoch))
})
test('cooldown, verified receipts, daily limit, expiry and tampering',()=>{
 const p=player();adCredit(p,c,epoch,'tx1')
 assert.throws(()=>adCredit(p,c,epoch+120000,'tx1'))
 assert.throws(()=>adCredit(p,c,epoch+119999,'tx2'))
 for(let i=2;i<=5;i++)adCredit(p,c,epoch+i*120000,'tx'+i)
 assert.throws(()=>adCredit(p,c,epoch+1000000,'tx6'))
 assert.equal(p.wallet[3],5)
 assert.throws(()=>perform(p,{op:'previewAd'},c,epoch))
 refresh(p,late);adCredit(p,late,epoch+7*day,'again');assert.equal(p.ads.n,1)
 const key=crypto.randomUUID(),proof=sign(key,{exp:epoch+10,use:'session'})
 assert(open(key,proof,'session',epoch))
 assert.throws(()=>open(key,proof,'reward',epoch))
 assert.throws(()=>open(key,proof+'x','session',epoch))
 assert.throws(()=>open(key,proof,'session',epoch+11))
})
test('same NPC setup for new player and collector; no ad-based rubber banding',()=>{
 for(const m of C.missions.filter(m=>['main','apex'].includes(m.kind))){
  const p=player(),high=player()
  high.car='w01';high.cars.push('w01');high.ads.n=5;high.wallet[3]=10000
  const a=makeRace(m,[setup(p)],C.npc),b=makeRace(m,[setup(high)],C.npc)
  assert.deepEqual(a.grid.slice(1),b.grid.slice(1));assert.deepEqual(a.cfg,b.cfg)
  assert.deepEqual(setup(p,false,850),setup(high,false,850))
 }
})
test('ALL 160 career races + 12 EX stages with zero ads, real control replay and 12 endings',()=>{
 const seen=new Set(),ends=new Set()
 for(let team=0;team<3;team++){
  const p=player()
  for(let j=1;j<=80;j++){
   if(j===21)apply(p,{op:'team',id:team},c,epoch)
   // Simulate normal free progression: equip any stronger free car/parts earned from career without ads.
   if(p.cars.includes('story4')&&p.car!=='story4')apply(p,{op:'drive',id:'story4'},c,epoch)
   for(const z of p.parts){
    const eq=p.parts.find(x=>x.id===p.equip[z.slot])
    if(!eq||z.t>eq.t)apply(p,{op:'tune',mode:'equip',id:z.id},c,epoch)
   }
   if(j===41&&p.wallet[2]>=10){
    draw(p,{pool:2,count:10},c,good)
    for(const z of p.parts){
     const eq=p.parts.find(x=>x.id===p.equip[z.slot])
     if(!eq||z.t>eq.t)apply(p,{op:'tune',mode:'equip',id:z.id},c,epoch)
     while(z.level<10&&p.gold>=z.level*250&&p.metal>=2&&p.equip[z.slot]===z.id)apply(p,{op:'tune',mode:'upgrade',id:z.id},c,epoch)
    }
   }
   const m=C.missions.find(v=>v.kind==='main'&&unlocked(p,v,c))
   assert(m,'missing stage '+j)
   const run=start(p,{id:m.id,loan:false},c,epoch)
   const {inputs,ok}=testDrive(m,run.spec)
   assert(ok,m.id)
   const out=perform(p,{op:'finish',key:run.key,inputs},c,epoch+250000)
   assert(out.ok);seen.add(m.id)
   assert.throws(()=>perform(p,{op:'finish',key:run.key,inputs},c,epoch+250001))
  }
  for(const id of ['s000','s001','s002']){
   assert(unlocked(p,byId[id],c))
   const run=start(p,{id,loan:true},c,epoch)
   const inputs=testDrive(byId[id],run.spec).inputs
   assert(perform(p,{op:'finish',key:run.key,inputs},c,epoch+250000).ok)
  }
  for(const i of [0,1,2]){
   const clone=structuredClone(p)
   apply(clone,{op:'end',id:i},c,epoch)
   ends.add(clone.endings[0])
  }
  apply(p,{op:'end',id:0},c,epoch)
  for(let i=1;i<=12;i++){
   const id='ex'+String(i).padStart(2,'0')
   assert(unlocked(p,byId[id],c),id)
   seen.add(id)
   if(i===10){apply(p,{op:'decision',id:1},c,epoch);continue}
   const run=start(p,{id,loan:true},c,epoch)
   const {inputs}=testDrive(byId[id],run.spec,id==="ex12"?4:-3.7)
   const out=perform(p,{op:'finish',key:run.key,inputs},c,epoch+250000)
   assert(out.ok,id)
  }
  apply(p,{op:'legacy',id:team},c,epoch)
  ends.add(p.endings.at(-1));assert(p.cars.includes('zero'));assert.equal(p.ads.n,0)
  apply(p,{op:'replay'},c,epoch)
  assert(p.cars.includes('zero')&&p.cursor===21&&p.team===-1)
 }
 assert.equal(seen.size,172);assert.equal(ends.size,12)
})
test('all event, side and tuning objectives reachable with free cars',()=>{
 for(const m of C.missions.filter(m=>['side','tech','event','special'].includes(m.kind)))
  assert([-3.7,-4.5,4].some(x=>testDrive(m,undefined,x).ok),m.id)
})
test('iOS bundled engine replays on validation service without accepting client result claims',()=>{
 const m=byId.m01,spec=setup(player())
 const a=ios.start({mid:m.id,track:0,grid:[{spec}]})
 assert.equal(a.grid.length,6)
 let tick
 for(let i=0;i<6000;i++){tick=ios.advance([0]);if(tick.end)break}
 const state=makeRace(m,[spec],C.npc)
 assert(Math.abs(replay(state,tick.inputs).time-tick.state.cars[0][13])<=.00551)
 assert.deepEqual(frame(state),tick.state)
 assert.throws(()=>replay(makeRace(m,[spec],C.npc),[[127,5]]))
 assert.throws(()=>replay(makeRace(m,[spec],C.npc),[[0,6001]]))
})
test('1-6 player awards, no AI ranking',()=>{
 for(let n=1;n<=6;n++){
  const p=player()
  const out=finish(p,byId.play2,{time:80,place:1,humanPlace:1,drift:0},c,n,n>1)
  assert.equal(out.gold,Math.round([0,.4,.6,.7,.8,.9,1][n]*1400))
  if(n===1)assert.equal(p.rating,1000)
 }
})
test('EX Xuan is 000 with fixed homologation; retirement and replay choices persist',()=>{
 const m=byId.ex12
 const s=makeRace(m,[setup(player())],C.npc)
 assert.equal(s.grid[1].id,'zero');assert.equal(s.grid[1].pi,1060)
 assert.equal(s.grid[1].skill,98);assert.equal(s.grid[1].miss,2)
 assert.deepEqual(s.grid[1].stats,[108,106,105,104,107,105])
 const x=player();x.ex=12
 for(let i=0;i<3;i++)finish(x,m,{time:67.5,drift:510,place:1,hits:i,boost:5},c)
 assert(x.badges.includes('signature')&&x.badges.includes('beyond')&&x.cars.includes('zero'))
 assert(unlocked(x,byId.x3,c));assert.equal(unlocked(x,byId.x4,late),false)
})
test('all five pick-ups affect car state and consume exactly once',()=>{
 for(let item=1;item<=5;item++){
  const s=makeRace(byId.play3,[setup(player())],C.npc)
  const k=s.cars[0];k.item=item
  step(s,[{steer:0,use:true}])
  assert.equal(k.item,0)
  if(item===1||item===5)assert(k.thrust>0)
  if(item===2||item===5)assert(k.shield>0)
  if(item===3)assert(s.cars.some(t=>t.slow>0))
  if(item===4)assert.equal(k.n,100)
 }
})
test('all special car missions require ownership, 3 completions and the right loadout',()=>{
 const p=player(),m=byId.vn10
 assert.equal(unlocked(p,m,c),false)
 p.cars.push('n1')
 assert.throws(()=>start(p,{id:m.id},c,epoch))
 p.car='n1'
 for(let i=0;i<3;i++){
  assert(!unlocked(p,byId.vn11,c))
  finish(p,m,{time:84,drift:0,hits:0,boost:0,place:1},c)
 }
 assert(unlocked(p,byId.vn11,c));assert(p.badges.includes('vn10'))
})

