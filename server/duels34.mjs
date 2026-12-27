// SPDX-License-Identifier: AGPL-3.0-only
import {sameRoad} from './grid32.mjs'

// A single player, the invited driver in slot one and four distinct guests.
// A fixed roster and tune make a retry independent of the garage and ad history.
export function invite(m,d){
 const rivals=[d.person]
 for(let i=0;rivals.length<5;i++){
  const n=(d.track+3*i)%16
  if(n!==d.person)rivals.push(n)
 }
 return {...m,rivals,skill:62+4*d.id,miss:14-d.id,pi:600}
}
export function setupDuel(s,d,npcs){
 const {cfg,grid}=s
 cfg.duel34=d.id
 for(const car of grid){
  car.pi=600;car.stats=[87,91,90,91,91,90]
  delete car.edge
  if(!car.h){
   const n=npcs[car.npc],form=car.slot===1?d.form:Math.min(2,d.form)
   car.id=n.career.key;car.kit=n.career.forms[form].kit.slice()
   car.number=n.number;car.evolution=form;car.tactics=n.career.tactic
  }
 }
 s.duel={card:d,target:0,charge:0,until:0,paid:0,passes:0,flash:0,items:0,types:0,special:0,speed:0,exit:0}
}
function release(a){a.target=0;a.charge=0;a.until=0}

// At 20 Hz, follow a single car continuously for 0.6 s. The pass window is
// measured in simulation ticks; pausing, changing targets or crossing roads
// cannot bank charge. A cleared bumper, not a rank swap, earns the refill.
export function chase(s){
 const {cars,tick,duel:a}=s,k=cars[0]
 if(k.v*3.6>=210)a.speed++
 if(tick<=80||k.lock||k.contact||k.v<=23||k.branch32||k.dnf||cars.some(r=>r.i&&s.touching?.has(r.i))){
  release(a);return
 }
 const lead=cars[a.target]
 if(a.until){
  if(tick>a.until||lead.t||!sameRoad(k,lead)){release(a);return}
  if(k.d-lead.d>=(k.tail??2.18)+(lead.nose??2.18)){
   a.paid|=1<<lead.i;a.passes++;a.flash=tick+24
   a.refill=Math.min(25,100-k.n)
   k.n+=a.refill
   release(a)
  }
  return
 }
 let pick=0,dist=23
 for(let i=1;i<cars.length;i++){
  const r=cars[i],gap=r.d-k.d
  if(r.t||!sameRoad(k,r)||(a.paid&(1<<i))||Math.abs(r.x-k.x)>=1.45)continue
  if(gap>4.35&&gap<dist){pick=i;dist=gap}
 }
 if(!pick){release(a);return}
 a.charge=pick===a.target?a.charge+1:1
 a.target=pick
 if(a.charge===12)a.until=tick+60
}
export function deployed(a,id){
 const flag=1<<id
 if(!(a.items&flag)){a.items|=flag;a.types++}
 if(id===9||id===11||id===12)a.special=1
}
export function duelProgress(s){
 const a=s.duel,k=s.cars[0],cut=Number(!!k.passages?.length)
 const bits=Number(!!k.perfect32)|Number(k.drift>=80)<<1|cut<<2
 let value=0
 switch(a.card.task){
  case 'speed':value=a.speed;break
  case 'drift':value=Math.floor(k.drift);break
  case 'items':value=a.types;break
  case 'pass':value=a.passes;break
  case 'cut':value=cut;break
  case 'exit':value=a.exit;break
  case 'special':value=a.special;break
  case 'final':value=Number(!!k.perfect32)+Number(k.drift>=80)+cut;break
 }
 return {value:Math.min(value,a.card.target),bits}
}
export function duelFrame(s){
 const a=s.duel
 return {...duelProgress(s),target:a.target,charge:a.charge,left:Math.max(0,a.until-s.tick),
  flash:a.flash>s.tick,refill:Math.round(a.refill||0),passes:a.passes}
}
export function duelResult(s,list){
 const a=s.duel
 return {id:a.card.id,...duelProgress(s),rival:list.findIndex(c=>c.i===1)+1,passes:a.passes}
}

// Saved bits: finish, beat the named rival, meet the skill goal.
// Never award the same objective twice, even across different successful runs.
export function awardDuel(p,res,d){
 const r=res.duel34
 const old=p.duels34[d.id],before=old?.stars||0
 const stars=1|(res.place<r.rival?2:0)|(r.value>=d.target?4:0)
 const gain=stars&~before,all=stars|before,record=!old||res.time<old.best
 const gold=(gain&1?1200:0)+(gain&2?800:0),metal=gain&4?4:0
 p.gold+=gold;p.metal+=metal
 const best=record?res.time:old.best
 p.duels34[d.id]={stars:all,best}
 return {...r,stars,gain,all,gold,metal,best,record}
}
