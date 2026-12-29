import C from '../app/data/catalog.json' with {type:'json'}
import {matchCode} from './codes.mjs'
import {awardDuel} from './duels34.mjs'
import {saveEvent} from './events35.mjs'
import {validCup} from './cup37.mjs'
export {C}
export const byId=Object.fromEntries(C.missions.map(m=>[m.id,m]))
export const guard=(ok,error='invalid')=>{if(!ok)throw Error(error)}
export const clamp=(v,a,b)=>Math.min(b,Math.max(a,v))
export const rand=()=>crypto.getRandomValues(new Uint32Array(1))[0]/4294967296
const day=86400000
const maxPi=[350,480,650,820,1000]
const bonus=[8,7,8,7,8,7,7,6,8]
const stats=[0,1,1,3,3,2,0,4,5]
const owned=(p,c)=>p.cars.includes(c)
const take=(a,r)=>a[Math.floor(r()*a.length)]
const list=(n,f)=>Array.from({length:n},(_,i)=>f(i))
const B=C.bonuses
const GD=C.gachaDecal
const COMMON_BY_ID=Object.fromEntries(GD.common.map(x=>[x.id,x]))

export function clock(now,epoch){
 const d=Math.floor(now/day), cycle=Math.max(0,Math.floor((now-epoch)/(day*7)))
 // After the release calendar, rerun only non-retired drops.
 return {d,cycle,w:cycle%12+1,expiry:epoch+(cycle+1)*7*day,season:Math.floor(cycle/4),month:new Date(now).toISOString().slice(0,7),anniversary:cycle%52===0}
}
export function profile(){
 const starter=B.starterCar||'c06'
 return {version:2,intro31:0,introTuned:false,races31:0,bodykits:{},tour:{},car:starter,cars:[starter],gold:5000,metal:20,xp:0,rating:1000,
  wallet:[100,3,5,0],pity:[0,0,0,0,0,0],draws:0,parts:[],serial:0,equip:{},paint:{},decals:[],
  wraps:B.basicWraps.slice(),shards:0,decalPity:0,cosmetics27:{owned:[],mini:'',plate:'',horn:'',nitroColor:'',founder:false},
  totalDrift:0,winStreak:0,bestStreak:0,totalWeekly:0,nextBoost:0,lossStreak:{id:'',n:0},
  redeemed:[],codeLock:{fails:0,until:0},ssTickets:0,gm:false,founderLook:false,
  wins:{},bests:{},trust:0,points:0,team:-1,cursor:1,ex:1,choice:0,endings:[],badges:[],
  ads:{d:-1,n:0,last:0},daily:{},weekly:{},season:{},grants:[],run:null}
}
function grant(p,id){if(!owned(p,id))p.cars.push(id);else p.metal+=12}
function badge(p,id){if(!p.badges.includes(id))p.badges.push(id)}
function modifier(t,r){let lo=[0,1,3,3,4,4][t],hi=[0,3,5,7,9,9][t];return [Math.floor(r()*7),lo+Math.floor(r()*(hi-lo+1))]}
function part(p,t,slot,src,r,model=''){
 const id=++p.serial,mods=list([0,1,1,2,3,3][t],()=>modifier(t,r))
 const o={id,t,slot,src,model,mods,level:1,locked:false}
 p.parts.push(o);return o
}
export function partScore(item){
 const base=(bonus[item.slot]-[6,5,4,2,0,0][item.t])*(.5+item.level*.05)
 const mods=(item.mods||[]).reduce((s,[,v])=>s+Math.min(v,9)*.1,0)
 const adExtra=item.t===5?base*B.adPartExtraPct*8:0
 return +(base+mods+adExtra).toFixed(4)
}
export function isPartProtected(p,item){
 if(!item)return true
 if(item.src==='intro31'&&p.intro31===3)return true
 if(item.locked)return true
 if(item.src==='black21'||item.src==='weekly'||item.t>=5)return true
 return Object.values(p.equip||{}).some(v=>Number(v)===Number(item.id))
}
export function rotation(ctx){
 const a=C.weeks[ctx.w-1]
 if(ctx.cycle<12)return a
 return {...a,fleet:a.fleet.filter(x=>!C.cars[x].retired)}
}
export function turn(was,now,slack=0){return !(was>=0)||now>was?'new':now<was-slack?'back':''}
function equippedPart(p){
 return p.parts.find(item=>p.equip[item.slot]===item.id)
}
// Older saves can contain a partial task record for the current day or week.
// Keep existing counters and claimed reward IDs. Do not reset the period to
// recover a missing field: doing that could pay a completed task twice.
function normalizeTasks(p){
 const check=v=>guard(v,'backup')
 const count=n=>Number.isSafeInteger(n)&&n>=0&&n<=1e12
 const record=(row,stamp,counters,lists)=>{
  check(row&&typeof row==='object'&&!Array.isArray(row))
  if(!Object.hasOwn(row,stamp)){
   check(Object.keys(row).length===0)
   return
  }
  check(count(row[stamp]))
  for(const key of counters){
   if(!Object.hasOwn(row,key))row[key]=0
   check(count(row[key]))
  }
  for(const [key,valid] of Object.entries(lists)){
   if(!Object.hasOwn(row,key))row[key]=[]
   const values=row[key]
   check(Array.isArray(values)&&values.every(valid)&&new Set(values).size===values.length)
  }
 }
 const d=p.daily,w=p.weekly
 const id=v=>typeof v==='string'&&v.length>0&&v.length<=64
 const track=v=>Number.isInteger(v)&&v>=0&&v<C.places.length
 const hadDaily=Object.hasOwn(d,'claims'),hadWeekly=Object.hasOwn(w,'claims')
 record(d,'d',['n','drift','online','nitro'],{cars:id,claims:v=>Number.isInteger(v)&&v>=0&&v<=3})
 record(w,'id',['n','top','tech'],{tracks:track,done:id,claims:v=>Number.isInteger(v)&&v>=4&&v<=7})
 if(Object.hasOwn(d,'clean'))check(count(d.clean))
 // Missing claim history with completed goals is ambiguous. Fail the import
 // before replacing the on-device save rather than minting duplicate rewards.
 check(hadDaily||!(d.n>=1||d.drift>=30||d.nitro>=1))
 check(hadWeekly||!(w.n>=5||w.tracks?.length>=3||w.top>=3))
}
// Six goals, with the original eight reward IDs. When two old goals merge,
// pay only the missing component, even across backup/restore.
function collectTasks(p,c){
 const d=p.daily,w=p.weekly,ids=[]
 const ready=[d.n>=1,d.drift>=30,d.nitro>=1,d.nitro>=1,w.n>=5,w.tracks.length>=3,w.top>=3,w.top>=3]
 for(const [i,done] of ready.entries()){
  const claimed=(i<4?d:w).claims
  if(!done||claimed.includes(i))continue
  claimed.push(i);ids.push(i)
  if(i===0)p.gold+=3000
  if(i===1||i===6)p.metal+=i===1?10:30
  if(i===2||i===5)p.wallet[2]+=i===2?1:5
  if(i===3||i===4)p.wallet[1]+=i===3?1:5
  if(i===7)badge(p,'tech-'+c.cycle)
 }
 return ids
}
export function refresh(p,c){
 normalizeTasks(p)
 p.tour??={};p.bodykits??={};p.version=2
 // New profiles explicitly start at zero. Every older profile, including
 // one that never finished a race, keeps immediate access to Race World.
 p.intro31??=4
 p.introTuned=!!equippedPart(p)
 p.races31??=Object.entries(p.wins||{}).reduce((n,[id,wins])=>n+(id==='ex10'?0:wins),0)
 // Old times and gate counts cannot be compared with these routes. Keep the
 // archive in the save itself, including when the player moves via backup.
 if(!p.legacy31){
  const archive=p.legacy31={bests:p.bests||{},tour:{}}
  p.bests={}
  for(const [id,record] of Object.entries(p.tour)){
   archive.tour[id]={fastest:record.fastest||0,score:record.score||0,tries:record.tries||0}
   record.fastest=record.score=record.tries=0
  }
  if(p.season.cup){
   archive.cup=p.season.cup;archive.season=p.season.id
   delete p.season.cup
  }
 }
 // Each layout revision owns a separate leaderboard. Keep the pre-31
 // snapshot intact, including when an old backup skips the last release.
 if(!p.legacy32){
  const a=p.legacy32={bests:p.bests||{},trackBests:p.trackBests||{},tour:{}}
  p.bests={};p.trackBests={}
  for(const [id,r] of Object.entries(p.tour)){
   a.tour[id]={fastest:r.fastest||0,score:r.score||0,tries:r.tries||0}
   r.fastest=r.score=r.tries=0
  }
  if(p.season.cup){a.cup=p.season.cup;a.season=p.season.id;delete p.season.cup}
  if(p.campaign21?.bests){a.black=p.campaign21.bests;p.campaign21.bests={}}
 }
 p.passages32??={}
 p.duels34??={}
 p.trackBests??={}
 // Preserve everything existing players already owned or used (wraps, decals, cars).
 if(!Array.isArray(p.wraps)){
  const legacy=Object.keys(p.wins||{}).length>0||(p.xp||0)>0||(p.cars||[]).length>1||Object.keys(p.films||{}).length>0
  p.wraps=legacy?[0,1,2,3,4,5]:B.basicWraps.slice()
 }
 for(const f of Object.values(p.films||{}))if(Number.isInteger(f)&&f>=0&&f<=5&&!p.wraps.includes(f))p.wraps.push(f)
 p.shards??=0;p.decalPity??=0;p.commonRun??=0
 p.cosmetics27??={owned:[],mini:'',plate:'',horn:'',nitroColor:'',founder:false}
 p.cosmetics27.owned??=[]
 p.totalDrift??=0;p.winStreak??=0;p.bestStreak??=0;p.totalWeekly??=0
 p.nextBoost??=0;p.lossStreak??={id:'',n:0}
 p.redeemed??=[];p.codeLock??={fails:0,until:0};p.ssTickets??=0
 p.gm=!!p.gm;p.founderLook=!!p.founderLook
 const ads=turn(p.ads.d,c.d,2),daily=turn(p.daily.d,c.d,2),weekly=turn(p.weekly.id,c.cycle,1),season=turn(p.season.id,c.season)
 if(ads==='new')p.ads={d:c.d,n:0,last:p.ads.last}
 if(ads==='back')p.ads={d:c.d,n:p.ads.n,last:Math.min(p.ads.last,c.d*day)}
 if(daily==='new')p.daily={d:c.d,n:0,drift:0,cars:[],online:0,claims:[]}
 if(daily==='back')p.daily.d=c.d
 if(weekly==='new')p.weekly={id:c.cycle,n:0,tracks:[],top:0,tech:0,claims:[],done:[]}
 if(weekly==='back')p.weekly.id=c.cycle
 if(season==='new')p.season={id:c.season,points:0}
 if(season==='back')p.season.id=c.season
 p.daily.nitro??=0
 collectTasks(p,c)
 if(p.ink>0)p.metal+=Math.floor(p.ink)
 delete p.ink
}
function validKit(kit){
 const limits=kit?.length===5?C.league.legacySlots:C.league.slots
 return Array.isArray(kit)&&kit.length===limits.length&&limits.every((n,i)=>Number.isInteger(kit[i])&&kit[i]>=0&&kit[i]<n)
}
export function restore(text){
 let p
 try{p=JSON.parse(text)}catch{throw Error('backup')}
 const ok=(v)=>guard(v,'backup'),whole=(v,hi=1e12)=>Number.isSafeInteger(v)&&v>=0&&v<=hi,plain=v=>!!v&&typeof v==='object'&&!Array.isArray(v)
 ok(plain(p));guard(!(p.version>2),'backup_new')
 ok([1,2].includes(p.version)&&Array.isArray(p.cars)&&p.cars.length>0&&p.cars.length<=Object.keys(C.cars).length&&new Set(p.cars).size===p.cars.length&&p.cars.every(id=>typeof id==='string'&&Object.hasOwn(C.cars,id))&&p.cars.includes(p.car))
 ok([p.gold,p.metal,p.xp,p.draws,p.serial,p.trust,p.points].every(v=>whole(v))&&whole(p.cursor,82)&&p.cursor>0&&whole(p.ex,14)&&Number.isInteger(p.team)&&p.team>=-1&&p.team<3)
 ok(Array.isArray(p.wallet)&&p.wallet.length===4&&p.wallet.every(v=>whole(v,1e6))&&Array.isArray(p.pity)&&p.pity.length===6&&p.pity.every(v=>whole(v,100)))
 ok(Array.isArray(p.parts)&&p.parts.length<20000&&p.parts.every(z=>plain(z)&&whole(z.id)&&whole(z.t,5)&&whole(z.slot,8)&&whole(z.level,10)&&z.level>0&&(z.locked===undefined||typeof z.locked==='boolean')&&Array.isArray(z.mods)&&z.mods.length<=3&&z.mods.every(m=>Array.isArray(m)&&whole(m[0],6)&&whole(m[1],10)))&&new Set(p.parts.map(z=>z.id)).size===p.parts.length&&p.parts.every(z=>z.id<=p.serial))
 ok([p.wins,p.bests,p.equip,p.paint,p.ads,p.daily,p.weekly,p.season].every(plain)&&Object.entries(p.wins).every(([id,n])=>Object.hasOwn(byId,id)&&whole(n)))
 normalizeTasks(p)
 ok((p.ads.d===-1||whole(p.ads.d))&&whole(p.ads.n,5)&&whole(p.ads.last,Number.MAX_SAFE_INTEGER))
 if(p.legacy32!==undefined)ok(plain(p.legacy32)&&plain(p.legacy32.bests)&&plain(p.legacy32.tour)&&plain(p.legacy32.trackBests))
 if(p.passages32!==undefined)ok(plain(p.passages32)&&Object.entries(p.passages32).every(([id,n])=>/^(?:[0-9]|1[0-7])-[12]$/.test(id)&&n===1))
 if(p.legacy31!==undefined)ok(plain(p.legacy31)&&plain(p.legacy31.bests)&&plain(p.legacy31.tour))
 if(p.trackBests!==undefined)ok(plain(p.trackBests)&&Object.values(p.trackBests).every(plain))
 if(p.intro31!==undefined)ok(whole(p.intro31,4))
 if(p.cup37!==undefined)ok(validCup(p.cup37,C.cars))
 if(p.rivals35!==undefined){
  const {lead,people}=p.rivals35||{}
  ok(plain(p.rivals35)&&whole(lead,15)&&plain(people)&&Object.hasOwn(people,lead))
  for(const [id,r] of Object.entries(people)){
   ok(whole(Number(id),15)&&String(Number(id))===id&&plain(r)&&
    [r.wins,r.losses,r.ties,r.best].every(v=>whole(v))&&[-1,0,1].includes(r.last)&&
    r[r.last===1?'wins':r.last===-1?'losses':'ties']>0&&['chase','drift'].includes(r.mode)&&
    Number.isFinite(r.fastest)&&r.fastest>=0&&r.fastest<=240)
  }
 }
 if(p.duels34!==undefined){
  ok(plain(p.duels34))
  for(const [id,z] of Object.entries(p.duels34)){
   const d=C.duels34[Number(id)-1]
   ok(d&&String(d.id)===id&&plain(z)&&whole(z.stars,7)&&(z.stars&1)&&
    Number.isFinite(z.best)&&z.best>0&&z.best<=240&&(d.id===1||p.duels34[d.id-1]))
  }
 }
 if(p.races31!==undefined)ok(whole(p.races31))
 ok([p.decals,p.endings,p.badges,p.grants].every(Array.isArray)&&p.decals.every(id=>Object.hasOwn(C.decals,id)))
 if(p.bodykits!==undefined)ok(plain(p.bodykits)&&Object.entries(p.bodykits).every(([id,kit])=>Object.hasOwn(C.cars,id)&&validKit(kit)))
 if(p.shards!==undefined)ok(whole(p.shards,1e7))
 if(p.decalPity!==undefined)ok(whole(p.decalPity,GD.legendaryPity))
 if(p.commonRun!==undefined)ok(whole(p.commonRun,9))
 if(p.ssTickets!==undefined)ok(whole(p.ssTickets,1000))
 if(p.nextBoost!==undefined)ok(whole(p.nextBoost,20))
 if(p.redeemed!==undefined)ok(Array.isArray(p.redeemed)&&p.redeemed.every(x=>typeof x==='string'&&x.length<=32))
 if(p.wraps!==undefined)ok(Array.isArray(p.wraps)&&p.wraps.every(x=>Number.isInteger(x)&&x>=0&&x<=5))
 if(p.gm!==undefined)ok(typeof p.gm==='boolean')
 if(p.founderLook!==undefined)ok(typeof p.founderLook==='boolean')
 p.run=null
 return p
}
export function adCredit(p,c,now,transaction){
 guard(typeof transaction==='string'&&transaction.length>0&&!p.grants.includes(transaction),'duplicate')
 guard(p.ads.n<5&&now-p.ads.last>=120000,'cooldown')
 p.ads.n++;p.ads.last=now;p.wallet[3]++;p.nextBoost=Math.min(5,(p.nextBoost||0)+1);p.grants=[transaction,...p.grants.slice(0,19)]
}
function addBonus(arr,entry){
 if(!entry||entry.stat<0)return 0
 let tot=0
 if(entry.pct>0){arr[entry.stat]+=entry.pct;tot+=entry.pct}
 if(entry.stat2>=0&&entry.pct2>0){arr[entry.stat2]+=entry.pct2;tot+=entry.pct2}
 return tot
}
// Computes full car performance including parts, bodykit + set bonus, cosmetics (<=5% free cap),
// and ad-sourced bonuses (hard-capped at <=8% above equivalent free build).
export function setup(p,ranked=false,loan=0,carOverride=null){
 const carId=carOverride||p.car
 const car=C.cars[carId]
 if(loan){
  const v=clamp(Math.round(60+(loan-250)*.037),60,88)
  return {id:'loan',pi:Math.floor(loan),base:Math.floor(loan),delta:0,stats:[v,v,v,v,v,v]}
 }
 const freeStats=car.stats.slice()
 let freePower=0
 const srcCounts={}
 let adPartExtraPct=0
 const adStatPct=[0,0,0,0,0,0]
 for(const item of p.parts||[]){
  const {id,slot,t,level,mods,src}=item
  if(Number(p.equip?.[slot])!==Number(id))continue
  const base=(bonus[slot]-[6,5,4,2,0,0][t])*(.5+level*.05)
  freeStats[stats[slot]]+=base;freePower+=base
  srcCounts[src]=(srcCounts[src]||0)+1
  for(const [k,v]of mods||[]){
   const q=Math.min(v,9)*.1
   freeStats[[1,1,3,2,3,5,4][k]]+=q;freePower+=q
  }
  if(t===5){
   // Ad-exclusive SS+ part adds +2.5% extra stat/power over equivalent free SS part.
   adPartExtraPct+=B.adPartExtraPct
   adStatPct[stats[slot]]+=B.adPartExtraPct
  }
 }
 // Part set bonus (4+ or 6+ equipped parts from the same series)
 const maxSameSrc=Math.max(0,...Object.values(srcCounts))
 const partSetPct=maxSameSrc>=6?B.partSet6Pct:maxSameSrc>=4?B.partSet4Pct:0
 // Keep the original three-part set intact. Extra hardware has its own stat direction.
 const kit=p.bodykits?.[carId]||car.kit||[0,0,0,0,0]
 const kitPctByStat=[0,0,0,0,0,0]
 let kitPct=0
 kitPct+=addBonus(kitPctByStat,B.wheel[kit[1]||0])
 kitPct+=addBonus(kitPctByStat,B.wing[kit[2]||0])
 kitPct+=addBonus(kitPctByStat,B.aero[kit[3]||0])
 kitPct+=addBonus(kitPctByStat,B.exhaust[kit[5]||0])
 kitPct+=addBonus(kitPctByStat,B.hood[kit[6]||0])
 let kitSetPct=0
 if(kit[1]>0&&kit[2]>0&&kit[3]>0){
  const matched=(kit[1]===kit[2]&&(kit[3]===kit[1]||(kit[1]===3&&kit[3]===2)))
  kitSetPct=matched?B.kitSetMatchedPct:B.kitSetMixedPct
 }
 // Free cosmetics (paint, stripes, free wraps, free decals, common cosmetics, founder set) capped at <=5%
 const freeCosByStat=[0,0,0,0,0,0]
 let freeCosTotal=0
 freeCosTotal+=addBonus(freeCosByStat,B.paint[kit[0]||0])
 freeCosTotal+=addBonus(freeCosByStat,B.stripe[kit[4]||0])
 const film=p.films?.[carId]??(p.wraps?.includes(0)?0:5)
 const filmBonus=B.film[film]
 if(filmBonus)freeCosTotal+=addBonus(freeCosByStat,filmBonus)
 const activePaint=p.paint?.[carId]?.sets?.[p.paint?.[carId]?.active]
 let adCosPct=0
 if(activePaint&&C.decals[activePaint.decal]){
  const d=C.decals[activePaint.decal]
  if(d.adTier){
   adCosPct+=B.adDecalPct
   adStatPct[d.stat]+=B.adDecalPct
  }else{
   freeCosByStat[d.stat]+=d.pct;freeCosTotal+=d.pct
  }
 }
 const c27=p.cosmetics27||{}
 for(const k of ['mini','plate','horn','nitroColor']){
  const item=COMMON_BY_ID[c27[k]]
  if(item&&c27.owned?.includes(item.id))freeCosTotal+=addBonus(freeCosByStat,item)
 }
 if(p.founderLook&&c27.founder)freeCosTotal+=addBonus(freeCosByStat,B.founder)
 const cosScale=freeCosTotal>B.freeCosmeticCap?B.freeCosmeticCap/freeCosTotal:1
 const cappedCosTotal=Math.min(freeCosTotal,B.freeCosmeticCap)
 for(let i=0;i<6;i++){
  const mult=1+partSetPct+kitPctByStat[i]+kitSetPct+freeCosByStat[i]*cosScale
  freeStats[i]=+(freeStats[i]*mult).toFixed(3)
 }
 const cap=maxPi[car.tier]
 const basePartsPi=Math.round(car.pi+(cap-car.pi)*freePower/60)
 const stylePct=partSetPct+kitPct+kitSetPct+cappedCosTotal
 const stylePi=Math.round(car.pi*stylePct*0.55)
 const freePi=Math.floor(Math.min(cap,basePartsPi+stylePi))
 // Hard-code ad power cap: at most +8% over the equivalent free build (both PI and every individual stat).
 const rawAdPct=adPartExtraPct+adCosPct
 const adPct=Math.min(B.adPowerCap,rawAdPct)
 const adStatScale=rawAdPct>B.adPowerCap&&rawAdPct>0?B.adPowerCap/rawAdPct:1
 const finalStats=freeStats.map((v,i)=>{
  const extra=Math.min(B.adPowerCap,adStatPct[i]*adStatScale)
  return +Math.min(v*(1+B.adPowerCap),v*(1+extra)).toFixed(3)
 })
 const maxAdPi=Math.floor(freePi*(1+B.adPowerCap))
 const tierAdCap=Math.floor(cap*(1+B.adPowerCap))
 const finalPi=Math.min(maxAdPi,tierAdCap,Math.floor(freePi*(1+adPct)))
 const delta=Math.max(0,finalPi-freePi)
 return {
  id:carId,pi:finalPi,base:freePi,delta,stats:finalStats,
  breakdown:{
   partPower:+freePower.toFixed(1),
   partSetPct:+(partSetPct*100).toFixed(1),
   kitPct:+(kitPct*100).toFixed(1),
   kitSetPct:+(kitSetPct*100).toFixed(1),
   cosPct:+(cappedCosTotal*100).toFixed(1),
   adPct:+(adPct*100).toFixed(1),
   adCapPct:Math.round(B.adPowerCap*100),
   freePi,stylePi
  }
 }
}
export function decalTaskProgress(p,id){
 const d=C.decals[id]
 if(!d||d.via!=='task'||!d.task)return [0,0]
 const t=d.task
 let cur=0
 if(t.kind==='chapter')cur=Math.floor(Math.max(p.races31||0,(p.cursor||1)-1)/10)
 else if(t.kind==='trust')cur=p.trust||0
 else if(t.kind==='drift')cur=Math.floor(p.totalDrift||0)
 else if(t.kind==='streak')cur=p.bestStreak||0
 else if(t.kind==='weekly')cur=p.totalWeekly||0
 return [cur,t.target]
}
export function storyProgress(p){
 return C.stories.roster.map(r=>r.ids.reduce((n,id,i)=>n===i&&p.wins[id]>0?n+1:n,0))
}
export function unlocked(p,m,c){
 if(!m)return false
 switch(m.kind){
 case 'main':return m.order===p.cursor&&(m.team<0||p.team===m.team)
 case 'side':return !m.stage||m.stage===1||p.wins['s'+String(m.person).padStart(2,'0')+(m.stage-2)]
 case 'tech':return !m.stage||p.wins['t'+m.slot+(m.stage-1)]
 case 'car':return owned(p,m.car)&&(!m.stage||(m.stage===1?p.wins['v'+m.car+0]>=3:p.wins['v'+m.car+1]))
 case 'special':return p.wins.ex12>0&&(m.stage!==4||c.anniversary)
 case 'event':return m.week===c.w
 case 'apex':return p.ex>=m.stage+1
 case 'chronicle':return !m.requires||p.wins[m.requires]>0
 case 'contract':return !m.requires||p.wins[m.requires]>0
 case 'tour':return m.requires.every(id=>p.wins[id]>0)
 case 'open':return true
 }
}
function weighted(r,percentages){
 let n=r()*percentages.reduce((a,b)=>a+b,0)
 for(const [i,pc]of percentages.entries()){n-=pc;if(n<0)return i}
 return percentages.length-1
}
export function draw(p,a,c,r=rand){
 const {pool:b,count:n,target}=a
 if(b===5){
  // 痛貼四級抽卡池：可用遊戲內配件券 (slot 2) 或看廣告的限定券 (slot 3)，支援單抽與十連！
  const slot=a.ticketSlot===2?2:3
  guard([1,10].includes(n)&&p.wallet[slot]>=n,'tickets')
  p.wallet[slot]-=n
  p.decalPity??=0;p.shards??=0;p.cosmetics27??={owned:[],mini:'',plate:'',horn:'',nitroColor:'',founder:false}
  const results=[]
  p.commonRun??=0
  for(let i=0;i<n;i++){
   p.decalPity++
   let rarity
   if(p.decalPity>=GD.legendaryPity){
    rarity=3
   }else if(p.commonRun>=9){
    rarity=1+weighted(r,GD.rates.slice(1))
   }else{
    rarity=weighted(r,GD.rates)
   }
   p.commonRun=rarity===0?p.commonRun+1:0
   if(rarity===3)p.decalPity=0
   if(rarity===0){
    const item=take(GD.common,r)
    if(item.kind==='gold'){
     p.gold+=item.amount
     results.push({kind:'common',id:item.id,rarity:0,dup:false,shards:0})
    }else if(item.kind==='metal'){
     p.metal+=item.amount
     results.push({kind:'common',id:item.id,rarity:0,dup:false,shards:0})
    }else{
     const dup=p.cosmetics27.owned.includes(item.id)
     if(dup){p.shards+=GD.shardYield[0]}
     else p.cosmetics27.owned.push(item.id)
     results.push({kind:'common',id:item.id,rarity:0,dup,shards:dup?GD.shardYield[0]:0})
    }
   }else{
    const listPool=rarity===1?GD.rare:rarity===2?GD.epic:GD.legendary
    const id=take(listPool,r)
    const dup=p.decals.includes(id)
    const sh=dup?GD.shardYield[rarity]:0
    if(dup)p.shards+=sh
    else p.decals.push(id)
    results.push({kind:'decal',id,rarity,dup,shards:sh})
   }
  }
  p.pity[5]=p.decalPity
  return results
 }
 const slot=Math.min(3,b)
 guard(Number.isInteger(b)&&b>=0&&b<5&&([1,10].includes(n)||b===0&&n>0&&n<=100&&n===p.wallet[0])&&p.wallet[slot]>=n&&(b<3||n===1),'tickets')
 const week=rotation(c), results=[]
 p.wallet[slot]-=n
 for(let i=0;i<n;i++){
  p.pity[b]++
  if(b===0){
   p.draws++
   const idx=(!p.cars.some(k=>k[0]==='n')&&p.draws===30)?0:weighted(r,[2,5,10,13,5,15,25,25])
   if(idx>=4)results.push(part(p,8-idx,Math.floor(r()*9),'rookie',r))
   else{
    const id=idx===0?take(['n1','n2','n3'],r):take(Object.values(C.cars).filter(k=>k.source==='standard'&&k.tier===4-idx),r).id
    grant(p,id);results.push(id)
   }
   if(idx===0)p.pity[0]=0
  }else if(b<=2){
   const tier=p.pity[b]>=(b===1?60:30)?4:4-weighted(r,b===1?[1.5,6.5,22,40,30]:[3,12,30,35,20])
   if(tier===4)p.pity[b]=0
   if(b===2)results.push(part(p,tier,Math.floor(r()*9),'standard',r))
   else{const id=take(Object.values(C.cars).filter(k=>k.source==='standard'&&k.tier===tier),r).id;grant(p,id);results.push(id)}
  }else{
   const l=[week.fleet,week.parts.map(x=>x.id)][b-3]
   guard(a.week===c.cycle&&l.includes(target),'rotation')
   if(p.pity[b]>=[8,4][b-3]||r()<[.12,.25][b-3]){
    p.pity[b]=0
    if(b===3)grant(p,target)
    if(b===4){results.push(part(p,5,week.parts.find(x=>x.id===target).slot,'weekly',r,target));continue}
    results.push(target)
   }else if(b===4){p.metal+=5;results.push('metal5')}
   else{p.metal+=3;results.push('metal3')}
  }
 }
 return results
}
export function passed(m,res){
 if(res.dnf||res.time>m.timeLimit)return false
 if(res.event35)return res.event35.ok
 if(m.challenge)return Number.isFinite(res.score)&&res.score>=m.challenge.target&&(!m.challenge.place||res.place<=m.challenge.place)
 const driftNeed=m.driftGoal??100,cleanMax=m.cleanMax??2
 return {finish:true,podium:res.place<=3,win:res.place===1,drift:res.drift>=driftNeed,clean:res.hits<=cleanMax,boost:res.boost>=1}[m.goal]===true
}
const uniq=(l,x)=>{if(!l.includes(x))l.push(x)}
// v30 capped speed at 125 m/s with up to 4% inside-line gain. Even a
// perfect old run took at least oldLength / 130 s. Only time reconstructed
// by the race engine counts, never menu time, pauses or an unfinished run.
export function racePay(amount,seconds,oldLength){
 if(!oldLength)return amount
 return Math.max(amount,Math.ceil(amount*seconds*130/oldLength))
}
export function finish(p,m,res,c,players=1,ranked=false,r=rand,boosted=false){
 guard(Number.isFinite(res.time)&&res.time>0&&res.place>=1&&res.place<=6)
 const {id,kind:k,stage:j}=m, first=!p.wins[id]
 const ok=passed(m,res)&&(id!=='m04'||p.intro31===4||!!equippedPart(p))
 if(res.dnf||res.time>m.timeLimit){
  p.winStreak=0
  return {...res,dnf:true,ok:false,gold:0,first:false,boosted:false,freeBoost:false,unlock:'',bonus:0,earned:0,starGain:0,record:false,fastest:0}
 }
 const event=res.event35?saveEvent(p,res):null
 // Interception can end before the first corner. It is a loss in the
 // rivalry, not a completed run or a way to earn free-run rewards.
 if(event&&!ok){
  p.winStreak=0
  return {...res,event35:event,gold:0,metal:0,ok:false,first:false,boosted:false,freeBoost:false}
 }
 const pay=amount=>racePay(amount,res.time,m.oldLength)
 let bonus=0,unlock='',earned=0,starGain=0,record=false,freeBoost=false,introDone=false
 if(k==='chronicle'){
  guard(unlocked(p,m,c)&&res.track===m.ch,'locked')
  if(ok&&first){
   bonus=m.bonus
   if(m.prize){
    grant(p,m.prize);unlock=m.prize
    badge(p,'driver-'+m.person)
   }
  }
 }
 if(k==='contract'){
  guard(unlocked(p,m,c)&&res.track===m.ch,'locked')
  if(ok&&first){
   bonus=j?3600:1400
   if(m.prize){
    grant(p,m.prize);unlock=m.prize;badge(p,'keys-'+m.person)
   }
  }
 }
 if(k==='tour'){
  guard(unlocked(p,m,c)&&res.track===m.ch&&Number.isInteger(res.score)&&res.score>=0,'locked')
  p.tour??={}
  const saved=p.tour[id]??={stars:0,score:0,tries:0,fastest:0}
  saved.tries++
  saved.score=Math.max(saved.score,res.score)
  if(ok){
   record=!saved.fastest||res.time<saved.fastest
   if(record)saved.fastest=res.time
   const clean=res.hits<=(m.cleanMax??Math.ceil(2*m.length/m.oldLength))
   const expert=m.goal==='zone'?res.score>=Math.ceil(m.challenge.target*1.4):res.score>=Math.min(m.challenge.marks.length,m.challenge.target+1)
   earned=1+Number(clean)+Number(expert)
   starGain=Math.max(0,earned-saved.stars)
   saved.stars=Math.max(saved.stars,earned)
   bonus=first?m.bonus:0
   p.metal+=pay(starGain*3)
   if(first){
    if(m.prize){grant(p,m.prize);unlock=m.prize;badge(p,'tape-'+m.district)}
    else part(p,Math.min(4,m.district+2),m.slot,'tour',r,id)
   }
  }
 }
 const factor=k!=='open'?1:players===1?.4:m.id==='play1'?1:.4+.1*players
 bonus=pay(bonus)
 let gold=bonus+pay(Math.round((800+(6-res.place)*120)*factor))
 if(event)gold=1500+(event.outcome===1?600:0)
 const cup=k==='special'&&ok?'cup-'+j+'-'+(j<2?c.cycle:j===2?c.month:c.season):null
 if(cup&&!p.badges.includes(cup)){gold+=pay(5000);p.metal+=pay(10)}
 if(boosted&&p.nextBoost>0){
  gold*=2
  p.nextBoost=Math.max(0,p.nextBoost-1)
 }
 p.gold+=gold;p.xp+=pay(Math.round(100*factor));p.metal+=event?5:pay(Math.ceil(4*factor))
 p.totalDrift=(p.totalDrift||0)+Math.floor(res.drift||0)
 const d=p.daily,w=p.weekly
 p.races31=(p.races31||0)+1
 if(res.boost>0)d.nitro=1
 d.n++;d.drift+=Math.floor(res.drift);uniq(d.cars,res.car||p.car);w.n++;uniq(w.tracks,res.track??m.ch)
 if(res.place<=3)w.top++
 if(p.offline&&res.hits<=2)d.clean=(d.clean||0)+1
 if(players>=2){d.online++;if(ranked)p.rating=Math.max(0,p.rating+Math.round(24*((players+1)/2-res.humanPlace)/(players-1)))}
 // Only server-replayed, complete legs can be entered in the logbook.
 if(res.passages)for(const n of res.passages){
  if(C.roads.routes[res.track]?.cuts?.[n-1]) (p.passages32??={})[res.track+'-'+n]=1
 }
 const duel=res.duel34?awardDuel(p,res,C.duels34[res.duel34.id-1]):null
 if(duel)gold+=duel.gold
 else if(!event)p.bests[id]=Math.min(p.bests[id]||1e6,res.time)
 if(!duel&&!event&&k==='open'&&Number.isInteger(res.track)){
  const best=p.trackBests[id]??={}
  best[res.track]=Math.min(best[res.track]||1e6,res.time)
 }
 p.lossStreak??={id:'',n:0}
 if(ok){
  if(!duel&&!event)p.wins[id]=(p.wins[id]||0)+1
  p.winStreak=(p.winStreak||0)+1
  p.bestStreak=Math.max(p.bestStreak||0,p.winStreak)
  p.lossStreak={id:'',n:0}
  if(k==='main'){
   if(p.intro31<4&&m.order===p.intro31+1){
    p.intro31++
    introDone=p.intro31===4
    if(p.intro31===3){
     const gift=part(p,2,0,'intro31',r,'intro31')
     gift.locked=true
     p.introTuned=!!equippedPart(p)
    }
   }
   p.cursor++;p.points+=res.place===1?3:res.place<=3?2:1
   if(first){
    p.wallet[2]++;if(j===9)p.wallet[1]+=3
    if(m.order===10)grant(p,'story0')
    if(m.order===30)grant(p,'story'+(p.team+1))
    if(m.order===70)grant(p,'story4')
    if(j===9)part(p,[1,2,2,3,3,3,4,4][m.ch],[1,5,2,4,0,3,8,6][m.ch],'story',r,'M'+m.order)
    if(m.order===60||m.order===80)badge(p,id)
   }
   if(j===9&&p.draws===100){const x=['n1','n2','n3'].find(v=>!owned(p,v));if(x)grant(p,x)}
  }
  if(k==='tech'){w.tech++;if(first){p.metal+=pay(12);if(j===2)part(p,3,m.slot,'tech',r,id)}}
  if(k==='side'&&first){p.trust+=5;badge(p,id);if(j===3)part(p,3,m.person%9,'side',r,id)}
  if(k==='event'){
   p.totalWeekly=(p.totalWeekly||0)+1
   if(!w.done.includes(id)){w.done.push(id);p.season.points+=10;badge(p,'season-'+c.cycle+'-'+j)
    if(j===7)part(p,4,c.w%9,'event',r,'E'+c.cycle)
    if(p.season.points===160)grant(p,'season'+c.season%3)}
  }
  if(k==='car'){if(j!==0||p.wins[id]>=3)badge(p,id)}
  if(cup){
   badge(p,cup)
   if(j===3)p.season.cup=Math.min(p.season.cup||1e6,res.time)
  }
  if(k==='apex'){
   if(j+1===p.ex)p.ex++
   if([0,5,7,8].includes(j))badge(p,id)
   if(j===11){
    if(first)grant(p,'zero')
    if(!res.hits)badge(p,'signature')
    if(p.wins[id]>=3)badge(p,'engine')
    if(p.badges.includes('engine')&&p.badges.includes('signature'))badge(p,'beyond')
   }
  }
 }else{
  p.winStreak=0
  if(p.lossStreak.id===id)p.lossStreak.n++
  else p.lossStreak={id,n:1}
  if(p.lossStreak.n>=3){
   p.nextBoost=Math.min(5,(p.nextBoost||0)+1)
   p.lossStreak.n=0
   freeBoost=true
  }
 }
 if(k==='chronicle'&&ok&&first&&storyProgress(p).every(v=>v===4))badge(p,'full-grid')
 const autoClaims=collectTasks(p,c),taskGold=autoClaims.includes(0)?3000:0
 if(event)return {...res,event35:event,gold:gold+taskGold,metal:5,autoClaims,taskGold,ok,first:false,boosted:!!boosted,freeBoost:false}
 return {gold:gold+taskGold,autoClaims,taskGold,introDone,ok,first:duel?!!(duel.gain&1):ok&&first,boosted:!!boosted,freeBoost,...res,...(duel?{duel34:duel}:{}),...(k==='contract'||k==='chronicle'?{unlock,bonus}:{}),...(k==='tour'?{bonus,unlock,earned,starGain,record,fastest:p.tour[id].fastest}:{})}
}
export function apply(p,a,c,now,r=rand){
 const item=p.parts.find(x=>x.id===a.id)
 switch(a.op){
 case 'introTune':{
  guard(p.intro31===3,'locked')
  const installed=equippedPart(p)
  const engine=installed||p.parts.find(z=>z.src==='intro31'&&z.slot===0)
  guard(engine,'locked')
  if(!installed)p.equip[0]=engine.id
  p.introTuned=true
  return {introTuned:true,part:engine.id}
 }
 case 'draw':return draw(p,a,c,r)
 case 'bodykit':{
  guard(owned(p,a.id)&&Object.hasOwn(C.cars,a.id),'car')
  guard(validKit(a.kit))
  if(a.film!==undefined){
   guard(Number.isInteger(a.film)&&a.film>=0&&a.film<=5)
   const allowedWrap=B.basicWraps.includes(a.film)||(p.wraps||[]).includes(a.film)||p.films?.[a.id]===a.film||p.gm
   guard(allowedWrap,'locked')
   p.films??={}
   p.films[a.id]=a.film
  }
  p.bodykits??={}
  p.bodykits[a.id]=a.kit.slice()
  break
 }
 case 'cosmetic27':{
  p.cosmetics27??={owned:[],mini:'',plate:'',horn:'',nitroColor:'',founder:false}
  if(a.kind==='founder'){
   guard(p.founderLook||!a.on,'locked')
   p.cosmetics27.founder=!!a.on
   break
  }
  guard(['mini','plate','horn','nitroColor'].includes(a.kind),'invalid')
  if(!a.id){p.cosmetics27[a.kind]='';break}
  const entry=COMMON_BY_ID[a.id]
  guard(entry&&entry.kind===a.kind&&p.cosmetics27.owned.includes(a.id),'locked')
  p.cosmetics27[a.kind]=a.id
  break
 }
 case 'claim_decal':{
  const d=C.decals[a.id]
  guard(d&&d.via==='task'&&!p.decals.includes(a.id),'locked')
  const [cur,target]=decalTaskProgress(p,a.id)
  guard(cur>=target,'locked')
  p.decals.push(a.id)
  return {decal:a.id}
 }
 case 'exchange_decal':{
  const d=C.decals[a.id]
  guard(d&&d.via==='gacha'&&!p.decals.includes(a.id),'invalid')
  const cost=GD.shardCost[d.rarity]
  guard(cost>0&&(p.shards||0)>=cost,'funds')
  p.shards-=cost
  p.decals.push(a.id)
  return {decal:a.id,shardsLeft:p.shards}
 }
 case 'redeem':{
  p.codeLock??={fails:0,until:0};p.redeemed??=[]
  if(p.codeLock.until>now)return {redeemError:'code_locked',waitSec:Math.ceil((p.codeLock.until-now)/1000)}
  const m=matchCode(a.code,now)
  if(!m){
   p.codeLock.fails=(p.codeLock.fails||0)+1
   if(p.codeLock.fails>=5){
    p.codeLock.fails=0;p.codeLock.until=now+60000
    return {redeemError:'code_locked',waitSec:60}
   }
   return {redeemError:'code_invalid',failsLeft:5-p.codeLock.fails}
  }
  if(m.expired)return {redeemError:'code_expired'}
  if(p.redeemed.includes(m.id))return {redeemError:'code_used'}
  p.codeLock={fails:0,until:0}
  p.redeemed.push(m.id)
  if(m.kind==='gm'){
   for(const cid of Object.keys(C.cars))if(!p.cars.includes(cid))p.cars.push(cid)
   for(let slot=0;slot<9;slot++){
    const hasMax=p.parts.some(x=>x.slot===slot&&x.t>=4&&x.level===10)
    if(!hasMax){
     const id=++p.serial
     p.parts.push({id,t:4,slot,src:'gm',model:'GM'+slot,mods:[[0,9],[1,9],[5,9]],level:10,locked:true})
    }
   }
   for(const did of Object.keys(C.decals))if(!p.decals.includes(did))p.decals.push(did)
   p.wraps=[0,1,2,3,4,5]
   p.cosmetics27??={owned:[],mini:'',plate:'',horn:'',nitroColor:'',founder:false}
   for(const ci of GD.common)if(!['gold','metal'].includes(ci.kind)&&!p.cosmetics27.owned.includes(ci.id))p.cosmetics27.owned.push(ci.id)
   p.founderLook=true
   p.gold=Math.max(p.gold,9999999);p.metal=Math.max(p.metal,9999999)
   p.wallet=[Math.max(p.wallet[0],999),Math.max(p.wallet[1],999),Math.max(p.wallet[2],999),Math.max(p.wallet[3],999)]
   p.shards=Math.max(p.shards||0,9999)
   p.gm=true
   return {redeemed:'gm',id:m.id}
  }
  if(m.kind==='founder'){
   p.ssTickets=(p.ssTickets||0)+1
   p.gold+=30000;p.metal+=500
   p.founderLook=true
   if(!p.wraps.includes(0))p.wraps.push(0)
   return {redeemed:'founder',id:m.id,ssTickets:p.ssTickets}
  }
  p.ssTickets=(p.ssTickets||0)+1
  return {redeemed:m.kind,id:m.id,ssTickets:p.ssTickets}
 }
 case 'redeem_ss':{
  guard((p.ssTickets||0)>0&&Object.hasOwn(C.cars,a.id)&&C.cars[a.id].tier===4,'invalid')
  p.ssTickets--
  const dup=owned(p,a.id)
  if(!dup)p.cars.push(a.id)
  else p.metal+=50
  return {ssCar:a.id,dup,ssTickets:p.ssTickets}
 }
 case 'drive':guard(owned(p,a.id));p.car=a.id;break
 case 'tune':{
  if(a.mode==='scrap_bulk'){
   guard(Array.isArray(a.ids)&&a.ids.length>0,'invalid')
   const uniqIds=[...new Set(a.ids.map(Number))]
   const victims=[]
   for(const id of uniqIds){
    const z=p.parts.find(x=>x.id===id)
    guard(z&&!isPartProtected(p,z),'locked')
    if(a.maxTier!==undefined)guard(z.t<=a.maxTier,'invalid')
    victims.push(z)
   }
   let gained=0
   const victimSet=new Set(victims)
   for(const z of victims)gained+=2+z.t
   p.parts=p.parts.filter(x=>!victimSet.has(x))
   p.metal+=gained
   return {scrapped:victims.length,metal:gained}
  }
  guard(item);const price=250*item.level
  if(a.mode==='equip'){p.equip[item.slot]=item.id;p.introTuned=true}
  else if(a.mode==='lock'){item.locked=typeof a.locked==='boolean'?a.locked:!item.locked}
  else if(a.mode==='upgrade'){guard(item.level<10&&p.gold>=price&&p.metal>=2,'funds');p.gold-=price;p.metal-=2;item.level++}
  else if(a.mode==='roll'){guard(item.src!=='black21','locked');guard(p.metal>=8&&item.mods.length&&Number.isInteger(a.lock)&&a.lock>=-1&&a.lock<item.mods.length,'funds')
   item.mods=item.mods.map((v,i)=>i===a.lock?v:modifier(item.t,r));p.metal-=8}
  else if(a.mode==='scrap'){guard(!isPartProtected(p,item),'locked');p.metal+=2+item.t;p.parts=p.parts.filter(x=>x!==item)}
  else throw Error('mode')
  break
 }
 case 'paint':{
  const {position,x,scale,angle,slot,decal,mirror,alpha}=a
  guard(p.decals.includes(decal)&&[0,1,2,3,4].includes(slot)&&[0,1,2,3].includes(position))
  guard([x,scale,angle,alpha].every(Number.isFinite)&&Math.abs(x)<=1&&scale>=.4&&scale<=2&&Math.abs(angle)<=180&&alpha>=.2&&alpha<=1)
  const entry=p.paint[p.car]??={active:0,sets:{}}
  entry.active=slot;entry.sets[slot]={position,x,scale,angle,decal,mirror:!!mirror,alpha};break
 }
 case 'team':guard(p.cursor===21&&p.team<0&&[0,1,2].includes(a.id));p.team=a.id;break
 case 'decision':guard(p.ex===10&&[0,1].includes(a.id));p.choice=a.id;p.ex=11;p.wins.ex10=1;break
 case 'end':{
  guard(p.cursor===81&&[0,1,2].includes(a.id))
  guard(a.id===2||(a.id===0?p.points>=180:p.trust>=15),'locked')
  uniq(p.endings,p.team*3+a.id);p.cursor=82;badge(p,'invite');break
 }
 case 'replay':guard(p.cursor===82);p.cursor=21;p.team=-1;p.points=50;break
 case 'legacy':guard(p.ex===13&&[0,1,2].includes(a.id));uniq(p.endings,9+a.id);p.ex=14;break
 case 'rookie':{
  guard(p.draws===100&&['n1','n2','n3'].includes(a.id)&&!owned(p,a.id)&&Object.keys(p.wins).filter(x=>x.startsWith('t')).length>=3*p.cars.filter(x=>x[0]==='n').length,'locked');grant(p,a.id);break}
 case 'claim':throw Error('locked') // paid automatically at settlement
 default:throw Error('unknown')
 }
 return []
}
