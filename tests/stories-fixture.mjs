// Play through a new career entirely through the device API, never injecting results.
import {readFileSync,writeFileSync,mkdirSync} from 'node:fs'
import {runInNewContext} from 'node:vm'
import assert from 'node:assert/strict'
import {C,byId} from '../server/domain.mjs'
import {drive} from './arcade-pilot.mjs'
import * as source from '../ios/engine.mjs'
let sim=source
const dir=process.argv[2]||'.cache/stories'
mkdirSync(dir,{recursive:true})
if(process.argv[3]){
 const swift=readFileSync(process.argv[3],'utf8'),context={}
 runInNewContext(Buffer.from(swift.match(/compiledSimulation = "([A-Za-z0-9+/=]+)"/)[1],'base64').toString(),context)
 sim=context.NL
}
let old='',idx=0,now=Date.UTC(2026,11,21)
function api(a){
 const res=sim.deviceAction(old,{...a,series:1,tour:1,chronicle:1,hull:1,motion:3},'t'+(++idx),now)
 assert(!res.error,JSON.stringify([a.op,a.id,res.error]))
 old=res.data
 return res.payload
}
const fresh=api({op:'profile'}),stats=[],films=[],afterFinals=[]
const excerpt=new Set(['d001','d012','d032','d082','d113','d143','d154'])
for(const r of C.stories.roster){
 for(const [stage,id] of r.ids.entries()){
  const m=byId[id],view=api({op:'profile'})
  assert(view.allowed.includes(id),id)
  if(stage<3)assert(!view.allowed.includes(r.ids[stage+1]))
  const run=api({op:'start',id}).out
  const pack=sim.start({mid:id,track:m.ch,grid:[{spec:run.spec}]})
  pack.you=0;pack.delay=0
  assert.equal(pack.grid[1].id,r.key)
  assert.equal(pack.grid[1].evolution,stage)
  assert.equal(pack.grid[1].pi,m.pi)
  let tape
  for(const lane of [-4.55,4.7,0,-3.7,3.45]){
   tape=drive(m,{spec:run.spec,lane,film:false})
   if(tape.ok)break
  }
  assert(tape.ok,id)
  let tick
  const frames=[{...pack.initial,mask:0}]
  for(const [mask,n]of tape.inputs)for(let i=0;i<n;i++){
   tick=sim.advance([mask])
   if(excerpt.has(id)&&frames.length<280)frames.push({...tick.state,mask})
  }
  assert(tick.end)
  now+=90000
  const after=api({op:'finish',key:run.key,inputs:tick.inputs})
  const z=after.out
  assert(z.ok&&z.first&&z.bonus===m.bonus,id)
  assert.equal(z.time,tape.res.time)
  assert.equal(z.unlock,m.prize||'')
  if(stage===3){
   assert.equal(after.p.cars.filter(key=>key===r.key).length,1)
   afterFinals.push(after)
  }
  stats.push({id,driver:r.code,track:m.ch,goal:m.goal,pi:m.pi,place:z.place,time:z.time,unlock:z.unlock,score:z.score,ticks:tick.state.tick})
  if(excerpt.has(id))films.push({id,profile:view,after,packet:pack,frames})
 }
}
const end=api({op:'profile'})
assert(end.p.badges.includes('full-grid'))
assert.equal(end.p.draws,0)
assert.equal(end.p.cars.length,17)
assert.equal(end.p.ads.n,0)
const owned=api({op:'drive',id:'legend15'})
assert.equal(owned.p.car,'legend15')
writeFileSync(dir+'/campaign.json',JSON.stringify({fresh,end,owned,films,stats,afterFinals}))
console.log('STORIES_OK',stats.length,'verified races,',afterFinals.length,'cars,',stats.reduce((s,x)=>s+x.ticks,0),'ticks, no draws or ads')
