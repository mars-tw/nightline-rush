// SPDX-License-Identifier: AGPL-3.0-only
// Offline only. Snapshot the rule card at launch, never trust a result supplied by the HUD.
import catalog from '../app/data/catalog.json' with {type:'json'}
import {racePay} from './domain.mjs'
const db=catalog.black21
const check=(x,code='locked')=>{if(!x)throw Error(code)}
const clamp=(n,a,b)=>Math.min(b,Math.max(n,a))
const pad=i=>'bp0'+(i+1)
const tickDay=now=>Math.floor((now+28800000)/86400000)
const modes=['hunt','crew','survive','cargo','relay','restore','dispatch','apex']
export function init21(p,now){
 const d=p.campaign21??={v:1,stars:{},evidence:[],built:[],seen:[],choice:{},elite:{},pity:{},collection:[],endings:[],daily:{day:0,won:[]},series:{},cosmetics:[],imperator:false}
 d.imperator??=false
 check(d.v===1&&d.stars&&Array.isArray(d.built),'save')
 const day=tickDay(now)
 if(day>d.daily.day){
  d.daily={day,won:[],jobs:[0,1,2].map(i=>({level:[0,3,4,2,5][(day+i*2)%5]*10+1+(day*13+i*3)%6,track:(day*7+i*5)%18,seed:(day*491+i*177)%100000+10000}))}
 }
 // 時間曾經調到很後面，改回來後從今天接著算，領過的不重開。
 else if(day<d.daily.day-2)d.daily.day=day
 return d
}
export function total(d){return Object.values(d.stars).reduce((x,y)=>x+y,0)}
export function complete(d,c){return Array.from({length:10},(_,j)=>d.stars[c*10+j]).every(Boolean)}
export function trueEnding(d){return d.evidence.length===8&&d.built.length===8&&total(d)>=180&&d.stars[79]>0}
function once(a,b){if(!a.includes(b))a.push(b)}
function chain(i){return i===19||i===79}
function actionKey(i,elite){return (elite?'e':'n')+i}
export function act21(p,a,c,now,key,setup){
 const d=init21(p,now)
 if(a.type==='ending'){
  check(d.stars[79]&&[0,1,2].includes(a.option))
  if(a.option===2){check(trueEnding(d));d.imperator=true}
  once(d.endings,a.option);return {ending:a.option}
 }
 const i=a.index
 check(Number.isInteger(i)&&i>=0&&i<80,'invalid')
 const ch=Math.floor(i/10),j=i%10,id=pad(ch)
 if(a.type==='build'){
  check(complete(d,ch)&&!d.built.includes(ch))
  once(d.built,ch);once(p.cars,id)
  p.bodykits[id]=catalog.cars[id].kit.slice()
  return {built:id}
 }
 if(a.type==='look'){
  check(d.built.includes(ch)&&((a.style===-1&&ch===7&&d.imperator)||a.style===0||d.cosmetics.includes(a.style)&&Math.floor((a.style-1)/10)===ch))
  d.finishes??={};d.finishes[id]=a.style
  return {look:id}
 }
 if(a.type==='choice'){
  check(j===4&&d.stars[i]&&[1,2].includes(a.option))
  d.choice[ch]=a.option;return {option:a.option}
 }
 check(a.type==='start','invalid')
 const daily=a.job??-1
 check(Number.isInteger(daily)&&daily>=-1&&daily<3,'invalid')
 const mission=db.stages[i]
 const elite=a.elite===true
 if(daily>=0){
  check(!elite&&d.daily.jobs[daily].level===i&&!d.daily.won.includes(daily),'rotation')
 }else{
  if(elite)check([3,7,9].includes(j)&&complete(d,ch))
  else check(!i||d.stars[i-1])
  if(j>4)check(d.choice[ch])
 }
 const seriesKey=actionKey(i,elite)
 const round=chain(i)?d.series[seriesKey]||0:0
 const dayCard=d.daily.jobs[daily]
 const mode=ch===6?['hunt','cargo','relay','restore','survive','hunt','crew','cargo','relay','hunt'][j]:modes[ch]
 const track=dayCard?.track??(i===79?[8,15,8][round]:i===19?[1,13,14][round]:mission.track)
 const seed=dayCard?.seed??(21113+i*197+round*29+Number(elite)*431)
 const stage=daily>=0?0:round
 const useLoan=a.loan!==false||mode==='restore'
 const pi=580+ch*36+j*4
 const preset=setup(p,false,pi)
 const garage=p.cars.filter(k=>catalog.cars[k])
 const available=k=>garage.includes(k)||['c01','c04','c05'].includes(k)
 const first=mode==='restore'?pad(5):mode==='relay'?a.first||'c01':useLoan?['c01','c04','c05'][ch%3]:p.car
 const second=mode==='relay'?a.second||'c04':null
 if(second)check(available(first)&&available(second)&&first!==second,'car')
 function tune(car){
  const ref=catalog.cars[car]
  const real=!useLoan||mode==='relay'
  const custom=real&&p.cars.includes(car)?setup({...p,car}):null
  const v=custom?custom.stats:ref.stats
  const stats=v.map(n=>Math.round(90+clamp((n-78)*.24,-8,10)))
  const film=custom?(p.films?.[car]??(p.wraps?.includes(0)?0:5)):0
  return {id:car,pi:real&&mode!=='relay'?Math.max(pi,custom.pi):pi,stats,kit:mode==='restore'?[0,j>=5?2:0,j>=7?3:0,j>=4?2:0,j===9?3:0]:p.bodykits[car]||ref.kit||[0,0,0,0,0],film,finish21:d.finishes?.[car]||0,...(p.paint[car]?{paint:p.paint[car].sets[p.paint[car].active]}:{})}
 }
 const focus=ch===7?[10,11,12,13,14,10,11,13,14,15][j]:ch*2+(j%2)
 const grade=elite?1:0
 const oldLength=mode==='survive'?19800:chain(i)?1880+stage*185:3050+160*(j%4)+ch*45
 const length=catalog.roads.lengths[track]
 const scale=length/oldLength
 const spec={...preset,...tune(first),series:1,tour:1,hull:1,motion:3,handling:20,cornerAssist:a.cornerAssist!==false,...(p.nextBoost>0?{nextBoost:true}:{}),era:String(Math.min(3,1+Math.floor(j/4)+grade)).repeat(16)}
 const card={i,ch,j,mode,stage,focus,elite,daily,day:d.daily.day,seed,track,length,oldLength,pi,
  stars:0,story:d.choice[ch]||0,duel:i===79&&stage===2,chain:chain(i),second:second?tune(second):null,
  limit:mode==='survive'?150:Math.min(240,Math.ceil(length/(elite?55:50))+(mode==='cargo'?7:12)),minCargo:elite?74:55,
  driftGoal:10*Math.ceil((elite?24:11)*scale),cleanMax:Math.ceil((elite?4:7)*scale),
  exam:mode==='restore'?['speed','brake','drift','grip'][j%4]:'',
  rain:daily>=0?Boolean(seed%2):track===16||i===79&&round===1||elite&&j===7,
  proof:daily<0&&j===7?Math.floor(mode==='survive'?2450:length*.67):0,barriers:[],zones:[]}
 const r=(salt)=>((Math.imul(seed+salt*79,1664525)+1013904223)>>>0)%1000
 if(['hunt','survive'].includes(mode)||elite){
  const n=mode==='survive'?26:Math.ceil(length/(elite?950:1500))
  for(let q=0;q<n;q++){
   const dist=Math.floor(length*(q+1)/(n+1))
   if(card.proof&&Math.abs(dist-card.proof)<160)continue
   card.barriers.push([dist,(r(q)%2?1:-1)*(elite?2.1:1.6),elite?3.75:4.45])
  }
 }
 if(mode==='hunt')card.zones=[.18,.39,.61,.82].map(at=>Math.floor(length*at))
 spec.bp=card
 const run={key,mid:'play0',track,spec,ts:now,cycle:c.cycle}
 p.run=run
 return run
}
export function settle21(p,run,res,now,random=Math.random){
 const d=init21(p,now)
 const b=run.spec.bp
 check(res.bp&&res.bp.i===b.i&&res.bp.stage===b.stage&&res.track===b.track,'invalid')
 const out={...res,ok:res.bp.ok&&!res.dnf&&res.time<=b.limit,gold:0,metal:0,stars:0,first:false,index:b.i,elite:b.elite,job:b.daily}
 if(!out.ok)return out
 let seconds=res.time,oldLength=b.oldLength
 const pay=amount=>b.mode==='survive'?amount:racePay(amount,seconds,oldLength)
 if(b.daily>=0){
  check(b.day===d.daily.day&&!d.daily.won.includes(b.daily),'rotation')
  once(d.daily.won,b.daily)
  out.gold=pay(1700);out.metal=pay(6)
  p.gold+=out.gold;p.metal+=out.metal
  return out
 }
 const k=actionKey(b.i,b.elite)
 const bests=d.bests??={}
 const route=k+'-'+b.stage
 out.best=bests[route]=Math.min(bests[route]||1e6,res.time)
 if(b.chain){
  check((d.series[k]||0)===b.stage)
  // Settle the three heats once. A v30 checkpoint may have no timed heats yet.
  d.seriesTimes??={}
  const prior=d.seriesTimes[k]
  if(prior&&b.stage){seconds+=prior.seconds;oldLength+=prior.oldLength}
  if(b.stage<2){
   d.series[k]=b.stage+1
   d.seriesTimes[k]={seconds,oldLength}
   return {...out,next:b.stage+1}
  }
  delete d.series[k];delete d.seriesTimes[k]
 }
 out.gold=pay(450+75*b.ch+50*b.j+(b.elite?650:0))
 out.metal=pay(b.elite?4:2)
 if(b.elite){
  d.elite[b.i]=(d.elite[b.i]||0)+1
  const misses=d.pity[b.i]||0
  if(misses>=3||random()<.25){
   d.pity[b.i]=0
   const prize=db.parts.find(x=>x.level===b.i)
   if(!d.collection.includes(b.i)){
    once(d.collection,b.i)
    const item={id:++p.serial,t:4,slot:prize.slot,src:'black21',model:prize.id,mods:prize.mods.map(x=>x.slice()),level:1}
    p.parts.push(item);out.part=prize
   }else{out.metal+=12;out.duplicate=true}
  }else d.pity[b.i]=misses+1
 }else{
  const before=d.stars[b.i]||0
  const clean=b.mode==='survive'?2:Math.ceil(2*b.length/b.oldLength)
  const rating=1+Number(res.hits<=clean)+Number(b.mode==='survive'?res.bp.distance>b.length*.65:res.time<=b.length/61+9)
  d.stars[b.i]=Math.max(before,rating)
  out.stars=rating;out.first=!before
  if(out.first){out.gold+=pay(1200+b.ch*200);out.piece=b.j}
  if(rating===3&&before<3){once(d.cosmetics,b.i+1);out.cosmetic=b.i+1}
  if(b.proof&&res.bp.proof&&!d.evidence.includes(b.ch)){once(d.evidence,b.ch);out.evidence=b.ch}
 }
 if(run.spec.nextBoost&&p.nextBoost>0){out.gold*=2;p.nextBoost=Math.max(0,p.nextBoost-1);out.boosted=true}
 p.gold+=out.gold;p.metal+=out.metal
 return out
}
