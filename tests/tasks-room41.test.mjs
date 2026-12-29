import test from 'node:test'
import assert from 'node:assert/strict'
import {profile,restore,byId,C} from '../server/domain.mjs'
import {validRaceRoom} from '../server/worker.mjs'
import {deviceAction} from '../ios/engine.mjs'
import {chase} from './arcade-pilot.mjs'
const when=Date.UTC(2026,11,29,8)
let key=0
const act=(data,op)=>deviceAction(data,{tour:1,series:1,chronicle:1,hull:1,handling:20,motion:3,...op},'case-'+(++key),when)
const create=()=>JSON.parse(act('',{op:'profile'}).data)
const load=p=>act('',{op:'import',save:JSON.stringify(p)})
function settle(p){
 const imported=load(p)
 assert.equal(imported.error,undefined)
 const started=act(imported.data,{op:'start',id:'play0',track:15})
 assert.equal(started.error,undefined)
 const run=started.payload.out
 const result=chase(byId[run.mid],run.spec,run.track)
 assert.ok(result.res.time>0)
 const finish=act(started.data,{op:'finish',key:run.key,inputs:result.inputs})
 assert.equal(finish.error,undefined)
 return JSON.parse(finish.data)
}
test('41 canonical room tags accept every catalog track and reject invalid tags',()=>{
 assert.equal(C.places.length,18)
 for(const region of ['apac','enam','weur','oc'])for(const mode of [1,2,3]){
  for(let i=0;i<C.places.length;i++)assert.ok(validRaceRoom(region+'-play'+mode+'-'+i+'-225'))
  for(const i of ['18','19','01','-1','1.5','1e1','', '999999999999999999999'])assert.equal(validRaceRoom(region+'-play'+mode+'-'+i+'-225'),false)
 }
 for(const malformed of [null,false,'','oc-play0-1-225','xy-play1-1-225','apac-play1-1-225/','oc-play4-1-225','oc-play1-17-','oc-play1-17-a'])assert.equal(validRaceRoom(malformed),false)
})
test('41 partial same-day records settle and retain task state',()=>{
 for(const field of ['cars','claims','n','drift','online','nitro']){
  const p=create()
  delete p.daily[field]
  const after=settle(p)
  assert.equal(after.daily.n,1)
  assert.ok(Number.isInteger(after.daily.drift)&&after.daily.drift>=0)
  assert.ok(after.daily.cars.includes(p.car))
  assert.deepEqual(after.daily.claims.filter(x=>x===0),[0])
 }
 const p=create()
 p.daily={d:p.daily.d}
 delete p.weekly.tracks
 delete p.weekly.done
 const after=settle(p)
 assert.equal(after.daily.n,1)
 assert.deepEqual(after.weekly.tracks,[15])
 assert.deepEqual(after.weekly.done,[])
})
test('41 preserving previous rewards, limits, inventory and legacy saves',()=>{
 const p=create()
 Object.assign(p.daily,{n:5,drift:80,nitro:1,claims:[0,1,2,3]})
 Object.assign(p.weekly,{n:5,tracks:[15,16,17],top:4,claims:[4,5,6,7]})
 Object.assign(p.ads,{n:5,last:when})
 const keep=['wallet','gold','metal','claims','ads','cars','parts','xp','grants','nextBoost']
 for(const version of [1,2]){
  const old={...structuredClone(p),version}
  delete old.daily.cars
  const first=load(old)
  assert.equal(first.error,undefined)
  const again=act(first.data,{op:'profile'})
  assert.equal(again.error,undefined)
  const saved=JSON.parse(again.data)
  for(const k of keep)assert.deepEqual(saved[k],p[k])
  assert.deepEqual(saved.daily.claims,p.daily.claims)
  assert.deepEqual(saved.weekly,p.weekly)
  assert.equal(act(again.data,{op:'adReward'}).error,'cooldown')
 }
 const q=settle(p)
 assert.deepEqual(q.daily.claims,p.daily.claims)
 assert.deepEqual(q.weekly.claims,p.weekly.claims)
 assert.deepEqual(q.wallet,p.wallet)
 assert.deepEqual(q.ads,p.ads)
 assert.deepEqual(restore(JSON.stringify(profile())).daily,{})
})
test('41 reject malformed or ambiguous backups without writing replacement data',()=>{
 for(const change of [p=>delete p.daily,p=>p.daily=null,p=>p.daily.cars={},p=>p.daily.cars=[{}],p=>p.daily.claims='0',p=>p.daily.claims=[0,0],p=>p.daily.claims=[5],p=>p.daily.n=-1,p=>p.daily.drift='9',p=>p.daily.d=null,p=>p.weekly.tracks=[18],p=>p.weekly.claims=[0],p=>p.ads.n=6,p=>p.ads.last=-1,p=>{p.daily.n=1;delete p.daily.claims},p=>{p.weekly.top=3;delete p.weekly.claims}]){
  const p=create()
  change(p)
  const failed=load(p)
  assert.equal(failed.error,'backup')
  assert.ok(!Object.hasOwn(failed,'data'))
 }
})
