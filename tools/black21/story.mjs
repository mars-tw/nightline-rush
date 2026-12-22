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
 ['消失的車架號碼~The missing chassis','追捕~Pursuit','刻錯日期的拓印~A misdated rubbing','交給許岑~Give it to Cen','讓林曜帶路~Follow Yao','港務印章在左側。~Port seal on the left.','右側有拖車的暗記。~Tow marks on the right.',[0,0,9,0,15,9,11,15,11,15]],
 ['地下王座~Underground crown','車隊戰~Team battle','拆過的發令燈~A tampered start lamp','相信蓮的碼表~Trust Ren’s watch','保住凜的底片~Keep Rin’s film','左道的光慢半拍。~The left lamp lags.','右邊有反光。~A reflection on the right.',[1,1,13,1,13,14,13,1,14,1]],
 ['活到最後~Last one running','生存淘汰~Elimination','沒有車手的號碼布~The driverless entry','救下替補車手~Help the reserve','盯緊幽靈車~Trail the ghost','左邊的維修口。~Service bay on the left.','計時員在右邊。~Timekeeper on the right.',[2,3,4,2,7,4,3,2,4,3]],
 ['禁運物資~Contraband','限時運送~Courier','繼電器的焦痕~Burnt relay contacts','先送冷藏箱~Move the cooler','先送錄音帶~Move the tape','左邊有冰水痕。~Ice trail on the left.','右邊有磁帶。~Tape on the right.',[4,5,10,4,7,16,10,16,5,16]],
 ['兩個人的終點~A finish for two','雙車接力~Relay','同秒出現的兩張收據~Two simultaneous receipts','把鑰匙給 Maya~Keys to Maya','把鑰匙給 Adrian~Keys to Adrian','她在左側交接。~She passed it on the left.','他停在右側。~He stopped on the right.',[6,6,9,7,12,15,6,12,15,17]],
 ['被遺忘的原型車~The forgotten prototype','原型車修復~Restoration','停賽訊號的副軌~A second stop signal','修復原廠電路~Repair factory wiring','保留私接線路~Keep the bypass','原廠線走左邊。~Stock leads go left.','跳線從右側穿過。~Jumper goes right.',[3,7,4,13,10,11,2,4,13,10]],
 ['午夜委託~Midnight dispatch','情報委託~Dispatch','監察席的金屬鑰匙~The steward’s key','將消息放上電台~Broadcast the tip','靜默跟車~Follow in silence','發射站在左側。~Mast on the left.','右邊的影子動了。~A shadow on the right.',[14,11,12,13,9,14,17,11,15,17]],
 ['第十秒~The tenth second','黑峰首領戰~Black Apex','第十秒的原始指令~The original restart order','由 Selena 作證~Selena testifies','請軒割交出金錶~Ask Xuan for the watch','左邊能看見證人席。~Witness box on the left.','腕錶指向右邊。~The watch points right.',[12,13,14,17,15,8,13,17,15,8]]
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
  [0,...tr('上回你跑贏軒割，他在鏡頭前替我澄清。可這本簿子，少了一頁。~Xuan cleared my name after your race. But this logbook is missing a page.')],
  [1,...tr('十年前的事故？紅旗舉起九秒後，計時器又走了。~The crash ten years ago? Nine seconds after the red flag, the clock started again.')],
  [15,...tr('那九秒是我扣住的。你該查的是第十秒，誰叫他們繼續跑。~I held those nine seconds. Find out who told them to race on the tenth.')],
  [0,...tr('八台事故測試車，拆散送往八座車庫。先去基隆找第一副車架。~Eight test cars, scattered across eight garages. Start with the frame in Keelung.')]],
 endings:[
 ['黑峰崩落~Apex falls','你把原始資料交給公開聽證會。贊助人撤資，黑峰解散。~You release the logs at a public hearing. Sponsors leave. Black Apex dissolves.','那天我擅自扣住紅旗的紀錄，也在裡面吧？~You included the delay I ordered, didn’t you?','每一秒都在。今天，許岑揮旗。~Every second. Cen waves the flag today.'],
 ['午夜共犯~Midnight pact','你把原件交給獨立車手保管。黑峰卸下招牌，車隊改由眾人投票決定。~Independent drivers take custody of the originals. The team votes on its future.','新聯盟第一條規矩，誰來寫？~Who writes our first rule?','維修站任何一個人都有權叫停。你也得聽。~Anyone in the pits can call a stop. Even you have to listen.'],
 ['第十秒~Second ten','八台車的時鐘對齊。復賽命令來自贊助方監察長顧衡，他要保住最後十秒的轉播違約金。~All eight clocks agree. Sponsor steward Gu Heng restarted the race to avoid a broadcast penalty.','我的錶證明他用了備用鑰匙。可那九秒的沉默，是我自己選的。~My watch proves he used the spare key. But I chose those nine seconds of silence.','顧衡被停職調查。清晨，許岑把黑金鑰匙還給你。這次，等她說可以再起步。~Gu is suspended. At dawn Cen hands you the black and gold key. This time, wait for her signal.']
 ].map(row=>row.map(tr))}
}
