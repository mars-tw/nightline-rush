import {makeRace,step,frame,result,decode} from './race.mjs'
import {C,byId} from './domain.mjs'
// One room owns a single clock. Peers can submit controls only.
export class Room{
 constructor(mid,track,ranked,save,onClose,timeout=25000){
  this.mid=mid;this.track=track;this.max=mid==='play1'?2:6;this.ranked=ranked
  this.save=save;this.onClose=onClose;this.people=[];this.age=0;this.timeout=timeout
 }
 send(peer,data){try{peer.socket?.send(JSON.stringify(data))}catch{this.drop(peer.socket)}}
 join(socket,user,run){
  const old=this.people.find(p=>p.user===user)
  if(old){
   if(!this.sim||old.socket||old.done||old.run.key!==run.key||Date.now()-old.left>15000)return false
   old.socket=socket;old.left=0;this.beginPeer(old);return true
  }
  if(this.sim||this.people.length>=this.max)return false
  this.people.push({socket,user,run,mask:0,done:false,left:0,seq:-1})
  if(!this.open){this.open=Date.now();this.timer=setInterval(()=>{this.advance();if(this.sim&&Date.now()-this.start>(this.sim.tick+1)*50)this.advance()},50)}
  if(this.people.length===this.max||this.timeout===0)this.begin()
  else this.wait()
  return true
 }
 wait(){for(const p of this.people)this.send(p,{type:'wait',players:this.people.length,seconds:Math.ceil((this.timeout-Date.now()+this.open)/1000)})}
 input(socket,msg){
  const p=this.people.find(p=>p.socket===socket)
  if(p&&msg.type==='key'&&Number.isSafeInteger(msg.seq)&&msg.seq>p.seq&&Number.isInteger(msg.mask)&&msg.mask>=0&&msg.mask<(p.run.spec.motion===3?256:64)){p.mask=msg.mask;p.seq=msg.seq}
 }
 drop(socket){
  const p=this.people.find(p=>p.socket===socket);if(!p)return
  p.socket=null;p.left=Date.now()
  if(!this.sim)this.people=this.people.filter(x=>x!==p)
  if(!this.people.length)this.close()
 }
 begin(){
  this.sim=makeRace(byId[this.mid],this.people.map((p,i)=>({...p.run.spec,alias:'P'+(i+1)})),C.npc,this.track)
  this.start=Date.now()+3000
  for(const p of this.people)this.beginPeer(p)
 }
 beginPeer(p){
  this.send(p,{type:'start',cfg:this.sim.cfg,grid:this.sim.grid,you:this.people.indexOf(p),players:this.people.length,
   ranked:this.ranked&&this.people.length>1,delay:Math.max(0,this.start-Date.now()),...{initial:frame(this.sim)}})
 }
 advance(){
  if(this.closed)return
  if(!this.sim){if(Date.now()-this.open>=this.timeout)this.begin();else if(!(this.age++%20))this.wait();return}
  if(Date.now()<this.start+50*this.sim.tick)return
  const s=this.sim,people=this.people
  step(s,people.map(p=>p.socket?decode(p.mask):{auto:true}))
  const frameData=frame(s)
  for(const [i,p]of people.entries()){
   if(p.done)continue
   if(!p.socket&&Date.now()-p.left>=15000){p.done=true;continue}
   this.send(p,frameData)
   if(s.cars[i].t&&p.socket){
    p.done=true;p.saving=true
    Promise.resolve().then(()=>this.save(p,result(s,i),people.length,this.ranked&&people.length>=2))
     .then(payload=>this.send(p,{type:'result',payload})).catch(e=>{console.error('room settle',e.message);this.send(p,{type:'error',message:'expired'})})
     .finally(()=>{p.saving=false;if(people.every(v=>v.done&&!v.saving))setTimeout(()=>this.close(),2500)})
   }
  }
  if(s.tick>6000||people.every(p=>!p.socket&&p.done))this.close()
 }
 close(){
  if(this.closed)return;this.closed=true;clearInterval(this.timer)
  this.onClose?.(this)
  for(const p of this.people)try{p.socket?.close()}catch{}
 }
}
