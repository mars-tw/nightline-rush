// The tour has a fixed seed per location. The route shown on the event card is the route raced.
import {design} from '../server/arcade.mjs'
export function tourData(places,missions){
 const districts=[
  {place:['蘇花海崖','Suhua Cliffs'],tag:'COAST',color:'35edd8',car:'r01',seed:3702,pi:260,skill:41,boss:1,
   intro:['許岑從舊車上拆下一台錄音機，裡面有三段雜音。第一段混著海浪，還有起跑的蜂鳴聲。「收音機沒壞，是有人錄的。」','Cen pulls an old recorder out of the car, with three noisy tapes. The first has waves on it, and a starting buzzer. “Somebody recorded this.”'],
   payoff:['林曜把潮汐號的鑰匙拋給你。「借你……好啦，送你啦。」第一段錄音放慢之後，聽得到有人在報合歡山的彎道編號。','Yao tosses you the Tidebreak keys. “You can borrow it... fine, keep it.” Slowed down, the first tape has someone reading out a corner number on Hehuan.'],
   gates:[245,485,680,916,1135,1400,1610,1850],lanes:[-3.25,3.25,0,-3.25,3.25,-3.25,0,3.25],
   stages:[
    ['海岸校準','Calibration','許岑在車道上裝了感應器。車身中間穿過發光的門，替她找回第一個時間戳。','Drive the middle of your car through each lit gate to recover the first timestamp.','gate',2,1220],
    ['林曜的備份','Yao’s copy','林曜說錄音開始得太晚，前面一定還有。「那條線我記得啦，靠海那一側，超刺激。」照他的路線，穿過海崖的門。','The tape starts too late, says Yao. There must be more. “I remember that line. Right next to the sea. Terrifying.” Follow his route through the cliff gates.','gate',4,1510],
    ['潮汐表','Tide table','維修站的相機要夠快才會拍。許岑說：「開太慢，它以為你來買菜。」把氮氣留到測速線前，拍下海面倒影裡的號碼。','The pit camera only fires if you’re quick. “Too slow and it thinks you’re out shopping,” says Cen. Save nitro for the traps and catch the numbers reflected in the sea.','speed',3,1530,175],
    ['末班渡輪','Last ferry','林曜帶著另外四台車先走了。「渡輪不等人，我也不等喔！」開船前追上他，沿路的門也別漏太多。','Yao has set off with four other cars. “The ferry won’t wait and neither will I!” Catch him before it sails, and don’t miss too many gates on the way.','gate',5,1940,0,3]]},
  {place:['合歡雪嶺','Hehuan Pass'],tag:'RIDGE',color:'a5bcff',car:'r02',seed:7408,pi:390,skill:57,boss:3,
   intro:['第二段錄音有兩種輪胎聲。星野凜翻開當年的路書。「那晚有兩台車，一前一後過彎。不是回音。」','There are two sets of tyres on the second tape. Rin opens her old pace notes. “Two cars that night, one behind the other. It’s not an echo.”'],
   payoff:['星野凜把雪隼交給你。「它怕吵，你安靜一點。」兩台車的無線電裡，都錄到同一聲貨櫃吊臂的警示音。','Rin hands you the Snowfinch. “It doesn’t like noise. Be quiet around it.” Both radios caught the same alarm from a container crane.'],
   gates:[236,473,704,928,1166,1388,1644,1870],lanes:[0,-3.25,3.25,0,-3.25,3.25,0,-3.25],
   stages:[
    ['第一道雪痕','First tracks','在紫色路段裡，一邊轉向一邊按住煞車。聽到輪胎叫了，方向放鬆一點，讓車尾順著彎滑出去。','Inside the violet zones, steer and hold the brake. When the tyres squeal, ease off the steering and let the tail follow the bend.','zone',120,1290],
    ['回音谷','Echo run','星野凜在彎心留了記號。「紫色區段裡面的甩尾才算。外面甩得再帥，我都當沒聽到。」','Rin has marked the apexes. “Only drifting inside the violet zones counts. Look as cool as you like outside them. I didn’t hear it.”','zone',280,1600],
    ['失焦的鏡頭','Out of focus','雪水糊住了攝影機。穿過亮起的感應門，替許岑把另一台車的畫面對上。擦鏡頭，她說要另外算錢。','Meltwater has blurred the camera. Cross the lit gates so Cen can sync the other car’s footage. Cleaning the lens, she says, is extra.','gate',4,1700],
    ['雙車交會','Two cars','跟星野凜一起進彎，讓兩台車的輪胎聲疊在一起，像錄音裡那樣。出彎再用氮氣守住前三。「不要搶拍。」','Go into the bends with Rin so your tyres overlap like on the tape. Boost out to hold the top three. “Don’t rush the beat.”','zone',480,2070,0,3]]},
  {place:['高雄南港區','Kaohsiung Docks'],tag:'DOCKS',color:'ff9258',car:'r03',seed:9690,pi:510,skill:68,boss:15,
   intro:['許岑查到了，警示音來自第七座吊臂。軒割傳來一張舊賽程表，最後一欄被人塗黑。他沒有附說明。','Cen has traced the alarm to crane seven. Xuan sends an old race schedule with the last column blacked out. He doesn’t explain.'],
   payoff:['最後一段錄音裡，軒割喊的是「停止計時」。許岑把三段原檔交給裁判，替當年被取消成績的車手申請複查。碼頭廠車的鑰匙，現在是你的。','On the last tape Xuan is shouting to stop the clock. Cen sends all three originals to the stewards to reopen the cancelled result. The dock racer is yours.'],
   gates:[271,468,723,970,1210,1495,1715,1980],lanes:[3.25,0,-3.25,3.25,-3.25,0,3.25,-3.25],
   stages:[
    ['七號吊臂','Crane seven','把舊雷達叫醒。每過一道橘色測速線，它只記你那一瞬間的車速，前面開多快都不算。','Wake up the old radar. Each orange line reads your speed only at the moment you cross. However fast you were before doesn’t count.','speed',3,1390,190],
    ['港口夜班','Night shift','夜班的技師大哥記得，隔幾個貨櫃就有一道門。「少年仔，跟著亮的走，免驚。」走對車道，找回被塗掉的車號。','The night mechanic remembers a gate every few containers. “Follow the lit ones, kid. Nothing to be scared of.” Take the right lanes and recover the blacked-out number.','gate',5,1820],
    ['最後通話','Last call','軒割在出彎的地方等你的訊號。先甩尾蓄氮氣，車身打直了再噴，衝過測速線。「我會看著。」','Xuan is waiting past the exit for your signal. Drift to charge nitro, then boost through the traps once the car is straight. “I will be watching.”','speed',4,1830,215],
    ['停錶之前','Stop the clock','六台車重新排上起跑線。跟緊軒割，在計時中斷之前，把最後幾組讀數送回維修區。許岑說她不敢看，結果一直在看。','Six cars line up again. Stay with Xuan and get the last readings back to the pits before the clock cuts out. Cen says she can’t watch. She hasn’t looked away.','speed',5,2150,225,2]]}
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

