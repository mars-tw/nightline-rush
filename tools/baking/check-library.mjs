// SPDX-License-Identifier: AGPL-3.0-only
import {readFileSync,writeFileSync,existsSync} from 'node:fs'
import {join,resolve,dirname,sep} from 'node:path'
import assert from 'node:assert/strict'
import {createRequire} from 'node:module'
const root=resolve(process.argv[2])
const validate=createRequire(join(root,'index.cjs'))('gltf-validator')
const list=JSON.parse(readFileSync(join(root,'library.json'),'utf8')).cars
const summary={validated:0,errors:0,warnings:0,types:{},notices:[]}
function safe(relative){
 const p=resolve(root,relative)
 assert(p.startsWith(root+sep))
 return p
}
for(const c of list){
 for(const k of ['Showroom','Race']){
  const path=safe(c[k].path),raw=readFileSync(path)
  const model=JSON.parse(raw)
  const read=uri=>new Uint8Array(readFileSync(safe(join(dirname(path),decodeURIComponent(uri)))))
  const result=await validate.validateBytes(new Uint8Array(raw),{uri:c[k].path,externalResourceFunction:async uri=>read(uri),maxIssues:100})
  const issues=result.issues
  summary.validated++
  summary.errors+=issues.numErrors
  summary.warnings+=issues.numWarnings
  for(const m of issues.messages){
   summary.types[m.code]=(summary.types[m.code]||0)+1
   if(m.severity<=1&&summary.notices.length<6)summary.notices.push([c[k].path,m.code,m.message,m.pointer])
  }
  const names=model.nodes.map(n=>n.name)
  for(const tag of ['FrontL','FrontR','RearL','RearR']){
   const n=model.nodes[names.indexOf(tag)]
   assert(n.children.includes(names.indexOf('Caliper_'+tag)))
   assert(n.children.includes(names.indexOf('Spin_'+tag)))
   assert(Math.abs(n.translation[1]-.355)<.0001)
   assert(Math.abs(Math.abs(n.translation[2])-c.body.base*.005)<.0001)
  }
  assert(names.includes(k==='Race'?'RoadBody':'Coachwork'))
  assert(model.materials.some(m=>m.name==='illustration'))
  assert.equal(model.images[0].uri,'../paint/panel'+c.livery.panel+'.png')
  for(const p of model.meshes[0].primitives){
   if(model.materials[p.material].name==='illustration'){
    const a=model.accessors[p.attributes.TEXCOORD_0],v=model.bufferViews[a.bufferView]
    const data=read(model.buffers[v.buffer].uri)
    const uv=new Uint16Array(data.buffer,data.byteOffset+v.byteOffset,v.byteLength/2)
    for(let s=1;s<uv.length;s+=2)assert.equal(Math.floor(4*uv[s]/65535),c.livery.row)
   }
  }
  if(process.argv[4]==='one'&&summary.validated===1){console.log(JSON.stringify(summary));process.exit(0)}
 }
}
console.log(JSON.stringify(summary))
writeFileSync(process.argv[3],JSON.stringify(summary,null,2))
assert.equal(summary.validated,174)
assert.equal(summary.errors,0)
