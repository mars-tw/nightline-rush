import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,mkdtempSync,copyFileSync,mkdirSync,writeFileSync,rmSync} from 'node:fs'
import {join,dirname} from 'node:path'
import {tmpdir} from 'node:os'
import {spawnSync} from 'node:child_process'
test('skin gate rejects unlisted exports, missing originals, silent changes, and license downgrades',()=>{
 const root=mkdtempSync(join(tmpdir(),'nightline-sources-'))
 const spec=JSON.parse(readFileSync('skins/manifest.json','utf8'))
 const run=()=>spawnSync(process.execPath,['tools/check-skins.mjs'],{cwd:root,encoding:'utf8'}).status
 try{
  for(const f of new Set(['tools/check-skins.mjs','tools/catalog.mjs',spec.styles.paddock.source,spec.coachwork.source,'app/data/catalog.json','skins/manifest.json','LICENSES/CC-BY-SA-4.0.txt',...spec.files.flatMap(x=>[x.path,x.source])])){
   mkdirSync(dirname(join(root,f)),{recursive:true});copyFileSync(f,join(root,f))
  }
  assert.equal(run(),0)
  const paddock=join(root,spec.styles.paddock.source)
  rmSync(paddock);assert.notEqual(run(),0);copyFileSync(spec.styles.paddock.source,paddock)
  const extra=join(root,'app/motors/hidden.glb')
  writeFileSync(extra,'hidden');assert.notEqual(run(),0);rmSync(extra)
  for(const bad of [{license:'CC0'},{source:'skins/source/absent.blend'},{source:'../private.blend'},{author:''},{sha256:'abcd'}]){
   const copy=structuredClone(spec);Object.assign(copy.files[0],bad)
   writeFileSync(join(root,'skins/manifest.json'),JSON.stringify(copy))
   assert.notEqual(run(),0)
  }
 }finally{rmSync(root,{recursive:true,force:true})}
})
