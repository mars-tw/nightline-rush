// The tour has a fixed seed per location. The route shown on the event card is the route raced.
import {design} from '../server/arcade.mjs'
export function tourData(places,missions){
 const districts=[
  {place:['蘇花海崖','Suhua Cliffs'],tag:'COAST',color:'35edd8',car:'r01',seed:3702,pi:260,skill:41,boss:1,
   intro:['許岑從舊車拆下一台錄音機。裡面只有三段雜音，第一段混著海浪和起跑的蜂鳴聲。','Cen finds an old recorder in the car. Three damaged tapes remain. Surf and a starting buzzer bleed through the first.'],
   payoff:['林曜交出潮汐號的鑰匙。把第一段錄音放慢，能聽見有人報出合歡山的彎道編號。','Yao hands over the Tidebreak keys. Slowed down, the tape reveals a corner number on Hehuan.'],
   gates:[245,485,680,916,1135,1400,1610,1850],lanes:[-3.25,3.25,0,-3.25,3.25,-3.25,0,3.25],
   stages:[
    ['海岸校準','Calibration','許岑在兩個車道上架了感應器。讓車身中心穿過發光的門，替她找回第一個時間戳。','Cross the lit lane with the center of your car to recover the first timestamp.','gate',2,1220],
    ['林曜的備份','Yao’s copy','林曜說錄音開始得太晚。從外線接近海崖，循著門柱的方位重走他的路線。','Yao thinks the tape starts late. Follow his line through the coastal gates.','gate',4,1510],
    ['潮汐表','Tide table','維修站的相機靠車速觸發。把氮氣留到測速線前，拍下海面倒影裡的號碼。','Save nitro for the speed traps and photograph the numbers reflected in the sea.','speed',3,1530,175],
    ['末班渡輪','Last ferry','林曜帶著另外四位車手出發了。在渡輪離港前跟上他，別漏掉太多道門。','Keep up with Yao and four other drivers before the ferry departs. Do not skip the gates.','gate',5,1940,0,3]]},
  {place:['合歡雪嶺','Hehuan Pass'],tag:'RIDGE',color:'a5bcff',car:'r02',seed:7408,pi:390,skill:57,boss:3,
   intro:['第二段錄音有兩種輪胎聲。星野凜拿出當年的路書，指出那晚有兩台車先後過彎。','The second tape holds two tire sounds. Rin’s notes place a second car in the pass.'],
   payoff:['星野凜讓你接手雪隼。兩台車的無線電裡都有同一聲貨櫃吊臂的警示音。','Rin gives you the Snowfinch. Both radios picked up the same container crane alarm.'],
   gates:[236,473,704,928,1166,1388,1644,1870],lanes:[0,-3.25,3.25,0,-3.25,3.25,0,-3.25],
   stages:[
    ['第一道雪痕','First tracks','在紫色路段內帶方向踩煞車。聽到輪胎尖叫後，放鬆轉向，讓車尾順著彎道滑出去。','Steer and hold the brake inside the violet zones. Ease off the stick as the rear slides.','zone',120,1290],
    ['回音谷','Echo run','星野凜在兩處彎心留下記號。只計算紫色區段內的有效甩尾距離。','Rin marked the apexes. Only controlled drifting inside violet zones counts.','zone',280,1600],
    ['失焦的鏡頭','Out of focus','雪水遮住了攝影機。穿過亮起的感應門，替許岑同步另一台車的畫面。','Meltwater blinded the camera. Cross the lit gates to sync the second car’s footage.','gate',4,1700],
    ['雙車交會','Two cars','和星野凜一起入彎，重現錄音裡重疊的輪胎聲。出彎再用氮氣守住名次。','Slide alongside Rin to match the overlapping tire noise. Boost out to defend your position.','zone',480,2070,0,3]]},
  {place:['高雄南港區','Kaohsiung Docks'],tag:'DOCKS',color:'ff9258',car:'r03',seed:9690,pi:510,skill:68,boss:15,
   intro:['許岑查出警示音來自第七座吊臂。軒割傳來一張舊賽程表，最後一欄被人塗掉了。','Cen traces the alarm to crane seven. Xuan sends a race schedule with the last column blacked out.'],
   payoff:['最後一段錄音裡，軒割喊的是「停止計時」。許岑把三段原檔交給裁判，替當年被取消成績的車手申請複查。你拿到了碼頭廠車的鑰匙。','Xuan was calling for the clock to stop. Cen sends all three tapes to the stewards for a review of the lost result. The dock racer is yours.'],
   gates:[271,468,723,970,1210,1495,1715,1980],lanes:[3.25,0,-3.25,3.25,-3.25,0,3.25,-3.25],
   stages:[
    ['七號吊臂','Crane seven','啟動舊雷達。每次跨過橘色測速線，系統只記錄當下的車速。','Wake up the old radar. Each orange line samples your speed once, right as you cross it.','speed',3,1390,190],
    ['港口夜班','Night shift','當班技師記得每隔幾個貨櫃就有一道門。穿過正確車道，找回被塗掉的車號。','Follow the shift mechanic’s gates to identify the missing car number.','gate',5,1820],
    ['最後通話','Last call','軒割在出彎處等你的訊號。先甩尾蓄力，拉直車身後再按氮氣衝過測速線。','Xuan is waiting for a signal. Charge a drift and add nitro once the car straightens.','speed',4,1830,215],
    ['停錶之前','Stop the clock','六台車重新排上起跑線。跟緊軒割，趕在計時中斷前把最後幾組讀數送回維修區。','Six cars return to the grid. Chase Xuan and transmit the final speed readings before the clock stops.','speed',5,2150,225,2]]}
 ]
 return districts.map((d,i)=>{
  const ch=places.length;places.push(d.place)
  const route=design({length:2300,seed:d.seed,track:ch})
  const ids=d.stages.map((_,j)=>'tour'+(i+1)+(j+1))
  const zoneList=route.bends.filter(b=>Math.abs(b[3])>.5).map(([s,n])=>[s+12,s+n-10])
  d.stages.forEach(([z,e,story,en,goal,target,length,speed=0,place=0],stage)=>{
   const requires=stage===0?(i?['tour'+i+'4']:[]):stage<3?[ids[0]]:[ids[1],ids[2]]
   const marks=goal==='zone'?zoneList.filter(([a,b])=>b<=length-26):d.gates.map((at,k)=>[at,goal==='gate'?d.lanes[k]:0]).filter(([at])=>at<length-33)
   const rivals=[d.boss,...[1,2,3,4,5,6,7,9].filter(n=>n!==d.boss).slice(i,i+4)]
   const challenge={goal,target,marks,speed,place,radius:2.7}
   missions.push({id:ids[stage],kind:'tour',ch,stage,title:[z,e],story:[story,en],goal,challenge,requires,rivals,team:-1,seed:d.seed,
    skill:d.skill+stage*2,pi:d.pi+stage*20,miss:14-3*i,rain:i===1,length,district:i,
    prize:stage===3?d.car:'',bonus:[1200,2000,2000,3500][stage],slot:i*3+stage%3})
  })
  const {place,tag,color,car,seed,intro,payoff}=d
  return {place,tag,color,car,seed,intro,payoff,ids,ch,bends:route.bends}
 })
}

