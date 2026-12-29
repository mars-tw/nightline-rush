// SPDX-License-Identifier: AGPL-3.0-only
// Solo career only. The run carries the selected driver and previous result,
// so the live simulation and a replay build the very same field.
import {sameRoad} from './grid32.mjs'
const clamp=(n,lo,hi)=>Math.max(lo,Math.min(hi,n))
const tracks={chase:[14,0,11,17],drift:[1,13,4,9]}
const target=3000
export const validEvent=(mode,who,track)=>
 ['chase','drift'].includes(mode)&&Number.isInteger(who)&&who>=0&&who<16&&tracks[mode][who>>2]===track

// Fictional curb masses from the car's proportions and construction. The
// original starter remains the reference. No parts, tier or ad multipliers.
const construction={barchetta:-135,kamm:-64,hatch:-57,prototype:-205,targa:-58,
 wedge:-74,mid:-96,bridge:-60,muscle:120,saloon:122,estate:135,box:61}
export function mass35({length,width,height,shape}){
 return clamp(Math.round(1420+(length-440)*2.95+(width-186)*3.5+(height-129)*3.6+(construction[shape]||0)),1020,1950)
}

export function roster35(m,h,track){
 if(m.id!=='play0'||!validEvent(h.event35,h.opponent35,track))throw Error('invalid')
 return {...m,rivals:[0,3,7,9,11].map(i=>(h.opponent35+i)%16),skill:77,miss:8}
}
const tally=()=>({points:0,pending:0,chain:0,best:0,rest:0,hits:0})
export function initEvent(s,npcs){
 const [h,rival]=s.grid,mode=h.event35
 s.cfg.event35=mode
 const driver=npcs[rival.npc]
 // A rematch changes the line and use of fuel, never top speed or fuel supply.
 const revenge=h.last35===1
 const form=revenge?3:2
 Object.assign(rival,{id:driver.career.key,kit:driver.career.forms[form].kit.slice(),
  lead:true,evolution:form,number:driver.number,tactics:driver.career.tactic,revenge35:revenge})
 s.event35={mode,person:rival.npc,locks:0,heat:0,cool:0,distance:null,player:tally(),rival:tally()}
 if(mode==='chase'){
  for(const o of s.grid.slice(2,4)){
   Object.assign(o,{police:true,alias:'PATROL '+(o.slot-1),id:o.slot===2?'c08':'w15',
    kit:[0,2,1,0,1,3,1],film:5,number:90+o.slot,skill:87,miss:4})
  }
 }
}

// A patrol pair follows on opposite sides. They must find the runner on
// the same branch and physically close the gap with their own throttle.
export function eventPilot(s,k,o,u,curve,grip){
 const runner=s.cars[0],delta=k.oldD-runner.oldD
 if(!sameRoad(runner,k)||s.tick<=60)return u
 const feed=clamp(curve*k.v*k.v*.23/grip,-9.6,9.6)/(14*(1-.23*Math.abs(k.slip)))
 const steer=x=>clamp((clamp(x,-5.45,5.45)-k.x)*.31-k.side*.06+feed,-1,1)
 if(o.police){
  const flank=(k.i===2?-1:1)*(delta>5?.65:2.48)
  if(Math.abs(delta)<56)u.steer=steer(runner.oldX+flank)
  u.brake=delta>12&&k.v>runner.v+1
  u.nitro=!u.brake&&delta< -9&&k.n>3&&Math.abs(curve)<.005
  if(u.brake)u.drift=false
  return u
 }
 if(k.i!==1)return u
 const t=o.tactics
 let line=t.line+t.apex*clamp(curve*115,-1,1)
 if(t.burst==='switch')line+=Math.sin(k.d/39)*2.1
 if(t.burst==='guard'&&delta>5&&delta<15)line=runner.oldX
 if(t.burst==='draft'&&delta< -6&&delta> -24)line=runner.oldX
 if(o.revenge35&&delta<0&&delta> -22)line=runner.oldX+(runner.oldX>0?-2.9:2.9)
 u.steer=steer(line)
 u.drift=k.v>22&&Math.abs(curve)>Math.min(.006,t.slide)&&!u.err
 u.brake=!u.drift&&Math.abs(curve)>t.brake&&k.v>58
 const press=o.revenge35&&Math.abs(delta)<24
 // The regular pilot preserves its own burst policy in styleNitro.
 u.nitro=!u.brake&&k.n>(press?3:t.reserve)&&
  (press&&Math.abs(curve)<.004||u.styleNitro||k.d>s.cfg.length-200)
 return u
}
function chaseTick(s,a,k){
 let nearest=Infinity,spotted=false
 for(let i=2;i<=3;i++){
  const police=s.cars[i]
  if(!sameRoad(k,police)||police.t)continue
  const gap=Math.abs(police.d-k.d)
  nearest=Math.min(nearest,gap)
  if(gap<10&&Math.abs(k.x-police.x)<2.85)spotted=true
 }
 a.distance=Number.isFinite(nearest)?Math.round(nearest):null
 if(a.cool>0){a.cool--;return}
 if(s.tick<=60||k.t)return
 // A real nitro burn shakes the lock, so saving fuel or taking the fork
 // can be worth more than sprinting for first place.
 a.heat=spotted&&k.gas!==1?a.heat+1:Math.max(0,a.heat-2)
 if(a.heat>=50){
  a.locks++;a.cool=65;a.heat=0
  if(a.locks>=3)k.t=s.tick*.05
 }
}
function driftTick(a,k,finish){
 // Count only tyre slip already validated against curve direction, speed,
 // body contact and road edges. A recent hit drops only the unbanked turn.
 const m=k.drift-k.startDrift35
 if(k.hits!==a.hits||k.contact||k.lock){
  a.pending=a.rest=a.chain=0;a.hits=k.hits;return
 }
 if(m>0){
  if(!a.pending)a.chain=Math.min(3,a.chain+1)
  a.best=Math.max(a.best,a.chain)
  a.pending+=m*(1.1+Math.abs(k.slip)*2+Math.min(1,k.v/65))*a.chain
  a.rest=0
 }else if(++a.rest>70)a.chain=0
 if(a.pending&&(finish||k.t||a.rest>=10)){
  a.points+=Math.round(a.pending);a.pending=0
 }
}
export function eventTick(s){
 const a=s.event35,[p,rival]=s.cars
 if(a.mode==='chase')chaseTick(s,a,p)
 else {
  driftTick(a.player,p,p.t)
  driftTick(a.rival,rival,p.t)
 }
}
export function eventFrame(s){
 const a=s.event35
 if(a.mode==='chase')return {locks:a.locks,heat:a.heat*2,cool:a.cool,distance:a.distance}
 return {points:a.player.points,pending:Math.round(a.player.pending),chain:a.player.chain,
  best:a.player.best,opponent:a.rival.points,target}
}
export function eventResult(s,list){
 const a=s.event35,report=eventFrame(s)
 const caught=a.locks>=3,ok=!s.cars[0].dnf&&(a.mode==='chase'?!caught:report.points>=target)
 const rival=list.indexOf(s.cars[1])+1
 const outcome=a.mode==='drift'?Math.sign(report.points-report.opponent):
  caught||list.indexOf(s.cars[0])+1>rival?-1:1
 return {...report,mode:a.mode,person:a.person,rival,outcome,ok}
}
export function saveEvent(p,res){
 const a=res.event35
 const saved=p.rivals35??={people:{}}
 saved.lead=a.person
 const r=saved.people[a.person]??={wins:0,losses:0,ties:0,best:0,fastest:0}
 r[a.outcome>0?'wins':a.outcome<0?'losses':'ties']++
 r.last=a.outcome
 r.mode=a.mode
 if(a.mode==='drift')r.best=Math.max(r.best,a.points)
 else if(a.ok)r.fastest=Math.min(r.fastest||Infinity,res.time)
 return {...a,bestScore:r.best,fastest:r.fastest}
}
