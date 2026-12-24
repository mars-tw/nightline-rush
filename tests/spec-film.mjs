// Generate footage from the exact JS bundled for iOS. Drive the earned cars with standard controls.
import {compiledEngine} from './compiled-engine.mjs'
import {readFileSync,writeFileSync} from 'node:fs'
import {runInNewContext} from 'node:vm'
import {drive} from './arcade-pilot.mjs'
import {byId,C} from '../server/domain.mjs'
import assert from 'node:assert/strict'
const swift=compiledEngine(process.argv[2])
const dir=process.argv[3]||'.cache/tour'
const sim={}
runInNewContext(Buffer.from(swift.match(/compiledSimulation = "([A-Za-z0-9+/=]+)"/)[1],'base64').toString(),sim)
const N=sim.NL,old=JSON.parse(readFileSync(dir+'/fixture.json')).finished.p
let saved=JSON.stringify({...old,grants:[],run:null}),now=Date.UTC(2026,11,20)
function act(a){
 const x=N.deviceAction(saved,a,'run'+now,now)
 assert(!x.error,x.error);saved=x.data;return x.payload
}
const video=[],proof=[]
for(const district of C.tour){
 const entry=byId.play5,id=entry.id,track=district.ch
 const profile=act({op:'drive',id:district.car})
 const spec=act({op:'start',id,track,loan:false,motion:3,tour:1}).out.spec
 const packet=N.start({mid:id,track,grid:[{spec}]})
 packet.you=0;packet.delay=0
 const run=drive(entry,{track,spec,film:true,lane:-5.2})
 const frames=[{...packet.initial,mask:0}]
 let tick
 for(const [bits,count] of run.inputs)for(let i=0;i<count;i++){
  tick=N.advance([bits])
  if(frames.length<301)frames.push({...tick.state,mask:bits})
 }
 now+=90000
 const result=act({op:'finish',inputs:tick.inputs,key:'run'+(now-90000)}).out
 assert.equal(result.time,run.res.time)
 video.push({profile,id,packet,frames,track})
 const history=run.frames
 const gap=history[180].cars[0][0]-Math.max(...history[180].cars.slice(1).map(c=>c[0]))
 const close=history.filter(x=>x.cars.slice(1).some(c=>Math.abs(c[0]-x.cars[0][0])<=12)).length/20
 proof.push({id,track,car:spec.id,inputs:tick.inputs,time:result.time,hits:result.hits,place:result.place,within12m:close,gap9:Math.round(gap)})
}
writeFileSync(dir+'/spec-film.json',JSON.stringify(video))
writeFileSync(dir+'/spec-inputs.json',JSON.stringify(proof))
console.log(proof.map(({track,car,gap9,within12m,place})=>({track,car,gap9,within12m,place})))
