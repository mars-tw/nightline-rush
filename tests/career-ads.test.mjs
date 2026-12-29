// 本機生涯的廣告獎勵：看完一支 1 張限定券、每天 5 張、間隔 120 秒、隔天重置，其他操作不能自己發券。
import test from 'node:test';import assert from 'node:assert/strict'
import {deviceAction} from '../ios/engine.mjs'
const T=Date.UTC(2026,11,22,4),base={tour:1,series:1,chronicle:1,hull:1,handling:20}
const act=(save,op,now,key='k'+now)=>deviceAction(save,{op,...base},key,now),ok=r=>{assert.equal(r.error,undefined);return [r.data,r.payload.p]}
test('one earned ad is one ticket, saved with the career',()=>{const [a,p]=ok(act('','profile',T)),[b,q]=ok(act(a,'adReward',T+1000));assert.equal(q.wallet[3],p.wallet[3]+1);assert.deepEqual(q.wallet.slice(0,3),p.wallet.slice(0,3));assert.deepEqual([q.ads.n,q.ads.last],[1,T+1000]);assert.deepEqual(q.cars,p.cars);const [,z]=ok(act(b,'profile',T+2000));assert.equal(z.wallet[3],q.wallet[3])})
test('120 second spacing, five a day, fresh allowance next day',()=>{let [s,p]=ok(act('','profile',T)),t=T;const start=p.wallet[3];[s]=ok(act(s,'adReward',t));assert.equal(act(s,'adReward',t+119999).error,'cooldown');for(let i=0;i<4;i++)[s]=ok(act(s,'adReward',t+=120000));assert.equal(act(s,'adReward',t+500000).error,'cooldown');[s,p]=ok(act(s,'adReward',T+86400000));assert.equal(p.wallet[3],start+6);assert.equal(p.ads.n,1)})
test('turning the clock back never opens another reward',()=>{let [s]=ok(act('','profile',T));[s]=ok(act(s,'adReward',T));assert.equal(act(s,'adReward',T-86400000).error,'cooldown')})
test('online and preview ad operations stay closed on the device',()=>{for(const op of ['previewAd','adIntent','demoReward'])assert.equal(act('',op,T).error,'invalid')})
test('first career save can also start from an ad reward; damaged saves are refused',()=>{const [,p]=ok(act('','adReward',T));assert.equal(p.ads.n,1);assert.equal(act('{"version":9}','adReward',T).error,'save')})
