import {writeFileSync,mkdirSync} from 'node:fs'
import {join} from 'node:path'
import assert from 'node:assert/strict'
import {C,byId} from '../server/domain.mjs'
import {drive} from './arcade-pilot.mjs'
import {deviceAction,start,advance} from '../ios/engine.mjs'
const path=process.argv[2]||'.cache/tour'
mkdirSync(path,{recursive:true})
let state='',now=Date.UTC(2026,11,20)
function call(a){
 const x=deviceAction(state,a,'test-'+now,now)
 assert.equal(x.error,undefined)
 state=x.data
 return x.payload
}
const sample={profile:call({op:'profile'}),regions:[]}
for(const area of C.tour){
 const record={start:call({op:'profile'})}
 for(const id of area.ids){
  const m=byId[id],run=call({op:'start',id,loan:true,motion:3,tour:1}).out
  const pack=start({mid:id,track:m.ch,grid:[{spec:run.spec}]})
  pack.you=0
  const pilot=drive(m,{spec:run.spec})
  let final,frames=[{...pack.initial,mask:0}]
  for(const [mask,count] of pilot.inputs)for(let i=0;i<count;i++){
   final=advance([mask]);frames.push({...final.state,mask})
  }
  now+=125000
  const result=call({op:'finish',key:run.key,inputs:final.inputs})
  assert(result.out.ok,m.id)
  if(m.stage===0){
   record.id=id;record.packet=pack
   record.demo=frames.filter(f=>f.tick%3===0&&f.cars[0][0]<600)
   writeFileSync(join(path,area.tag+'.json'),JSON.stringify({id,packet:pack,frames}))
  }
  if(m.stage===3)record.reward=result
 }
 sample.regions.push(record)
}
sample.finished=call({op:'profile'})
writeFileSync(join(path,'fixture.json'),JSON.stringify(sample))
console.log(sample.finished.p.cars,Object.keys(sample.finished.p.tour).length,'tour missions')

