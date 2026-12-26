import {C,profile,setup} from '../server/domain.mjs'
import {curvature} from '../server/arcade.mjs'
// Use the live garage calculator. All nine SS+ parts at level ten, each
// with three maximum nitro modifiers. Choose maximum boosted top speed.
export function topProfile(){
 const p=profile()
 const ss=Object.values(C.cars).filter(c=>c.tier===4)
 p.parts=Array.from({length:9},(_,slot)=>({id:slot+1,t:5,slot,src:'weekly',level:10,mods:[[5,9],[5,9],[5,9]],locked:true}))
 p.serial=9;p.equip=Object.fromEntries(p.parts.map(x=>[x.slot,x.id]))
 let best=-1,id
 for(const car of ss){
  p.car=car.id
  p.bodykits[p.car]=[1,4,4,4,2,2,4]
  p.wraps=[0,1,2,5];p.films={[p.car]:0}
  const o=setup(p)
  const top=(40+o.pi*.04+o.stats[0]*.115)*(1.186+o.stats[5]*.001)
  if(top>best){best=top;id=p.car}
 }
 p.car=id;p.cars.push(id);p.films={[id]:0};p.bodykits={[id]:p.bodykits[id]}
 return p
}
const driver=p=>({...setup(p),motion:3,tour:1,series:1,hull:1,handling:20,cornerAssist:true,era:'0'.repeat(16),kit:p.bodykits[p.car]})
export const topSpec=()=>driver(topProfile())
export const starterSpec=()=>driver(profile())
export function driveMask(s,expert=true){
 const k=s.cars[0],q=s.cfg
 const curve=curvature(q,k.d+k.v*.14)
 const drift=Math.abs(curve)>(expert?.0022:.0046)&&k.v>21
 const flow=Math.max(-9.6,Math.min(9.6,curve*k.v*k.v*.23/(.84+.002*s.grid[0].stats[3])))
 let x=Math.max(-2.7,Math.min(2.7,curve*240))
 if(q.challenge?.goal==='gate')x=q.challenge.marks[k.checkpoint]?.[1]??x
 for(const mark of [q.signature,q.cut]){
  if(mark&&k.d>mark[0]-34&&k.d<mark[0]+mark[1]*.68)x=mark[2]*3.85
 }
 if(q.black21){
  const gate=q.black21.barriers.find(row=>row[0]>=k.d&&row[0]<k.d+90)
  if(gate)x=gate[1]
  else if(q.black21.mode==='cargo')x=-1.35
 }
 const block=s.cars.find(v=>v!==k&&!v.t&&v.d>k.d&&v.d-k.d<16&&Math.abs(v.x-x)<2.3)
 if(block)x=block.x>0?block.x-2.8:block.x+2.8
 const want=(x-k.x)*.36-k.side*.052+flow/(14*(1-.23*Math.abs(k.slip)))
 const band=Math.min(4,Math.round(Math.abs(want)*4))
 return (band?((want<0?1:2)|((4-band)<<6)):0)|(drift?8:0)|(expert||(!drift&&k.n>12&&Math.abs(curve)<.002)?16:0)|(k.item?32:0)
}
