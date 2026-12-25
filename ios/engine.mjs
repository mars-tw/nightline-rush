import {makeRace,step,decode,frame} from '../server/race.mjs'
import {C,byId,profile,adCredit,restore} from '../server/domain.mjs'
import {current,perform,response} from '../server/service.mjs'
let race,keys,history,done
// Only the bundled script is executed. No downloaded JavaScript.
export function start(event){
 const {mid,track,grid}=event
 keys=grid.map(()=>0);history=[];done=new Set()
 const people=grid.map((v,i)=>({...v.spec,alias:'P'+(i+1)}))
 race=makeRace(byId[mid],people,C.npc,track)
 return {type:'start',cfg:race.cfg,grid:race.grid,players:grid.length,ranked:false,initial:frame(race),delay:3000}
}
export function advance(masks){
 if(!race)return {}
 const base=race.cfg.arcade===3?256:64
 keys=keys.map((_,i)=>Number(masks[i])&(base-1))
 // Six 8-bit controls (48 bits) fit exactly in a JavaScript number.
 const bits=keys.reduce((v,k,i)=>v+k*base**i,0)
 if(history.length&&history[history.length-1][0]===bits)history[history.length-1][1]++
 else history.push([bits,1])
 step(race,keys.map(decode))
 const finished=[]
 for(let i=0;i<keys.length;i++)if(race.cars[i].t&&!done.has(i)){finished.push(i);done.add(i)}
 return {state:frame(race),finished,inputs:finished.length?history:[],end:done.size===keys.length||race.tick>=6000}
}
// The whole career lives in one save on the device. Nothing here talks to a server.
// The native bridge supplies the request key; no browser crypto polyfill runs in JavaScriptCore.
export function deviceAction(snapshot,a,key,now){
 try{
  if(!a||typeof a.op!=='string')throw Error('invalid')
  if(a.op==='delete')return {data:'',payload:{deleted:true}}
  if(['identity','board','previewAd','adIntent','demoReward','report'].includes(a.op)||a.op==='start'&&['play1','play2'].includes(a.id))throw Error('invalid')
  // Backup codes carry the save as text. An imported save is checked field by field before it replaces anything.
  if(a.op==='export'){const save=snapshot||JSON.stringify(profile());return {data:save,payload:{save}}}
  if(a.op==='import'){
   const p=restore(a.save),c=current(now);p.offline=true;perform(p,{op:'profile'},c,now,false,{newKey:()=>key,rand:Math.random})
   return {data:JSON.stringify(p),payload:response(p,c,now,[])}
  }
  const p=snapshot?JSON.parse(snapshot):profile()
  if(!p||![1,2].includes(p.version)||!p.cars?.includes(p.car)||!C.cars[p.car])throw Error('save')
  p.offline=true
  const c=current(now)
  // adReward is posted only by the native bridge, once the ad SDK reports an earned reward.
  // Same allowance as online: five tickets a day, 120 seconds apart.
  let out
  if(a.op==='adReward'){perform(p,{op:'profile'},c,now,false,{newKey:()=>key,rand:Math.random});adCredit(p,c,now,key);out=[]}
  else out=perform(p,a,c,now,false,{newKey:()=>key,rand:Math.random})
  if(a.op==='start'||a.op==='bp'&&a.type==='start')out.transport='solo'
  return {data:JSON.stringify(p),payload:response(p,c,now,out)}
 }catch(err){
  const code=['locked','funds','tickets','rotation','expired','car','invalid','cooldown','backup','backup_new','code_locked','code_expired','code_used','code_invalid'].includes(err.message)?err.message:'save'
  return {error:code}
 }
}
