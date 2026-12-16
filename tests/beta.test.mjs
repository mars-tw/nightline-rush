import test from 'node:test'
import assert from 'node:assert/strict'
import * as ios from '../ios/engine.mjs'
import {profile,setup} from '../server/domain.mjs'
import {readFileSync} from 'node:fs'
import {runInNewContext} from 'node:vm'
import {buildSync} from 'esbuild'

test('test ad requires a credit; failed draws spend nothing; the selected car can be driven after pity',()=>{
 const info=ios.betaGarage(),id=info.targets[0]
 assert(info.targets.length>0)
 assert.equal(info.tickets,0)
 assert.equal(ios.car(id).id,'c01')
 assert.equal(ios.betaDraw(id).tickets,0)
 assert.equal(ios.betaDraw(id).pity,0)
 for(let i=0;i<8;i++){
  assert.equal(ios.betaCredit().tickets,1)
  assert.equal(ios.betaDraw('bogus').tickets,1)
  assert.equal(ios.betaDraw(id).tickets,0)
 }
 const earned=ios.car(id)
 assert.equal(earned.id,id)
 assert.equal(earned.motion,3)
 assert.equal(ios.start({mid:'play0',track:0,grid:[{spec:earned}]}).grid[0].id,id)
 assert.equal(ios.guest().p.wallet[3],0)
 assert(!profile().cars.includes(id))
 assert.equal(setup(profile()).id,'c01')
})
test('a new JS runtime discards beta tickets and cars',()=>{
 const bundle=buildSync({entryPoints:['ios/engine.mjs'],bundle:true,write:false,globalName:'NL',format:'iife',target:'safari16'}).outputFiles[0].text
 const boot=()=>runInNewContext(bundle+';NL',{}, {timeout:3000})
 const one=boot()
 assert.equal(one.betaCredit().tickets,1)
 const next=boot()
 assert.equal(next.betaGarage().tickets,0)
 assert.deepEqual([...next.betaGarage().cars],['c01'])
})
test('internal credits originate only from a rewarded callback, not the public API',()=>{
 const swift=readFileSync('ios/Nightline.swift','utf8')
 assert.equal((swift.match(/invoke\("betaCredit"/g)||[]).length,1)
 assert.match(swift,/ad\.present\(from:vc\)[\s\S]*lastBonus==receipt[\s\S]*lastBonus=nil[\s\S]*if self\.testFlight \{ self\.emit\(self\.invoke\("betaCredit"/)
 assert(!readFileSync('server/worker.mjs','utf8').includes('betaCredit'))
})
