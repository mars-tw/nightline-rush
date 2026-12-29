// SPDX-License-Identifier: AGPL-3.0-only
import {readFileSync,readdirSync,lstatSync,realpathSync} from 'node:fs'
import {resolve,relative,extname,sep} from 'node:path'
import {fileURLToPath} from 'node:url'
import {createHash} from 'node:crypto'
import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
const root=fileURLToPath(new URL('../',import.meta.url))
const read=path=>readFileSync(resolve(root,path))
const hash=bytes=>createHash('sha256').update(bytes).digest('hex')
const spec=JSON.parse(read('skins/manifest.json'))
const catalog=JSON.parse(read('app/data/catalog.json'))
const git=process.argv.includes('--tracked')?new Set(execFileSync('git',['ls-files','-z'],{cwd:root,encoding:'utf8'}).split('\0')):null
const local=(name)=>{
 assert(typeof name==='string'&&/^[A-Za-z0-9_.\/-]+$/.test(name)&&!name.includes('..')&&!name.startsWith('/'),String(name))
 const file=resolve(root,name)
 assert.equal(relative(root,realpathSync(file)).split(sep).join('/'),name,'Unsafe path '+name)
 assert(!lstatSync(file).isSymbolicLink()&&lstatSync(file).isFile(),'Missing source '+name)
 if(git)assert(git.has(name),'Untracked source '+name)
 const data=read(name)
 assert(data.length>20&&!data.subarray(0,64).toString().startsWith('version https://git-lfs.'),'Empty file or pointer '+name)
 return data
}
assert.equal(spec.license,'CC-BY-SA-4.0')
assert(read('LICENSES/CC-BY-SA-4.0.txt').length>15000)
const listed=new Set()
for(const a of spec.files){
 assert.equal(a.license,spec.license,a.path)
 assert(a.author?.trim().length>1&&a.rebuild?.trim().length>=12,'Missing attribution or rebuild notes '+a.path)
 assert(!listed.has(a.path),'Duplicate '+a.path)
 listed.add(a.path)
 const art=local(a.path)
 assert.equal(hash(art),a.sha256,'Asset changed without source review: '+a.path)
 const src=local(a.source)
 assert.equal(hash(src),a.sourceSha256,'Source hash mismatch: '+a.source)
 if(a.originalRaster){
  assert.equal(a.path,a.source)
  assert(a.path.startsWith('app/art/')&&extname(a.path)==='.png'&&art.subarray(1,4).toString()==='PNG')
  assert(a.path==='app/art/items32/night_market.png'||['garage','harbor','livery','icon','xuan'].includes(a.path.split('/').pop().slice(0,-4)),'New art needs a separate editable master')
 }else{
  assert.notEqual(a.path,a.source)
  assert(/^(skins\/source\/|tools\/coachwork\.py$|tools\/ui\/(render|cards|launch|lamps|puddles)\.py$|tools\/modules\/(modules\.py|response\.cu)$)/.test(a.source))
  assert(/\.(py|cu|svg|blend|ora|kra|xcf|psd|json|aseprite|gdshader)$/i.test(a.source),'Expected editable master '+a.source)
  assert(!art.equals(src),'Do not rename an export as source')
 }
}
function walk(base){
 for(const entry of readdirSync(resolve(root,base),{withFileTypes:true})){
  if(entry.name==='.godot')continue
  const file=base+'/'+entry.name
  assert(!entry.isSymbolicLink(),file)
  if(entry.isDirectory())walk(file)
  else if(!/\.(uid|import|txt|ttf|otf|gd|gdshader|gdshaderinc|cfg|godot|tscn)$/i.test(entry.name)&&file!=='app/data/catalog.json'){
   assert(listed.has(file),'Missing skin license and editable source: '+file)
  }
 }
}
walk('app')
assert.equal(spec.coachwork.source,'skins/source/coachwork.json')
const profiles=local(spec.coachwork.source)
assert.equal(spec.coachwork.sourceSha256,hash(profiles),'Review changed body stations and regenerate geometry')
const shapes=JSON.parse(profiles)
assert.equal(shapes.license,spec.license)
assert.deepEqual(Object.keys(shapes.cars).sort(),Object.keys(catalog.cars).sort(),'One profile per car')
const assigned=new Set(), masters=new Set(), plates=new Map()
for(let n=0;n<=24;n++){
 const path='app/art/lacquer/panel'+n+'.png'
 assert(listed.has(path),'Unlisted artwork '+path)
 const entry=spec.files.find(a=>a.path===path)
 assert.equal(entry.source,'skins/source/panel'+n+'.json')
 assert(!masters.has(entry.sha256),'Duplicate master '+path)
 masters.add(entry.sha256)
 if(n===4)continue
 const source=JSON.parse(read(entry.source))
 assert(source.file===path&&source.strips.length===4&&source.license===spec.license)
 plates.set(n,source.strips)
}
for(const [id,car] of Object.entries(catalog.cars)){
 const {panel,row,focus,name}=car.livery
 assert(Number.isInteger(row)&&row>=0&&row<4&&plates.has(panel),'Missing artwork '+id)
 assert(!assigned.has(panel+'/'+row),'Reused artwork '+id)
 assigned.add(panel+'/'+row)
 assert.deepEqual(plates.get(panel)[row],{id,name,focus},'Unreviewed artwork change '+id)
 assert(name.every(x=>x.trim().length)&&focus.every(x=>x>=.1&&x<=.9),'Bad registration '+id)
 assert(car.body===id&&listed.has('app/motors/cars/'+id+'.glb'),'Missing body for '+id)
 const src=shapes.cars[id]
 assert.equal(car.shell.length,src.fore+src.base+src.aft)
 assert.equal(car.shell.base,src.base)
 assert.equal(car.shell.width,src.width)
}
assert.equal(spec.styles.source,'tools/catalog.mjs')
assert.equal(spec.styles.license,spec.license)
assert(spec.styles.author&&spec.styles.rebuild)
local(spec.styles.source)
for(const k of ['cars','decals']){
 const ids=Object.keys(catalog[k]).sort()
 assert.deepEqual(Object.keys(spec.styles[k]).sort(),ids,'Undeclared style in '+k)
 for(const id of ids)assert.equal(spec.styles[k][id],hash(JSON.stringify(catalog[k][id])),'Update the editable source and manifest for '+id)
}
assert.equal(hash(local('tools/catalog.mjs')),spec.styles.sourceSha256)
assert.equal(spec.styles.paddock.source,'tools/paddock.mjs')
assert.equal(hash(local(spec.styles.paddock.source)),spec.styles.paddock.sha256)
console.log('Verified editable sources:',listed.size,'files,',Object.keys(catalog.cars).length,'cars,',Object.keys(catalog.decals).length,'decals')

