import test from 'node:test'
import assert from 'node:assert/strict'
import {Miniflare,convertV4MiniflareOptions} from 'miniflare'
import {buildSync} from 'esbuild'
import {readFileSync} from 'node:fs'
import {sign} from '../server/identity.mjs'
import {profile} from '../server/domain.mjs'
test('Worker + D1 local integration: auth, CAS inventory, duplicate protection, no fake ad or race, deletion', async()=>{
 const script=buildSync({entryPoints:['server/worker.mjs'],bundle:true,platform:'neutral',external:['node:crypto'],format:'esm',write:false}).outputFiles[0].text
 const key=crypto.randomUUID()
 const env=new Miniflare(convertV4MiniflareOptions({modules:true,script,compatibilityDate:'2026-09-01',compatibilityFlags:['nodejs_compat'],
   d1Databases:['DB'],durableObjects:{GRID:{className:'RaceGrid',useSQLite:true}},
   bindings:{SIGNING_KEY:key,BUNDLE_ID:'org.example.nightlinerush',FIRST_MONDAY:'2026-12-14T00:00:00.000Z',RANKED_BUDGET:'0',AD_UNIT:'',AD_REWARD:'ticket'}}))
 try{
  const db=await env.getD1Database('DB')
  await db.exec(readFileSync('server/schema.sql','utf8').replaceAll('\n',' ').split(';').filter(x=>x.trim()).join(';\n')+';')
  const uid=crypto.randomUUID(),token=sign(key,{use:'session',uid,exp:Date.now()+60000})
  await db.prepare('INSERT INTO profiles (id,rev,content) VALUES (?,1,?)').bind(uid,JSON.stringify(profile())).run()
  async function send(a,t=token){
   const res=await env.dispatchFetch('http://localhost/api',{method:'POST',headers:{authorization:'Bearer '+t},body:JSON.stringify(a)})
   return res.json()
  }
  assert.equal((await send({op:'profile'},'bad')).error,'unauthorized')
  assert.equal((await send({op:'profile'})).p.wallet[0],100)
  const previous=await send({op:'profile'})
  assert(!previous.allowed.includes('tour11'))
  const modern=await send({op:'profile',tour:1})
  assert(modern.allowed.includes('tour11'))
  assert.equal(modern.tourVersion,1)
  assert.equal((await send({op:'start',id:'tour11',motion:3})).error,'locked')
  const startTour=await send({op:'start',id:'tour11',motion:3,tour:1,loan:true})
  assert.equal(startTour.out.track,9)
  assert.equal(startTour.out.transport,'solo')
  assert((await send({op:'finish',key:startTour.out.key,score:9,inputs:[[0,1]],tour:1})).error)
  const double=await Promise.all([send({op:'draw',pool:0,count:100}),send({op:'draw',pool:0,count:100})])
  assert.equal(double.filter(x=>x.p?.wallet[0]===0).length,1)
  assert.equal((await send({op:'profile'})).p.draws,100)
  assert((await send({op:'previewAd'})).error)
  assert.equal((await send({op:'adIntent'})).error,'ads_unavailable')
  assert.equal((await send({op:'board'})).rows.length,0)
  // 同一位玩家一分鐘只收一則不當廣告回報
  assert((await send({op:'report'})).p);assert.equal((await send({op:'report'})).error,'cooldown')
  assert.equal((await db.prepare('SELECT count(*) AS n FROM reports').first()).n,1)
  const run=await send({op:'start',id:'play2',track:1})
  assert.equal(run.out?.transport,'gamekit')
  assert((await send({op:'finish',key:run.out.key,place:1,inputs:[[0,1]],proofs:[run.out.peer]})).error)
  assert((await send({op:'profile'})).p.rating===1000)
  // Both builds can open the same saved account. The legacy view must not erase newer vehicles.
  const next=profile();next.cars.push('r02');next.car='r02'
  await db.prepare('UPDATE profiles SET content=? WHERE id=?').bind(JSON.stringify(next),uid).run()
  const oldGarage=await send({op:'profile'})
  assert.equal(oldGarage.p.car,'c01')
  assert(!oldGarage.p.cars.includes('r02'))
  assert.equal((await send({op:'start',id:'play0',motion:3})).out.spec.id,'c01')
  const newGarage=await send({op:'profile',tour:1})
  assert.equal(newGarage.p.car,'r02')
  assert(newGarage.p.cars.includes('r02'))
  assert.equal((await send({op:'start',id:'play2',motion:3,track:11,tour:1})).out.track,11)
  await send({op:'delete'})
  assert.equal((await send({op:'profile'})).error,'unauthorized')
 }finally{await env.dispose()}
})

test('Local isolated SSV: signature, ticket credit exactly once, spend and cooldown',async()=>{
 const {generateKeyPairSync,sign:signTest}=await import('node:crypto')
 const {privateKey,publicKey}=generateKeyPairSync('ec',{namedCurve:'P-256'})
 const pub=publicKey.export({type:'spki',format:'der'}).toString('base64')
 const script=buildSync({entryPoints:['server/worker.mjs'],bundle:true,platform:'neutral',external:['node:crypto'],format:'esm',write:false}).outputFiles[0].text
 const key=crypto.randomUUID(),uid='local-ssv-test';let asked=0
 const env=new Miniflare(convertV4MiniflareOptions({modules:true,script,compatibilityDate:'2026-09-01',compatibilityFlags:['nodejs_compat'],
   d1Databases:['DB'],durableObjects:{GRID:{className:'RaceGrid',useSQLite:true}},
   outboundService:async req=>{asked++;assert.equal(req.url,'https://www.gstatic.com/admob/reward/verifier-keys.json');return Response.json({keys:[{keyId:42,base64:pub}]})},
   bindings:{SIGNING_KEY:key,BUNDLE_ID:'org.example.nightlinerush',FIRST_MONDAY:'2026-12-14T00:00:00.000Z',RANKED_BUDGET:'0',SSV_VERIFIED:'true',AD_UNIT:'local/0001',AD_REWARD:'ticket'}}))
 try{
  const db=await env.getD1Database('DB')
  await db.exec(readFileSync('server/schema.sql','utf8').replaceAll('\n',' ').split(';').filter(x=>x.trim()).join(';\n')+';')
  const token=sign(key,{use:'session',uid,exp:Date.now()+60000})
  await db.prepare('INSERT INTO profiles (id,rev,content) VALUES (?,1,?)').bind(uid,JSON.stringify(profile())).run()
  async function send(a){
   return (await env.dispatchFetch('http://localhost/api',{method:'POST',headers:{authorization:'Bearer '+token},body:JSON.stringify(a)})).json()
  }
  const pending=await send({op:'adIntent'})
  const query='ad_network=1&ad_unit=0001&custom_data='+pending.out.intent+'&reward_amount=1&reward_item=ticket&timestamp='+Date.now()*1000+'&transaction_id=local-example'
  const signature=signTest('sha256',Buffer.from(query),privateKey).toString('base64url')
  const url='http://localhost/ssv?'+query+'&signature='+signature+'&key_id=42'
  assert.equal((await env.dispatchFetch(url.replace('ad_network=1','ad_network=2'))).status,400)
  assert.equal((await send({op:'profile'})).p.wallet[3],0)
  assert.equal((await env.dispatchFetch(url)).status,200)
  assert.equal((await env.dispatchFetch(url)).status,200)
  const received=await send({op:'profile'})
  assert.equal(received.p.wallet[3],1)
  const spent=await send({op:'draw',pool:3,count:1,target:received.week.fleet[0],week:received.clock.cycle})
  assert.equal(spent.p.wallet[3],0)
  assert.equal((await send({op:'adIntent'})).error,'cooldown')
  assert.equal((await db.prepare('SELECT count(*) as n FROM ad_receipts').first()).n,1)
  // 亂填金鑰編號不能讓服務一直往外要金鑰
  const before=asked;for(let i=0;i<5;i++)assert.equal((await env.dispatchFetch(url.replace('key_id=42','key_id='+(100+i)))).status,400)
  assert.equal(asked,before)
 }finally{await env.dispose()}
})


test('Game Center transport with budget zero: six signed peers replay a race, no rank points, test slots closed',async()=>{
 const script=buildSync({entryPoints:['server/worker.mjs'],bundle:true,platform:'neutral',external:['node:crypto'],format:'esm',write:false}).outputFiles[0].text
 const key=crypto.randomUUID()
 const env=new Miniflare(convertV4MiniflareOptions({modules:true,script,compatibilityDate:'2026-09-01',compatibilityFlags:['nodejs_compat'],
   d1Databases:['DB'],durableObjects:{GRID:{className:'RaceGrid',useSQLite:true}},
   bindings:{SIGNING_KEY:key,BUNDLE_ID:'org.example.nightlinerush',FIRST_MONDAY:'2026-12-14T00:00:00.000Z',RANKED_BUDGET:'0',SSV_VERIFIED:'true',AD_UNIT:'local/0001',AD_REWARD:'ticket'}}))
 const sim=await import('../ios/engine.mjs')
 try{
  const db=await env.getD1Database('DB')
  await db.exec(readFileSync('server/schema.sql','utf8').replaceAll('\n',' ').split(';').filter(x=>x.trim()).join(';\n')+';')
  const peers=[]
  for(let i=0;i<6;i++){
   const uid='gctest'+i
   await db.prepare('INSERT INTO profiles(id,rev,content) VALUES (?,1,?)').bind(uid,JSON.stringify(profile())).run()
   const token=sign(key,{use:'session',uid,exp:Date.now()+90000})
   const send=async body=>(await env.dispatchFetch('http://localhost/api',{method:'POST',headers:{authorization:'Bearer '+token},body:JSON.stringify(body)})).json()
   const x=await send({op:'start',id:'play2',track:1})
   assert.equal(x.out.transport,'gamekit')
   assert((await send({op:'demoReward',intent:'test'})).error)
   peers.push({uid,send,run:x.out})
  }
  const start=sim.start({mid:'play2',track:1,grid:peers.map(p=>p.run)})
  assert.equal(start.grid.length,6)
  let s
  for(let i=0;i<6000&&!s?.end;i++)s=sim.advance([0,2,4,8,16,32])
  assert(s.end)
  const proofs=peers.map(p=>p.run.peer)
  const places=[]
  for(const p of peers){
   const a={op:'finish',key:p.run.key,inputs:s.inputs,proofs}
   assert((await p.send(a)).error,'cannot claim results faster than real time')
   await db.prepare("UPDATE profiles SET content=json_set(content,'$.run.ts',?) WHERE id=?").bind(Date.now()-s.state.tick*50,p.uid).run()
   const z=await p.send(a)
   assert.equal(z.p.rating,1000)
   assert.equal(z.p.daily.online,1)
   places.push(z.out.place)
   assert((await p.send(a)).error)
  }
  assert.deepEqual(places.sort(),[1,2,3,4,5,6])
  const rev={motion:3,tour:1,series:1}
  const demo=peers[0],stock=profile()
  stock.cars.push('ace01');stock.car='ace01'
  await db.prepare('UPDATE profiles SET content=? WHERE id=?').bind(JSON.stringify(stock),demo.uid).run()
  const classic=await demo.send({op:'profile',tour:1})
  assert.equal(classic.p.car,'c01');assert(!classic.p.cars.includes('ace01'))
  assert(!classic.allowed.includes('heat0'));assert(!classic.series)
  assert.equal((await demo.send({op:'start',id:'play0',track:12,motion:3,tour:1})).error,'locked')
  assert.equal((await demo.send({...rev,op:'profile'})).p.car,'ace01')
  for(let i=0;i<peers.length;i++){
   const p=peers[i],kit=[i+1,i%4,2,1,1]
   const view=await p.send({...rev,op:'bodykit',id:i===0?'ace01':'c01',kit})
   assert.deepEqual(view.p.bodykits[view.p.car],kit)
   const run=(await p.send({...rev,op:'start',id:'play2',track:14})).out
   assert.equal(run.transport,'gamekit')
   assert.deepEqual(run.spec.kit,kit)
   p.run=run
  }
  const grid=sim.start({mid:'play2',track:14,grid:peers.map(p=>p.run)})
  assert.equal(grid.cfg.series,1)
  assert.equal(new Set(grid.grid.map(x=>x.kit.join('/'))).size,6)
  let done
  for(let i=0;i<6000&&!done?.end;i++)done=sim.advance([0,2,i<10?4:1,8,16,32])
  assert(done.end&&done.state.cars.every(k=>k[13]>0))
  const signed=peers.map(p=>p.run.peer),results=[]
  for(const p of peers){
   await db.prepare("UPDATE profiles SET content=json_set(content,'$.run.ts',?) WHERE id=?").bind(Date.now()-done.state.tick*50,p.uid).run()
   const answer=await p.send({...rev,op:'finish',key:p.run.key,inputs:done.inputs,proofs:signed})
   assert.equal(answer.error,undefined)
   assert.equal(answer.p.rating,1000)
   results.push(answer.out.place)
  }
  assert.deepEqual(results.sort(),[1,2,3,4,5,6])
  const chapter={...rev,chronicle:1}
  const owner=profile()
  owner.cars.push('legend15');owner.car='legend15'
  owner.wins.d011=1
  await db.prepare('UPDATE profiles SET content=? WHERE id=?').bind(JSON.stringify(owner),demo.uid).run()
  const oldView=await demo.send({...rev,op:'profile'})
  assert(!oldView.p.cars.includes('legend15')&&!oldView.chronicle)
  assert(!oldView.allowed.includes('d012'))
  assert.equal((await demo.send({...rev,op:'drive',id:'legend15'})).error,'locked')
  assert.equal((await demo.send({...rev,op:'start',id:'d012'})).error,'locked')
  const modernView=await demo.send({...chapter,op:'profile'})
  assert(modernView.chronicle&&modernView.allowed.includes('d012'))
  assert.equal(modernView.p.car,'legend15')
  const storyStart=(await demo.send({...chapter,op:'start',id:'d012'})).out
  assert.equal(storyStart.spec.era[1],'1')
  assert.equal(storyStart.transport,'solo')
  assert.equal((await demo.send({...chapter,op:'start',id:'d014'})).error,'locked')
  const newGrid=await Promise.all(peers.map(p=>p.send({...chapter,op:'start',id:'play2',track:7})))
  assert(newGrid.every(row=>row.out.spec.era==='0'.repeat(16)))
  assert.equal(sim.start({mid:'play2',track:7,grid:newGrid.map(r=>r.out)}).grid.length,6)
  assert.throws(()=>sim.start({mid:'play2',track:7,grid:[newGrid[0].out,peers[1].run]}),/mixed/)
  assert.equal((await db.prepare('SELECT count(*) AS n FROM room_budget').first()).n,0)
 }finally{await env.dispose()}
})
