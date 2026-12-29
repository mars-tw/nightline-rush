// SPDX-License-Identifier: AGPL-3.0-only
import test from 'node:test'
import assert from 'node:assert/strict'
import {C,byId,profile,refresh,unlocked,finish,apply,isPartProtected,decalTaskProgress} from '../server/domain.mjs'
import {current} from '../server/service.mjs'
import {deviceAction} from '../ios/engine.mjs'

const now=Date.UTC(2026,11,26),c=current(now)
function act(p,a){
 const result=deviceAction(p?JSON.stringify(p):'',a,'test',now)
 assert.ifError(result.error)
 return {save:JSON.parse(result.data),out:result.payload.out}
}
function race(p,id,extra={}){
 const m=byId[id]
 return finish(p,m,{time:m.story31?48:150,track:m.ch,place:2,drift:0,hits:0,boost:0,...extra},c,1,false,()=>.45)
}
test('four intro results require a drift, nitro and an actual installed part',()=>{
 let {save:p}=act(null,{op:'profile'})
 assert.equal(p.intro31,0)
 assert.equal(p.introTuned,false)
 assert.throws(()=>apply(p,{op:'introTune'},c,now),/locked/)
 assert.ok(race(p,'m01').ok)
 assert.equal(p.intro31,1)
 assert.equal(race(p,'m02',{drift:29}).ok,false)
 assert.equal(p.intro31,1)
 assert.ok(race(p,'m02',{drift:30}).ok)
 assert.equal(p.intro31,2)
 assert.equal(race(p,'m03').ok,false)
 assert.equal(p.intro31,2)
 assert.ok(race(p,'m03',{boost:1}).ok)
 assert.equal(p.intro31,3)
 assert.equal(p.parts.length,1)
 const gift=p.parts[0]
 assert.equal(gift.slot,0)
 assert.ok(isPartProtected(p,gift))
 assert.equal(race(p,'m04').ok,false)
 assert.equal(p.cursor,4)
 const tuned=act(p,{op:'introTune'})
 assert.equal(tuned.out.part,gift.id)
 p=act(null,{op:'import',save:JSON.stringify(tuned.save)}).save
 assert.equal(p.intro31,3)
 assert.equal(p.introTuned,true)
 assert.equal(p.equip[0],gift.id)
 const z=race(p,'m04')
 assert.ok(z.ok&&z.introDone)
 assert.equal(p.intro31,4)
 assert.equal(p.cursor,5)
 assert.equal(p.parts.length,1)
 assert.equal(act(p,{op:'profile'}).save.intro31,4)
 console.log('intro',JSON.stringify({steps:p.intro31,slot:gift.slot,engine:p.equip[0],introDone:z.introDone,story:p.cursor}))
})
test('an existing build is kept, old saves start in Race World with no forced lesson',()=>{
 const p=profile()
 refresh(p,c)
 p.cursor=3;p.intro31=2
 p.parts.push({id:++p.serial,t:4,slot:0,src:'standard',mods:[],level:8})
 p.equip[0]=1
 race(p,'m03',{boost:1})
 assert.equal(p.parts.length,2)
 assert.equal(act(p,{op:'introTune'}).save.equip[0],1)
 const old=profile()
 delete old.intro31
 old.wins={m01:1,m02:1,m03:1};old.cursor=4
 const {save}=act(old,{op:'profile'})
 assert.equal(save.intro31,4)
 const z=race(save,'m04')
 assert.ok(z.ok&&!z.introDone)
 assert.deepEqual(save.equip,{})
 console.log('legacy',JSON.stringify({intro:save.intro31,equip:save.equip,story:save.cursor}))
})
test('racing, side roads, Black Apex and driver stories do not require career progress',()=>{
 const p=profile()
 refresh(p,c)
 const modes=C.missions.filter(m=>m.kind==='open'||m.kind==='event'&&m.week===c.w||m.kind==='side'&&m.stage===1||m.kind==='chronicle'&&!m.requires||m.id==='ex01')
 for(const m of modes)assert.ok(unlocked(p,m,c),m.id)
 assert.equal(p.cursor,1)
 const decal=Object.keys(C.decals).find(id=>C.decals[id].task?.kind==='chapter')
 if(decal){
  p.races31=C.decals[decal].task.target*10
  const [done,need]=decalTaskProgress(p,decal)
  assert.equal(done,need)
 }
 console.log('no career requirement',JSON.stringify({unlocked:modes.length,story:p.cursor}))
})
test('three daily and three weekly goals auto-pay once, including a partially claimed v30 save',()=>{
 const p=profile()
 refresh(p,c)
 p.daily.claims=[2];p.weekly.claims=[7]
 const first=race(p,'play0',{drift:30,boost:1,track:0})
 assert.deepEqual(first.autoClaims,[0,1,3])
 assert.equal(first.taskGold,3000)
 assert.deepEqual(p.wallet,[100,4,5,0])
 race(p,'play0',{track:1})
 assert.deepEqual(race(p,'play0',{track:2}).autoClaims,[5,6])
 race(p,'play0')
 assert.deepEqual(race(p,'play0').autoClaims,[4])
 assert.deepEqual(p.wallet,[100,9,10,0])
 const prior=structuredClone(p)
 const imported=act(null,{op:'import',save:JSON.stringify(p)}).save
 for(const key of ['gold','wallet','metal','daily','weekly'])assert.deepEqual(imported[key],prior[key])
 assert.deepEqual(race(p,'play0',{drift:30,boost:1}).autoClaims,[])
 assert.throws(()=>apply(p,{op:'claim',id:0},c,now),/locked/)
 refresh(p,current(now+86400000))
 assert.deepEqual(p.daily.claims,[])
 assert.deepEqual(p.weekly.claims,prior.weekly.claims)
 console.log('automatic',JSON.stringify({daily:prior.daily.claims,weekly:prior.weekly.claims,wallet:prior.wallet,nextDay:p.daily.claims}))
})
