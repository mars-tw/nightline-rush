// Distribution gate, run from repo root. No user saves, sockets or wall clock.
import assert from 'node:assert/strict'
import {createHash} from 'node:crypto'
import {readFileSync,writeFileSync} from 'node:fs'
import {makeRace,step,decode,result} from '../server/race.mjs'
import {C,byId,setup} from '../server/domain.mjs'
import {course,pace,speedLimit} from '../server/routes31.mjs'
import {topProfile,topSpec,starterSpec,driveMask} from './driver31.mjs'
import {act21,init21} from '../server/black21.mjs'
const files=['app/data/catalog.json','server/arcade.mjs','server/routes31.mjs','server/race.mjs','server/domain.mjs','server/service.mjs','server/black21-drive.mjs','server/black21.mjs','ios/engine.mjs','tests/driver31.mjs','tests/duration31.mjs']
const hash=createHash('sha256')
for(const path of files)hash.update(path).update(readFileSync(path,'utf8').replaceAll('\r',''))
const source=hash.digest('hex'),driver=topSpec(),trace=[]
assert.equal(C.cars[driver.id].tier,4)
assert.equal(driver.pi,1080)
const old=C.missions.filter(m=>m.id!=='play6')
assert.equal(old.length,517)
assert.equal(new Set(old.map(m=>m.id)).size,517)
assert.deepEqual(old.filter(m=>m.goal==='choice').map(m=>m.id),['ex10'])
assert.equal(C.places.length,18)
assert.equal(byId.play6.length,3250)
const short=old.filter(m=>m.story31)
const long=old.filter(m=>!m.story31&&m.goal!=='choice')
assert.equal(short.length,171)
assert.ok(short.every(m=>['main','apex'].includes(m.kind)))
assert.equal(long.length,345)
const lower=pace.reduce((a,v)=>a+122/(v*5),0)-.25 // lose a full tick per boundary, conservatively
assert.ok(lower>=120)
for(let i=0;i<C.places.length;i++){
 const r=course(i)
 assert.equal(r.length,C.roads.lengths[i])
 assert.ok(r.length>=8000&&r.length<=13000&&r.sectors.length>=4&&r.straight[1]>450)
 assert.equal(r.bends.length, C.roads.layouts[i].length)
 assert.equal(r.bends.at(-1)[0]+r.bends.at(-1)[1],r.length)
 assert.ok(r.signature[0]<r.length&&r.cut[0]>0)
}
function run(m,track,spec=driver,id=m.id){
 const s=makeRace(m,[{...spec,nextBoost:true}],C.npc,track)
 const k=s.cars[0],q=s.cfg
 if(m.story31)assert.ok(q.story31&&q.length===m.length)
 else{
  assert.equal(q.length,course(track).length,id+' length')
  assert.ok(q.sectors&&q.straight&&q.signature&&q.cut)
 }
 if(q.challenge){
  const test=q.challenge,marks=test.marks
  assert.ok(marks.every(([z,b],i)=>z>0&&(!i||z>marks[i-1][0])&&z<q.length&&(test.goal!=='zone'||b>z&&b<q.length)))
  assert.ok(test.target>0&&test.target<=(test.goal==='zone'?marks.reduce((n,[a,b])=>n+b-a,0):marks.length))
 }
 const gaps=[]
 while(!k.t&&s.tick<4800){
  // Deliberately stronger than a legal run: infinite charge, real steering,
  // drift, slipstream, launch, item effects, fixed cars and contact code.
  if(!m.story31)k.n=100
  const u=decode(driveMask(s,!m.story31))
  if(!m.story31)u.nitro=true
  const d=k.d
  step(s,[u])
  if(k.d-d>speedLimit(q,d)/20+1e-7)throw Error(id+' progress bound')
  if(s.tick%20===0)gaps.push(Math.min(...s.cars.slice(1).map(v=>Math.abs(v.d-k.d))))
 }
 const r=result(s,0)
 const survival=q.black21?.mode==='survive'
 assert.ok(!r.dnf&&k.t&&(survival?r.time===150:k.d>=q.length)&&r.time>=(m.story31?40:120)&&r.time<=(m.story31?60:240),id+' '+JSON.stringify(r))
 trace.push({id,track,length:q.length,seconds:r.time,drift:r.drift,boost:r.boost,short:!!m.story31,
  gap30:Math.round(gaps.at(-30)??0),bestGapLast30:Math.round(Math.min(...gaps.slice(-30)))})
}
const reuse=process.env.NL_DURATION_RECEIPT
if(reuse){
 const report=JSON.parse(readFileSync(reuse,'utf8'))
 assert.equal(report.source,source,'rebuild duration proof after source changes')
 assert.equal(report.passed,true)
 trace.push(...report.runs)
}else{
 // The optional story including its four introductory stages is a
 // separate 40–60s S-car check. ex10 is a choice with no launch action.
 for(const m of short)run(m,m.ch,starterSpec())
 for(const m of long)run(m,m.ch)
 for(const m of old.filter(v=>v.kind==='open'))for(let t=0;t<18;t++)if(t!==m.ch)run(m,t,driver,m.id+'@'+t)
 const p=topProfile(),now=1798243200000,d=init21(p,now)
 for(let i=0;i<80;i++){d.stars[i]=3;d.choice[Math.floor(i/10)]=1}
 for(let i=0;i<80;i++)for(const elite of [false,true]){
  if(elite&&![3,7,9].includes(i%10))continue
  for(let stage=0;stage<([19,79].includes(i)?3:1);stage++){
   d.series[(elite?'e':'n')+i]=stage
   const b=act21(p,{type:'start',index:i,elite,loan:false,first:driver.id,second:'c04'}, {},now,'check',setup)
   run(byId.play0,b.track,b.spec,'bp'+i+(elite?'e':'n')+'-'+stage)
  }
 }
}
assert.equal(trace.length,516+6*17+112)
assert.equal(new Set(trace.map(v=>v.id)).size,trace.length)
for(const m of [...long,...short]){
 const row=trace.find(v=>v.id===m.id)
 assert.ok(row&&row.track===m.ch&&row.length===m.length&&row.short===!!m.story31)
}
const story=trace.filter(v=>v.short).map(v=>v.seconds)
assert.ok(story.length===171&&story.every(t=>t>=40&&t<=60))
const timed=trace.filter(v=>!v.short)
assert.equal(timed.length,559)
const times=timed.map(r=>r.seconds)
assert.ok(times.every(t=>Number.isFinite(t)&&t>=120&&t<=240))
const summary={source,passed:true,car:driver.id,pi:driver.pi,ceilingSeconds:240,minByDistance:+lower.toFixed(3),
 calendar:old.length,storyCount:short.length,storyMin:Math.min(...story),storyMax:Math.max(...story),choiceExcluded:'ex10',fullCalendar:long.length,freeVariants:102,black:112,
 completed:timed.length,min:Math.min(...times),max:Math.max(...times),
 within100mLast30:timed.filter(r=>r.bestGapLast30<=100).length,within160mLast30:timed.filter(r=>r.bestGapLast30<=160).length}
if(process.argv[2])writeFileSync(process.argv[2],JSON.stringify({...summary,runs:trace},null,1)+'\n')
console.log(JSON.stringify(summary))
