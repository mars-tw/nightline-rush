// Default replays use the 16 earned vehicles. --prints uses only an in-memory trial garage.
import {compiledEngine} from './compiled-engine.mjs'
import {readFileSync,writeFileSync} from 'node:fs'
import {runInNewContext} from 'node:vm'
import {drive} from './arcade-pilot.mjs'
import {byId,C} from '../server/domain.mjs'
import {createPreview} from '../server/preview.mjs'
import assert from 'node:assert/strict'
const dir=process.argv[2]||'.cache/shape15/stories'
const swift=compiledEngine(process.argv[3])
const env={}
runInNewContext(Buffer.from(swift.match(/compiledSimulation = "([A-Za-z0-9+/=]+)"/)[1],'base64').toString(),env)
const sim=env.NL
const prints=process.argv.includes('--prints')
function trial(){
 const demo=createPreview(':memory:',Date.now,'atelier')
 try{demo.token('paint');return demo.load('paint')}
 finally{demo.close()}
}
let saved=JSON.stringify(prints?trial():JSON.parse(readFileSync(dir+'/campaign.json')).end.p),n=0,now=Date.UTC(2026,11,28)
function act(body){
 const a=sim.deviceAction(saved,{...body,tour:1,series:1,hull:1,chronicle:1,motion:3},'session'+(++n),now)
 assert(!a.error,a.error)
 saved=a.data
 return a.payload
}
const clips=[],records=[]
const showcase=['c01','w01','zero']
const roster=prints?Object.keys(C.cars):C.stories.roster.map(x=>x.key)
for(const [i,id] of roster.entries()){
 const track=prints?({c01:12,w01:9,zero:8}[id]??i%15):[3,12,1,10,4,9,14,13,6,2,0,10,11,5,14,8][i]
 const profile=act({op:'drive',id})
 const run=act({op:'start',id:'play5',track}).out
 const start=sim.start({mid:run.mid,track,grid:[run]})
 start.you=0;start.delay=0
 assert(start.cfg.hull===1&&start.grid.length===6&&start.grid[0].id===id)
 const result=drive(byId.play5,{track,film:true,spec:run.spec,lane:-2})
 let tick
 const frames=[]
 for(const [mask,len]of result.inputs)for(let j=0;j<len;j++){
  tick=sim.advance([mask])
  if(frames.length<230)frames.push({...tick.state,mask})
 }
 assert(tick.end)
 now+=90000
 const after=act({op:'finish',key:run.key,inputs:tick.inputs}).out
 assert.equal(result.res.time,after.time)
 records.push({id,track,ticks:tick.state.tick,time:after.time,place:after.place,grid:start.grid.map(x=>x.id)})
 if(prints?showcase.includes(id):[1,5,15].includes(i))clips.push({start,profile,frames,track})
}
writeFileSync(dir+'/fleet.json',JSON.stringify({records,clips}))
console.log('GRID_REPLAY',records.length,records.reduce((n,o)=>n+o.ticks,0))
