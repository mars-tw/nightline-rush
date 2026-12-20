// Generate footage from the exact JS bundled for iOS. Drive the earned cars with standard controls.
import {readFileSync,writeFileSync} from 'node:fs'
import {runInNewContext} from 'node:vm'
import {drive} from './arcade-pilot.mjs'
import {byId,C} from '../server/domain.mjs'
import assert from 'node:assert/strict'
const swift=readFileSync(process.argv[2]||'release/ios-8/NightlineRush/dummy.swift','utf8')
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
 const entry=byId[district.ids[0]],id=entry.id
 const profile=act({op:'drive',id:district.car})
 const spec=act({op:'start',id,loan:false,motion:3,tour:1}).out.spec
 const packet=N.start({mid:id,track:entry.ch,grid:[{spec}]})
 packet.you=0;packet.delay=0
 const run=drive(entry,{spec,film:true,lane:-5.2})
 const frames=[{...packet.initial,mask:0}]
 let tick
 for(const [bits,count] of run.inputs)for(let i=0;i<count;i++){
  tick=N.advance([bits])
  if(frames.length<201)frames.push({...tick.state,mask:bits})
 }
 now+=90000
 const result=act({op:'finish',inputs:tick.inputs,key:'run'+(now-90000)}).out
 assert.equal(result.time,run.res.time)
 video.push({profile,id,packet,frames})
 proof.push({id,car:spec.id,inputs:tick.inputs,score:result.score,time:result.time,hits:result.hits,stars:result.earned})
}
writeFileSync(dir+'/tour-film.json',JSON.stringify(video))
writeFileSync(dir+'/inputs.json',JSON.stringify(proof))
console.log(proof.map(({id,car,score,time,hits})=>({id,car,score,time,hits})))
