import {assignGrid37} from './grid37.mjs'
import {buildForks,forkPilot,forkFrame} from './branches32.mjs'
import {course,speedLimit} from './routes31.mjs'
import {stockRoad,itemControl,collectItems,itemFrame} from './items32.mjs'
import {setupArena,initArena,behavior,bpStep} from './black21-drive.mjs'
import {design,dynamics,integrate,pilot,extraFrame,curvature,wetness} from './arcade.mjs'
import {formGrid,launch,traffic,sameRoad} from './grid32.mjs'
import {invite,setupDuel,chase,duelFrame,duelResult} from './duels34.mjs'
import {mass35,roster35,initEvent,eventPilot,eventTick,eventFrame,eventResult} from './events35.mjs'
import fleet from '../app/data/catalog.json' with {type:'json'}
// Fixed 20 Hz. Coordinates are distance down a ribbon and signed lane offset in metres.
const clamp=(n,l,h)=>Math.min(h,Math.max(l,n))
export function rules(m,track=m.ch){
 if(!Number.isInteger(track)||track<0||track>=fleet.places.length)throw Error('unknown circuit')
 const seed=m.seed
 const road=course(track)
 const length=m.id==='play6'?m.length:m.kind==='open'&&m.oldLength?road.length:m.length
 const storm=[[76,169,264,258],[0,117,426,206],[354,212,400,312]][track-15]
 return {length,track,...(m.story31?{story31:true}:{}),timeLimit:m.timeLimit??240,...(length===road.length&&!m.story31?{sectors:road.sectors,seconds:road.seconds}:{}),...(storm?{storm,handling:20}:{}),...(m.id==='play5'?{specRace:true}:{}),seed:track>=9&&!m.challenge?[3702,7408,9690,12402,13807,14422,15043,16024,17093][track-9]:seed,wet:!!m.rain||track===10||track===13||!!storm,...(m.challenge?{challenge:m.challenge}:{}),items:m.id==='play3',a:30+track*2,b:8+(seed%6),f:89+(seed%23),g:39+(track%4)*4,phase:seed%12}
}
export function bend(q,d){
 return -q.a/Math.pow(q.f,2)*Math.sin(d/q.f+q.phase)-q.b/Math.pow(q.g,2)*Math.sin(d/q.g)
}
export function makeRace(m,humans,npcs,track){
 m=setupArena(m,humans,track)
 const h=humans[0]
 if(h?.event35||h?.trial35){
  if(humans.length!==1||h.bp||h.duel34||m.id!=='play0'||h.motion!==3||!h.series||!h.hull||h.event35&&h.trial35)throw Error('invalid')
  if(h.event35)m=roster35(m,h,track)
 }
 const duel=fleet.duels34[humans[0]?.duel34-1]
 if(duel){
  if(humans.length!==1||humans[0].bp||track!==duel.track||m.id!==duel.mode)throw Error('invalid')
  m=invite(m,duel)
 }
 const motion=humans[0]?.motion||1,arcade=motion===2||motion===3
 if(!humans.every(x=>(x.motion||1)===motion))throw Error('mixed motion')
 const cfg=arcade?design(rules(m,track)):rules(m,track),grid=humans.map((o,i)=>({...o,h:true,slot:i}))
 // Weekly weather comes from the mission. Practice stores its choice in the run
 // so a finish replay cannot change grip by submitting a different forecast.
 const sky=m.kind==='event'?m.weather:m.kind==='open'?humans[0].forecast:0
 if(motion===3&&humans.length===1&&!humans[0].bp&&[1,2,3].includes(sky)){
  cfg.forecast=sky
  cfg.reflectWet=cfg.wet
  cfg.wet=true
  cfg.front={
   phase:cfg.seed%19, tunnel:cfg.track>=9&&![13,17].includes(cfg.track)?0:cfg.track===17?730:[0,2,3,6].includes(cfg.track)?555:180,
   loss:[0,.15,.055,.23][sky], water:[0,1,.4,.64][sky]
  }
 }
 const series=motion===3&&humans[0].series===1
 if(!humans.every(x=>(x.series===1)===series))throw Error('mixed series')
 if(series)cfg.series=1
 if(humans.some(o=>o.handling===20)){
  if(!humans.every(o=>o.handling===20))throw Error('mixed handling')
  cfg.handling=20
 }
 const hull=humans[0].hull===1
 if(!humans.every(o=>(o.hull===1)===hull)||hull&&!series)throw Error('mixed body revision')
 const era=humans[0].era
 const episode=m.kind==='chronicle'
 if(era!==undefined&&(!series||!/^[0-4]{16}$/.test(era)||!humans.every(x=>x.era===era))||era===undefined&&humans.some(o=>o.era!==undefined))throw Error('mixed chapter')
 if(episode){
  cfg.person=m.person;cfg.chapter=m.stage
  for(const h of grid){h.pi=m.pi;h.stats=[89,91,91,94,93,91]}
 }
 if(m.kind==='contract'){
  cfg.contract=true
  grid.forEach(o=>{o.pi=600;o.stats=[87,91,90,91,91,90]})
 }
 for(const i of m.rivals.slice(0,1+m.rivals.length-humans.length)){
  const n=npcs[i]
  const pi=m.pi-(grid.length-1)*4
  const spec={h:false,slot:grid.length,alias:n.alias,style:n.style,id:n.car,npc:i,pi,skill:m.skill,miss:m.miss,stats:n.stats.slice()}
  if(series){
   const captain=i===m.person&&cfg.contract
   spec.kit=n.kit.slice()
   spec.number=n.number
   if(captain||n.signature&&[12,13,14].includes(cfg.track))spec.id=n.signature
   else if(i!==15){
    // Keep the team colors. Change wheels, lip and race markings to suit the road.
    spec.kit[1]=1+(i+cfg.track)%3
    spec.kit[2]=cfg.wet?2:n.kit[2]
    spec.kit[4]=1+(cfg.track+i*2)%3
   }
   if(captain){
    spec.pi=600
    spec.skill=Math.min(96,m.skill+12);spec.miss=3
    spec.stats=[87,91,90,91,91,90]
    const bias={drift:4,rain:3,block:2}[n.style]??0
    spec.stats[bias]+=6;spec.stats[(bias+3)%6]-=6
   }
  }
  if(era!==undefined||episode){
   const lead=episode&&m.person===i
   const form=lead?m.stage:Math.min(3,Number(era?.[i]||0))
   const data=n.career
   const stage=data.forms[form]
   if(!cfg.contract&&(lead||form>0||m.kind==='main'||m.kind==='apex')){
    spec.id=data.key
    spec.kit=stage.kit.slice()
    spec.number=n.number
    spec.evolution=form
   }
   if(!lead&&['main','apex'].includes(m.kind)){
    // Stay at the course PI. Progressively emphasize the driver's specialty.
    const focus=data.tactic.favored
    spec.stats[focus]+=form*2
    spec.stats[(focus+3)%6]-=form
   }
   if(lead){
    spec.pi=stage.pi;spec.stats=stage.stats.slice()
    spec.skill=stage.skill;spec.miss=stage.miss
    spec.lead=true
   }
   spec.tactics=data.tactic
  }
  if(m.kind==='event'&&grid.length===humans.length&&Number.isInteger(m.guest)){
   const guest=fleet.guests[m.guest]
   // Keep the event's original rating and AI error budget, independent of collection progress.
   Object.assign(spec,{guest:m.guest,id:guest.car,alias:guest.name[1],style:guest.style,kit:guest.kit.slice(),number:31+m.guest,film:5})
   delete spec.tactics
  }
  grid.push(spec)
 }
 if(cfg.specRace){
  if(!arcade)throw Error('spec race requires an arcade client')
  for(const o of grid){
   o.pi=600;o.stats=[87,91,90,91,91,90];o.style=o.h?'driver':['driver','brake','drift','speed','line','all'][o.slot]
  }
 }
 // Rating over the course, 0 to 1. A borrowed car matches its rivals and gets none; fixed-car events have none either.
 if(!episode&&!cfg.contract&&!cfg.specRace)for(const o of grid)if(o.h){const over=clamp((o.pi-(humans[0].bp?.pi??m.pi))/120,0,1);if(over>0)o.edge=+over.toFixed(3)}
 const race={cfg,grid,tick:0}
 if(duel)setupDuel(race,duel,npcs)
 if(h?.event35)initEvent(race,npcs)
 if(h?.trial35)cfg.trial35=200
 if(hull&&humans.length===1&&grid.length===6){
  assignGrid37(grid,fleet,!!(duel||h.event35||episode||cfg.contract||grid[1].guest!=null))
 }
 if(hull){
  cfg.hull=1
  for(const o of grid){
   const p=fleet.cars[o.id]?.shell
   if(!p)throw Error('missing vehicle')
   if(humans.length===1&&h.inertia35)o.mass35=mass35(p)
   // Use measured bumper stations and track width, independent of optional wings.
   o.dimensions={nose:(p.base*.5+p.fore+8)/100,tail:(p.base*.5+p.aft+9)/100,half:p.width/200}
  }
 }
 // Match the first pair by performance before the start. They still have to
 // steer, brake, spend their own nitro and survive contact like the player.
 if(cfg.sectors&&humans.length===1&&humans[0].bp?.mode!=='survive'){
  const h=grid[0]
  const first=humans[0].bp?.mode==='crew'?3:1
  for(const o of grid.slice(first,first+(h.event35==='chase'?3:2))){
   const weight=o.police?1.022:o.slot===first?1:.968
   o.pacePI=h.pi
   o.paceBase=(40+h.pi*.040+h.stats[0]*.115)*(1+.045*(h.edge||0))*weight
  }
 }
 if(motion===3)cfg.arcade=3
 const cars=grid.map((o,i)=>({...(arcade?dynamics():{}),i,d:-((Math.floor((grid.length-1-i)/2))*6),x:i%2?2:-2,v:0,side:0,slip:0,n:o.nextBoost?100:70,boost:0,drift:0,hits:0,lock:0,t:0,thrust:0,shield:0,slow:0,item:0,pick:0}))
 if(hull)for(const k of cars){
  Object.assign(k,grid[k.i].dimensions)
  if(grid[k.i].mass35)k.mass35=grid[k.i].mass35
  k.edge=Math.min(6.42,7.43-1.035*k.half)
 }
 if(cfg.items)stockRoad(cfg)
 if(cfg.challenge)for(const k of cars)Object.assign(k,{score:0,checkpoint:0,lastCheck:0,feedback:0})
 race.cars=cars
 if(humans[0].bp)initArena(race,humans[0].bp)
 if(motion===3&&humans.length===1){formGrid(race);cfg.forks32=buildForks(cfg)}
 if(cfg.event35==='chase')for(const k of cars)k.d=-6.8*[3,2,4,0,1,5][k.i]
 return race
}
function bot(s,k,o){
 const {seed}=s.cfg,sec=Math.floor((k.d+15)/120)
 const r=((seed*199+k.i*337+sec*617)%997)/997
 const err=r<o.miss/100
 const curve=bend(s.cfg,k.d+18)
 const lane=Math.sin(k.d/120+o.npc*4)*(o.style==='block'?3:1.9)-curve*220
 const control=clamp((lane-k.x)*.5+curve*42,-1,1)
 const canBoost=Math.abs(curve)<.0026&&(o.style==='nitro'||o.style==='all'||o.style==='speed'||r>.56)
 return {steer:control,drift:Math.abs(curve)>.005&&['drift','all'].includes(o.style),nitro:canBoost&&k.n>4,use:true,err}
}
// Only distances swept during this fixed step count. Interpolate the crossing rather than
// sampling the next frame, so frame rate, device and replay cannot change a near miss.
export function scoreStep(test,k,oldD,oldX,oldV,oldDrift){
 if(k.feedback>0)k.feedback--
 const [a,b]=test.marks[k.checkpoint]||[]
 const distance=k.d-oldD
 if(a===undefined||!(distance>0))return
 if(test.goal==='zone'){
  const overlap=Math.max(0,Math.min(b,k.d)-Math.max(a,oldD))
  if(overlap>0)k.score+=(k.drift-oldDrift)*overlap/distance
  if(k.d>=b)k.checkpoint++
 }else if(oldD<a&&k.d>=a){
  const t=(a-oldD)/distance
  const hit=test.goal==='gate'?Math.abs(oldX+(k.x-oldX)*t-b)<=test.radius:(oldV+(k.v-oldV)*t)*3.6>=test.speed
  k.score+=Number(hit)
  k.checkpoint++
  k.lastCheck=hit?1:-1
  k.feedback=14
 }
}
export function step(s,inputs=[]){
 const {cfg:q,cars,grid}=s;s.tick++
 if(s.m?.switch){bpStep(s);return}
 if(q.series||s.solo32)for(const k of cars){k.oldD=k.d;k.oldX=k.x;k.bump=(k.bump||0)*.75}
 if(q.event35==='drift')for(const k of [cars[0],cars[1]])k.startDrift35=k.drift
 for(const k of cars){
  if(k.t)continue
  const o=grid[k.i],ai=!o.h||inputs[k.i]?.auto
  let u=ai?(q.arcade?pilot(s,k,o):bot(s,k,o)):inputs[k.i]||{}
  if(s.m&&sameRoad(k,cars[0]))u=behavior(s,k,u)
  if(s.solo32){
   if(!ai)launch(s,k,u)
   else {
    const grip=(.84+.002*o.stats[3])*(1-.09*wetness(q,k.d))
    const bend=curvature(q,k.d+.13*k.v)
    if(s.event35)u=eventPilot(s,k,o,u,bend,grip)
    u=traffic(s,k,u,bend,grip)
    if(s.tick>100&&q.forks32.length)u=forkPilot(s,k,u)
   }
  }
  const turn=clamp(Number(u.steer)||0,-1,1),st=o.stats
  const curve=bend(q,k.d), slide=u.drift&&k.v>12
  if(!q.arcade)k.slip=slide?turn:0
  const radioTick=s.m?s.m.rawTicks+1:s.tick
  if(q.sectors&&radioTick%480===0){
   // Shared service radio every 24 s, using the simulation clock, including replay.
   const leg=(radioTick/480)%4
   if(leg===1)k.n=Math.min(100,k.n+33)
   if(leg===2)k.shield=Math.max(k.shield,61)
   if(leg===3){k.n=Math.min(100,k.n+18);k.thrust=Math.max(k.thrust,21)}
   if(!leg)k.n=Math.min(100,k.n+50)
  }
  if(q.items)itemControl(s,k,u,ai)
  if(k.slow>0)k.slow--
  if(k.shield>0)k.shield--
  if(k.thrust>0)k.thrust--
  if(q.arcade){
   const before=k.d,x=k.x,v=k.v,drift=k.drift
   integrate(s,k,o,u,ai)
   if(q.challenge)scoreStep(q.challenge,k,before,x,v,drift)
   continue
  }
  const nitro=u.nitro&&k.n>=1.6
  k.n=clamp(k.n+(nitro?-1.55:slide?.76:.19),0,100)
  if(nitro)k.boost++
  if(slide&&Math.abs(turn)>.12)k.drift+=k.v/20
  const grip=(.86+st[3]*.0019)*(q.wet&&o.style!=='rain'?.9:1)
  let top=(39+o.pi*.040+st[0]*.115)*(1+((nitro||k.thrust)?.13+st[5]*.00074:0))
  const force=Math.abs(curve)*k.v*k.v
  if(ai){
   const skill=(o.skill||60)/100
   top*=(.54+.398*skill+(o.style==='speed'?.014:0))*(u.err?.79:1)
  }
  top*=1-Math.min(.45,Math.max(0,force-(slide?15:11)*grip)*.012)
  if(k.slow>0)top*=.71
  if(u.brake)top=Math.min(top,24)
  const accel=(5.2+o.pi*.006+st[1]*.055)*(nitro?1.45:1)*(ai?.83:1)
  const scrub=!u.brake&&!slide&&k.v>18&&Math.abs(curve)>.002?Math.min(.45,Math.max(0,force-12*grip)*.014):0
  k.v=clamp(k.v+clamp(top-k.v,-(u.brake?1.7:.92),accel/20)-scrub,0,115)
  // Small lane assist, never a position-dependent speed bonus.
  const goal=turn*(5.7+st[2]*.026)*(slide?1.25:1)-curve*k.v*k.v*(slide?.14:.19)/grip
  k.side+=(goal-k.side)*(slide?.15+st[4]*.0003:.28)
  k.x+=k.side/20
  if(k.lock>0)k.lock--
  if(Math.abs(k.x)>6.45){
   k.x=Math.sign(k.x)*6.15;k.side=-k.side*.3
   if(!k.lock&&!k.shield){k.v*=.72;k.hits++;k.lock=18}
  }
  k.v=Math.min(k.v,speedLimit(q,k.d))
  k.d+=k.v/20
  if(k.d>=q.length)k.t=(s.tick-(k.d-q.length)/Math.max(.01,k.v/20))/20
 }
 // Do not let a position correction push a driver around a fork wall.
 if(q.items)collectItems(s)
 // A timeout is not a finish. Never award a win/record for standing still.
 if(s.tick>=q.timeLimit*20)for(const k of cars)if(!k.t){k.t=q.timeLimit;k.dnf=true}
 if(q.series||s.solo32){
  s.touching??=new Set();resolveContacts(cars,s.touching,s.solo32&&s.tick<=80)
  if(s.duel)chase(s)
  if(s.event35)eventTick(s)
  if(q.trial35&&s.tick===q.trial35)cars[0].t=s.tick*.05
  if(s.m)bpStep(s)
  return
 }
 for(let i=0;i<cars.length;i++)for(const b of cars.slice(i+1)){
  const a=cars[i]
  if(a.t||b.t||!sameRoad(a,b)||Math.abs(a.d-b.d)>=4.35||Math.abs(a.x-b.x)>=1.95)continue
  const sign=a.x>b.x?1:-1
  if(q.arcade){
   const separation=Math.min(.65,(1.96-Math.abs(a.x-b.x))*.52)
   a.x=clamp(a.x+sign*separation,-6.42,6.42);b.x=clamp(b.x-sign*separation,-6.42,6.42)
   a.side+=1.26*sign;b.side-=1.26*sign
   if(!a.lock&&!b.lock){a.impact=-sign*.52;b.impact=sign*.52}
  }else{a.x+=.12*sign;b.x-=.12*sign}
  const back=a.d<b.d?a:b
  if(!back.lock&&!back.shield&&!back.contact){back.v*=.93;back.lock=8;back.hits++}
  if(q.arcade)back.contact=10
 }
}
export function order(s){
 if(s.m?.out.length)return [...s.cars.filter(k=>!s.m.out.includes(k.i)).sort((a,b)=>b.d-a.d||a.i-b.i),...s.m.out.slice().reverse().map(i=>s.cars[i])]
 return [...s.cars].sort((a,b)=>a.t&&b.t?a.t-b.t:a.t?-1:b.t?1:b.d-a.d)}
export function result(s,i){
 const k=s.cars[i],list=order(s),leader=list[0]
 const myTime=+(s.m?s.m.rawTicks*.05:k.t).toFixed(3)
 const leadTime=leader?.t?+leader.t.toFixed(3):myTime
 const gap=leader===k?0:+Math.max(0,myTime-leadTime).toFixed(3)
 const guest=list.findIndex(car=>s.grid[car.i].guest!==undefined)
 return {...(s.duel&&i===0?{duel34:duelResult(s,list)}:{}),
  ...(s.event35&&i===0?{event35:eventResult(s,list)}:{}),
  ...(k.passages?{passages:[...k.passages]}:{}),...(k.dnf?{dnf:true}:{}),...(s.m?{bp:{...s.m}}:{}),place:list.indexOf(k)+1,humanPlace:list.filter(c=>s.grid[c.i].h).indexOf(k)+1,time:myTime,winnerTime:leadTime,gap,drift:Math.floor(k.drift),hits:k.hits,boost:k.boost,track:s.cfg.track,car:s.grid[i].id,...(guest>=0?{guestPlace:guest+1}:{}),...(s.cfg.challenge?{score:Math.floor(k.score)}:{})}
}
export function frame(s){
 return {type:'state',tick:s.tick,...(s.m?{black21:{...s.m,out:s.m.out.slice()}}:{}),order:order(s).map(k=>k.i),
  ...(s.duel?{duel34:duelFrame(s)}:{}),
  ...(s.event35?{event35:eventFrame(s)}:{}),
  ...(s.cfg.trial35?{trial35:Math.max(0,s.cfg.trial35-s.tick)}:{}),
  ...(s.cfg.items?{items32:itemFrame(s)}:{}),
  ...(s.cfg.forks32?.length?{fork32:forkFrame(s)}:{}),
  ...(s.tick<=30&&s.cars[0].perfect32?{perfect32:true}:{}),
  cars:s.cars.map(k=>[k.d,k.x,k.v,k.side,k.slip,k.n,k.item,k.shield,k.thrust,k.slow,k.drift,k.hits,k.boost,k.t,...(s.cfg.arcade?extraFrame(k):[]),...(s.cfg.challenge?[Math.floor(k.score),k.checkpoint,k.lastCheck,k.feedback]:[]),...(s.cfg.series?[k.bump||0]:[])].map(x=>Math.round(x*100)/100))}
}
export function decode(input){const mask=Number.isInteger(input)?input:0
 return {steer:((mask&1?-1:0)+(mask&2?1:0))*(1-((mask>>6)&3)*.25),brake:!!(mask&4),drift:!!(mask&8),nitro:!!(mask&16),use:!!(mask&32)}}
export function replay(state,run,idx=0){
 const width=state.grid.filter(x=>x.h).length,base=state.cfg.arcade===3?256:64
 if(!Array.isArray(run)||run.length>6000)throw Error('replay')
 for(const pair of run){
  if(!Array.isArray(pair)||pair.length!==2||!Number.isInteger(pair[1])||pair[1]<1||pair[1]>6000||state.tick+pair[1]>6000||!Number.isSafeInteger(pair[0])||pair[0]<0||pair[0]>=base**width)throw Error('replay')
  for(let i=0;i<pair[1];i++){
   step(state,Array.from({length:width},(_,j)=>decode(Math.floor(pair[0]/base**j)%base)))
   if(state.cars[idx].t)return result(state,idx)
  }
 }
 throw Error('unfinished')
}

// Swept lane-space hulls over one fixed tick. Only versioned grids use this response.
// Impact codes: +1 pushed in the rear, -1 hit the car ahead, +/-2 side contact.
function resolveContacts(cars,touching,soft){
 for(let i=0;i<cars.length;i++)for(let j=i+1;j<cars.length;j++){
  const a=cars[i],b=cars[j]
  if(a.t||b.t||!sameRoad(a,b)){touching.delete(i*8+j);continue}
  const z0=a.oldD-b.oldD,x0=a.oldX-b.oldX,z=a.d-b.d,x=a.x-b.x
  const length=a.half?(z0>=0?a.tail+b.nose:b.tail+a.nose):4.36
  const width=(a.half?1.014*(a.half+b.half):1.96)+Math.min(.33,.33*Math.abs(a.angle-b.angle))
  const pair=i*8+j
  if(Math.abs(z0)>length+.72||Math.abs(x0)>width+.46)touching.delete(pair)
  let enter=0,leave=1,longitudinal=Math.abs(z)/length>=Math.abs(x)/width
  for(const [before,after,size,long]of [[z0,z,length,true],[x0,x,width,false]]){
   const delta=after-before
   if(Math.abs(delta)<1e-6){if(Math.abs(before)>=size)leave=-1;continue}
   const start=(-Math.sign(delta)*size-before)/delta,stop=(Math.sign(delta)*size-before)/delta
   if(start>enter){enter=start;longitudinal=long}
   leave=Math.min(leave,stop)
  }
  if(leave<enter||leave<0||enter>1)continue
  const side=x0<0?-1:x0>0?1:x<0?-1:1
  // Wall clearance is finite. Give blocked displacement to the other car.
  const separate=(left,right,overlap)=>{
   const room=(right.forkMax32??right.edge??6.42)-right.x
   const move=Math.min(left.x-(left.forkMin32??-(left.edge??6.42)),Math.max(overlap*.5,overlap-room))
   left.x-=move;right.x+=Math.min(room,overlap-move)
  }
  const ready=!touching.has(pair)&&!a.contact&&!b.contact
  touching.add(pair)
  if(longitudinal){
   const [front,back]=z0>=0?[a,b]:[b,a]
   const closing=Math.max(0,back.v-front.v)
   const gap=length-(front.d-back.d)
   if(gap>0){
    // Never award forward distance from a bump.
    back.d=Math.max(back.oldD,Math.min(back.d,front.d-length))
   }
   if(soft){
    a.side+=side*.28;b.side-=side*.28
    continue
   }
   if(closing>.05){
    const fraction=back.mass35?2*front.mass35/(front.mass35+back.mass35):1
    const reduction=Math.min(back.v,ready?(.68*closing+.3)*fraction:closing)
    if(!back.shield)back.v-=reduction
    if(ready&&!front.shield)front.v=Math.min(125,front.v+Math.min(2.2,.21*closing*(2-fraction)))
   }
   if(ready&&closing>1.2){
    const force=clamp(.20+closing*.03,.22,.73)
    if(!back.shield){back.bump=-1;back.hits++;back.impact=-force;back.slip*=.72}
    if(!front.shield){front.bump=1;front.impact=force*.67}
    a.contact=b.contact=9
   }
  }else{
   const overlap=Math.max(0,width-side*x)
   if(side<0)separate(a,b,overlap)
   else separate(b,a,overlap)
   const closing=Math.max(0,(b.side-a.side)*side)
   if(soft){
    const push=Math.min(1.1,.32*closing)
    a.side+=side*push;b.side-=side*push
    continue
   }
   const impulse=.57*closing
   const fraction=a.mass35?2*b.mass35/(a.mass35+b.mass35):1
   if(!a.shield)a.side+=side*impulse*fraction
   if(!b.shield)b.side-=side*impulse*(2-fraction)
   if(ready&&closing>.35){
    const force=clamp(.16+closing*.048,.19,.68)
    for(const [k,sign]of [[a,-side],[b,side]])if(!k.shield){
     k.bump=2*sign;k.impact=force*sign;k.v*=1-force*.043
    }
    if(Math.abs(a.oldD-b.oldD)>1.2){
     const rear=a.oldD<b.oldD?a:b
     if(!rear.shield)rear.hits++
    }else for(const k of [a,b])if(!k.shield)k.hits++
    a.contact=b.contact=7
   }
  }
 }
}
