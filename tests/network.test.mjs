import test from 'node:test'
import assert from 'node:assert/strict'
import {WebSocket} from 'ws'
import {once} from 'node:events'
import {createPreview} from '../server/preview.mjs'
import {C,byId,setup,profile} from '../server/domain.mjs'
import {Room} from '../server/room.mjs'

test('6 distinct authenticated HTTP + websocket clients: start, reconnect and settle one result each',{timeout:100000},async()=>{
 const api=createPreview()
 const clients=[]
 try{
  api.server.listen(0,'127.0.0.1')
  await once(api.server,'listening')
  const url='http://127.0.0.1:'+api.server.address().port
  for(let i=0;i<6;i++){
   const id='p'+i,token=api.token(id)
   const post=async a=>(await fetch(url+'/api',{method:'POST',headers:{authorization:'Bearer '+token},body:JSON.stringify(a)})).json()
   const room=await post({op:'start',id:'play2',track:2})
   const obj={id,token,post,key:room.out.key,results:[],starts:[],rejoined:false}
   clients.push(obj)
  }
  function connect(o){
   return new Promise((resolve,reject)=>{
    const s=o.socket=new WebSocket(url.replace('http','ws')+'/race')
    s.on('error',reject)
    s.on('open',()=>s.send(JSON.stringify({type:'join',key:o.key,token:o.token})))
    s.on('message',raw=>{
     const p=JSON.parse(raw)
     if(p.type==='error')reject(Error(p.message))
     if(p.type==='start')o.starts.push(p)
     if(p.type==='state'&&p.tick%2===0){
      if(o.id==='p1'&&p.tick===16&&!o.rejoined){
       o.rejoined=true;s.close();setTimeout(()=>connect(o).then(resolve,reject),400);return
      }
      if(s.readyState===1)s.send(JSON.stringify({type:'key',mask:16,seq:p.tick}))
     }
     if(p.type==='result'){o.results.push(p.payload.out);resolve()}
    })
   })
  }
  await Promise.all(clients.map(connect))
  assert.deepEqual(clients.map(o=>o.results[0].place).sort(),[1,2,3,4,5,6])
  assert.equal(clients[1].starts.length,2)
  for(const o of clients){
   assert.equal(o.starts[0].players,6)
   assert(o.starts[0].ranked)
   assert.equal(o.results.length,1)
   const state=api.load(o.id)
   assert.equal(state.run,null);assert.equal(state.daily.online,1)
   assert.equal(state.gold,5000+o.results[0].gold)
  }
 }finally{for(const o of clients)o.socket?.terminate();api.close()}
})
test('empty slots become labeled AI; duplicate input cannot change steering',()=>{
 const room=new Room('play2',0,true,()=>{},()=>{},0)
 let start
 const s={send(raw){start=JSON.parse(raw)},close(){}}
 room.join(s,'driver',{spec:setup(profile())})
 try{
  assert.equal(start.grid.filter(o=>!o.h).length,5);assert.equal(start.ranked,false)
  room.input(s,{type:'key',mask:1,seq:4});room.input(s,{type:'key',mask:2,seq:4})
  assert.equal(room.people[0].mask,1)
 }finally{room.close()}
})
