// SPDX-License-Identifier: AGPL-3.0-only
import {design} from '../server/arcade.mjs'

// Body, wheels, wing, floor, stripes. The same parts fit every chassis.
export function rivals(places,missions,cars,npc){
 const palette=['','fc421e','0bcfb9','377cff','ecf5ff','ffb31d','b64cff','27293a','c5144c','96e531']
 const trims=['f5f9ff','151e32','092552','ffc052','e43448','273248','59eaff','fed15a','ffd9a8','102022']
 const classes=[
  {ch:12,seed:12402,person:1,car:'ace01',name:'Breakwater RS',model:'r01',tier:2,pi:532,stats:[86,92,89,88,94,86],parts:[1,2,1,1,2],
   place:['澎湖・風弦跨海橋','Penghu / Cable Strait'],title:['潮汐刻度','Tide Lines'],rivals:[1,2,4,6,9],
   qualifier:['林曜在橋面畫下兩條線。穿過第一座橋塔前，別急著把氮氣用完。','Yao marks two lines on the bridge. Save some nitro for the long straight beyond the first tower.'],
   final:['林曜把出彎的路線交給你。這次他守內線，你得在橋尾前找到超車的空間。','Yao shares his exit line, then takes the inside. Find a way past him before the last span.']},
  {ch:13,seed:13807,person:3,car:'ace02',name:'Hinomori 4R',model:'r02',tier:3,pi:703,stats:[86,93,101,106,102,82],parts:[3,1,2,2,3],
   place:['阿里山・雲杉林道','Alishan / Cedar Run'],title:['霧中的節拍','Cadence in Mist'],rivals:[3,5,7,11,0],
   qualifier:['星野凜請你跟著山路的反光柱練反打。兩座岩洞之間有一組連續彎。','Rin reads the reflectors to time her countersteer. Watch for the linked turns between tunnels.'],
   final:['雨水從岩壁滲出。凜的四驅車很早就能加速，壓住第一個彎的速度，搶第二個彎的出口。','Water seeps across the road. Brake early into the first turn to beat Rin’s all-wheel drive on the next exit.']},
  {ch:14,seed:14422,person:14,car:'ace03',name:'Viper GT-X',model:'r03',tier:4,pi:903,stats:[102,99,96,91,89,106],parts:[7,3,3,2,1],
   place:['台北・午夜環線','Taipei / Midnight Ring'],title:['最後一扇窗','Last Window'],rivals:[14,12,10,8,13],
   qualifier:['Selena 將車隊的遙測資料藏進環線的計時站。跟住前車，進入高架前先取得前三名的有利位置。','Selena left the team telemetry at a timing gate. Draft the pack and move up before the viaduct.'],
   final:['計時站記下最後一圈。Selena 說，誰先衝線，誰就帶著她親手調校的 GT-X 回車庫。','One last lap. Selena promises the first driver home the very GT-X she tuned for this circuit.']}
 ]
 const kits=[[4,2,1,0,1],[1,2,1,1,2],[7,1,2,1,3],[3,1,2,2,3],[5,3,0,1,2],[8,2,1,0,1],[9,3,2,1,3],[2,1,0,2,2],[6,3,3,2,2],[4,1,2,1,1],[1,1,3,2,3],[6,2,2,1,1],[8,3,0,2,2],[4,3,1,1,3],[7,3,3,2,1],[7,1,0,2,2]]
 npc.forEach((n,i)=>{n.kit=kits[i];n.number=[19,86,23,42,8,50,77,33,90,28,5,11,66,13,7,0][i]})
 classes.forEach((a,i)=>{
  if(places.length!==a.ch)throw Error('invalid route index')
  places.push(a.place)
  const driver=npc[a.person]
  driver.signature=a.car
  cars[a.car]={id:a.car,name:a.name,model:33+i,body:a.model,tier:a.tier,pi:a.pi,color:palette[a.parts[0]],stats:a.stats,source:'signature',owner:a.person,kit:a.parts,number:driver.number}
  a.ids=['heat'+i,'crown'+i]
  a.bends=design({track:a.ch,length:5200,seed:a.seed}).bends
  for(const stage of [0,1]){
   missions.push({id:a.ids[stage],kind:'contract',stage,person:a.person,ch:a.ch,seed:a.seed,goal:stage?'win':'podium',
    title:stage?[driver.name[0]+'的約定',driver.alias+' / Final']:a.title,story:stage?a.final:a.qualifier,
    skill:stage?79:62,miss:stage?7:13,team:-1,pi:600,rivals:a.rivals,rain:a.ch===13,length:stage?2200:1580,
    requires:stage?a.ids[0]:null,prize:stage?a.car:null})
  }
 })
 return {palette,trims,classes,slots:[palette.length,4,4,3,4]}
}
