// SPDX-License-Identifier: AGPL-3.0-only
// The mountain and coast championship uses the same five drivers for all
// three roads. Only save each round's finishing order, never client scores.
const tracks=[0,13,14]
const points=[10,7,5,3,2,1]
const podiumBonus=[3000,1500,1500,600,600,600]

export function validCup(cup,cars){
 const places=row=>Array.isArray(row)&&row.length===6&&new Set(row).size===6&&
  row.every(n=>Number.isInteger(n)&&n>=0&&n<6)
 return !!cup&&Array.isArray(cup.heats)&&cup.heats.length>=1&&cup.heats.length<=tracks.length&&
  cup.heats.every(places)&&Array.isArray(cup.cars)&&cup.cars.length===6&&
  cup.cars.every(id=>typeof id==='string'&&Object.hasOwn(cars,id))&&
  Number.isSafeInteger(cup.finished)&&cup.finished>=Number(cup.heats.length===tracks.length)&&
  Number.isSafeInteger(cup.wins)&&cup.wins>=0&&cup.wins<=cup.finished
}

export function scheduled(cup,round,track){
 return round===1+(cup?.heats.length??0)%tracks.length&&track===tracks[round-1]
}

export function standings(cup){
 const table=points.map((_,seat)=>{
  const scores=cup.heats.map(row=>points[row.indexOf(seat)])
  return {seat,scores,total:scores.reduce((n,v)=>n+v,0)}
 })
 // The most recent race decides ties, including at the end of the cup.
 const last=cup.heats.length-1
 return table.sort((a,b)=>b.total-a.total||b.scores[last]-a.scores[last])
}

export function recordCup(p,round,state,order,result){
 const previous=p.cup37
 if(!scheduled(previous,round,state.cfg.track))throw Error('expired')
 // Abandoning or timing out costs no round. A restart replaces the run
 // key. The previous cup stays visible until a new opening race finishes.
 if(!result.ok||result.dnf)return {round,counted:false,bonus:0}
 const row=order.map(k=>k.i)
 if(row.length!==6||row.indexOf(0)+1!==result.place)throw Error('invalid')
 const heats=round===1?[row]:[...previous.heats,row]
 const cup=p.cup37={heats,cars:state.grid.map(entry=>entry.id),
  finished:previous?.finished??0,wins:previous?.wins??0}
 const rank=standings(cup).findIndex(driver=>driver.seat===0)+1
 const final=round===tracks.length
 const bonus=final?podiumBonus[rank-1]:0
 if(final){
  cup.finished++
  if(rank===1)cup.wins++
  // The normal race payout already consumed the optional boost. The
  // championship premium is paid once on top of it, at the published rate.
  p.gold+=bonus
  result.gold+=bonus
 }
 return {round,counted:true,rank,points:points[result.place-1],bonus,final}
}
