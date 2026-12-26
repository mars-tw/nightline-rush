// SPDX-License-Identifier: AGPL-3.0-only
// Contract checks only. No simulated races or save writes.
import test from 'node:test'
import assert from 'node:assert/strict'
import {C,byId,profile} from '../server/domain.mjs'
import {makeRace} from '../server/race.mjs'
import {exposure,integrate,wetness} from '../server/arcade.mjs'
import {deviceAction,start} from '../ios/engine.mjs'

test('Solo weather survives the native bridge, respects the mission, and changes tyre response',()=>{
 const request={op:'start',id:'play0',series:1,tour:1,motion:3,chronicle:1,hull:1,handling:20,track:0}
 const launch=(changes)=>{
  const event=deviceAction(JSON.stringify(profile()),{...request,...changes},'test-run',Date.UTC(2026,11,26))
  assert.ok(event.payload,event.error)
  return JSON.parse(event.data).run.spec
 }
 const sky=launch({forecast:3})
 assert.equal(sky.forecast,3)
 assert.equal(launch({id:'m01',forecast:3}).forecast,undefined)
 assert.equal(launch({forecast:7}).forecast,undefined)
 assert.equal(C.places.length,18)
 const circuits=C.places.map((_,i)=>makeRace(byId.play0,[sky],C.npc,i).cfg)
 assert.ok(circuits.every(q=>q.forecast===3&&q.front.loss===.23))
 const sent=start({mid:'play0',track:0,grid:[{spec:sky}]}).cfg
 assert.deepEqual(sent,circuits[0])
 const weekly=C.missions.find(m=>m.kind==='event'&&m.weather===2)
 const fog=makeRace(weekly,[sky],C.npc,weekly.ch)
 assert.equal(fog.cfg.forecast,2)
 // The first tunnel starts at 321 m on the harbour track.
 assert.ok(wetness(sent,410)<wetness(sent,50))
 const sample=[0,1,2,3].map(forecast=>{
  const race=makeRace(byId.play0,[{...sky,forecast}],C.npc,0)
  const q=race.cfg
  const slide=style=>{
   const car={...race.cars[0],d:50,v:35}
   integrate(race,car,{...race.grid[0],style},{steer:1},false)
   return car.side
  }
  const response=slide('line')
  assert.equal(slide('rain'),response)
  return {forecast,loss:q.front?q.front.loss*exposure(q,50):0,side:response}
 })
 assert.ok(sample[0].side>sample[2].side&&sample[2].side>sample[1].side&&sample[1].side>sample[3].side)
 console.log(JSON.stringify({tracks:circuits.length,weekly:fog.cfg.forecast,sample}))
})
