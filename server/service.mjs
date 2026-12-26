import {act21,settle21,init21} from './black21.mjs'
import {C,byId,storyProgress,guard,apply,unlocked,profile,refresh,clock,setup,adCredit,finish,rotation} from './domain.mjs'
import {makeRace,replay} from './race.mjs'
export const version=1
export function current(now,epoch=Date.UTC(2026,11,14)){
 return clock(now,epoch)
}
export function response(p,c,now,out=[]){
 const {grants,run,...save}=p
 return {p:save,week:rotation(c),clock:c,now,out,allowed:C.missions.filter(m=>unlocked(p,m,c)).map(m=>m.id),
 setup:setup(p),rankSetup:setup(p,true),nightRoutes:1,tourVersion:1,specCup:1,series:1,chronicle:1}
}
export function start(p,a,c,now,ranked=false,newKey=()=>crypto.randomUUID()){
 const m=byId[a.id]
 guard(m&&unlocked(p,m,c)&&m.goal!=='choice','locked')
 if(m.kind==='tour'||m.kind==='open'&&(a.track>=9||m.id==='play5'))guard([2,3].includes(a.motion),'invalid')
 if(m.kind==='chronicle')guard(a.chronicle===1&&a.motion===3&&a.series===1&&a.tour===1&&!a.loan)
 if(m.kind==='contract'||m.kind==='open'&&a.track>=12)guard(a.series===1&&a.motion===3&&a.tour===1,'invalid')
 if(m.kind==='car')guard(m.car===p.car&&!a.loan&&(m.stage!==1||p.wins['v'+m.car+0]>=3),'car')
 const loan=m.id==='x0'||m.id==='play4'?1000:a.loan&&['apex','tech','side','event','special','tour'].includes(m.kind)?Math.min(1000,m.pi):0
 const track=m.kind==='open'&&Number.isInteger(a.track)&&a.track>=0&&a.track<C.places.length?a.track:m.ch
 const spec=setup(p,ranked,loan)
 spec.cornerAssist=a.cornerAssist!==false
 // Only the solo free-run modes allow the client to choose a weather front.
 if(!ranked&&a.motion===3&&['play0','play3','play4','play5','play6'].includes(m.id)&&[1,2,3].includes(a.forecast))spec.forecast=a.forecast
 if(!loan&&p.nextBoost>0)spec.nextBoost=true
 // Existing online queues keep their negotiated physics until every peer has upgraded.
 if(a.handling===20&&a.motion===3&&!['play1','play2','play3'].includes(m.id))spec.handling=20
 if(a.motion===2||a.motion===3)spec.motion=a.motion
 if(a.tour===1)spec.tour=1
 if(a.motion===3&&a.series===1&&a.tour===1){
  spec.series=1
  if(a.chronicle===1){
   if(a.hull===1){
    spec.hull=1
    if(!loan)spec.film=p.films?.[p.car]??(p.wraps?.includes(0)?0:5)
   }
   // Main-story tuning is a property of the mission, never the player's inventory.
   const level=m.kind==='main'?Math.floor((m.order-1)/20):m.kind==='apex'?Math.min(3,Math.floor(m.stage/3)):null
   spec.era=['play1','play2','play3'].includes(m.id)?'0'.repeat(16):
    level!==null?String(level).repeat(16):storyProgress(p).join('')
   if(m.kind==='chronicle'){
    spec.pi=spec.base=m.pi;spec.delta=0;spec.stats=[89,91,91,94,93,91]
   }
  }
  if(!loan&&p.bodykits?.[p.car])spec.kit=p.bodykits[p.car].slice()
 }
 if(loan)spec.id=m.kind==='tour'?['c01','c04','c05'][m.district]:m.ch===8?'story4':'c'+String(m.ch+1).padStart(2,'0')
 const paint=p.paint[p.car]
 if(!loan&&paint)spec.paint=paint.sets[paint.active]
 const run={key:newKey(),spec,mid:m.id,track,ts:now,cycle:c.cycle}
 p.run=run;return run
}
export function perform(p,a,c,now,local=false,device=null){
 refresh(p,c)
 if(local||device&&p.offline){
  init21(p,now)
  if(a.op==='bp')return act21(p,a,c,now,device?.newKey?.()??crypto.randomUUID(),setup)
 }
 if(a.op==='start')return start(p,a,c,now,false,device?.newKey)
 if(a.op==='finish'){
  // A device race pauses with the app and has no trusted clock, so only online runs expire.
  guard(p.run&&p.run.key===a.key&&(device||now-p.run.ts<600000),'expired')
  const {spec,mid,track,ts}=p.run,m=byId[mid]
  guard(m.kind!=='event'||p.run.cycle===c.cycle,'rotation')
  const res=replay(makeRace(m,[spec],C.npc,track),a.inputs)
  guard(device||now-ts>=(res.time-.5)*1000,'time')
  const snapshot=p.run
  p.run=null
  if(spec.bp)return settle21(p,snapshot,res,now,device?.rand)
  return finish(p,m,res,c,1,false,device?.rand,!!snapshot.spec.nextBoost)
 }
 if(a.op==='previewAd'&&local){adCredit(p,c,now,crypto.randomUUID());return []}
 if(a.op==='profile')return []
 return apply(p,a,c,now,device?.rand)
}
export function transact(old,a,now,epoch,local=false){
 const p=old?structuredClone(old):profile(),c=current(now,epoch)
 const out=perform(p,a,c,now,local)
 return {p,payload:response(p,c,now,out)}
}
export function settle(p,key,res,n,ranked,c){
 const run=p.run;guard(run&&run.key===key,'expired')
 const m=byId[run.mid]
 if(m.kind==='event')guard(c.cycle===run.cycle,'rotation')
 p.run=null;refresh(p,c)
 if(run.spec.bp)return settle21(p,run,res,c.startTime??run.ts)
 return finish(p,m,res,c,n,ranked,undefined,!!run.spec.nextBoost)
}
