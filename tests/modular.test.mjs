// SPDX-License-Identifier: AGPL-3.0-only
import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync as read} from 'node:fs'
import {createHash} from 'node:crypto'
const plans=JSON.parse(read('app/data/modules.json')).cars
function mesh(path){
 const b=read('app/motors/platform/'+path+'.glb')
 assert.equal(b.readUInt32LE(8),b.length)
 const g=JSON.parse(b.subarray(20,20+b.readUInt32LE(12)))
 return {g,b}
}
test('fleet 18 bodies, per-vehicle sockets and interchangeable kit mounts',()=>{
 assert.equal(Object.keys(plans).length,95)
 for(const [id,c] of Object.entries(plans)){
  assert.equal(Object.keys(c.decalZones).length,5)
  assert.equal(c.decalZones.Door.origin[0],-c.decalZones.DoorL.origin[0])
  const parts=mesh('Parts/'+id)
  assert.equal(parts.g.nodes.length,9)
  for(const n of parts.g.nodes)assert.deepEqual(n.translation,c.parts[n.name].origin)
  for(const tier of ['Race','Showroom']){
   const {g,b}=mesh(tier+'/'+id)
   const body=g.nodes.find(n=>n.name===(tier==='Race'?'RoadBody':'Coachwork'))
   assert.equal(createHash('sha256').update(b).digest('hex'),c[tier].hash)
   assert.equal(g.extras.sourceSha256,c[tier].source)
   assert(g.meshes[body.mesh].primitives.every(p=>Object.hasOwn(p.attributes,'TEXCOORD_0')))
   assert(!g.nodes.some(n=>n.name===(tier==='Race'?'Coachwork':'RoadBody')))
   for(const [name,point] of Object.entries({...c.sockets,...c[tier].sockets}))assert.deepEqual(g.nodes.find(n=>n.name===name).translation,point)
  }
  assert(c.Race.triangles<c.Showroom.triangles)
 }
})
test('one surface per racing wheel part, cloud response and tyre contact range',()=>{
 const {g}=mesh('Race/hardware')
 assert.equal(g.meshes.length,13)
 assert(g.meshes.every(m=>m.primitives.length===1))
 const lut=read('app/data/response.bin')
 assert.equal(lut.length,128*128*4)
 assert(lut[2]>220&&lut[lut.length-2]<8&&lut[508]>245)
 assert(lut[3]>=55&&lut[511]<=115)
 for(let n=1;n<128;n++)assert(lut[4*n+3]>=lut[4*n-1])
})
