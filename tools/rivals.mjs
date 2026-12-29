// SPDX-License-Identifier: AGPL-3.0-only
import {design} from '../server/arcade.mjs'

// Positions 0..4 stay compatible with the original five-slot presets.
export function rivals(places,missions,cars,npc){
 const palette=['','fc421e','0bcfb9','377cff','ecf5ff','ffb31d','b64cff','27293a','c5144c','96e531']
 const trims=['f5f9ff','151e32','092552','ffc052','e43448','273248','59eaff','fed15a','ffd9a8','102022']
 const classes=[
  {ch:12,seed:12402,person:1,car:'ace01',name:'Breakwater RS',model:'r01',tier:2,pi:532,stats:[86,92,89,88,94,86],parts:[1,2,1,1,2],
   place:['澎湖・風弦跨海橋','Penghu / Cable Strait'],title:['潮汐刻度','Tide Lines'],rivals:[1,2,4,6,9],
   qualifier:['林曜在橋上畫了兩條線。「過第一座橋塔以前，氮氣不要一次噴光，我就是這樣輸給自己的。」','Yao chalks two lines on the bridge. “Don’t burn all your nitro before the first tower. That’s how I beat myself.”'],
   final:['「出彎的線都教你了，再輸我就沒面子啦。」這次林曜守內線，你得在橋尾之前找到空間超過去。','“I taught you that line. Losing now would be embarrassing.” Yao guards the inside. Get past before the bridge ends.']},
  {ch:13,seed:13807,person:3,car:'ace02',name:'Hinomori 4R',model:'r02',tier:3,pi:703,stats:[86,93,101,106,102,82],parts:[3,1,2,2,3],
   place:['阿里山・雲杉林道','Alishan / Cedar Run'],title:['霧中的節拍','Cadence in Mist'],rivals:[3,5,7,11,0],
   qualifier:['星野凜用反光柱抓反打的拍子。「兩座岩洞中間有連續彎。第一下對了，後面就都對。」','Rin times her countersteer by the reflectors. “Bends between the tunnels. Get the first right and the rest follow.”'],
   final:['雨水從岩壁滲出來。凜的四驅車很早就能加速，第一個彎先把速度壓下來，搶第二個彎的出口。「別濺到我。」','Wet rock. Rin’s all-wheel drive pulls early, so slow for the first bend and win the second exit. “Don’t splash me.”']},
  {ch:14,seed:14422,person:14,car:'ace03',name:'Viper GT-X',model:'r03',tier:4,pi:903,stats:[102,99,96,91,89,106],parts:[7,3,3,2,1],
   place:['台北・午夜環線','Taipei / Midnight Ring'],title:['最後一扇窗','Last Window'],rivals:[14,12,10,8,13],
   qualifier:['Selena 把車隊的遙測資料藏在環線的計時站。「想看，先跑進前三。」跟住前車，上高架之前把位置占好。','Selena hid the team telemetry on the ring. “Top three, and you may see it.” Draft, and move up before the viaduct.'],
   final:['「先衝線的人，開走我親手調的 GT-X。」Selena 看著計時站亮起來。「有錄音，有人證。我方不會反悔。」','“First home keeps the GT-X I tuned.” Selena watches the timing post light up. “It’s on record. We won’t back out.”']}
 ]
 const finals=[['最後一座橋塔','The last tower'],['第二個彎的出口','Out of the second bend'],['她親手調的那台','The one she tuned']]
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
    title:stage?finals[i]:a.title,story:stage?a.final:a.qualifier,
    skill:stage?79:62,miss:stage?7:13,team:-1,pi:600,rivals:a.rivals,rain:a.ch===13,length:stage?2200:1580,
    requires:stage?a.ids[0]:null,prize:stage?a.car:null})
  }
 })
 return {palette,trims,classes,slots:[palette.length,7,7,7,4,7,7],legacySlots:[palette.length,4,4,3,4]}
}
