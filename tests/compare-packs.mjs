// Equal driving strategy, not prerecorded key timing from a faster car.
import {drive} from './arcade-pilot.mjs'
import {makeRace,step,decode,frame,result} from '../server/race.mjs'
import {C,byId,profile,setup} from '../server/domain.mjs'
import {writeFileSync} from 'node:fs'
import assert from 'node:assert/strict'
const rows=[]
for(const district of C.tour)for(const mode of ['tour','spec'])for(const car of ['starter','loaner','reward']){
 const base=byId[district.ids[0]],mission=mode==='tour'?base:byId.play5
 const spec=setup({...profile(),car:car==='reward'?district.car:'c01'},false,car==='loaner'?base.pi+50:0)
 // On spec circuits use the exact same buttons across all three body styles.
 const source=mode==='spec'?setup({...profile(),car:district.car}):spec
 const run=drive(mission,{spec:source,track:base.ch,film:true,lane:-5.2})
 const state=makeRace(mission,[{...spec,motion:3}],C.npc,base.ch)
 const frames=[frame(state)]
 for(const [bits,n] of run.inputs)for(let i=0;i<n;i++){step(state,[decode(bits)]);frames.push(frame(state))}
 const res=result(state,0)
 assert(res.time>0)
 const gap=frames[180].cars[0][0]-Math.max(...frames[180].cars.slice(1).map(k=>k[0]))
 const close=frames.filter(x=>x.cars.slice(1).some(k=>Math.abs(k[0]-x.cars[0][0])<12)).length/20
 const first=frames.find(x=>x.order[0]===0)
 rows.push({track:district.tag,mode,car,time:res.time,place:res.place,firstLead:first?first.tick/20:null,within12m:close,metresAheadAtNineSeconds:Math.round(gap)})
}
for(const d of C.tour){
 const t=rows.filter(x=>x.track===d.tag&&x.mode==='spec')
 assert(t.every(x=>x.time===t[0].time&&x.place===t[0].place&&x.within12m===t[0].within12m))
}
if(process.argv[2])writeFileSync(process.argv[2],JSON.stringify(rows,null,2)+'\n')
console.table(rows.filter(r=>r.mode==='tour'||r.car==='reward'))

