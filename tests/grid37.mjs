// SPDX-License-Identifier: AGPL-3.0-only
import assert from 'node:assert/strict'
import {starterSpec} from './driver31.mjs'
import {makeRace} from '../server/race.mjs'
import {C,byId} from '../server/domain.mjs'
import {assignGrid37} from '../server/grid37.mjs'

const spec=starterSpec()
const grid=makeRace(byId.m01,[spec],C.npc,0).grid
const inspect=field=>field.map(({id,kit,slot,npc,film})=>{
 const {shell,livery,color}=C.cars[id]
 return {slot,npc,id,shape:shell.shape,tail:shell.tail,colour:C.league.palette[kit?.[0]]||color,
  livery:film===5?'plain':livery.panel+'-'+livery.row,rims:kit?.[1],wing:kit?.[2]}
})
function check(field){
 const rows=inspect(field)
 for(const key of ['id','shape','colour','livery'])assert.equal(new Set(rows.map(x=>x[key])).size,6,key)
}
check(grid)
// Data invariant, no extra races. Force a duplicate model and colour in
// every slot, including the player. The assignment must not mutate a save.
for(const id of Object.keys(C.cars)){
 const entries=grid.map(o=>({...o,id,kit:[2,0,0,0,0]}))
 const player=structuredClone(entries[0])
 const stats=entries.map(o=>[o.npc,o.pi,o.stats,o.skill])
 assignGrid37(entries,C)
 assert.deepEqual(entries[0],player)
 assert.deepEqual(entries.map(o=>[o.npc,o.pi,o.stats,o.skill]),stats)
 check(entries)
}
console.log(JSON.stringify({race:'m01',rows:inspect(grid),duplicateFixtures:Object.keys(C.cars).length,playerAndRatingsPreserved:true},null,2))
