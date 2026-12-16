import {C,byId,guard,apply,unlocked,profile,refresh,clock,setup,adCredit,finish,rotation} from './domain.mjs'
import {makeRace,replay} from './race.mjs'
export const version=1
export function current(now,epoch=Date.UTC(2026,11,14)){
 return clock(now,epoch)
}
export function response(p,c,now,out=[]){
 const {grants,run,...save}=p
 return {p:save,week:rotation(c),clock:c,now,out,allowed:C.missions.filter(m=>unlocked(p,m,c)).map(m=>m.id),
 setup:setup(p),rankSetup:setup(p,true)}
}
export function start(p,a,c,now,ranked=false){
 const m=byId[a.id]
 guard(m&&unlocked(p,m,c)&&m.goal!=='choice','locked')
 if(m.kind==='car')guard(m.car===p.car&&!a.loan&&(m.stage!==1||p.wins['v'+m.car+0]>=3),'car')
 const loan=m.id==='x0'||m.id==='play4'?1000:a.loan&&['main','apex','tech','side','event','special'].includes(m.kind)?Math.min(1000,m.pi+50):0
 const track=m.kind==='open'&&Number.isInteger(a.track)&&a.track>=0&&a.track<=8?a.track:m.ch
 const spec=setup(p,ranked,loan)
 if(a.motion===2||a.motion===3)spec.motion=a.motion
 if(loan)spec.id=m.ch===8?'story4':'c'+String(m.ch+1).padStart(2,'0')
 const paint=p.paint[p.car]
 if(!loan&&paint)spec.paint=paint.sets[paint.active]
 const run={key:crypto.randomUUID(),spec,mid:m.id,track,ts:now,cycle:c.cycle}
 p.run=run;return run
}
export function perform(p,a,c,now,local=false){
 refresh(p,c)
 if(a.op==='start')return start(p,a,c,now)
 if(a.op==='finish'){
  guard(p.run&&p.run.key===a.key&&now-p.run.ts<600000,'expired')
  const {spec,mid,track,ts}=p.run,m=byId[mid]
  guard(m.kind!=='event'||p.run.cycle===c.cycle,'rotation')
  const res=replay(makeRace(m,[spec],C.npc,track),a.inputs)
  guard(now-ts>=(res.time-.5)*1000,'time')
  p.run=null;return finish(p,m,res,c)
 }
 if(a.op==='previewAd'&&local){adCredit(p,c,now,crypto.randomUUID());return []}
 if(a.op==='profile')return []
 return apply(p,a,c,now)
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
 return finish(p,m,res,c,n,ranked)
}
