// SPDX-License-Identifier: AGPL-3.0-only
// Only exercise the patrol override and the relay exchange, not full races.
import assert from 'node:assert/strict'
import {starterSpec} from './driver31.mjs'
import {makeRace} from '../server/race.mjs'
import {C,byId} from '../server/domain.mjs'
import {bpStep} from '../server/black21-drive.mjs'
const arena=(mode,second)=>makeRace(byId.play0,[{...starterSpec(),bp:{
 mode,second,barriers:[],zones:[],track:0,i:0,ch:0,j:0,focus:3,seed:1000,length:3200,pi:440,limit:120
}}],C.npc,0)
function check(s){
 const rows=s.grid.map(o=>({id:o.id,shell:C.cars[o.id].shell.shape,paint:C.league.palette[o.kit?.[0]]||C.cars[o.id].color,patrol:!!o.police}))
 for(const key of ['shell','paint'])assert.equal(new Set(rows.map(row=>row[key])).size,6)
 return rows
}
const hunt=arena('hunt')
assert.ok(hunt.grid.slice(1).every(v=>v.police))
const relay=arena('relay',{id:hunt.grid[1].id,kit:hunt.grid[1].kit.slice()})
const before=check(relay)
Object.assign(relay.cars[0],{d:1601,oldD:1599,v:40})
bpStep(relay)
assert.ok(relay.m.swapped)
const after=check(relay)
assert.deepEqual(after.slice(1),before.slice(1))
const briefs=C.duels34.map(d=>{
 const field=makeRace(byId[d.mode],[{...starterSpec(),duel34:d.id}],C.npc,d.track).grid
 const expected=C.npc[d.person].career
 assert.deepEqual(field[1].kit,expected.forms[d.form].kit)
 assert.equal(field[1].id,expected.key)
 return {duel:d.id,model:field[1].id,kit:field[1].kit}
})
console.log(JSON.stringify({hunt:check(hunt),before,after,briefs},null,2))
