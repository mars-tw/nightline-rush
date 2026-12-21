import assert from 'node:assert/strict'
import test from 'node:test'
import {profile,C,byId,setup} from '../server/domain.mjs'
import {start,current} from '../server/service.mjs'
import {makeRace,step,decode,replay,frame} from '../server/race.mjs'
import {drive} from './arcade-pilot.mjs'
import * as client from '../ios/engine.mjs'
const starter=setup(profile())
const high=setup({...profile(),car:'r03'})
test('all spec entrants share the same car limits irrespective of vehicle and ad history',()=>{
 const m=byId.play5
 const grid=makeRace(m,[{...high,motion:3}],C.npc,10)
 const base=makeRace(m,[{...starter,motion:3}],C.npc,10)
 for(const member of grid.grid){
  assert.equal(member.pi,600)
  assert.deepEqual(member.stats,[87,91,90,91,91,90])
 }
 const now=Date.UTC(2026,11,14)
 const a=start(profile(),{id:m.id,track:9,motion:3},current(now),now)
 const b=start({...profile(),ads:{n:5,last:now}},{id:m.id,track:9,motion:3},current(now),now)
 assert.deepEqual(a.spec,b.spec)
 const original=makeRace(byId.play0,[{...high,motion:3}],C.npc,10)
 assert.equal(original.grid[0].pi,862)
 assert.equal(high.pi,862)
 for(let i=0;i<150;i++){step(grid,[decode(i%3)]);step(base,[decode(i%3)]);assert.deepEqual(frame(grid),frame(base))}
})
test('spec cup replay on all fifteen roads matches the device simulation and never modifies normal events',()=>{
 for(let track=0;track<C.places.length;track++){
  const m=byId.play5
  const run=drive(m,{spec:high,film:true,lane:-5.2,track})
  const spec={...high,motion:3,tour:1}
  const s=makeRace(m,[spec],C.npc,track)
  assert.equal(run.ok,true,'podium on route '+track)
  const grid=client.start({mid:'play5',track,grid:[{spec}]})
  assert.equal(grid.cfg.specRace,true)
  let end
  for(const [mask,n] of run.inputs)for(let i=0;i<n;i++)end=client.advance([mask])
  assert.deepEqual(replay(s,end.inputs),run.res)
  assert.deepEqual(frame(s),end.state)
  assert(!makeRace(byId.tour11,[spec],C.npc).cfg.specRace)
 }
})

