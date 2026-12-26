import {makeRace,step,result,bend} from '../server/race.mjs'
import {setup,profile,C,passed} from '../server/domain.mjs'
export function testDrive(m,spec=setup(profile(),false,Math.min(1000,m.pi+50)),lane=-3.7){
 const s=makeRace(m,[spec],C.npc),k=s.cars[0],inputs=[]
 while(!k.t && s.tick<6000){
  let steer=0
  const r=bend(s.cfg,k.d+2),target=lane
  const err=(target-k.x)*.7+r*k.v*k.v*.19/7-k.side*.08
  if(Math.abs(err)>.25)steer=Math.sign(err)
  const drift=m.goal==='drift'&&k.drift<(m.driftGoal||100)+10
  if(drift&&!steer)steer=k.x<-3?1:-1
  const nitro=k.n>=8&&Math.abs(r)<.007
  const mask=(steer===1?2:steer===-1?1:0)+(drift?8:0)+(nitro?16:0)
  if(inputs.at(-1)?.[0]===mask)inputs.at(-1)[1]++
  else inputs.push([mask,1])
  step(s,[{steer,nitro,drift}])
 }
 const res=result(s,0)
 return {res,ok:passed(m,res),inputs}
}
