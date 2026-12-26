// SPDX-License-Identifier: AGPL-3.0-only
// Each entry points at a dedicated 3 × 2 print sheet. The last two liveries
// belong to the visiting drivers only and never dilute the collection pool.
const roster = [
 ['葉丹','Dan Yeh','焰隼','Fire Kestrel','ff5939','speed',
  '聽到我的排氣聲？那就得趕快換檔了。','Hear my exhaust? Better shift.',
  '你在我換檔的空檔鑽過去，真敢。','You passed me between shifts. Brave.',
  '剛才那聲回火，連我自己都嚇了一跳。','That backfire even made me jump.'],
 ['阿洛','Alo','潛流','Riptide','26efdf','rain',
  '水花會蓋住煞車點，盯著路邊的燈。','Follow the lamps if spray hides the braking point.',
  '我還在找路邊那盞燈，你就出彎了。','I was still looking for the lamp when you pulled away.',
  '這段路我夜班下工天天跑。換條路再比？','I drive this way home every night. Try another road?'],
 ['賀苒','Ran Ho','蘭刃','Orchid Blade','cbfa60','brake',
  '我把煞車點往後挪了兩步。陪我試試？','I moved my brake marker back two steps. Race me?',
  '晚那兩步，剛好把內線讓給你了。','Those two steps cost me the inside line.',
  '明天再往後挪一步好了。','One more step back tomorrow.'],
 ['柯艾','Kai Cole','黃斑','Sun Jaguar','ffb937','nitro',
  '前半段我會安靜一點。猜猜氮氣留在哪用？','A quiet start. Guess where I’ll use the boost.',
  '糟了，氮氣還剩半瓶就到終點了。','Half a bottle left at the line. Oops.',
  '有沒有看到？出彎才開氮氣。','See that? Boost on the way out.'],
 ['白澪','Mio Bai','霜爪','Snow Claw','6cf0ff','grip',
  '方向盤握輕一點，輪胎一滑就知道。','Light hands. You’ll feel the tyres slip.',
  '你出彎的車尾比我穩。胎壓打多少？','Steadier exit than mine. What pressures do you run?',
  '剛剛滑了一下，還好救回來了。','Had to catch a little slide there.'],
 ['岳峻','Jun Yue','赤角','Red Horn','fd7749','drift',
  '這排胎是我自己換的，磨光也甘願。','Fitted these tyres myself. Time to wear them out.',
  '光顧著甩尾，讓你搶走一個車身。','One slide too many. You got a car length on me.',
  '你聞，這就是新輪胎的味道。','Smell that? Brand-new rubber.'],
 ['夏羽','Yu Hsia','振翅','Hummingbird','48fac6','line',
  '我妹在終點拍照，記得靠近一點！','My sister’s taking photos at the line. Stay close!',
  '合照裡只剩我的車頭啦！','Only my bonnet made the photo!',
  '照片我傳你。下次換你在前面。','I’ll send the photo. You take the lead next time.'],
 ['瀨川律','Ritsu','暮鴉','Dusk Raven','ffc777','block',
  '內線留了一點空位，你敢進來嗎？','Left you a gap inside. Going to take it?',
  '居然繞外線。這一圈我想再看一次。','Round the outside! I need to see that again.',
  '空位是我故意留的。再來？','That gap was bait. Again?'],
 ['安海晴','Haru An','浮光','Sea Glow','ff8bcf','rain',
  '我把儀表調暗了，這樣比較看得清楚路。','Dimmed the dash. Easier to read the road.',
  '被你超過的時候，剛好看見整片車貼。','Got a good look at your paint as you passed.',
  '待會兒一起繞回去看夜景吧。','Let’s drive back for the view.'],
 ['尼可','Nico','琥珀翼','Amber Wing','ffab53','speed',
  '我才剛換完齒比。直線上陪我拉一趟。','New gear ratios. Let’s try the straight.',
  '最高檔拉不完，得回去換短一點。','Didn’t top out. I’ll shorten that last gear.',
  '剛好在終點碰到紅線，漂亮！','Hit the redline right at the flag. Perfect!'],
 ['雷茵','Raine','雷狼','Storm Wolf','ba9dff','nitro',
  '我倒數到三。你先別偷踩喔。','On three. No jumping the start.',
  '原來你留了一手，最後才加速。','You saved that burst for the very end.',
  '這趟起跑很順，連我都意外。','Surprised myself with that launch.'],
 ['池叔','Uncle Chi','游金','Gilt Koi','66e8a8','line',
  '車修了二十年，還是起跑前最緊張。','Twenty years in the shop. Still get the jitters.',
  '這手我得學。收工來車廠喝茶？','Teach me that move over tea at the shop?',
  '跑得開心就好。走，吃碗麵。','That was fun. Let’s get noodles.']
]
const prints=[['候場','Staging'],['收旗','Flag Drop'],['逆風','Headwind'],['圖騰','Crest'],['戰盔','Visor'],['整車痛繪','Full Wrap']]
const goals = [
 ['weekly',[1,2,4,7,12,18],'每週賽累計過關 %d 場','Clear %d weekly races'],
 ['drift',[300,1200,4000,9000,18000],'累計甩尾 %d 公尺','Drift %d m in all'],
 ['chapter',[1,2,4,6,8],'主線過完第 %d 章','Clear chapter %d'],
 ['trust',[5,20,40,60],'對手信任達 %d 點','Reach %d trust'],
 ['streak',[2,3,4,6],'連勝 %d 場','Win %d in a row']
]
export function paddock(weeks,missions,decals,pool) {
 const drivers=roster.map(([zh,en,sign,alias,color,style,z0,e0,z1,e1,z2,e2],index)=>{
  const sheet=index+1,car=weeks[index].fleet[1]
  return {name:[zh,en],sign:[sign,alias],sheet,car,color,style,before:[z0,e0],beaten:[z1,e1],ahead:[z2,e2],
   kit:[0,1+index%6,1+(index+2)%6,1+(index+4)%6,0,1+(index+3)%6,1+(index+1)%6]}
 })
 const tasks=goals.flatMap(([kind,levels,z,e])=>levels.map(target=>({kind,target,label:[z,kind==='weekly'&&target===1?'Clear 1 weekly race':e].map(t=>t.replace('%d',target))})))
 let at=0
 for(const driver of drivers.slice(0,10)){
  const {sheet,color,sign}=driver
  for(const [tile,labels] of prints.entries()){
   const id='d'+(72+(sheet-1)*6+tile+1)
   const name=sign.map((s,j)=>s+(j?' ':'・')+labels[j])
   const task=tile===0||tile===3||(tile===2&&sheet%2===0&&sheet<10)
   const rarity=tile===5?3:tile===4?2:1
   const d={name,color,sheet,tile,theme:11+sheet,shape:tile,stat:(sheet-1+tile)%6,via:task?'task':'gacha',rarity,
    pct:task ? .011 : [0,.010,.014,.020][rarity]}
   if(task)d.task=tasks[at++]
   else pool[['','rare','epic','legendary'][rarity]].push(id)
   if(tile===5){d.fullWrap=true;d.adTier=true}
   decals[id]=d
  }
 }
 if(at!==tasks.length)throw Error('Mismatch in print tasks')
 // Each week features eight opponents. The final round belongs to the weekly headliner.
 for(const m of missions.filter(v=>v.kind==='event')){
  m.guest=(m.week+6-m.stage)%12
  m.weather=1+(m.week+m.stage-1)%3
  m.rain=m.weather===1
 }
 return drivers
}
