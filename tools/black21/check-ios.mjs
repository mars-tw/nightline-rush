// Replay the new story against the JS shipped inside the isolated Xcode export.
import {compiledEngine} from '../../tests/compiled-engine.mjs'
import {readFileSync,writeFileSync} from 'node:fs'
import {runInNewContext} from 'node:vm'
import assert from 'node:assert/strict'
import {drive21} from '../../tests/black21-pilot.mjs'
import {C} from '../../server/domain.mjs'
const js=compiledEngine(process.argv[2]).match(/compiledSimulation = "([^"]+)"/)[1]
const box={}
runInNewContext(Buffer.from(js,'base64').toString(),box)
const app=box.NL
let save='',now=Date.UTC(2026,11,22,3),serial=0
const doAction=a=>{
 const r=app.deviceAction(save,a,'ios21-'+(++serial),now)
 assert(!r.error,JSON.stringify([a.op,a.index,a.type,r.error]))
 save=r.data;return r.payload
}
const command=(type,index,details={})=>doAction({op:'bp',type,index,...details})
const initial=doAction({op:'profile'})
const rows=[],daily=[]
function race(index,elite=false,job=-1){
 let leg=0,rec
 do{
  const run=command('start',index,{elite,job,loan:true}).out
  assert.equal(run.transport,'solo')
  const stage=run.spec.bp
  assert.equal(stage.stage,leg)
  let best
  for(const lane of [-3.3,3.8,0,1.8,-4.8,4.8,-1.4]){
   const test=drive21(JSON.parse(JSON.stringify(run)),lane)
   if(test.res.bp.ok&&(!stage.proof||elite||test.res.bp.proof)){best=test;break}
  }
  assert(best,'level '+index)
  now+=Math.ceil((best.res.time+6)*1000)
  const finish={op:'finish',key:run.key,inputs:best.inputs}
  rec=doAction(finish).out
  assert(rec.ok&&rec.bp.i===index)
  assert.equal(app.deviceAction(save,finish,'again',now).error,'expired')
  const log={index,elite,leg,mode:stage.mode,track:run.track,car:run.spec.id,seconds:rec.time,place:rec.place,stars:rec.stars,first:rec.first,evidence:rec.evidence}
  if(job<0)rows.push(log);else daily.push(log)
  leg++
 }while(rec.next)
}
for(let i=0;i<80;i++){
 race(i)
 if(i%10===4)command('choice',i,{option:i%20===4?1:2})
 if(i%10===9){
  command('build',i)
  for(const k of [i-6,i-2,i])race(k,true)
 }
}
for(const option of [0,1,2])command('ending',79,{option})
for(const [j,d] of initial.p.campaign21.daily.jobs.entries()){
 race(d.level,false,j)
 assert.equal(app.deviceAction(save,{op:'bp',type:'start',index:d.level,job:j},'again',now).error,'rotation')
}
const out=doAction({op:'profile'}).p
const d=out.campaign21
assert.equal(d.built.length,8);assert.equal(d.endings.length,3)
assert.equal(d.evidence.length,8);assert.equal(Object.keys(d.elite).length,24)
assert.equal(out.wallet[0],100)
assert.equal(out.draws,0)
const data={source:'ios-21 JS simulation in isolated VM, not phone FPS',levels:Object.keys(d.stars).length,stars:Object.values(d.stars).reduce((a,b)=>a+b,0),elite:Object.keys(d.elite).length,storyLegs:rows.length,assembled:d.built.map(x=>C.black21.acts[x].car),clues:d.evidence.length,endings:d.endings.length,draws:out.draws,daily,rows}
writeFileSync('release/black21/mission-audit.json',JSON.stringify(data,null,2)+'\n')
console.log(JSON.stringify({...data,rows:undefined,daily:daily.length}))
