import {makeRace,step,decode,frame} from '../server/race.mjs'
import {C,byId} from '../server/domain.mjs'
import {transact} from '../server/service.mjs'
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
export function car(){return {id:'c01',motion:3,stats:C.cars.c01.stats,pi:231}}
