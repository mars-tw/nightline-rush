// SPDX-License-Identifier: AGPL-3.0-only
// All rules use the 20 Hz simulation clock. Only a compact state summary reaches the display.
import catalog from '../app/data/catalog.json' with {type:'json'}
const clamp=(v,a,b)=>Math.min(b,Math.max(a,v))
export function setupArena(m,humans,track){
 const b=humans[0]?.bp
 if(!b)return m
 if(m.id!=='play0'||humans.length!==1||track!==b.track)throw Error('bad campaign grid')
 const lead=b.i===79?[12,14,15][b.stage]:b.focus
 const crew=b.mode==='crew'
 const roster=crew?[0,1,lead,(lead+6)%16,(lead+10)%16]:
     Array.from({length:b.duel?1:5},(_,j)=>(lead+j*3)%16)
 return {...m,seed:b.seed,length:b.length,pi:b.pi-(b.elite?0:55),rivals:roster,
  skill:49+2*b.ch+b.j+(b.elite?8:0),miss:b.elite?4:9,rain:b.rain}
}
export function initArena(s,b){
 s.cfg.black21=b
 if(b.rain&&!s.cfg.storm)s.cfg.storm=[0,145,b.length,200]
 const hunt=b.mode==='hunt'
 s.m={heat:1,pinned:0,integrity:100,out:[],proof:false,switch:0,shield:0,fast:0,brake:false,breach:0,escaped:0,
  reason:'',ok:false,remaining:30,points:[0,0],marks:0,rawTicks:0,stage:b.stage,i:b.i}
 for(let i=1;i<s.grid.length;i++){
  const d=s.grid[i]
  if(hunt){
   d.alias='PATROL '+i;d.style=i===1?'block':'speed'
   d.paint={};d.kit??=[0,2,1,0,1];d.police=true
   if(i<3)s.cars[i].d=-24-i*5
  }
  if(b.mode==='crew'){d.ally=i<=2;if(d.ally){d.skill+=i===1?19:15;d.pi+=i===1?42:22}d.alias=(d.ally?'TEAM ':'VS ')+d.alias}
  if(b.mode==='apex'&&i===1){d.lead=true;d.skill+=b.elite?6:2}
  if(b.mode==='survive')d.skill-=b.elite?0:7
 }
 s.cars[0].shield=b.mode==='cargo'?100:22
}
export function behavior(s,k,u){
 const b=s.cfg.black21,p=s.cars[0],m=s.m
 if(k.i===0){m.appliedBrake=u.brake;return u}
 const delta=k.d-p.d
 if(b.mode==='hunt'&&Math.abs(delta)<34){
  const flank=(k.i%2?1:-1)*(2.15-.12*m.heat)
  const desired=clamp(p.x+(delta>3?0:flank),-5.5,5.5)
  return {...u,steer:clamp(u.steer*.42+(desired-k.x)*.19-k.side*.048,-1,1),nitro:delta< -9&&k.n>10}
 }
 if(b.mode==='crew'&&k.i<=2){
  const line=k.i===1? -3.6:3.6
  const threat=s.cars.slice(3).find(t=>(t.branch32||0)===(k.branch32||0)&&Math.abs(t.d-k.d)<10)
  const x=k.i===1&&threat?clamp(threat.x+Math.sign(line)*2.25,-5,5):line
  return {...u,steer:clamp(.68*u.steer+(x-k.x)*.12,-1,1),nitro:k.i===2?delta<0&&k.n>18:u.nitro}
 }
 if(b.mode==='apex'&&k.i===1){
  if(b.focus===15){
   const phase=Math.floor(k.d/190)%2
   return {...u,steer:clamp(u.steer+(phase?.18:-.18),-1,1),nitro:k.n>12&&(k.exit>0||!phase&&delta<0)}
  }
  if(b.elite)return {...u,nitro:u.nitro||k.n>28&&delta< -4&&k.d>150}
 }
 return u
}
export function bpStep(s){
 const b=s.cfg.black21,m=s.m,k=s.cars[0]
 m.rawTicks++
 if(m.switch>0){
  m.switch--;m.rawTicks--
  if(!m.switch){m.shield=32;k.shield=32}
  return
 }
 if(m.shield>0)m.shield--
 const dist=k.d
 const cross=z=>k.oldD<z&&dist>=z
 m.fast=Math.max(m.fast,k.v*3.6)
 if(m.appliedBrake&&k.v>22)m.brake=true
 let damage=0
 if(k.hits>(m.last||0))damage=(Math.abs(k.bump||0)>1.8?3:6)+Math.min(12,Math.abs(k.impact)*10)
 for(const [z,center,radius] of b.barriers)if(cross(z)){
  if(Math.abs(k.x-center)>radius&&!k.shield){
   m.breach++;k.v*=.75;k.hits++;k.impact=.86*Math.sign(k.x-center);k.lock=6
   damage+=9
  }else m.marks++
 }
 m.last=k.hits
 if(b.proof&&cross(b.proof)&&Math.abs(k.x-(b.story===2?2.3:-2.3))<=3.3)m.proof=true
 const fail=why=>{if(!m.reason){m.reason=why;k.t=s.tick*.05}}
 if(b.mode==='hunt'){
  const nearby=s.cars.slice(1).filter(x=>(x.branch32||0)===(k.branch32||0)&&Math.abs(x.d-k.d)<10&&Math.abs(x.x-k.x)<4.8).length
  m.heat=clamp(m.heat+.008*nearby+(damage?.5:0)-(k.v>42?.011:0),1,5)
  m.pinned=k.v<9&&nearby>=2?m.pinned+1:0
  if(m.pinned>=100)fail('boxed')
  for(const z of b.zones)if(cross(z)&&k.v>=24){m.escaped++;m.heat=Math.max(1,m.heat-1.6)}
 }
 if(b.mode==='cargo'){
  m.integrity=Math.max(0,m.integrity-Math.ceil(damage*Math.sqrt(b.oldLength/b.length)))
  if(m.integrity<b.minCargo)fail('cargo')
 }
 if(b.mode==='relay'&&!m.swapped&&cross(b.length/2)){
  m.swapped=true;m.switch=24;k.shield=56
  Object.assign(s.grid[0],b.second)
  const body=catalog.cars[b.second.id].shell
  Object.assign(k,{nose:(body.base*.5+body.fore+8)/100,tail:(body.base*.5+body.aft+9)/100,half:body.width/200})
  k.edge=Math.min(6.42,7.43-1.035*k.half)
  k.slip=0;k.side=0;k.n=Math.max(60,k.n);k.v=Math.max(27,k.v)
 }
 const sorted=()=>s.cars.filter(c=>!m.out.includes(c.i)).sort((a,b)=>a.t&&b.t?a.t-b.t:a.t?-1:b.t?1:b.d-a.d||a.i-b.i)
 if(k.dnf)fail('time')
 if(b.mode==='survive'){
  m.remaining=(600-m.rawTicks%600)/20
  if(m.rawTicks%600===0){
   const loser=sorted().at(-1)
   m.out.push(loser.i);loser.t=s.tick*.05
   if(!loser.i)fail('knockout')
   else if(m.out.length===5)k.t=s.tick*.05
  }
 }else if(!k.t&&m.rawTicks>=b.limit*20)fail('time')
 const order=sorted()
 if(b.mode==='crew'){
  m.points=[0,0]
  order.forEach((v,n)=>m.points[v.i<3?0:1]+=[10,7,5,3,2,1][n])
 }
 if(k.t&&!m.reason){
  const rank=order.indexOf(k)+1
  if(b.mode==='crew'&&(m.points[0]<m.points[1]||m.points[0]===m.points[1]&&order[0].i>=3))fail('crew')
  if(b.mode==='hunt'&&m.escaped<1)fail('escape')
  if(b.mode==='relay'&&(!m.swapped||rank>(b.elite?2:3)))fail('relay')
  if(b.mode==='restore'){
   if(b.exam==='speed'&&m.fast<(b.elite?239:210))fail('speed')
   if(b.exam==='brake'&&!m.brake)fail('brake')
   if(b.exam==='drift'&&k.drift<b.driftGoal)fail('drift')
   if(b.exam==='grip'&&k.hits>b.cleanMax)fail('grip')
  }
  if(b.mode==='apex'&&rank>(b.duel||b.elite?1:3))fail('place')
  if(b.elite&&m.breach>1)fail('barrier')
 }
 m.distance=Math.floor(k.d);m.ok=!!k.t&&!m.reason
}
