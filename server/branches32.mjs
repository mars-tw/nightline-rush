// SPDX-License-Identifier: AGPL-3.0-only
// Integrate the centreline on the renderer's two-metre grid. A fork is a
// second road, sampled by its own arc length. d always remains ranked
// main-course chainage, x always refers to the corresponding merge lane.
const clamp=(v,a,b)=>Math.max(a,Math.min(b,v))
const heading=(bends,d)=>{
 let yaw=0
 for(const [z,n,a,b] of bends){
  if(z>d)break
  yaw=a+b*(.5-.5*Math.cos(Math.PI*Math.min(1,(d-z)/n)))
 }
 return yaw
}
const distance=(a,b)=>Math.hypot(a[0]-b[0],a[1]-b[1])
const slide=(p,a,m)=>[p[0]+Math.sin(a)*m,p[1]-Math.cos(a)*m]
const precision=x=>Math.round(x*1000)/1000
export function buildForks(q){
 if(!q.cuts||q.black21?.mode==='survive'||q.challenge)return []
 let p=[0,0],d=0
 function anchor(z,side){
  while(d<z){p=slide(p,heading(q.bends,d),Math.min(2,z-d));d+=2}
  const theta=heading(q.bends,z)
  return [slide(p,theta+Math.PI/2,side*4.55),theta]
 }
 return q.cuts.map(([z,span,side],index)=>{
  const [a,from]=anchor(z,side),[b,to]=anchor(z+span,side)
  const type=(q.track*2+index)%6
  // Departure and merge angles taper away from the main road. Tune the
  // handles, never the clock, to remove about a hundred metres.
  const wanted=span-89-(type%3)*9
  let lo=span*.09,hi=span*.6,table,length
  for(let n=0;n<12;n++){
   const m=(lo+hi)/2
   const c=slide(a,from+side*.245,m),e=slide(b,to-side*.245,-m)
   table=[[...a,0]];length=0
   for(let i=1;i<=96;i++){
    const u=i/96,v=1-u
    const point=[0,1].map(k=>v**3*a[k]+3*v*v*u*c[k]+3*v*u*u*e[k]+u**3*b[k])
    length+=distance(point,table[i-1]);table.push([...point,length])
   }
   if(length<wanted)lo=m
   else hi=m
  }
  let j=1
  const points=Array.from({length:65},(_,i)=>{
   const l=length*i/64
   while(j<96&&table[j][2]<l)j++
   const u=table[j-1],v=table[j],f=(l-u[2])/(v[2]-u[2])
   return [0,1].map(k=>precision(u[k]+(v[k]-u[k])*f))
  })
  const bends=points.map((v,i)=>{
   if(!i||i===64)return 0
   const a=points[i-1],b=points[i+1]
   const yaw=Math.atan2(b[0]-v[0],v[1]-b[1])-Math.atan2(v[0]-a[0],a[1]-v[1])
   return Math.atan2(Math.sin(yaw),Math.cos(yaw))*64/length
  })
  return {id:index+1,z,span,side,type,length:precision(length),points,bends,
    hidden:type===1||type===5,drift:type===1||type===4,obstacle:type%2?-1:1}
 })
}
export function localBend(f,d){
 const u=clamp((d-f.z)*64/f.span,0,64),i=Math.min(63,Math.floor(u))
 return f.bends[i]+(f.bends[i+1]-f.bends[i])*(u-i)
}
export function forkPilot(s,k,u){
 for(const f of s.cfg.forks32){
  const delta=f.z-k.d
  if(delta>125||delta<=-f.span)continue
  if(delta>0){
   if(k.i!==1+(s.cfg.seed+f.id+s.cfg.track)%5)continue
   if(s.cars.some(r=>r!==k&&!r.t&&Math.abs(k.d-r.d)<9&&Math.abs(r.x-f.side*4.55)<2.2))continue
   u.steer=clamp((f.side*4.65-k.x)*.38-k.side*.074,-1,1)
   u.drift=f.drift&&delta<34;u.brake=false;u.nitro=true
  }else if(k.branch32===f.id){
   const u32=-delta/f.span
   const aim=f.side*4.55-(u32>.18&&u32<.65?f.obstacle*.75:0)
   const bend=localBend(f,k.d+8)
   u.steer=clamp((aim-k.x)*.36-k.side*.067+clamp(bend*k.v*k.v*.016,-.64,.64),-1,1)
   u.brake=false;u.drift=false;u.nitro=true
  }
 }
 return u
}
function strike(k,dir){
 // A hard impact leaves the tyres scrambling for traction. Keep steering
 // live, but limit acceleration for three seconds, including under boost.
 k.hits++;k.impact=dir;k.lock=10;k.v*=.17;k.slow=Math.max(k.slow,44)
 k.recovery33=60
 k.side=-dir*2;k.slip*=.25;k.exit=0;k.charge=0;k.foul32=true
}
// Only a forward swept crossing can enter. Each gate is consumed on
// passing it, even on a miss. Neither the client nor the save sets progress.
export function advanceFork(s,k,advance,input){
 const end=k.d+Math.max(0,advance)
 if(!k.branch32){
  if(k.bounce33){
   // Slide along the barrier into the through lane instead of driving
   // straight through an unbroken panel. Keep distance monotonic.
   const side=k.bounce33
   k.x=side*Math.max(2.45,Math.min(k.x*side,(k.oldX??k.x)*side-.42))
   k.side=-side*4
   if(k.x*side>2.45)return k.d
   k.bounce33=0
  }
  for(const f of s.cfg.forks32){
   if(f.id<=(k.passed32||0)||k.d>=f.z||end<f.z)continue
   k.passed32=f.id
   if(k.x*f.side<3.05)continue
   const ready=f.drift?k.v>=16&&(input.drift||Math.abs(k.slip)>.22):k.v>=31
   if(k.lock||!ready){
    // A locked or slow car bounces back onto the road. The intact gate
    // cannot be re-entered by backing up over the approach line.
    k.v*=.64;k.side=-f.side*2.5;k.failedGate32=s.tick
    if(!f.drift){
     k.hits++;k.impact=f.side;k.lock=Math.max(k.lock,6)
     k.slip*=.25;k.exit=0;k.charge=0
     k.bounce33=f.side;k.v*=.4
     return f.z
    }
    continue
   }
   if(!f.drift){
    // Each car can break each barrier once. Keep this separate from
    // passage credit, which still requires a clean run through the fork.
    ;(k.broken33??=[]).push(f.id)
    k.breakAt33=s.tick
    k.impact=f.side*.42
    k.v*=.97
   }
   k.branch32=f.id;k.foul32=false;k.enter32=s.tick
   const clearance=3.05-(k.half??1.03)
   k.forkMax32=f.side*4.55+clearance;k.forkMin32=f.side*4.55-clearance
   k.side*=.42;k.slip*=.42
   return f.z+(end-f.z)*f.span/f.length
  }
  return end
 }
 const f=s.cfg.forks32[k.branch32-1],t=(k.d-f.z)/f.span
 const next=t+Math.max(0,advance)/f.length,x=k.x-f.side*4.55
 // A 6.1 m road with a recessed opening on either bank. Bumper width
 // is evaluated on this road even though the main road is wider.
 const edge=3.05-(k.half??1.03)
 if(Math.abs(x)>edge){
  const dir=Math.sign(x)
  k.x=f.side*4.55+dir*(edge-.11)
  if(!k.lock)strike(k,dir)
  else k.side=-dir*1.5
 }
 if(t<.54&&next>=.54&&x*f.obstacle>.12){
  strike(k,f.obstacle);k.x=f.side*4.55-f.obstacle*.4
 }
 if(next<1)return f.z+next*f.span
 k.branch32=0;k.forkMax32=k.forkMin32=null
 if(!k.foul32){
  k.found32=f.id;k.foundAt32=s.tick
  ;(k.passages??=[]).push(f.id)
 }
 // Convert only the remaining metres to ordinary road motion.
 return f.z+f.span+(next-1)*f.length
}
export function forkFrame(s){
 const k=s.cars[0]
 return {lanes:s.cars.map(r=>r.branch32||0),found:k.found32||0,at:k.foundAt32||0,
  broken:k.broken33?.slice()??[],breakId:k.broken33?.at(-1)??0,breakAt:k.breakAt33??-100,
  foul:!!k.branch32&&!!k.foul32,denied:s.tick-(k.failedGate32??-90)<24}
}
