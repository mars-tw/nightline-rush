// Exercise release physics at 20 Hz, using the same 8-bit controls as the pad.
import {C,byId} from '../server/domain.mjs'
import {curvature,wetness} from '../server/arcade.mjs'
import {step,makeRace,decode,result} from '../server/race.mjs'
export function drive21(run,bias=0){
 const state=makeRace(byId[run.mid],[{...run.spec}],C.npc,run.track)
 const k=state.cars[0],card=state.cfg.black21
 let input=0
 const history=[]
 while(!k.t&&state.tick<6000){
  const curve=curvature(state.cfg,k.d+k.v*.14)
  const grip=(.84+.002*state.grid[0].stats[3])*(1-wetness(state.cfg,k.d)*.09)
  let target=bias
  const next=card.barriers.find(x=>x[0]>k.d)
  if(next&&next[0]-k.d<84)target=next[1]
  if(card.proof>0&&k.d<card.proof&&card.proof-k.d<100)target=card.story===2?2.3:-2.3
  const slip=Math.abs(curve)>.003&&k.v>21
  const flow=Math.min(9.6,Math.max(-9.6,curve*k.v*k.v*.23/grip))
  const want=(target-k.x)*.36-k.side*.052+flow/(14*(1-.23*Math.abs(k.slip)))
  const band=Math.min(4,Math.round(Math.abs(want)*4))
  const steer=band?((want<0?1:2)|((4-band)<<6)):0
  const brake=card.exam==='brake'&&k.d>120&&k.d<129
  input=steer|(brake?4:(slip?8:0))|(!slip&&!brake&&k.n>2&&Math.abs(curve)<.006?16:0)
  if(history.length&&history.at(-1)[0]===input)history.at(-1)[1]++
  else history.push([input,1])
  step(state,[decode(input)])
 }
 if(!k.t)throw Error('timeout '+card.i)
 return {res:result(state,0),inputs:history}
}
