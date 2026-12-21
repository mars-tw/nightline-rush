// SPDX-License-Identifier: AGPL-3.0-only
import {readFileSync,writeFileSync,readdirSync} from 'node:fs'
import {createRequire} from 'node:module'
import {join,resolve} from 'node:path'
import assert from 'node:assert/strict'
const root=resolve(process.argv[2]),validator=createRequire(join(root,'index.cjs'))('gltf-validator')
const counts={files:0,errors:0,warnings:0,stats:{},samples:[]}
for(const f of readdirSync(root,{recursive:true}).filter(x=>x.endsWith('.glb'))){
 const raw=readFileSync(join(root,f)),scene=JSON.parse(raw.subarray(20,20+raw.readUInt32LE(12)))
 assert(scene.asset.version==='2.0'&&scene.extras.source==='Fleet 18'&&scene.buffers.length===1&&!scene.buffers[0].uri)
 assert(!scene.textures&&scene.materials.every(m=>m.pbrMetallicRoughness.baseColorFactor[0]===.76))
 const report=await validator.validateBytes(new Uint8Array(raw),{uri:f,maxIssues:200})
 counts.files++
 for(const m of report.issues.messages){
  counts.stats[m.code]=(counts.stats[m.code]||0)+1
  if(m.severity<=1&&counts.samples.length<4)counts.samples.push([f,m.code,m.message])
 }
 counts.errors+=report.issues.numErrors
 counts.warnings+=report.issues.numWarnings
}
console.log(counts)
writeFileSync(process.argv[3],JSON.stringify(counts))
assert.equal(counts.errors,0)
