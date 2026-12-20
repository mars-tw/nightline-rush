import {design,dynamics,integrate,pilot,extraFrame} from './arcade.mjs'
// Fixed 20 Hz. Coordinates are distance down a ribbon and signed lane offset in metres.
const clamp=(n,l,h)=>Math.min(h,Math.max(l,n))
export function rules(m,track=m.ch){
 const seed=m.seed
 return {length:m.length,track,...(m.id==='play5'?{specRace:true}:{}),seed:track>=9&&!m.challenge?[3702,7408,9690][track-9]:seed,wet:m.rain||track===10,...(m.challenge?{challenge:m.challenge}:{}),items:m.id==='play3',a:30+track*2,b:8+(seed%6),f:89+(seed%23),g:39+(track%4)*4,phase:seed%12}
}
export function bend(q,d){
 return -q.a/Math.pow(q.f,2)*Math.sin(d/q.f+q.phase)-q.b/Math.pow(q.g,2)*Math.sin(d/q.g)
}
export function makeRace(m,humans,npcs,track){
 const motion=humans[0]?.motion||1,arcade=motion===2||motion===3
 if(!humans.every(x=>(x.motion||1)===motion))throw Error('mixed motion')
 const cfg=arcade?design(rules(m,track)):rules(m,track),grid=humans.map((o,i)=>({...o,h:true,slot:i}))
 for(const i of m.rivals.slice(0,1+m.rivals.length-humans.length)){
  const n=npcs[i]
  const pi=m.pi-(grid.length-1)*4
  grid.push({h:false,slot:grid.length,alias:n.alias,style:n.style,id:n.car,npc:i,pi,skill:m.skill,miss:m.miss,stats:n.stats.slice()})
 }
 if(cfg.specRace){
  if(!arcade)throw Error('spec race requires an arcade client')
  for(const o of grid){
   o.pi=600;o.stats=[87,91,90,91,91,90];o.style=o.h?'driver':['driver','brake','drift','speed','line','all'][o.slot]
  }
 }
 if(motion===3)cfg.arcade=3
 const cars=grid.map((o,i)=>({...(arcade?dynamics():{}),i,d:-((Math.floor((grid.length-1-i)/2))*6),x:i%2?2:-2,v:0,side:0,slip:0,n:70,boost:0,drift:0,hits:0,lock:0,t:0,thrust:0,shield:0,slow:0,item:0,pick:0}))
 if(cfg.challenge)for(const k of cars)Object.assign(k,{score:0,checkpoint:0,lastCheck:0,feedback:0})
 return {cfg,grid,cars,tick:0}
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
 for(const k of cars){
  if(k.t)continue
  const o=grid[k.i],ai=!o.h||inputs[k.i]?.auto
  const u=ai?(q.arcade?pilot(s,k,o):bot(s,k,o)):inputs[k.i]||{}
  const turn=clamp(Number(u.steer)||0,-1,1),st=o.stats
  const curve=bend(q,k.d), slide=u.drift&&k.v>12
  if(!q.arcade)k.slip=slide?turn:0
  if(q.items&&Math.floor((k.d+30)/320)>k.pick){
   k.pick++;if(!k.item)k.item=1+(q.seed+k.pick*7+k.i*3)%5
  }
  if(u.use&&k.item){
   switch(k.item){
    case 1:k.thrust=36;break
    case 2:k.shield=70;break
    case 3:{const rival=cars.filter(v=>v.d>k.d&&!v.t).sort((a,b)=>a.d-b.d)[0];if(rival&&!rival.shield)rival.slow=23;break}
    case 4:k.n=100;break
    case 5:k.shield=45;k.thrust=16
   }
   k.item=0
  }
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
  k.v=clamp(k.v+clamp(top-k.v,-(u.brake?1.7:.92),accel/20),0,115)
  // Small lane assist, never a position-dependent speed bonus.
  const goal=turn*(5.7+st[2]*.026)*(slide?1.25:1)-curve*k.v*k.v*(slide?.14:.19)/grip
  k.side+=(goal-k.side)*(slide?.15+st[4]*.0003:.28)
  k.x+=k.side/20
  if(k.lock>0)k.lock--
  if(Math.abs(k.x)>6.45){
   k.x=Math.sign(k.x)*6.15;k.side=-k.side*.3
   if(!k.lock&&!k.shield){k.v*=.72;k.hits++;k.lock=18}
  }
  k.d+=k.v/20
  if(k.d>=q.length)k.t=(s.tick-(k.d-q.length)/Math.max(.01,k.v/20))/20
 }
 for(let i=0;i<cars.length;i++)for(const b of cars.slice(i+1)){
  const a=cars[i]
  if(a.t||b.t||Math.abs(a.d-b.d)>=4.35||Math.abs(a.x-b.x)>=1.95)continue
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
export function order(s){return [...s.cars].sort((a,b)=>a.t&&b.t?a.t-b.t:a.t?-1:b.t?1:b.d-a.d)}
export function result(s,i){
 const k=s.cars[i],list=order(s)
 return {place:list.indexOf(k)+1,humanPlace:list.filter(c=>s.grid[c.i].h).indexOf(k)+1,time:+k.t.toFixed(3),drift:Math.floor(k.drift),hits:k.hits,boost:k.boost,track:s.cfg.track,car:s.grid[i].id,...(s.cfg.challenge?{score:Math.floor(k.score)}:{})}
}
export function frame(s){
 return {type:'state',tick:s.tick,order:order(s).map(k=>k.i),cars:s.cars.map(k=>[k.d,k.x,k.v,k.side,k.slip,k.n,k.item,k.shield,k.thrust,k.slow,k.drift,k.hits,k.boost,k.t,...(s.cfg.arcade?extraFrame(k):[]),...(s.cfg.challenge?[Math.floor(k.score),k.checkpoint,k.lastCheck,k.feedback]:[])].map(x=>Math.round(x*100)/100))}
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
