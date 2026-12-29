import http from 'node:http'
import {WebSocketServer} from 'ws'
import {DatabaseSync} from 'node:sqlite'
import {mkdirSync,existsSync,writeFileSync} from 'node:fs'
import {homedir} from 'node:os'
import {spawn} from 'node:child_process'
import {fileURLToPath} from 'node:url'
import {resolve,join} from 'node:path'
import {Room} from './room.mjs'
import {transact,current,response,settle} from './service.mjs'
import {C,byId,guard,profile} from './domain.mjs'

export function createPreview(path=':memory:',now=Date.now,exhibition=false){
 const db=new DatabaseSync(path)
 db.exec('CREATE TABLE IF NOT EXISTS saves (id TEXT PRIMARY KEY, content TEXT NOT NULL)')
 const tokens=new Map(),rooms=new Map()
 const load=id=>JSON.parse(db.prepare('SELECT content FROM saves WHERE id=?').get(id)?.content||'null')
 const put=(id,p)=>db.prepare('INSERT OR REPLACE INTO saves VALUES (?,?)').run(id,JSON.stringify(p))
 // Earlier desktop builds share this SQLite file. Keep their garage readable
 // without discarding cars or overwriting a newer client's active selection.
 const signature=id=>C.cars[id]?.source==='signature'
 function view(payload,modern,chronicle){
  if(!chronicle){
   delete payload.chronicle
   payload.p.cars=payload.p.cars.filter(id=>C.cars[id]?.source!=='legend')
   payload.allowed=payload.allowed.filter(id=>byId[id]?.kind!=='chronicle')
  }
  if(modern)return payload
  delete payload.series
  payload.p.cars=payload.p.cars.filter(id=>!signature(id))
  delete payload.p.bodykits
  payload.allowed=payload.allowed.filter(mid=>byId[mid]?.kind!=='contract')
  return payload
 }
 const token=(id,k=crypto.randomUUID())=>{
  tokens.set(k,id)
  if(exhibition){
   const p=profile()
   p.cars.push('n1','zero','n2','n3','story4')
   if(exhibition==='atelier'){
    p.cars=Object.keys(C.cars);p.car='c01'
   }else if(exhibition==='tour-demo'){
    p.cars=['r01','r02','r03',...p.cars]
    p.car='r01'
   }else if(exhibition!=='arcade')Object.assign(p,{cursor:82,endings:[0],ex:12,team:0,car:exhibition==='showroom'?'c01':'story4'})
   put(id,p)
  }
  return k
 }
 const server=http.createServer(async(req,res)=>{
  res.setHeader('Content-Type','application/json')
  try{
   const id=tokens.get(req.headers.authorization?.slice(7))
   guard(id&&req.method==='POST'&&!req.headers.origin,'unauthorized')
   let raw='';for await(const chunk of req){raw+=chunk;if(raw.length>150000)throw Error('size')}
   const a=JSON.parse(raw),old=load(id)
   if(a.op==='board'){
    const c=current(now()),rows=db.prepare("SELECT id, json_extract(content,'$.season.cup') AS time FROM saves WHERE json_extract(content,'$.season.id')=? AND json_extract(content,'$.season.cup') IS NOT NULL ORDER BY time LIMIT 20").all(c.season)
    res.end(JSON.stringify({rows}));return
   }
   if(a.op==='delete'){db.prepare('DELETE FROM saves WHERE id=?').run(id);res.end('{}');return}
   const selected=old?.car
   const story=a.chronicle===1&&a.series===1&&a.tour===1
   const hidden=id=>!story&&C.cars[id]?.source==='legend'
   if(!story){
    guard(a.op!=='start'||byId[a.id]?.kind!=='chronicle','locked')
    guard(!['bodykit','drive'].includes(a.op)||!hidden(a.id),'locked')
    if(hidden(selected))old.car='c01'
   }
   if(a.series!==1){
    guard(a.op!=='bodykit'&&(a.op!=='drive'||!signature(a.id)),'locked')
    if(signature(selected))old.car='c01'
   }
   const {p,payload}=transact(old,a,now(),undefined,true)
   if((hidden(selected)||a.series!==1&&signature(selected))&&a.op!=='drive')p.car=selected
   put(id,p);res.end(JSON.stringify(view(payload,a.series===1,story)))
  }catch(e){res.writeHead(400);res.end(JSON.stringify({error:e.message}))}
 })
 const wss=new WebSocketServer({server,maxPayload:1024})
 wss.on('connection',(socket,req)=>{
  let room
  const timeout=setTimeout(()=>socket.close(),5000)
  socket.on('error',()=>socket.close())
  socket.on('message',b=>{
   try{
    const msg=JSON.parse(b.toString())
    if(room){room.input(socket,msg);return}
    const id=tokens.get(msg.token),run=id&&load(id)?.run
    guard(!req.headers.origin&&run&&run.key===msg.key&&now()-run.ts<600000)
    clearTimeout(timeout)
    const match=['play1','play2','play3'].includes(run.mid)
    const name=match?[run.mid,run.track,run.spec.motion||1,run.spec.tour||0,run.spec.series||0,run.spec.era||0,run.spec.hull||0,msg.code?.slice(0,8)||'public'].join('-'):run.key
    let lobby=rooms.get(name)
    if(!lobby){lobby=[];rooms.set(name,lobby)}
    room=lobby.find(r=>r.people.some(p=>p.user===id&&p.run.key===run.key))||lobby.find(r=>!r.sim)
    if(!room){
     room=new Room(run.mid,run.track,match&&run.mid!=='play3',(peer,result,n,ranked)=>{
      const p=load(peer.user),t=now(),c=current(t),out=settle(p,peer.run.key,result,n,ranked,{...c,startTime:t})
      put(peer.user,p)
      if(peer.run.spec.series!==1&&signature(p.car)||!peer.run.spec.era&&C.cars[p.car]?.source==='legend')p.car='c01'
      return view(response(p,c,t,out),peer.run.spec.series===1,!!peer.run.spec.era)
     },r=>{const i=lobby.indexOf(r);if(i>=0)lobby.splice(i,1);if(!lobby.length)rooms.delete(name)},match?25000:0)
     lobby.push(room)
    }
    guard(room.join(socket,id,run))
   }catch{socket.close()}
  })
  socket.on('close',()=>{clearTimeout(timeout);room?.drop(socket)})
 })
 return {server,token,load,close(){for(const x of [...rooms.values()])for(const r of [...x])r.close();wss.close();server.close();db.close()}}
}
if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 const home=join(process.env.LOCALAPPDATA||homedir(),'NightlineRush')
 mkdirSync(home,{recursive:true})
 const args=process.argv.slice(2),dir=fileURLToPath(new URL('..',import.meta.url))
 const exhibition=args.includes('--atlas')?'atelier':args.includes('--arcade')?(args.includes('--tour')?'tour-demo':'arcade'):args.includes('--showroom')?'showroom':args.includes('--exhibition')
 const preview=createPreview(args.includes('--qa')||exhibition?':memory:':join(home,args.includes('--tour')?'tour.sqlite':'preview.sqlite'),Date.now,exhibition)
 const binary=join(dir,'release',args.includes('--black21')?'NightlineRush-Black21.exe':args.includes('--modular')?'NightlineRush-Modular.exe':args.includes('--detail')?'NightlineRush-Detail.exe':args.includes('--paint')?'NightlineRush-Paint.exe':args.includes('--studio')?'NightlineRush-Studio.exe':args.includes('--chronicles')?'NightlineRush-Chronicles.exe':args.includes('--rivals')?'NightlineRush-Rivals.exe':args.includes('--sound')?'NightlineRush-Sound.exe':args.includes('--pro')?'NightlineRush-Pro.exe':args.includes('--night')?'NightlineRush-Night.exe':args.includes('--tour')?'NightlineRush-Tour.exe':args.includes('--arcade')?'NightlineRush-Arcade.exe':'NightlineRush.exe')
 const movie=args.includes('--qa')&&args.includes('--view=movie')&&!args.includes('--sample')
 const filmPath=args.find(x=>x.startsWith('--shots='))?.slice(8)
 const engine=process.env.GODOT||'godot'
 const editor=!existsSync(binary)||args.includes('--source')
 const count=Number(args.find(x=>x.startsWith('--players='))?.split('=')[1]||1)
 guard(count>=1&&count<=6&&Number.isInteger(count))
 preview.server.listen(0,'127.0.0.1',()=>{
  const base='http://127.0.0.1:'+preview.server.address().port
  const owner=Number(args.find(x=>x.startsWith('--owner='))?.split('=')[1])
  if(owner){
   const key=args.find(x=>x.startsWith('--secret='))?.slice(9)
   if(!/^[a-f0-9]{64}$/.test(key||''))throw Error('Expected local session key')
   preview.token('player-0',key)
   const file=join(home,owner+'.port')
   writeFileSync(file,base,{encoding:'ascii'})
   const check=setInterval(()=>{
    try{process.kill(owner,0)}
    catch{clearInterval(check);preview.close()}
   },1500)
   return
  }
  let alive=count
  for(let i=0;i<count;i++){
   const key=preview.token('player-'+i)
   const child=spawn(editor?engine:binary,[...(editor?['--path',join(dir,'app')]:[]),...(args.includes('--headless')?['--headless']:[]),...(args.includes('--verbose')?['--verbose']:[]),
    ...(movie?['--write-movie',join(filmPath,'video.avi'),'--fixed-fps','30']:args.includes('--qa')?['--audio-driver','Dummy']:[]),'--','url='+base,'token='+key,...args],{cwd:dir,stdio:'inherit',windowsHide:args.includes('--qa')})
   child.on('error',console.error)
   child.on('close',code=>{if(code)process.exitCode=code;if(--alive===0)preview.close()})
  }
 })
}
