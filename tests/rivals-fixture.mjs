// Test the actual device career with fixed input tapes, including the newly earned cars.
import {readFileSync,writeFileSync,mkdirSync} from 'node:fs'
import {runInNewContext} from 'node:vm'
import {byId,C} from '../server/domain.mjs'
import {drive} from './arcade-pilot.mjs'
import * as dev from '../ios/engine.mjs'
import assert from 'node:assert/strict'
const dir=process.argv[2]||'.cache/rivals'
mkdirSync(dir,{recursive:true})
let N=dev
if(process.argv[3]){
 const src=readFileSync(process.argv[3],'utf8'),sim={}
 runInNewContext(Buffer.from(src.match(/compiledSimulation = "([A-Za-z0-9+/=]+)"/)[1],'base64').toString(),sim)
 N=sim.NL
}
let saved='',now=Date.UTC(2026,11,21),serial=0
function call(a){
 const x=N.deviceAction(saved,{...a,tour:1,series:1,chronicle:1,hull:1,motion:3},'check-'+(++serial),now)
 assert(!x.error,x.error)
 saved=x.data
 return x.payload
}
const profile=call({op:'profile'}),video=[],wins=[]
const custom=call({op:'bodykit',id:'c01',kit:[6,1,3,2,2]})
for(const [i,area] of C.league.classes.entries()){
 for(const id of area.ids){
  const view=call({op:'profile'})
  const m=byId[id],a=call({op:'start',id,track:m.ch,loan:false}).out
  const pack=N.start({mid:id,track:m.ch,grid:[{spec:a.spec}]})
  pack.you=0;pack.delay=0
  const run=drive(m,{spec:a.spec,lane:[-2,0,0][i],film:true})
  assert(run.ok,id)
  const frames=[{...pack.initial,mask:0}]
  let last
  for(const [bits,steps] of run.inputs)for(let j=0;j<steps;j++){
   last=N.advance([bits])
   frames.push({...last.state,mask:bits})
  }
  now+=90000
  const after=call({op:'finish',key:a.key,inputs:last.inputs})
  const r=after.out
  assert.equal(r.time,run.res.time)
  assert.equal(r.unlock,m.prize||'')
  assert.equal(r.ok,true)
  assert.equal(pack.grid[1].id,area.car)
  assert.equal(new Set(pack.grid.slice(1).map(c=>c.kit.join('/'))).size,5)
  wins.push({id,place:r.place,prize:r.unlock,time:r.time,hits:r.hits,contacts:frames.filter(f=>Math.abs(f.cars[0].at(-1))>=1).length})
  if(m.prize){
   video.push({id,profile:view,after,packet:pack,frames:frames.slice(0,280),track:m.ch})
   call({op:'drive',id:m.prize})
  }
 }
}
const finished=call({op:'profile'})
assert(C.league.classes.every(c=>finished.p.cars.includes(c.car)))
writeFileSync(dir+'/rivals.json',JSON.stringify({profile,custom,video,wins,finished}))
console.log(JSON.stringify(wins))
