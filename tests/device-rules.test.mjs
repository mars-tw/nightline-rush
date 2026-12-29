// 本機生涯：切到背景很久、手機時間被調過，都不能弄丟成績，也不能重複領獎。
import test from 'node:test';import assert from 'node:assert/strict'
import {deviceAction,start,advance} from '../ios/engine.mjs'
import {turn} from '../server/domain.mjs'
const DAY=86400000,T=Date.UTC(2026,11,23,4),base={tour:1,series:1,chronicle:1,hull:1,handling:20}
let n=0;const act=(save,a,now)=>deviceAction(save,{...base,...a},'k'+(++n),now)
const ok=r=>{assert.equal(r.error,undefined);return r}
function race(save,now,wait,id='play0'){
 const s=ok(act(save,{op:'start',id,track:0,loan:false,motion:3},now)),run=s.payload.out
 start({mid:run.mid,track:run.track,grid:[run]});let v;do{v=advance([16])}while(!v.end)
 return act(s.data,{op:'finish',key:run.key,inputs:v.inputs,proofs:[]},now+wait)
}
test('a race left in the background for an hour still counts',()=>{const r=ok(race('',T,3600000));assert.equal(r.payload.p.daily.n,1);assert.ok(r.payload.p.gold>5000)})
test('a phone clock corrected during the race does not lose the result',()=>{assert.equal(ok(race('',T,-120000)).payload.p.daily.n,1)})
test('turning the clock back never reopens a claimed task',()=>{
 let s='';for(let i=0;i<3;i++)s=ok(race(s,T+i*200000,100000)).data
 const paid=ok(act(s,{op:'claim',id:0},T+700000));s=paid.data
 for(const back of [1,2,3,40]){const r=ok(act(s,{op:'profile'},T-back*DAY));assert.equal(r.payload.p.daily.claims.includes(0),true,'back '+back);assert.equal(act(r.data,{op:'claim',id:0},T-back*DAY).error,'locked')}
 // 往後一天再回來，同一天也不會再開一次
 const ahead=ok(act(s,{op:'profile'},T+DAY)).data,home=ok(act(ahead,{op:'profile'},T)).data,again=ok(act(home,{op:'profile'},T+DAY)).payload.p.daily
 assert.equal(again.d,ok(act(ahead,{op:'profile'},T+DAY)).payload.p.daily.d);assert.equal(ok(act(s,{op:'profile'},T+DAY)).payload.p.daily.claims.length,0)
})
test('a clock that was wrong by a year does not freeze tasks or ads afterwards',()=>{
 let s=ok(act('',{op:'adReward'},T+365*DAY)).data
 s=ok(act(s,{op:'profile'},T)).data;const today=JSON.parse(s)
 assert.equal(today.daily.d,Math.floor(T/DAY));assert.equal(today.ads.n,1);assert.ok(today.ads.last<=T)
 assert.equal(ok(act(s,{op:'adReward'},T+121000)).payload.p.ads.n,2)
 const next=ok(act(s,{op:'profile'},T+DAY)).payload.p;assert.equal(next.ads.n,0);assert.equal(next.campaign21.daily.day,Math.floor((T+DAY+28800000)/DAY))
})
test('day comparison',()=>{assert.deepEqual([turn(undefined,5),turn(-1,5),turn(4,5),turn(5,5),turn(6,5,2),turn(8,5,2)],['new','new','new','','','back'])})
test('claims accept whole numbers only',()=>{const s=ok(act('',{op:'profile'},T)).data;for(const id of ['0',[0],null,1.5])assert.ok(act(s,{op:'claim',id},T).error)})
