// One 20 Hz simulation runs in the app and during replay. The six unique
// starting lines allow even the widest car (2.16 m) to pass without contact.
const gridX=[-1.25,1.70,-3.80,3.95,-6.05,6.18]
const clamp=(v,a,b)=>Math.max(a,Math.min(b,v))
export const sameRoad=(a,b)=>(a.branch32||0)===(b.branch32||0)

export function formGrid(s){
 const n=s.cars.length
 const hunt=s.cfg.black21?.mode==='hunt'
 // Two patrol cars start behind in pursuit events.
 const row=hunt?[3,4,5,0,1,2]:[n-1,0,1,2,3,4]
 for(const k of s.cars){
  k.x=k.startX=gridX[k.i]
  k.d=-6.8*row[k.i]
 }
 s.solo32=true
}

// Already holding Nitro on the first sample is a normal start. A fresh
// press after GO has a 350 ms window. Replays require no extra input bit.
export function launch(s,k,u){
 if(s.tick>8||k.launchPressed||!u.nitro)return
 k.launchPressed=true
 if(s.tick===1||u.brake||k.n<1.45)return
 k.perfect32=true
 k.thrust=Math.max(k.thrust,23)
}

// Blend each driver's own line in gradually after three seconds. Work in
// steering space so even a correction near a rail goes through the tyres.
// The driver can choose a different lane to pass, but never crosses an
// occupied one. When boxed in, lift off or brake and wait for a gap.
export function traffic(s,k,u,curve,grip){
 const slip=Math.abs(k.slip)
 const feed=clamp(curve*k.v*k.v*.23/grip,-9.6,9.6)/(14*(1-.23*slip))
 const steerTo=x=>clamp((x-k.x)*.31-.06*k.side+feed,-1,1)
 if(s.tick<=60){
  u.steer=steerTo(k.startX)
  u.drift=false
  u.brake=false
  // The front row spends fuel first. Stagger the other drivers by reaction time.
  u.nitro=k.n>6&&s.tick>=1+(k.i-1)*2
  return u
 }
 const margin=k.edge??6.42
 const reach=margin-.28
 let target=clamp(k.x+(u.steer+.06*k.side-feed)/.31,-reach,reach)
 const merge=clamp((s.tick-60)/50,0,1)
 if(merge<1){
  target=k.startX+(target-k.startX)*merge*merge*(3-2*merge)
  if(merge<.5)u.drift=false
 }
 let left=-reach,right=reach,blocked=false,passing=null
 for(const v of s.cars){
  if(v===k||v.t||!sameRoad(k,v))continue
  // Read from a common tick boundary, independent of integration order.
  const gap=v.oldD-k.oldD, dx=k.oldX-v.oldX
  const closing=k.v-v.v
  const ahead=gap>=0
  const sideBySide=Math.abs(gap)<8.5
  if(!sideBySide&&Math.abs(gap)>12+Math.max(0,ahead?closing:-closing)*.76)continue
  const clearance=(k.half??1)+(v.half??1)+.58+.28*slip
  const projected=v.oldX+clamp(v.side*.24,-.86,.86)
  if(Math.abs(dx)>1.45){
   if(dx<0)right=Math.min(right,projected-clearance)
   else left=Math.max(left,projected+clearance)
  }else if(ahead&&(!passing||gap<passing.gap)){
   passing={gap,projected,clearance,closing}
  }
 }
 if(passing){
  const {gap,projected,clearance,closing}=passing
  const l=projected-clearance,r=projected+clearance
  if(l>=left&&(r>right||Math.abs(l-target)<Math.abs(r-target)))right=Math.min(l,right)
  else if(r<=right)left=Math.max(r,left)
  else blocked=true
  if(gap<7.5+Math.max(closing,0)*.38&&Math.abs(k.x-projected)<clearance-.15){
   u.nitro=false
   if(blocked||closing>1.5){u.brake=true;u.drift=false}
  }
 }
 if(left>right){
  // The only safe line in a closing gap is the existing one.
  u.nitro=false
  u.steer=steerTo(k.x)
 }else if(merge<1||target<left||target>right){
  u.steer=steerTo(clamp(target,left,right))
 }
 return u
}
