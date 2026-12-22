import {makeRace,step,decode,frame} from '../server/race.mjs'
import {C,byId,profile,rotation,draw,setup,adCredit} from '../server/domain.mjs'
import {transact,current,perform,response} from '../server/service.mjs'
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
export function guest(){
 // Practice has no durable inventory and cannot migrate to the online account.
 const {payload}=transact(null,{op:'profile'},Date.now())
 payload.p.wallet=[0,0,0,0]
 payload.allowed=['play0']
 return payload
}
// The TestFlight wallet lives in this JS context only. Never post test credit to a server.
let demo
export function betaGarage(result=''){
 if(!demo)demo=profile()
 const c=current(Date.now())
 return {type:'betaGarage',tickets:demo.wallet[3],pity:demo.pity[3],cars:demo.cars,targets:rotation(c).fleet,result}
}
const completedAds=new Set()
export function betaCredit(receipt){
 const current=betaGarage()
 if(receipt!==undefined){
  if(typeof receipt!=='string'||!receipt||completedAds.has(receipt))return current
  completedAds.add(receipt)
 }
 demo.wallet[3]++
 return betaGarage('ticket')
}
export function betaDraw(target){
 const view=betaGarage()
 if(view.tickets<=0||!view.targets.includes(target))return view
 const c=current(Date.now())
 return betaGarage(draw(demo,{pool:3,count:1,target,week:c.cycle},c,Math.random)[0])
}
export function car(id='c01'){
 if(demo?.cars.includes(id)&&id!=='c01')return {...setup({...demo,car:id}),handling:20,motion:3,series:1,hull:1,era:'0'.repeat(16)}
 return {id:'c01',handling:20,motion:3,series:1,hull:1,era:'0'.repeat(16),stats:C.cars.c01.stats,pi:231}
}

// A permanent device career is kept completely separate from Game Center and demo ads.
// The Swift bridge supplies the request key; no browser crypto polyfill runs in JavaScriptCore.
export function deviceAction(snapshot,a,key,now){
 try{
  if(!a||typeof a.op!=='string')throw Error('invalid')
  if(a.op==='delete')return {data:'',payload:{deleted:true}}
  if(['identity','board','previewAd','adIntent','demoReward','report'].includes(a.op))throw Error('online')
  if(a.op==='start'&&['play1','play2'].includes(a.id))throw Error('online')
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
  const code=['locked','funds','tickets','rotation','expired','online','car','invalid','cooldown'].includes(err.message)?err.message:'save'
  return {error:code}
 }
}
