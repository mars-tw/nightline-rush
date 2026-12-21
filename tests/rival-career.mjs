// Exercise the Windows preview service over HTTP and WebSocket, then reopen SQLite.
import {createPreview} from '../server/preview.mjs'
import {byId} from '../server/domain.mjs'
import {drive} from './arcade-pilot.mjs'
import {mkdirSync,existsSync} from 'node:fs'
import {once} from 'node:events'
import WebSocket from 'ws'
import assert from 'node:assert/strict'
mkdirSync('.cache',{recursive:true})
const db='.cache/rival-career-'+process.pid+'.sqlite'
assert(!existsSync(db))
let client,base,token
const id='offline-rivals'
const open=async()=>{
 client=createPreview(db)
 client.server.listen(0,'127.0.0.1')
 await once(client.server,'listening')
 token=client.token(id)
 base='http://127.0.0.1:'+client.server.address().port
}
const stories=process.argv.includes('--stories')
const send=async(a,series=1,chronicle=Number(stories))=>{
 const res=await fetch(base+'/api',{method:'POST',headers:{Authorization:'Bearer '+token},body:JSON.stringify({...a,chronicle,series,tour:1,motion:3,hull:chronicle})})
 const body=await res.json()
 assert(!body.error,body.error)
 return body
}
const compete=async mid=>{
 const run=(await send({op:'start',id:mid})).out
 const pilot=drive(byId[mid],{spec:run.spec,lane:0,film:true})
 const masks=pilot.inputs.flatMap(([k,n])=>Array(n).fill(k))
 const ws=new WebSocket(base.replace('http:','ws:')+'/race')
 await once(ws,'open')
 return new Promise((resolve,reject)=>{
  const timer=setTimeout(()=>{ws.terminate();reject(Error('timeout'))},90000)
  ws.on('error',reject)
  ws.on('message',raw=>{
   const f=JSON.parse(raw)
   if(f.type==='result'){
    clearTimeout(timer);ws.close()
    console.log(mid,f.payload.out.place,f.payload.out.time,f.payload.out.unlock)
    resolve(f.payload);return
   }
   if(f.type==='error'){clearTimeout(timer);reject(Error(f.message));return}
   if(f.type==='start'){
    assert.equal(f.grid[1].id,stories?'legend01':'ace01')
    if(stories)assert.equal(f.grid[1].evolution,byId[mid].stage)
    assert.deepEqual(f.grid[0].kit,[6,1,3,2,2])
   }
   const tick=f.type==='start'?0:f.tick
   if(typeof tick==='number')ws.send(JSON.stringify({type:'key',mask:masks[tick]||0,seq:tick+1}))
  })
  ws.send(JSON.stringify({type:'join',token,key:run.key}))
 })
}
try{
 await open()
 await send({op:'bodykit',id:'c01',kit:[6,1,3,2,2]})
 const stages=stories?['d011','d012','d013','d014']:['heat0','crown0']
 const prize=stories?'legend01':'ace01'
 for(const [n,mid] of stages.entries()){
  const res=await compete(mid)
  assert(res.out.ok&&res.out.first)
  if(n+1===stages.length)assert.equal(res.out.unlock,prize)
  else assert(res.allowed.includes(stages[n+1]))
 }
 await send({op:'drive',id:prize})
 client.close()
 await open()
 const old=await send({op:'profile'},stories?1:0,0)
 assert.equal(old.p.car,'c01');assert(!old.p.cars.includes(prize))
 const load=await send({op:'profile'})
 assert.equal(load.p.car,prize);assert(load.p.cars.includes(prize))
 assert(stages.every(mid=>load.p.wins[mid]===1))
 assert.deepEqual(load.p.bodykits.c01,[6,1,3,2,2])
 console.log('CAREER_OK restored car, kit, eligibility and compatibility')
}finally{client?.close()}
