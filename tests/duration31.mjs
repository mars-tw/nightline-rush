// SPDX-License-Identifier: AGPL-3.0-only
// Build gate. One legal stock S run per unique road, including any streamed
// captures. NL_DURATION_RECEIPT reuses the same evidence, never a stale build.
import assert from 'node:assert/strict'
import {createHash} from 'node:crypto'
import {readFileSync,writeFileSync,existsSync} from 'node:fs'
import {pathToFileURL} from 'node:url'
import {makeRace,step,decode,result} from '../server/race.mjs'
import {C,byId} from '../server/domain.mjs'
import {course,speedLimit} from '../server/routes31.mjs'
import {stockSpec,driveMask} from './driver31.mjs'

const files=['app/data/catalog.json','server/arcade.mjs','server/routes31.mjs','server/race.mjs',
 'server/domain.mjs','server/black21-drive.mjs','server/grid32.mjs','server/items32.mjs',
 'server/branches32.mjs','server/duels34.mjs','server/events35.mjs','server/grid37.mjs','server/cup37.mjs','tests/driver31.mjs','tests/duration31.mjs']
const hash=createHash('sha256')
for(const path of files){
 const url=new URL('../'+path,import.meta.url)
 if(existsSync(url))hash.update(path).update(readFileSync(url,'utf8').replaceAll('\r',''))
}
const source=hash.digest('hex'),stock=stockSpec()
const limits={60:[55,75],120:[105,135],180:[160,200]}
const stockMatches=spec=>spec.id===stock.id&&spec.pi===stock.pi&&spec.stats.every((v,i)=>v===stock.stats[i])

function validateCatalog(){
 assert.equal(C.places.length,18)
 assert.equal(C.tiers[C.cars[stock.id].tier],'S')
 assert.equal(C.missions.length,518)
 assert.equal(new Set(C.missions.map(m=>m.id)).size,C.missions.length)
 assert.equal(byId.play6.length,3250)
 const stories=C.missions.filter(m=>m.story31)
 assert.equal(stories.length,171)
 for(const m of C.missions){
  if(m.goal==='choice'||m.id==='play6')continue
  const r=course(m.ch)
  if(m.story31){
   assert.ok(['main','apex'].includes(m.kind)&&m.length>=3000&&m.length<=3450,m.id)
   assert.ok(m.seconds>=40&&m.seconds<=60&&m.length/speedLimit(m,0)>=40,m.id)
   assert.ok(m.length<r.length,m.id)
  }else{
   assert.equal(m.length,r.length,m.id)
   assert.equal(m.seconds,r.seconds,m.id)
  }
  if(m.challenge){
   const {marks,target,goal}=m.challenge
   assert.ok(marks.every(([a,b],i)=>a>0&&(!i||a>marks[i-1][0])&&a<m.length&&(goal!=='zone'||b>a&&b<m.length)),m.id)
   assert.ok(target>0&&target<=(goal==='zone'?marks.reduce((n,[a,b])=>n+b-a,0):marks.length),m.id)
  }
 }
 const routes=C.roads.routes
 assert.deepEqual([60,120,180].map(t=>routes.filter(r=>r.seconds===t).length),[12,4,2])
 assert.equal(routes.filter(r=>r.kind==='speed').length,3)
 assert.ok(routes.filter(r=>r.kind==='extreme').length>=2)
 for(const [i,r] of routes.entries()){
  const data=course(i)
  assert.equal(r.length,C.roads.lengths[i]);assert.equal(r.length,data.length)
  assert.deepEqual(r.cuts,data.cuts);assert.deepEqual(r.grade,data.grade)
  assert.deepEqual(C.roads.layouts[i],data.rows)
  assert.ok(r.sectors.length===5&&r.cuts.length>=1&&r.signature[0]<r.length)
  assert.ok(r.kind==='speed'||r.straight[1]<=r.length*.25)
 }
 return stories.length
}
function verifyRun(run){
 const {track,length,target,seconds}=run,road=course(track)
 assert.equal(run.source,source,'rebuild duration proof after source changes')
 assert.ok(Number.isInteger(track)&&road)
 assert.equal(run.car,stock.id);assert.equal(run.pi,stock.pi)
 assert.equal(length,road.length);assert.equal(target,road.seconds)
 assert.ok(run.id==='play0'||run.id==='play3')
 const [min,max]=limits[target]
 assert.ok(Number.isFinite(seconds)&&seconds>=min&&seconds<=max,'track '+track+' ran '+seconds+' s, expected '+min+'–'+max+' s')
}
// Call at the finish, on the very state that supplied the screenshots.
export function checkDuration(s){
 const q=s.cfg,r=result(s,0)
 assert.ok(!r.dnf&&s.cars[0].t&&s.cars[0].d>=q.length)
 assert.ok(stockMatches(s.grid[0]),'stock S only')
 const run={source,id:q.items?'play3':'play0',track:q.track,length:q.length,target:q.seconds,
  seconds:r.time,car:r.car,pi:s.grid[0].pi,hits:r.hits,drift:r.drift,boost:r.boost}
 verifyRun(run)
 return run
}
export function durationReport(runs){
 const storyCount=validateCatalog()
 assert.equal(runs.length,18)
 assert.equal(new Set(runs.map(r=>r.track)).size,18)
 for(const run of runs)verifyRun(run)
 const classes=[60,120,180].map(target=>{
  const times=runs.filter(r=>r.target===target).map(r=>r.seconds)
  return {target,count:times.length,min:Math.min(...times),max:Math.max(...times)}
 })
 return {source,passed:true,car:stock.id,pi:stock.pi,completed:runs.length,classes,
  storyCatalogChecked:storyCount,runs:[...runs].sort((a,b)=>a.track-b.track)}
}
function measure(track){
 const s=makeRace(byId.play0,[{...stockSpec(),inertia35:1}],C.npc,track)
 while(!s.cars[0].t&&s.tick<s.cfg.timeLimit*20)step(s,[decode(driveMask(s,true))])
 return checkDuration(s)
}
if(process.argv[1]&&pathToFileURL(process.argv[1]).href===import.meta.url){
 if(process.argv[2]==='--check'){
  const storyCatalogChecked=validateCatalog()
  console.log(JSON.stringify({source,storyCatalogChecked,courses:C.roads.routes.length,mode:'catalog only, no timed runs'}))
  process.exit(0)
 }
 const reuse=process.env.NL_DURATION_RECEIPT
 let report
 if(reuse){
  const saved=JSON.parse(readFileSync(reuse,'utf8'))
  assert.equal(saved.source,source,'rebuild duration proof after source changes')
  assert.equal(saved.passed,true)
  report=durationReport(saved.runs)
 }else{
  validateCatalog()
  report=durationReport(C.places.map((_,i)=>measure(i)))
 }
 if(process.argv[2])writeFileSync(process.argv[2],JSON.stringify(report,null,2)+'\n')
 const {runs,...summary}=report
 console.log(JSON.stringify(summary))
}
