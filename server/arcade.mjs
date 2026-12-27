// Route distance in metres. Each turn is a raised-cosine interpolation of heading.
// Renderers integrate this same heading on a fixed two-metre arc-length grid.
const clamp=(v,a,b)=>Math.max(a,Math.min(b,v))
const sign=Math.sign
import {advanceFork,localBend} from './branches32.mjs'
import {speedLimit,longDesign} from './routes31.mjs'
import {sameRoad} from './grid32.mjs'
export {roads} from './routes31.mjs'
export const design=longDesign
// Road water follows the same distance profile for every driver, including replays.
// Two wave lengths make the front build up and break up along the route.
// The 820 m tunnel cycle and portal ramps match the road shader.
export function exposure(q,d){
 const {phase,tunnel}=q.front
 let strength=.79+.14*Math.sin(d/111+phase)+.07*Math.sin(d/53+phase*.5)
 if(tunnel){
  const u=(d+tunnel)%820
  const t=clamp(Math.min((u-56)/36,(235-u)/39),0,1)
  strength*=1-.8*t*t*(3-2*t)
 }
 return strength
}
export function wetness(q,d){
 if(q.front)return exposure(q,d)*q.front.water
 if(!q.storm)return q.wet?1:0
 const [start,rise,hold,fall]=q.storm
 const t=clamp(Math.min((d-start)/rise,(start+rise+hold+fall-d)/fall),0,1)
 return .09+.91*t*t*(3-2*t)
}
export function curvature(q,d){
 for(const [start,len,,swing] of q.bends){
  if(d<start)return 0
  if(d<start+len)return swing*Math.PI*.5/len*Math.sin(Math.PI*(d-start)/len)
 }
 return 0
}
export function dynamics(){
 return {wheel:0,travel:0,slideFor:0,exit:0,impact:0,skid:0,gas:0,gear:1,rpm:.19,shift:0,drafting:0,contact:0,charge:0,angle:0,preBrake:0,assistPrep:0,scrub:0}
}
function aim(s,k,o){
 const q=s.cfg
 const zone=Math.floor(Math.max(0,k.d)/108)
 const skill=(o.skill||58)/100
 const dice=((q.seed*193+k.i*449+zone*257)%991)/991
 const miss=dice<(o.miss||8)/100
 const plan=o.tactics
 const forecast=curvature(q,k.d+k.v*(plan?plan.read:.19+.23*skill))
 const next=curvature(q,k.d+27)
 const preferred=[-5.35,5.35,-2.65,2.65,0,5.35][k.i]
 let line=preferred*.93+Math.sin(k.i*5+k.d/72)*.44+clamp((forecast-next)*85,-.65,.65)
 if(plan){
  const bend=clamp(forecast*88,-1,1)
  const phase=k.d/57+k.i
  const move=plan.burst
  line=plan.line*.72+plan.apex*bend+Math.sin(phase)*.34
  if(move==='switch')line+=Math.abs(forecast)>.005&&Math.abs(next)<Math.abs(forecast)?-bend*2.7:Math.sin(phase)*1.2
  if(move==='guard'&&s.cars.some(v=>v!==k&&sameRoad(k,v)&&k.d-v.d>0&&k.d-v.d<12))line=clamp(4.6*bend,-4.6,4.6)
  if(move==='draft'){
   const lead=s.cars.filter(v=>v!==k&&sameRoad(k,v)&&v.d>k.d+4.2&&v.d<k.d+26&&!v.t).sort((a,b)=>a.d-b.d)[0]
   if(lead)line=lead.x+(k.drafting>.68?(lead.x>0?-2.85:2.85):0.)
  }
  if(move==='emperor')line+=Math.sin(k.d/120)*1.1
  line=clamp(line,-5.1,5.1)
 }
 if(miss)line+=k.i%2===0?.77:-.77
 for(const other of s.cars){
  const gap=other.d-k.d
  if(other.i===k.i||!sameRoad(k,other)||gap<0||gap>13||Math.abs(other.x-line)>2.08)continue
  const options=[other.x-2.48,other.x+2.48].sort((a,b)=>Math.abs(k.x-a)-Math.abs(k.x-b))
  for(const alt of options){
   if(Math.abs(alt)>5.45||s.cars.some(v=>v.i!==k.i&&sameRoad(k,v)&&Math.abs(k.d-v.d)<7&&Math.abs(alt-v.x)<2.15))continue
   line=alt;break
  }
 }
 const wide=Math.abs(forecast),road=Math.abs(next)
 const snap=plan?.burst==='snap'
 const slide=plan?wide>plan.slide&&k.v>29&&!miss&&(!snap||k.slideFor<7):
  wide>(q.specRace?.0045:.0075)&&k.v>33&&['drift','all','brake'].includes(o.style)&&!miss
 const steer=clamp((line-k.x)*.30-k.side*.062+clamp(forecast*k.v*k.v*.016,-.71,.71)*(slide?1.12:1),-1,1)
 const sprint=q.specRace?(k.n>6&&(k.d<54&&s.tick>=9+k.i*2||k.d>140&&Math.abs(next)<.003&&k.exit<3&&!miss)):(o.style==='nitro'||o.style==='all'||dice>.67)&&Math.abs(next)<.003&&k.n>22&&k.d>85
 if(!plan){
  const slow=wide>.0054&&k.v>46&&road>=wide*.75&&!slide
  return {steer,drift:slide,brake:slow,nitro:!slow&&sprint,use:true,err:miss}
 }
 const straight=road<.0038&&wide<.006
 const long=straight&&Math.abs(curvature(q,k.d+62))<.0036
 const exit=k.exit>0||Math.abs(curvature(q,k.d-25))>.006&&wide<.004
 const left=q.length-k.d,finish=left<225
 const pass=s.cars.some(x=>x!==k&&sameRoad(k,x)&&x.d>=k.d-3&&x.d<=k.d+14&&!x.t)
 let fire=false
 switch(plan.burst){
  case 'launch':fire=k.d<64||long;break
  case 'pass':fire=straight&&pass;break
  case 'short':fire=straight&&s.tick%31<10;break
  case 'cruise':fire=long&&k.v>42;break
  case 'split':fire=straight&&Math.floor(k.d)%240<75;break
  case 'draft':fire=(k.drafting>.42&&road<.006)||(pass&&straight&&k.d>130);break
  case 'finish':fire=left<q.length*.37&&straight;break
  case 'long':fire=long;break
  case 'snap':fire=k.exit>0||straight&&s.tick%36<12;break
  case 'shift':fire=k.shift>0||straight&&k.rpm<.69;break
  case 'switch':fire=exit||pass&&straight;break
  case 'guard':fire=pass&&road<.0045;break
  case 'emperor':fire=(k.d<28||exit||long||left<450&&straight);break
  default:fire=exit||long&&k.d>280
 }
 const slow=wide>plan.brake&&k.v>52&&road>=wide*.85&&!slide
 return {steer,drift:slide,brake:slow,nitro:!slow&&!miss&&!slide&&((fire&&k.n>plan.reserve)||(finish&&k.n>2&&straight)),use:true,err:miss}
}
export function pilot(s,k,o){
 const u=aim(s,k,o)
 if(!o.paceBase)return u
 if(s.event35&&k.i===1)u.styleNitro=u.nitro
 const r=curvature(s.cfg,k.d+k.v*.13),gap=s.cars[0].d-k.d
 const charge=k.d<145||k.d>s.cfg.length-1900||gap>14
 // Keep the chase pair clear of the outer rail at boost speed. The leading
 // driver takes a late apex, the wing car takes the opposite entry.
 const grip=(.84+.002*o.stats[3])*(1-.09*wetness(s.cfg,k.d))
 const pull=clamp(r*k.v*k.v*.23/grip,-9.6,9.6)
 let lane=(k.i%2?2.2:-2.2)+clamp(175*r,-1.65,1.65)
 const ahead=s.cars.find(v=>v!==k&&sameRoad(k,v)&&!v.t&&v.d>=k.d&&v.d-k.d<17&&Math.abs(v.x-lane)<2.35)
 if(ahead)lane=clamp(ahead.x+(ahead.x>0?-2.75:2.75),-4.4,4.4)
 u.steer=clamp((lane-k.x)*.32-.056*k.side+pull/(14*(1-.23*Math.abs(k.slip))),-1,1)
 u.drift=Math.abs(r)>.0023&&k.v>24&&(!u.err||k.v>74)
 u.brake=!u.drift&&Math.abs(r)>.006&&k.v>65
 u.nitro=!u.brake&&k.n>(charge?2:24)&&(charge||Math.abs(r)<.0016)
 return u
}
function transmission(k){
 const gears=[0,18,30,44,59,76,94,122]
 if(k.shift>0)k.shift--
 if(!k.shift&&k.v>gears[k.gear]&&k.gear<7){k.gear++;k.shift=3}
 else if(k.gear>1&&k.v<gears[k.gear-1]*.83){k.gear--;k.shift=2}
 const low=k.gear===1?0:gears[k.gear-1]
 const fraction=clamp((k.v-low)/(gears[k.gear]-low),0,1)
 const rpm=(k.gear===1?.24+.73*fraction:.56+.43*fraction)+Math.abs(k.slip)*.12
 k.rpm=clamp(k.rpm+(rpm-k.rpm)*.56,.19,1)
}
export function integrate(s,k,o,input,ai){
 const q=s.cfg,st=o.stats,fork=k.branch32?q.forks32[k.branch32-1]:null
 const bendAt=d=>fork?localBend(fork,d):curvature(q,d)
 const curve=bendAt(k.d),turn=clamp(input.steer||0,-1,1)
 // The rain specialty only applies to legacy rain missions. All drivers face
 // the same grip loss at the same metre in a selected weather front.
 const loss=q.front?q.front.loss*exposure(q,k.d):o.style==='rain'?0:.09*wetness(q,k.d)
 const grip=(.84+.002*st[3])*(1-loss)
 const sport=q.handling===20
 // The current offline chassis has finite turn-in and recovery. Cap the
 // response to keep even a short wheelbase stable during opposite lock.
 const response=k.mass35?clamp(1420/k.mass35,.74,1.28):1
 const steerPower=.85+.00185*st[2]
 const fast=clamp((k.v-12)/32,0,1)
 const angleDemand=curve*k.v*k.v
 const counter=turn*k.slip<-.12
 const initiate=input.drift&&Math.abs(turn)>.15&&k.v>15&&k.lock===0&&!input.brake
 const keeping=input.drift&&!input.brake&&k.v>14&&k.lock===0&&Math.abs(k.slip)>.13
 if(k.contact>0)k.contact--
 if(k.exit>0)k.exit--
 if(k.lock>0)k.lock--
 // Fast initial bite and a quicker unwind. Do not use player PI or collection to select assistance.
 k.wheel+=(turn-k.wheel)*(sport?(counter?.66:turn===0?.57:.46):(counter?.54:.37))*response
 if(keeping||initiate){
  const direction=keeping?sign(k.slip):sign(turn)
  const limit=clamp(.43+Math.abs(curve)*22+.16*fast+st[4]*.0009,.42,.97)
  const yaw=direction*limit*(counter?.18:Math.abs(turn)<.1?.62:1)
  k.slip+=(yaw-k.slip)*(sport?(counter?.52:.255):(counter?.4:.21))*response
 }else k.slip*=(counter?.55:.76)+(1-response)*.2
 if(Math.abs(k.slip)<.025)k.slip=0
 const slide=Math.abs(k.slip)
 // Auto corner-brake assist (default on for humans unless disabled in settings): gently feathers brake right before sharp bends
 // to prevent heavy tyre scrub and understeer, without granting the full manual pre-brake exit surge.
 const aheadBend=Math.max(Math.abs(bendAt(k.d+20)),Math.abs(bendAt(k.d+34)),Math.abs(bendAt(k.d+clamp(k.v*.92,40,88))))
 let autoBrake=0
 if(!ai&&o.cornerAssist!==false&&!input.brake&&!keeping&&!initiate&&k.lock===0&&k.v>36){
  const aheadLoad=aheadBend*k.v*k.v
  if(aheadBend>.0046&&aheadLoad>15.0*grip&&Math.abs(curve)<aheadBend*.92){
   autoBrake=clamp((aheadLoad-15.0*grip)*.025,.14,aheadBend>.013?.86:.40)
   k.assistPrep=Math.min(.78,(k.assistPrep||0)+.20)
   k.scrub=Math.max(0,(k.scrub||0)-.16)
  }
 }
 if(!autoBrake&&(k.assistPrep||0)>0)k.assistPrep=Math.max(0,k.assistPrep-.021)
 // Direct steering without braking or drifting scrubs tyre speed, softens exit grip briefly, and pushes the nose slightly wide (understeer).
 // A driver who pre-braked before the corner enters with balanced tyres and avoids heavy scrub.
 let scrubLoss=0,steerGrip=1,pushOut=0
 const prepared=Math.min(1,(k.preBrake||0)+(k.assistPrep||0)*.78+(k.exit>0?.65:0))
 if(!input.brake&&!autoBrake&&slide<.16&&k.v>18){
  const steerDemand=Math.abs(k.wheel)*k.v*(.05+Math.abs(curve)*15)
  const scrubExcess=Math.max(0,Math.abs(angleDemand)+steerDemand*.48-6.5*grip)
  if(scrubExcess>0){
   const factor=1-.85*prepared
   scrubLoss=clamp(scrubExcess*.115*factor,0,2.6)
   steerGrip=1-clamp(scrubExcess*.024*factor,0,.34)
   if(Math.abs(curve)>.001)pushOut=-sign(curve)*clamp(scrubExcess*.14*factor,0,2.8)/grip
   if(factor>.3)k.scrub=Math.min(1,(k.scrub||0)+clamp(scrubExcess*.022*factor,.04,.25))
  }else if((k.scrub||0)>0)k.scrub=Math.max(0,k.scrub-.06)
 }else if((k.scrub||0)>0)k.scrub=Math.max(0,k.scrub-.12)
 // Pre-corner braking keeps tyres cool and sets up a stronger corner exit when getting back on power.
 const cornerNear=Math.max(Math.abs(curve),Math.abs(bendAt(k.d+28)))
 if(input.brake&&!keeping&&k.v>18&&cornerNear>.0018){
  k.preBrake=Math.min(1,(k.preBrake||0)+.28)
  k.scrub=0
  steerGrip*=1.12
 }else if(!input.brake&&!autoBrake&&!keeping&&(k.preBrake||0)>.18&&k.lock===0&&Math.abs(k.x)<6.1&&(Math.abs(curve)<.0055||Math.abs(curve)<=Math.abs(bendAt(k.d-12))+.0004)){
  k.exit=Math.max(k.exit,14+Math.round(12*k.preBrake))
  k.preBrake=0
 }else if(!input.brake&&!autoBrake&&(k.preBrake||0)>0){
  k.preBrake=Math.max(0,k.preBrake-.018)
 }
 // While drifting the chassis points into the bend, but inertia keeps the rear moving outward.
 const flow=clamp(curve*k.v*k.v*.23/grip,-9.6,9.6)
 const turning=(k.wheel*(10.9+fast*3.5)*steerPower*steerGrip)*Math.min(1,k.v/9)
 const follow=sport&&slide>.18&&k.slip*curve>0?slide*clamp(1-Math.abs(turn)*.25,.55,1):0
 const sideTarget=turning*(1-slide*.38)-flow*(1-slide*.18-.19*follow)+pushOut
 const sideResponse=counter?.35:(.32-.195*slide)*grip
 k.side+=(sideTarget-k.side)*sideResponse*response
 if(k.v<1)k.side*=k.v
 k.x+=k.side*.05
 k.travel=Math.atan2(k.side,Math.max(15,k.v))
 k.angle=clamp(k.travel+(sport?.69:.62)*k.slip+.047*k.wheel,-.79,.79)
 k.skid=Math.max(clamp((slide-.13)*1.4,0,1),scrubLoss>0?clamp(scrubLoss*.55,0,.62):0)
 const loaded=slide>.26&&Math.abs(k.x)<6.18&&k.v>19&&!k.lock
 if(loaded&&Math.abs(curve)>.0018&&k.slip*curve>0){
  k.drift+=k.v*.05
  k.slideFor++
  k.charge=Math.min(1,k.charge+.071*grip)
 }else if(!keeping&&!initiate){
  if(k.slideFor>=8&&Math.abs(k.x)<6.02&&!k.lock&&!input.brake){
   k.exit=7+Math.round(9*k.charge)
   if(s.duel&&k.i===0)k.driftExit34=s.tick+k.exit
   if(sport&&input.nitro&&k.n>=1.45)k.exit+=3
   k.n=Math.min(100,k.n+8*k.charge)
  }
  k.slideFor=0;k.charge=0
 }
 let draft=0
 for(const r of s.cars){
  const gap=r.d-k.d
  if(r.i!==k.i&&sameRoad(k,r)&&gap>4.35&&gap<23&&Math.abs(k.x-r.x)<1.45&&!r.t&&k.v>23)draft=1
 }
 k.drafting=clamp(k.drafting+(draft?.12:-.15),0,1)
 const boost=input.nitro&&k.n>=1.45&&!input.brake&&k.lock===0
 k.gas=boost?1:k.thrust>0?.9:k.exit>0?.62:0
 if(boost)k.boost++
 if(s.duel&&k.i===0&&boost&&k.exit>0&&s.tick<k.driftExit34)s.duel.exit=1
 k.n=clamp(k.n+(boost?-1.43:loaded?.64:.14+.21*k.drafting),0,100)
 // A tuned car should feel tuned: rating above the field adds pull and pace, and shrugs off a brush with the wall.
 const edge=o.edge||0
 const vbase=o.paceBase||(40+o.pi*.040+st[0]*.115)*(1+.045*edge)
 let top=vbase*(1+k.gas*(.186+st[5]*.001)+k.drafting*.046)
 if(o.paceBase){
  // Low-pass drafting pressure fades completely in the final 1.8 km.
  // No warping, forced passes, extra energy or changes to player controls.
  const shadow=clamp((s.cars[0].d-k.d)/75,-1,1)*clamp((q.length-k.d-1800)/650,0,1)
  k.pressure=(k.pressure||0)*.98+shadow*.02
  top*=(.978+.00020*o.skill+.049*k.pressure)*(input.err?.94:1)
 }else if(ai&&!q.specRace)top*=(.693+.245*(o.skill||60)/100+(o.style==='speed'?.012:0))*(input.err?.82:1)
 const turnLoad=Math.max(0,Math.abs(angleDemand)-(14+slide*16)*grip)
 top*=1-clamp(turnLoad*.0075,0,.37)
 if(k.slow>0)top*=.67
 const tuned=o.paceBase?clamp((o.pacePI-750)/330,0,1):edge
 const throttle=(6.3+(o.pacePI??o.pi)*.005+st[1]*.052)*(1+.3*tuned)*(1+.44*(1-fast))*(ai&&!q.specRace&&!o.paceBase?.89:1)
 const releasePush=sport&&k.exit>0&&boost?4.5:0
 const launchPush=k.perfect32&&s.tick<=22?8:0
 const push=throttle*(k.shift>0?.46:1)*(1-(k.scrub||0)*.28)+k.gas*14+2.8*k.drafting+releasePush+launchPush
 const pull=Math.sqrt(response)
 const dv=input.brake?-Math.min(k.v,(1.38+.0025*st[3])*pull):(autoBrake>0?-Math.min(k.v,autoBrake*(1.25+.002*st[3])*pull):clamp(top-k.v,-1.36,push*.05*pull)-scrubLoss)
 const limit=speedLimit(q,k.d)
 const traction=k.recovery33>0?Math.min(dv,.35):dv
 if(k.recovery33>0)k.recovery33--
 k.v=clamp(k.v+traction,0,Math.min(125,limit))
 k.impact*=.67
 if(!fork&&Math.abs(k.x)>(k.edge??6.42)){
  const signWall=sign(k.x)
  k.x=signWall*6.14;k.side=-signWall*Math.max(1.25,Math.abs(k.side)*.32)
  if(!k.shield&&!k.lock){
   k.v*=.56+.17*edge;k.hits++;k.impact=signWall;k.lock=9
  }else if(!k.shield)k.v*=.95
  k.exit=0;k.slideFor=0;k.charge=0;k.slip*=.28
 }
 transmission(k)
 // The late apex rewards a precise line, but never skips distance.
 if(q.signature&&!fork){
  const [entry,span,inside]=q.signature
  if(k.d<entry+span*.55&&k.d+k.v*.05>=entry+span*.55&&k.x*inside>3.1&&!k.lock){
   k.thrust=Math.max(k.thrust,32);k.n=Math.min(100,k.n+28)
  }
 }
 const advance=Math.min(limit*.05,k.v*.05*Math.max(.87,Math.cos(k.travel))*(1-(sport?.032:.047)*slide*slide)*(1+clamp(curve*(k.x-(fork?fork.side*4.55:0)),-.04,.04)))
 k.d=q.forks32?.length?advanceFork(s,k,advance,input):k.d+advance
 if(k.d>=q.length)k.t=(s.tick-(k.d-q.length)/Math.max(.01,advance))*.05
}
export function extraFrame(k){
 return [k.angle,k.wheel,k.gas,k.impact,k.rpm,k.gear,k.shift,k.exit,k.drafting,k.skid,k.charge]
}

