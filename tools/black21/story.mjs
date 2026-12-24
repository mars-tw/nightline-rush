// SPDX-License-Identifier: AGPL-3.0-only
import {design} from '../../server/arcade.mjs'
import {readFileSync} from 'node:fs'
const tr=t=>{
 const pair=t.split('~')
 if(pair.length!==2||pair.some(x=>!x.trim()))throw Error('Expected two languages: '+t)
 return pair
}
const files = new URL('./dialogue.txt',import.meta.url)
const chapters=[
 ['消失的車架號碼~The missing chassis','追捕~Pursuit','刻錯日期的拓印~A misdated rubbing','交給許岑~Give it to Cen','讓林曜帶路~Follow Yao','左邊，橋墩上有港務的章。~Left. The port seal is on the pier.','右邊，有拖車留下的暗記。~Right. The tow truck left its mark.',[0,0,9,0,15,9,11,15,11,15]],
 ['地下王座~Underground crown','車隊戰~Team battle','拆過的發令燈~A tampered start lamp','相信蓮的碼表~Trust Ren’s watch','保住凜的底片~Keep Rin’s film','左邊，那盞燈慢了半拍。~Left. That lamp lags half a beat.','右邊，有東西在反光。~Right. Something’s catching the light.',[1,1,13,1,13,14,13,1,14,1]],
 ['活到最後~Last one running','生存淘汰~Elimination','沒有車手的號碼布~The driverless entry','救下替補車手~Help the reserve','盯緊幽靈車~Trail the ghost','左邊，有一個維修口。~Left. There’s a service hatch.','右邊，計時員就站在那裡。~Right. That’s where the timekeeper stood.',[2,3,4,2,7,4,3,2,4,3]],
 ['禁運物資~Contraband','限時運送~Courier','繼電器的焦痕~Burnt relay contacts','先送冷藏箱~Move the cooler','先送錄音帶~Move the tape','左邊，路上有融冰的水痕。~Left. There’s a trail of meltwater.','右邊，掉了一截磁帶。~Right. A strip of tape fell here.',[4,5,10,4,7,16,10,16,5,16]],
 ['兩個人的終點~A finish for two','雙車接力~Relay','同秒出現的兩張收據~Two simultaneous receipts','把鑰匙給 Maya~Keys to Maya','把鑰匙給 Adrian~Keys to Adrian','左邊，她當年在這裡交接。~Left. This is where she handed over.','右邊，他把車停在這裡。~Right. This is where he pulled up.',[6,6,9,7,12,15,6,12,15,17]],
 ['被遺忘的原型車~The forgotten prototype','原型車修復~Restoration','停賽訊號的副軌~A second stop signal','修復原廠電路~Repair factory wiring','保留私接線路~Keep the bypass','左邊，原廠線走這一側。~Left. The factory wiring runs here.','右邊，跳線從這一側穿過去。~Right. The jumper wire goes through here.',[3,7,4,13,10,11,2,4,13,10]],
 ['午夜委託~Midnight dispatch','情報委託~Dispatch','監察席的金屬鑰匙~The steward’s key','讓 Dante 上電台爆料~Put Dante on the air','照 Zero 說的，安靜跟車~Tail them quietly, like Zero says','左邊，發射站在這一側。~Left. The transmitter is on this side.','右邊，剛剛有影子動了一下。~Right. A shadow just moved.',[14,11,12,13,9,14,17,11,15,17]],
 ['第十秒~The tenth second','黑峰首領戰~Black Apex','第十秒的原始指令~The original restart order','由 Selena 作證~Selena testifies','請軒割交出金錶~Ask Xuan for the watch','左邊，看得到證人席。~Left. You can see the witness box.','右邊，錶的指針指著這裡。~Right. The watch hand points here.',[12,13,14,17,15,8,13,17,15,8]]
]
const pieces=['車體骨架~Frame','引擎總成~Engine','進氣系統~Intake','變速箱~Transmission','懸吊總成~Suspension','煞車系統~Brakes','輪胎與輪圈~Wheels','空力套件~Aero','燈組與外殼~Body and lamps','電腦、鑰匙與彩繪~ECU, keys and wrap'].map(tr)
const rewards=['追跡凸輪軸~Trace cams','霧港渦輪~Mist turbine','短行程齒組~Short gears','夜櫻熱熔胎~Sakura slicks','雷鳴對向鉗~Thunder calipers','風切避震~Shear dampers','鈦骨分流器~Titan splitter','競技薄殼~Feather shell','赤牛雙瓶~Twin charge','密封汽缸頭~Sealed head','耐寒葉片~Frost impeller','信差長齒比~Courier gears','日蝕雨胎~Eclipse wets','熱交換碟~Thermal rotors','雙速阻尼~Twin dampers','白羽底板~White floor','手敲鋁門~Alloy doors','古典噴嘴~Heritage jets','無聲曲軸~Silent crank','綠焰增壓器~Jade compressor','密碼序列箱~Cipher gearbox','帝冠競技胎~Regent tyres','黑金陶瓷碟~Obsidian discs','王座主動懸吊~Throne springs'].map(tr)
export function campaign(){
 const rows=readFileSync(files,'utf8').trim().split(/\r?\n/).filter(l=>l&&!l.startsWith('#'))
 if(rows.length!==80)throw Error('Missing campaign scene: '+rows.length)
 const acts=chapters.map(([name,mode,proof,a,b,x,y,tracks],ch)=>({name:tr(name),mode:tr(mode),proof:tr(proof),options:[tr(a),tr(b)],leads:[tr(x),tr(y)],tracks,car:'bp0'+(ch+1),actors:[ch*2,ch*2+1]}))
 const stages=rows.map((row,i)=>{
  const ch=Math.floor(i/10),j=i%10
  const [title,...lines]=row.split('|').map(tr)
  if(lines.length!==6)throw Error('Dialogue count '+i)
  return {id:'bp-'+(i+1),ch,j,title,track:acts[ch].tracks[j],lines}
 })
 const parts=rewards.map((name,n)=>({id:'relic'+n,name,level:Math.floor(n/3)*10+[3,7,9][n%3],slot:n%9,mods:[[n%7,9],[(n*3+1)%7,8+n%3],[(n+4)%7,9]]}))
 const shots=acts.map((a,i)=>[0,4,9].map((j,scene)=>design({track:a.tracks[j],length:1400,phase:2+scene,seed:21123+i*13+scene,wet:scene===1,items:false,series:1,...(scene===1?{storm:[0,100,900,180]}:{})})))
 return {acts,stages,parts,pieces,shots,
 prologue:[
  [0,...tr('上次你跑贏軒割，他在鏡頭前還我清白，這個我記著。可是這本簿子，少了一頁。~You beat Xuan, and he cleared my name on camera. I won’t forget that. But this logbook is missing a page.')],
  [1,...tr('三年前那場事故？紅旗舉了九秒，然後計時器自己又走了欸。有夠毛。~The crash three years ago? The red flag was up nine seconds, and then the clock just started again. So creepy.')],
  [15,...tr('那九秒，是我扣住的。你該查的是第十秒。是誰叫他們繼續跑。~I held those nine seconds. What you should look into is the tenth. Who told them to keep racing.')],
  [0,...tr('八台測試車，拆散了藏在八座車庫。先去基隆，把第一副車架給我找回來。~Eight test cars, taken apart and hidden in eight garages. Start in Keelung. Find me the first frame.')]],
 // Spoken in order by Selena, Xuan and Cen. Keep each line in that person's mouth.
 endings:[
 ['黑峰崩落~Apex falls','原始資料全部送進公開聽證會，沒有遮掉一個字。贊助人撤資，黑峰今天解散。~The logs went to a public hearing, nothing redacted. The sponsors are out. Black Apex is dissolved.','我扣住的那九秒，也在裡面。~The nine seconds I held back are in there too.','每一秒都在，我數過了。今天的旗子我來揮。我沒揮，誰都不准動。~Every second. I counted. I’m waving the flag today, and nobody moves until I do.'],
 ['午夜共犯~Midnight pact','原件交給獨立車手輪流保管。黑峰的招牌拆了，車隊以後投票決定，一人一票。~Independent drivers will hold the originals. The Black Apex sign is down. From now on, the team votes.','新聯盟的第一條規矩，誰來寫？~Who writes the first rule?','我寫。維修站裡隨便哪個人喊停，全部都要停。你也一樣。~Me. If anyone in the pits calls stop, everybody stops. That means you too.'],
 ['第十秒~Second ten','八台車的時鐘對上了。下令復賽的是監察長顧衡，為了不賠那十秒的轉播違約金。他已經停職，接受調查。~All eight clocks agree. The steward, Gu Heng, restarted the race to dodge a broadcast penalty. He is suspended.','我的錶證明，他用了備用鑰匙。可是那九秒的沉默，是我自己選的。~My watch proves he used the spare key. But those nine seconds of silence were my own choice.','天亮了。黑金的鑰匙還你，車我檢查過了。這次，等我說可以，你再走。~It’s morning. Here’s the black and gold key. I’ve been over the car. This time, wait until I say go.']
 ].map(row=>row.map(tr))}
}
