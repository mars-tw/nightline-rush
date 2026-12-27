// SPDX-License-Identifier: AGPL-3.0-only
import {deployed} from './duels34.mjs'
// 一份 20 Hz 規則供伺服器與 App 內的離線引擎共用。距離、名次與道具都只從模擬取得。
const normal=[[1,4,7,7,8,10],[1,2,4,6,7,8,10],[1,2,3,4,5,6,8,10],[2,3,3,5,6,6,8,10],[3,3,5,5,6,6,10],[3,3,5,6,6,10]]
const lanes=[[-4.8,0,4.8],[-5.25,-1.75,1.75,5.25],[-5,-.9,3.7],[-3.8,1.2,5.2]]
const isClear=(q,d,space)=>!(q.cuts||[]).some(([a,n])=>a-space<d&&d<a+n+space)
export function stockRoad(q){
 // 一人一份，前車撿完後車仍要自己選線。避開分岔口，讓兩種選擇都看得清楚。
 const rows=q.boxes32=[],ramps=q.ramps32=[]
 for(let d=210,j=0;d<q.length-125;d+=[357,428,321,394][(j+q.track)%4],j++){
  if(isClear(q,d,46))rows.push([d,lanes[rows.length?(j+q.track)%4:0]])
 }
 // 挑遠離隧道側門、道具排與急彎的路段。一個跳台只有一條車道寬。
 for(let d=580;d<q.length-165;d+=12){
  if(!isClear(q,d,98)||rows.some(([a])=>Math.abs(a-d)<90))continue
  if((q.bends||[]).some(([z,n,,a])=>z<d+78&&z+n>d-50&&Math.abs(a)/n>.004))continue
  ramps.push([d,(ramps.length+q.track)%2?-2.55:2.55])
  d+=1650
 }
}
function notify(s,mode,owner,target,id,source=0){
 s.itemLog32??=[]
 s.itemLog32.push([s.tick,mode,owner.i,target?.i??-1,id,source])
 if(s.itemLog32.length>24)s.itemLog32.shift()
}
function receive(s,k,id,source){
 if(k.item&&k.spare32){notify(s,'full',k,null,id,source);return}
 if(k.item)k.spare32=id
 else k.item=id
 k.ready32=s.tick+12
 k.auto32=s.tick+26+(k.i*11+s.tick)%29
 notify(s,'get',k,null,id,source)
}
function hit(s,k,target,id,ticks){
 if(target.shield>0){notify(s,'guard',k,target,id);return}
 target.slow=Math.max(target.slow,ticks)
 if(id===2)target.fog32=s.tick+25
 if(id===1||id===5)target.n=Math.max(0,target.n-(id===1?9:14))
 if(id===3){
  const steal=Math.min(25,target.n)
  target.n-=steal;k.n=Math.min(100,k.n+steal);k.thrust=Math.max(k.thrust,26)
 }
 notify(s,'hit',k,target,id)
}
function deploy(s,k,id){
 const others=s.cars.filter(c=>c!==k&&!c.t&&(c.branch32||0)===(k.branch32||0))
 const front=others.filter(c=>c.d>k.d).sort((a,b)=>a.d-b.d)
 const back=others.filter(c=>c.d<=k.d).sort((a,b)=>b.d-a.d)
 if(([3,5].includes(id)&&!front.length)||(id===2&&!back.length)||(k.branch32&&[1,4].includes(id))){
  notify(s,'wait',k,null,id);return false
 }
 notify(s,'use',k,null,id)
 switch(id){
  case 1:case 4:{ // 珍奶一大灘，違停錐兩道錯開；放在車尾，彎外也能繞過。
   s.traps32??=[]
   for(const dx of id===1?[0]:[-1,1]){
    const x=Math.max(-6,Math.min(6,k.x+dx*1.18))
    s.traps32.push([k.d-5-2*dx,x,id,k.i,s.tick+170])
   }
   break
  }
  case 2: hit(s,k,back[0],id,12);break
  case 3: hit(s,k,front[0],id,24);break
  case 5: for(const c of front.slice(0,2))hit(s,k,c,id,15);break
  case 6: k.thrust=Math.max(k.thrust,52);break
  case 7: k.shield=Math.max(k.shield,85);k.slow=0;k.fog32=0;break
  case 8: k.n=100;k.thrust=Math.max(k.thrust,15);break
  case 9: k.exit=Math.max(k.exit||0,36);k.n=Math.min(100,k.n+35);k.shield=Math.max(32,k.shield);break
  case 10: k.magnet32=s.tick+220;break
  case 11: k.shield=Math.max(k.shield,60);k.thrust=Math.max(k.thrust,46);k.slow=0;k.fog32=0;break
  case 12: if(front.length)hit(s,k,front.at(-1),id,21)
   k.n=Math.min(100,k.n+45);k.thrust=Math.max(35,k.thrust);break
 }
 return true
}
export function itemControl(s,k,u,bot){
 k.itemD32=k.d;k.itemX32=k.x;k.slide32=k.slideFor||0;k.split32=k.branch32||0
 if(!bot&&u.use&&!k.useHeld32&&k.item)k.tap32=s.tick+12
 k.useHeld32=!!u.use
 if(!k.item||s.tick<k.ready32||!(bot?s.tick>=k.auto32:s.tick<=k.tap32))return
 k.tap32=-1;k.auto32=s.tick+29
 if(deploy(s,k,k.item)){
  if(s.duel&&k.i===0)deployed(s.duel,k.item)
  k.item=k.spare32||0;k.spare32=0
  k.ready32=s.tick+5
 }
}
// 道具判定在所有車的物理步之後做，同一排名次採同一時間，不能把擠車位移當成撞箱。
export function collectItems(s){
 s.traps32=(s.traps32||[]).filter(t=>t[4]>s.tick)
 if(s.itemLog32)s.itemLog32=s.itemLog32.filter(e=>s.tick-e[0]<44)
 const q=s.cfg
 for(const k of s.cars){
  if(k.t)continue
  if(k.found32&&k.found32!==k.seen32){
   k.seen32=k.found32
   receive(s,k,11,'cut')
  }
  if(k.slide32>=10&&!k.slideFor&&k.exit>0&&!k.lock&&s.tick>=(k.driftPrize32||0)){
   k.driftPrize32=s.tick+190;receive(s,k,9,'drift')
  }
  const d0=k.itemD32
  if(k.d<=d0||k.split32||k.branch32)continue
  const cross=d=>d0<d&&k.d>=d
  const lateral=d=>k.itemX32+(k.x-k.itemX32)*(d-d0)/(k.d-d0)
  for(const [j,[d,choices]] of q.boxes32.entries()){
   if(j<k.pick||!cross(d))continue
   k.pick=j+1
   const x=lateral(d)
   const lane=choices.reduce((a,b)=>Math.abs(a-x)<Math.abs(b-x)?a:b)
   if(Math.abs(x-lane)>1.62&&!(k.magnet32>s.tick))continue
   const place=s.cars.filter(c=>c.t||c.d>k.d).length
   const pool=normal[Math.min(place,5)]
   const ticket=(q.seed+k.i*23+j*43+choices.indexOf(lane)*17+s.tick*7)>>>0
   receive(s,k,pool[ticket%pool.length],['box',d,lane])
  }
  for(const [d,x] of q.ramps32){
   if(!cross(d)||d<=(k.jumpD32||0)||Math.abs(lateral(d)-x)>1.64||k.v<27||k.lock)continue
   k.jumpD32=d;k.air32=s.tick+15
   receive(s,k,12,'jump')
  }
  for(const t of s.traps32){
   const [d,x,id,owner]=t
   if(owner===k.i||!t[4]||!cross(d)||Math.abs(lateral(d)-x)>(id===1?2.28:1.22)||k.air32>s.tick)continue
   t[4]=0;hit(s,s.cars[owner],k,id,id===1?27:19)
  }
 }
}
export function itemFrame(s){
 const left=t=>Math.max(0,(t||0)-s.tick)
 return {gear:s.cars.map(k=>[k.spare32||0,left(k.fog32),left(k.air32),left(k.magnet32)]),
  traps:(s.traps32||[]).filter(t=>t[4]).map(t=>t.slice(0,4)),log:(s.itemLog32||[]).slice()}
}
