import {curvature} from '../server/arcade.mjs'
import {makeRace,step,result,decode,frame} from '../server/race.mjs'
import {setup,profile,C,passed} from '../server/domain.mjs'

// Uses the six public keyboard bits only. No assistance or track edits in replay.
export function drive(m,{spec=setup(profile(),false,Math.min(1000,m.pi+50)),lane=-4.55,film=false,coast=false,track=m.ch}={}){
 const s=makeRace(m,[{...spec,motion:spec.series===1?3:2}],C.npc,track),k=s.cars[0],inputs=[]
 const frames=film?[{...frame(s),mask:0}]:[]
 const grip=(.84+.002*spec.stats[3])*(s.cfg.wet&&spec.style!=='rain'?.91:1)
 let mask=0
 while(!k.t&&s.tick<6000){
  if(!coast&&s.tick%2===0){
   const r=curvature(s.cfg,k.d+k.v*.13)
   const flow=Math.max(-9.6,Math.min(9.6,r*k.v*k.v*.23/grip))
   const slide=Math.abs(r)>.0032&&k.v>21
   const target=m.goal==='gate'&&k.d>80?(m.challenge.marks[k.checkpoint]?.[1]??0):film&&k.d>79?Math.max(-3.6,Math.min(3.6,curvature(s.cfg,k.d+23)*283)):lane
   const err=(target-k.x)*.35-k.side*.057+flow/(14*(1-.23*Math.abs(k.slip)))
   const turn=Math.abs(err)>.29?Math.sign(err):0
   const boost=(k.d>(film?12:-7)&&k.d<64||k.d>218&&Math.abs(r)<.003&&k.exit<4)&&k.n>4
   mask=(turn>0?2:turn<0?1:0)+(slide?8:0)+(boost?16:0)+(k.item?32:0)
  }
  if(inputs.at(-1)?.[0]===mask)inputs.at(-1)[1]++
  else inputs.push([mask,1])
  step(s,[decode(mask)])
  if(film)frames.push({...frame(s),mask})
 }
 const res=result(s,0)
 return {res,ok:!!res.time&&passed(m,res),inputs,frames,grid:s.grid,cfg:s.cfg,hits:s.cars.map(v=>v.hits)}
}

// 比較像真人的開法：彎裡甩尾蓄氣，直線才噴，前面有車就換邊。最後的軒割要這樣才跑得贏。
export function chase(m,spec,track,line=0){
 const s=makeRace(m,[spec],C.npc,track),k=s.cars[0],grip=.84+.002*spec.stats[3],inputs=[]
 while(!k.t&&s.tick<6000){
  const c=curvature(s.cfg,k.d+k.v*.14),flow=Math.max(-9.6,Math.min(9.6,c*k.v*k.v*.23/grip)),slip=Math.abs(c)>.0035&&k.v>21
  let target=line+Math.max(-2.5,Math.min(2.5,c*200));const block=s.cars.find(v=>v!==k&&v.d>k.d&&v.d-k.d<16&&Math.abs(v.x-target)<2.3&&!v.t)
  if(block)target=block.x>0?block.x-2.8:block.x+2.8
  const want=(target-k.x)*.36-k.side*.052+flow/(14*(1-.23*Math.abs(k.slip))),band=Math.min(4,Math.round(Math.abs(want)*4))
  const mask=(band?((want<0?1:2)|((4-band)<<6)):0)|(slip?8:0)|(!slip&&k.n>2&&Math.abs(c)<.006?16:0)
  if(inputs.at(-1)?.[0]===mask)inputs.at(-1)[1]++;else inputs.push([mask,1])
  step(s,[decode(mask)])
 }
 return {res:result(s,0),inputs}
}
