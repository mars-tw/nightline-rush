import './compat.mjs'
import {start,advance,deviceAction} from '../ios/engine.mjs'
// 對應 Nightline.swift 的 beginRace 與計時器內容，
// 運算仍是 iPhone 和伺服器共用的同一份 race.mjs。
let proofs=[],finished=false
const text=v=>JSON.stringify(v)
function open(run){
 const grid=[run],begin=start({mid:run.mid,track:run.track,grid})
 if(!begin.initial)throw Error('simulation')
 begin.peers=['local']
 begin.proofs=proofs=grid.map(v=>v.peer).filter(v=>typeof v==='string')
 begin.you=0
 finished=false
 return begin
}
export function solo(run){return text(open(run))}
export function tick(mask){
 const step=advance([mask]),packets=[]
 if(!step.state)return {packets,end:true}
 if(!finished)packets.push(text(step.state))
 if(step.finished.includes(0)){
  finished=true
  packets.push(text({type:'replay',index:0,proofs,inputs:step.inputs}))
 }
 // 跑滿五分鐘還沒衝線，比賽作廢，通知遊戲離開賽道。
 if(step.end&&!finished)packets.push(text({type:'error'}))
 return {packets,end:step.end===true}
}
export function career(save,action,key,now){
 const out=deviceAction(save,action,key,now)
 if(typeof out.data!=='string'||!out.payload)return {error:out.error||'save'}
 return {data:out.data,packet:text({type:'deviceResult',payload:out.payload})}
}
