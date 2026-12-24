// SPDX-License-Identifier: AGPL-3.0-only
// 畫面寫什麼就真的給什麼；看廣告拿不到更高的性能。雲端建置會跑這份。
import test from 'node:test';import assert from 'node:assert/strict'
import {readFileSync,existsSync} from 'node:fs'
import {C,byId,profile,setup,draw,apply,refresh,finish,clock} from '../server/domain.mjs'
import {transact} from '../server/service.mjs'
import {deviceAction} from '../ios/engine.mjs'
import {drive} from './arcade-pilot.mjs'
import {makeRace} from '../server/race.mjs'
const T=Date.UTC(2026,11,24,4),c=clock(T,Date.UTC(2026,11,14)),week=C.weeks[c.w-1],shop=readFileSync('app/yard.gd','utf8'),menus=['main','menu','yard','tour'].map(f=>readFileSync('app/'+f+'.gd','utf8')).join('\n')
const base={tour:1,series:1,chronicle:1,hull:1,handling:20},hit=()=>0,miss=()=>.999
const player=()=>{const p=profile();refresh(p,c);p.wallet[3]=50;return p}
const pull=(p,pool,r)=>{const target=[week.fleet[0],week.parts[0].id,week.stickers[0]][pool-3],was=p.metal,out=draw(p,{pool,target,count:1,week:c.cycle},c,r);return [p.metal-was,out[0]]}

test('a missed limited draw pays the materials the screen promises',()=>{
 for(const [pool,n,said] of [[3,3,'指定車 12%，3 份材料 88%'],[4,5,'指定配件 25%，5 份材料 75%'],[5,3,'指定貼紙 50%，3 份材料 50%']]){
  const p=player(),[got,out]=pull(p,pool,miss)
  assert.equal(got,n,'池 '+pool);assert.equal(out,'metal'+n)
  assert(shop.includes(said),'機率說明少了「'+said+'」')
 }
 // 抽完的畫面直接用這個數字，看廣告前的說明也一樣
 assert(shop.includes('str(z).trim_prefix("metal")')&&shop.includes('沒抽中會給材料：限定車種和痛車貼紙 3 份，特殊改裝 5 份'))
})
test('winning something already owned pays what the screen says',()=>{
 let p=player();pull(p,5,hit);assert.deepEqual(p.decals,[week.stickers[0]])
 assert.deepEqual(pull(p,5,hit),[5,'metal5']);assert.equal(p.decals.length,1)
 assert(shop.includes('已經有這張貼紙時，抽中換成 5 份材料')&&shop.includes('已經有這張貼紙，換成材料'))
 p=player();pull(p,3,hit);assert.deepEqual(pull(p,3,hit),[12,week.fleet[0]])
 assert(shop.includes('已經有這台車時，抽中換成 12 份材料')&&shop.includes('已經有了，換成 12 份材料'))
})
test('pigment in an older save becomes materials one for one, once',()=>{
 const old=player();old.ink=38;old.metal=20
 const act=(save,op,now)=>{const r=deviceAction(save,{op,...base},'k'+now,now);assert.equal(r.error,undefined);return r}
 let r=act(JSON.stringify(old),'profile',T);assert.equal(r.payload.p.metal,58);assert(!('ink' in r.payload.p)&&!('ink' in profile()))
 for(let i=1;i<5;i++){r=act(r.data,'profile',T+i*86400000);assert.equal(r.payload.p.metal,58,'第 '+i+' 次又領到')}
 // 雲端車庫走同一套。沒有這個欄位的存檔和數字壞掉的都不受影響。
 const a=transact(old,{op:'profile'},T).p;assert.equal(a.metal,58);assert.equal(transact(a,{op:'profile'},T+9).p.metal,58)
 for(const ink of [undefined,null,0,-4]){const p=player();p.metal=20;p.ink=ink;refresh(p,c);assert.equal(p.metal,20)}
})

// 不看廣告拿不到的：每週限定車（weekly）和 SS+ 配件（t 5）。限定券只有看廣告會給。
const AD=car=>car.source==='weekly'
const fit=(car,t,kind,value)=>{const p=profile();p.car=car;p.cars=[car];for(let slot=0;slot<9;slot++){const id=++p.serial;p.parts.push({id,t,slot,src:'x',model:'',level:10,mods:Array.from({length:[0,1,1,2,3,3][t]},()=>[kind,value])});p.equip[slot]=id}return p}
test('limited tickets come from ads only',()=>{
 const p=player(),was=p.wallet[3];p.daily.n=9;p.daily.drift=9e3;p.daily.cars=['a','b'];p.daily.online=9;Object.assign(p.weekly,{n:99,tracks:[1,2,3,4,5],top:9,tech:9})
 for(let id=0;id<8;id++)apply(p,{op:'claim',id},c,T)
 for(const m of C.missions.filter(m=>['main','event','tech'].includes(m.kind)).slice(0,60))finish(p,m,{time:60,place:1,hits:0,drift:500,boost:5},c)
 assert.equal(p.wallet[3],was)
})
test('every car with every part tier: ads never raise the ceiling',()=>{
 const best={free:{pi:0},ads:{pi:0}},perCar={}
 for(const car of Object.values(C.cars))for(const t of [0,1,2,3,4,5])for(let kind=0;kind<7;kind++)for(const value of [0,9,10]){
  const s=setup(fit(car.id,t,kind,value)),ranked=setup(fit(car.id,t,kind,value),true),side=AD(car)||t===5?'ads':'free'
  assert(s.pi<=1000&&s.delta===0,car.id+' 配件 '+t+' 性能 '+s.pi);assert.equal(ranked.pi,s.pi)
  best[side].pi=Math.max(best[side].pi,s.pi)
  s.stats.forEach((v,i)=>{const k=kind+'/'+i;best[side][k]=Math.max(best[side][k]||0,v)})
  if(t>3)(perCar[car.id+kind+value]??=[]).push(JSON.stringify(s))
 }
 assert.equal(best.free.pi,1000)
 for(const k of Object.keys(best.ads))assert(best.ads[k]<=best.free[k],'看廣告的上限比較高 '+k+' '+best.ads[k]+' > '+best.free[k])
 // 同一台車裝 SS+ 和裝 SS，副屬性一樣時每一項數值都一樣
 for(const [k,v] of Object.entries(perCar))assert.equal(new Set(v).size,1,k)
 // 每台限定車都找得到一台不看廣告的車，六項全部不輸它
 const free=Object.values(C.cars).filter(x=>!AD(x));for(const w of Object.values(C.cars).filter(AD))assert(free.some(f=>f.stats.every((v,i)=>v>=w.stats[i])),w.id)
})
test('on an empty track the fastest car without ads is never slower than the fastest one with ads',()=>{
 const spec=(id,t,kind)=>({...setup(fit(id,t,kind,t===5?10:9)),series:1,hull:1,handling:20,motion:3,era:'0'.repeat(16)}),top=Object.values(C.cars).filter(x=>x.tier===4)
 for(const id of ['m80','play2']){
  const m={...byId[id],rivals:[]},best={free:1e9,ads:1e9}
  for(const car of top)for(const kind of [0,5])for(const t of [4,5]){const side=AD(car)||t===5?'ads':'free',time=drive(m,{spec:spec(car.id,t,kind),lane:0}).res.time;if(time)best[side]=Math.min(best[side],time)}
  assert(best.free<=best.ads,id+' 不看廣告 '+best.free+' 秒，看廣告 '+best.ads+' 秒')
 }
})
test('SS+ parts roll the same bonuses as SS parts',()=>{
 const range=t=>{const p=player();p.metal=1e6;const seen=[];for(let i=0;i<400;i++){const q=player();q.wallet[2]=1;q.pity[2]=29;const [z]=t===5?draw(q,{pool:4,target:week.parts[0].id,count:1,week:c.cycle},c,()=>(i%20)/80):draw(q,{pool:2,count:1,week:c.cycle},c,()=>(i%20)/80);assert.equal(z.t,t)
   z.id=1;q.parts=[z];q.metal=8;apply(q,{op:'tune',mode:'roll',id:1,lock:-1},c,T,()=>(i%100)/100);seen.push(...z.mods.map(m=>m[1]))}return [Math.min(...seen),Math.max(...seen)]}
 assert.deepEqual(range(5),range(4))
})
test('owners keep every car, part and bonus',()=>{
 const p=player();p.cars.push('w01');p.car='w01';p.parts.push({id:1,t:5,slot:0,src:'weekly',model:'p01',level:10,mods:[[0,10],[1,10],[2,6]]});p.serial=1;p.equip[0]=1
 const r=deviceAction(JSON.stringify(p),{op:'profile',...base},'k',T).payload.p
 assert.deepEqual([r.cars,r.car,r.parts,r.equip],[p.cars,p.car,p.parts,{0:1}])
})

test('a borrowed car only matches its rivals; a car you tuned pulls away from them',()=>{
 for(const m of C.missions.filter(m=>['main','apex','tour','tech'].includes(m.kind)&&m.goal!=='choice')){
  const p=player();Object.assign(p,{cursor:m.order||82,ex:m.stage+1,endings:[0],team:Math.max(0,m.team??0)});for(const x of C.missions)if(x!==m)p.wins[x.id]=1
  const run=transact(p,{op:'start',id:m.id,loan:true,motion:3,tour:1,series:1,chronicle:1,hull:1,handling:20},T).payload.out,race=makeRace(m,[run.spec],C.npc,run.track)
  assert.equal(run.spec.pi,Math.min(1000,m.pi),m.id);assert.equal(race.grid[0].edge,undefined,m.id+' 借車不該有優勢')
 }
 const m=byId.m45a,fast=pi=>drive({...m,rivals:[]},{spec:{...setup(profile(),false,pi),id:'c05',series:1,hull:1,handling:20,motion:3,era:'0'.repeat(16)},lane:0}).res.time
 assert(fast(m.pi)-fast(m.pi+60)>1,'高 60 要看得出快');assert(fast(m.pi+60)-fast(m.pi+120)>.8,'高 120 要再快')
 assert(!/pi\+50/.test(menus))
})
test('nothing pretends to be a ranked ladder, a server feature or an unfinished entry',()=>{
 assert(!/排位/.test(readFileSync('app/data/catalog.json','utf8')))
 for(const word of ['排位','籌備中','真人','好友房','rankSetup','改色材料','雲端車庫'])assert(!menus.includes(word),word)
})
test('the ad button says it is an ad and what it gives',()=>{assert(shop.includes('"看廣告領 1 張券","Watch ad for 1 ticket"')&&shop.includes('看完一支廣告，領 1 張限定券'))})
test('a backup made on one phone opens on another with nothing lost, and bad ones are refused',()=>{
 for(const f of ['new','early','mid','late','team']){
  const save=JSON.parse(deviceAction(readFileSync('tests/saves-22/'+f+'.json','utf8'),{op:'profile',...base},'k',T).data),out=deviceAction(JSON.stringify(save),{op:'export'},'k',T).payload.save,r=deviceAction('',{op:'import',save:out},'k',T)
  assert.equal(r.error,undefined,f);const got=JSON.parse(r.data);save.run=got.run=null;assert.deepEqual(got,save,f)
 }
 const good=JSON.parse(deviceAction('',{op:'profile',...base},'k',T).data),broken=[x=>x.cars.push('nope'),x=>x.car='w01',x=>x.gold=-1,x=>x.gold='9',x=>x.wallet=[1],x=>x.parts=[{id:1,t:9,slot:0,level:1,mods:[]}],x=>x.wins={zz:1},x=>delete x.daily,x=>x.cursor=0]
 for(const change of broken){const x=structuredClone(good);change(x);assert.equal(deviceAction('',{op:'import',save:JSON.stringify(x)},'k',T).error,'backup',String(change))}
 for(const text of ['','{','null','[]',undefined])assert.equal(deviceAction('',{op:'import',save:text},'k',T).error,'backup');assert.equal(deviceAction('',{op:'import',save:JSON.stringify({...good,version:3})},'k',T).error,'backup_new')
})
