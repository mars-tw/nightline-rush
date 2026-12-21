// SPDX-License-Identifier: AGPL-3.0-only
import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {createHash} from 'node:crypto'
const digest=v=>createHash('sha256').update(v).digest('hex')
const read=p=>readFileSync(new URL('../'+p,import.meta.url))
const root='skins/source/baked/'
const d=JSON.parse(read(root+'fields.json'))
const catalog=JSON.parse(read('app/data/catalog.json'))
test('GPU bake matches every shell, car, sample count and corresponding source kernel',()=>{
 assert.deepEqual(Object.keys(d.cars).sort(),Object.keys(catalog.cars).sort())
 assert.equal(Object.keys(d.cars).length,87)
 assert.equal(d.license,'CC-BY-SA-4.0')
 assert.equal(d.archive,digest(read(root+'accessibility.npz')))
 assert.equal(d.kernel,digest(read('tools/baking/visibility.cu').toString().replaceAll('\r\n','\n')))
 const fields=new Set()
 let total=0
 for(const [id,c] of Object.entries(d.cars)){
  assert.equal(c.source,digest(read('app/motors/cars/'+id+'.glb')),id+' needs a new bake')
  assert(c.cells>0&&c.meanAmbient>0&&c.meanAmbient<1&&c.meanSky>0&&c.meanSky<1)
  total+=c.cells
  fields.add(c.field)
 }
 assert.equal(fields.size,87)
 assert.equal(total,d.samples)
 assert.equal(total*d.raysPerSample,d.rays)
})
