import {publicPage} from './public.mjs'
import {createHash} from 'node:crypto'
import {replay,makeRace} from './race.mjs'
import {C,byId,setup,guard,adCredit,profile,refresh} from './domain.mjs'
import {current,perform,response,settle} from './service.mjs'
import {Room} from './room.mjs'
import {apple,verifySSV,open,sign} from './identity.mjs'
const json=(v,status=200)=>Response.json(v,{status,headers:{'Cache-Control':'no-store'}})
const time=(env,now)=>current(now,Date.parse(env.FIRST_MONDAY))
async function load(env,id){
 const row=await env.DB.prepare('SELECT rev,content FROM profiles WHERE id=?').bind(id).first()
 return {rev:row?row.rev:0,p:row?JSON.parse(row.content):profile()}
}
async function save(env,id,rev,p,receipt){
 const q=env.DB.prepare(rev?'UPDATE profiles SET content=?,rating=?,rev=rev+1 WHERE id=? AND rev=?':'INSERT INTO profiles(content,rating,id,rev) VALUES(?,?,?,?)').bind(JSON.stringify(p),p.rating,id,rev||1)
 if(!receipt){guard((await q.run()).meta.changes===1,'conflict');return}
 // INSERT OR ROLLBACK with a NOT NULL constraint makes a stale CAS roll back both changes.
 const [res]=await env.DB.batch([q,env.DB.prepare('INSERT INTO ad_receipts(tx,intent,expires) VALUES(CASE WHEN changes()=1 THEN ? END,?,?)').bind(receipt.tx,receipt.nonce,Date.now()+2592000000)])
 guard(res.meta.changes===1,'conflict')
}
async function grant(env,url,now){
 let g
 try{g=await verifySSV(url,env,now)}
 catch(error){
  if(url.searchParams.get('custom_data')==='nightline-verify-v1'&&now<Date.parse(env.TRIAL_UNTIL||'')){
   const reason=String(error.message||'unknown')
   const diag={name:error.name,reason:/^[a-zA-Z0-9._ ,:()'=-]{1,140}$/.test(reason)?reason:'verification failed',
    fields:[...url.searchParams.keys()].filter(k=>/^[a-z_]{1,30}$/.test(k)),
    size:url.searchParams.get('signature')?.length||0}
   await env.DB.prepare('INSERT OR REPLACE INTO checks VALUES (?,?,?)').bind('probe-error',now,JSON.stringify(diag)).run()
  }
  throw error
 }
 if(g.probe){
  await env.DB.prepare('INSERT OR REPLACE INTO checks VALUES (?,?,?)').bind('ssv',now,JSON.stringify(g)).run()
  return new Response('OK')
 }
 if(await env.DB.prepare('SELECT tx FROM ad_receipts WHERE tx=? OR intent=?').bind(g.tx,g.nonce).first())return new Response('OK')
 const {p,rev}=await load(env,g.uid)
 guard(rev&&p.intent===g.nonce,'expired')
 const c=time(env,now);refresh(p,c);adCredit(p,c,now,g.tx);delete p.intent
 await save(env,g.uid,rev,p,g)
 await env.DB.prepare('DELETE FROM ad_receipts WHERE expires<=?').bind(now).run()
 return new Response('OK')
}
async function reserve(env,now,uid,run,code,region){
 const budget=Math.min(500000,Math.max(0,Number(env.RANKED_BUDGET)||0))
 if(run.mid==='play3'||code||!budget)return 'gamekit'
 // Reserve the maximum number of billed inbound frames before opening a room.
 const period=new Date(now-13*86400000).toISOString().slice(0,7)
 const row=await env.DB.prepare('INSERT INTO room_budget VALUES(?,0) ON CONFLICT DO NOTHING').bind(period).run()
 const used=await env.DB.prepare('UPDATE room_budget SET used=used+175 WHERE period=? AND used+175<=? RETURNING used').bind(period,Math.floor(budget*.85)).first()
 if(!used||used.used>budget*.70&&parseInt(uid.slice(0,2),16)%2)return 'gamekit'
 run.room=[region,run.mid,run.track,Math.floor(now/90000)*10+(run.spec.hull?6:run.spec.era?4:run.spec.series?9:(run.spec.motion||0)+(run.spec.tour?5:0))].join('-')
 return 'ranked'
}
function testUser(env,uid,now){return /^trial-[0-9a-f]{16}$/.test(uid)&&now<Date.parse(env.TRIAL_UNTIL||'')}
export function validRaceRoom(room){
 if(typeof room!=='string')return false
 const match=/^(?:apac|enam|weur|oc)-play[123]-(0|[1-9][0-9]*)-[0-9]+$/.exec(room)
 return !!match&&Number(match[1])<C.places.length
}
async function handle(request,env){
 const url=new URL(request.url),now=Date.now()
 if(request.method==='GET'||request.method==='HEAD'){
  const page=publicPage(url)
  if(page)return request.method==='HEAD'?new Response(null,{headers:page.headers}):page
 }
 if(url.pathname==='/status')return json({service:'nightline-rush',version:8,motion:[1,2,3],tour:1,specCup:1,series:1,chronicle:1,tracks:C.places.length,configured:!!(env.SIGNING_KEY&&env.BUNDLE_ID),ads:env.SSV_VERIFIED==='true',ranked:Number(env.RANKED_BUDGET)>0})
 if(!env.SIGNING_KEY)return json({error:'configuration'},503)
 if(url.pathname==='/ssv'&&request.method==='GET')return grant(env,url,now)
 if(url.pathname==='/race'&&request.headers.get('Upgrade')==='websocket'){
  const room=url.searchParams.get('room')
  guard(validRaceRoom(room))
  const ticket=open(env.SIGNING_KEY,url.searchParams.get('access'),'grid',now)
  guard(ticket.room===room&&(Number(env.RANKED_BUDGET)>0||testUser(env,ticket.uid,now)))
  return env.GRID.get(env.GRID.idFromName(room),{locationHint:room.split('-')[0]}).fetch(request)
 }
 guard(request.method==='POST'&&url.pathname==='/api','method')
 guard(+request.headers.get('content-length')<=120000,'size')
 const a=await request.json()
 if(a.op==='redeemTrial'&&now<Date.parse(env.TRIAL_UNTIL||'')){
  guard(typeof a.pass==='string'&&/^[a-f0-9]{48}$/.test(a.pass),'unauthorized')
  const hash=createHash('sha256').update(a.pass).digest('hex')
  const valid=await env.DB.prepare('DELETE FROM trial_pass WHERE digest=? AND expires>? RETURNING digest').bind(hash,now).first()
  guard(valid,'unauthorized')
  const uid='trial-'+crypto.randomUUID().replaceAll('-','').slice(0,16)
  return json({token:sign(env.SIGNING_KEY,{uid,use:'session',exp:Math.min(now+7200000,Date.parse(env.TRIAL_UNTIL))})})
 }
 const login=a.op==='identity'
 const uid=login?await apple(env,a,now):open(env.SIGNING_KEY,request.headers.get('authorization')?.slice(7),'session',now).uid
 const qa=testUser(env,uid,now)
 guard(!uid.startsWith('trial-')||qa,'expired')
 if(a.op==='board'){
  const row=await env.DB.prepare("SELECT substr(id,1,8) AS id, json_extract(content,'$.season.cup') AS time FROM profiles WHERE json_extract(content,'$.season.id')=? AND json_extract(content,'$.season.cup') IS NOT NULL ORDER BY time LIMIT 20").bind(time(env,now).season).all()
  return json({rows:row.results})
 }
 if(a.op==='delete'){
  await env.DB.batch(['DELETE FROM profiles WHERE id=?','DELETE FROM reports WHERE player=?'].map(q=>env.DB.prepare(q).bind(uid)))
  return json({})
 }
 const {rev,p}=await load(env,uid),c=time(env,now)
 guard(rev||login||qa,'unauthorized')
 refresh(p,c)
 // Old builds have no new models. Keep the selected prize and full inventory in D1,
 // but supply a compatible vehicle for every action started by an old client.
 const legacy=a.tour!==1
 const older=legacy||a.series!==1
 const selected=p.car
 const preStory=older||a.chronicle!==1
 const unsupported=id=>legacy&&C.cars[id]?.source==='tour'||older&&C.cars[id]?.source==='signature'||preStory&&C.cars[id]?.source==='legend'
 if(preStory){
  guard(a.op!=='start'||byId[a.id]?.kind!=='chronicle','locked')
  guard(!['drive','bodykit'].includes(a.op)||C.cars[a.id]?.source!=='legend','locked')
 }
 if(unsupported(selected))p.car='c01'
 if(older){
  guard(a.op!=='bodykit'&&(a.op!=='drive'||!unsupported(a.id)),'locked')
  if(a.op==='start')guard(byId[a.id]?.kind!=='contract'&&!(a.track>=12),'locked')
 }
 if(legacy){
  guard(a.op!=='drive'||C.cars[a.id]?.source!=='tour','locked')
  if(a.op==='start')guard(byId[a.id]?.kind!=='tour'&&a.id!=='play5'&&!(a.track>8),'locked')
 }
 let out=[]
 if(a.op==='report'){
  // One report a minute per player, so a script cannot fill the table.
  guard(!(now-p.reported<60000),'cooldown');p.reported=now
  await env.DB.prepare('INSERT INTO reports VALUES(?,?,?,?)').bind(crypto.randomUUID(),uid,now,env.AD_UNIT||'').run()
 }else if(qa&&a.op==='demoReward'){
  guard(p.intent&&p.intent===a.intent&&p.intentUntil>now,'expired')
  adCredit(p,c,now,p.intent);delete p.intent;p.intentUntil=0
 }else if(a.op==='adIntent'){
  guard(qa||env.SSV_VERIFIED==='true'&&env.AD_UNIT,'ads_unavailable')
  guard(p.ads.n<5&&now-p.ads.last>=120000,'cooldown')
  guard((p.intentUntil||0)<=now,'pending')
  p.intent=crypto.randomUUID();p.intentUntil=now+120000
  out={intent:qa?p.intent:sign(env.SIGNING_KEY,{use:'reward',uid,nonce:p.intent,ts:now,exp:now+3600000})}
 }else if(a.op==='finish'&&p.run?.transport==='gamekit'){
  const {key,mid,track,ts}=p.run
  guard(a.key===key&&Array.isArray(a.proofs)&&a.proofs.length>=1&&a.proofs.length<=(mid==='play1'?2:6))
  const users=a.proofs.map(t=>open(env.SIGNING_KEY,t,'peer',now)),idx=users.findIndex(u=>u.uid===uid)
  guard(idx>=0&&new Set(users.map(x=>x.uid)).size===users.length&&users.every(x=>x.mid===mid&&x.track===track&&x.spec.motion===p.run.spec.motion&&x.spec.tour===p.run.spec.tour&&x.spec.series===p.run.spec.series&&x.spec.era===p.run.spec.era&&x.spec.hull===p.run.spec.hull)&&users[idx].key===key)
  const res=replay(makeRace(byId[mid],users.map(x=>x.spec),C.npc,track),a.inputs,idx)
  guard(now-ts>=(res.time-.5)*1000,'time')
  out=settle(p,key,res,users.length,false,c)
 }else if(!login){
  guard(a.op!=='finish'||p.run?.transport!=='ranked','invalid')
  out=perform(p,a,c,now)
  if(a.op==='start'){
   const multi=['play1','play2','play3'].includes(out.mid)
   const region=({NA:'enam',EU:'weur',OC:'oc'})[request.cf?.continent]||'apac'
   out.transport=multi?await reserve(env,now,uid,out,a.code,region):'solo'
   if(qa&&multi){
    // Device lab sessions have a separate, finite reservation. They cannot enter the public rankings.
    const slot=await env.DB.prepare("INSERT INTO room_budget VALUES('device-lab',175) ON CONFLICT(period) DO UPDATE SET used=used+175 WHERE used<5075 RETURNING used").first()
    guard(slot,'quota')
    out.transport='ranked'
    out.room=['apac',out.mid,out.track,(Number(env.LAB_GROUP)||1)*10+(out.spec.hull?6:out.spec.era?4:out.spec.series?9:(out.spec.motion||0)+(out.spec.tour?5:0))].join('-')
   }
   if(out.transport==='gamekit')out.peer=sign(env.SIGNING_KEY,{use:'peer',uid,key:out.key,spec:out.spec,mid:out.mid,track:out.track,exp:now+600000})
   if(out.transport==='ranked'){
   
    out.spec={...setup(p,true),...(out.spec.motion?{motion:out.spec.motion}:{}),...(out.spec.tour?{tour:1}:{}),...(out.spec.paint?{paint:out.spec.paint}:{}),...(out.spec.series?{series:1,kit:out.spec.kit,era:out.spec.era,hull:out.spec.hull,film:out.spec.film}:{})}
    out.access=sign(env.SIGNING_KEY,{use:'grid',uid,key:out.key,room:out.room,exp:now+480000})
   }
  }
 }
 const body=response(p,c,now,out)
 if(preStory){
  delete body.chronicle
  body.p.cars=body.p.cars.filter(id=>C.cars[id]?.source!=='legend')
  body.allowed=body.allowed.filter(id=>byId[id]?.kind!=='chronicle')
  if(a.op!=='drive')p.car=selected
 }
 if(older){
  body.p.cars=body.p.cars.filter(id=>!unsupported(id))
  body.allowed=body.allowed.filter(id=>byId[id]?.kind!=='contract')
  delete body.series;delete body.p.bodykits
  if(a.op!=='drive')p.car=selected
 }
 if(legacy){
  body.allowed=body.allowed.filter(id=>byId[id]?.kind!=='tour'&&id!=='play5')
  delete body.tourVersion;delete body.specCup
  if(a.op!=='drive')p.car=selected
 }
 if(!rev||(!login&&a.op!=='profile'))await save(env,uid,rev,p)
 delete body.p.intent;delete body.p.intentUntil
 if(login)body.token=sign(env.SIGNING_KEY,{use:'session',uid,exp:now+86400000})
 return json(body)
}
export default {async fetch(request,env){
 try{return await handle(request,env)}catch(e){
  const error=['identity','configuration','ads_unavailable','unauthorized','cooldown','locked','expired','funds','tickets','pending','rotation','conflict','car'].includes(e.message)?e.message:'invalid'
  return json({error},error==='conflict'?409:400)
 }
}}
export class RaceGrid{
 constructor(_state,env){this.env=env;this.rooms=[]}
 async fetch(req){
  const u=new URL(req.url),{uid,room}=open(this.env.SIGNING_KEY,u.searchParams.get('access'),'grid')
  const {p}=await load(this.env,uid),run=p.run
  guard(run&&run.room===room&&run.key===open(this.env.SIGNING_KEY,u.searchParams.get('access'),'grid').key)
  const pair=new WebSocketPair(),sock=pair[1]
  sock.accept()
  let r=null,frames=0,last=0
  let expiry=setTimeout(()=>sock.close(1008,'join required'),5000)
  sock.addEventListener('message',evt=>{
   try{
    guard(typeof evt.data==='string'&&evt.data.length<1024&&++frames<=3200)
    const a=JSON.parse(evt.data)
    if(r){if(Date.now()-last<60)return;last=Date.now();r.input(sock,a);return}
    guard(a.key===run.key)
    clearTimeout(expiry)
    r=this.rooms.find(x=>x.people.some(t=>t.user===uid))||this.rooms.find(x=>!x.sim)
    if(!r){
     r=new Room(run.mid,run.track,!uid.startsWith('trial-'),async(peer,res,n,ranked)=>{
      const {rev,p}=await load(this.env,peer.user),now=Date.now(),c=time(this.env,now)
      const out=settle(p,peer.run.key,res,n,ranked,c)
      await save(this.env,peer.user,rev,p)
      return response(p,c,now,out)
     },ended=>{this.rooms=this.rooms.filter(x=>x!==ended)})
     this.rooms.push(r)
    }
    guard(r.join(sock,uid,run))
   }catch{sock.close(1008,'invalid')}
  })
  sock.addEventListener('close',()=>{clearTimeout(expiry);r?.drop(sock)})
  return new Response(null,{status:101,webSocket:pair[0]})
 }
}
