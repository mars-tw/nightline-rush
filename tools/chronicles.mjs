// SPDX-License-Identifier: AGPL-3.0-only
// Each row is a playable scene. Track, objective, chapter title, briefing and finish radio.
import {design} from '../server/arcade.mjs'
const scripts=[
[
'0 finish|漏油的千斤頂|Jack stand|許岑把二手車推上頂車機。「先繞港一趟，我得聽聽右前輪。」|Cen lifts your used car. “One run round the port. I need to hear that front wheel.”|她從輪拱取出一截鉛封，上面打著三年前的日期。|She finds a dated seal in the wheel arch. Three years old.',
'9 gate|第二本簿子|Carbon copy|副本上有三排數字。沿著她標出的檢查門跑，找出當年的維修站。|Three columns in her duplicate log point to the service checkpoints. Drive through them.|每一道門的時間都吻合，只有簽名那欄被挖掉。|Every timestamp fits. Only the signature has been cut out.',
'13 clean|沒蓋的章|No clearance|她裝上新煞車，要求你在雨裡少碰護欄。「那晚我根本沒准車子上場。」|Cen tests new brakes in the rain. “I never cleared that car.” Keep it off the rails.|油污底下透出兩個字。停賽。|Under the grease a single order survives. Suspend.',
'0 win|她的名字|Sign here|許岑把正本壓在工具箱下。「贏了我，我就親手把名字補上。」|Cen pins the original beneath her toolbox. “Beat me and I’ll sign it again.”|她在停賽建議上簽名，把筆和車鑰匙一起塞給你。|Cen signs the suspension request and hands you the pen and her keys.'
],
[
'12 boost|後照鏡的標價|For sale|林曜還留著第一台二手車的售價牌。橋塔前亮一下氮氣，看看舊渦輪還撐不撐得住。|Yao kept the price tag from his first car. Try the old turbo with a burst of nitro before the tower.|紙牌背面有一串拆車場的零件編號。|A salvage yard part number sits on the back of the tag.',
'0 speed|轉速表不說謊|Red needle|他拿著那組編號找到一具轉速表。跑過測速線，校對儀表的誤差。|He tracks down a tachometer. Run the speed traps to check how far the needle drifts.|時速過百後，指針始終慢了半拍。|Above a hundred, the needle always lags a beat.',
'1 zone|遲半拍的彎|Half a beat|林曜換上短齒比，在紫色路段用甩尾記住轉速，不再低頭看表。|Yao fits shorter gears. Drift the violet sectors and learn the revs by ear.|拆下來的表殼刻著黑峰試車組的縮寫。|The old dial bears the initials of the Apex test crew.',
'12 win|售價零元|No charge|他把標價牌掛回後照鏡。「最後一座橋塔前別鬆油，我可不讓。」|The tag goes back on the mirror. “Stay on it past the last tower. I won’t lift.”|林曜在標價上畫了個零。「別賣，帶它去下一站。」|Yao crosses out the price. “Don’t sell it. Take it to the next stop.”'
],
[
'1 finish|等了三年|Three winters|神谷蓮每年都來這條山路等一輛沒有出現的車。今晚他讓你先走。|Ren returns each winter to wait for a missing rival. Tonight he waves you through.|終點的木牌背後，還釘著另一人的起跑號碼。|A second start number is pinned behind the finish board.',
'10 gate|空著的起跑格|Empty grid|依那張號碼卡背面的左右記號走。蓮說，他們以前總在霧裡這樣傳話。|Follow the marks on the card. This was how the pair used to signal in fog.|最後一個記號指向救援車道。|The last mark points to the rescue lane.',
'13 podium|讓出一條線|Leave a lane|五名車手在林道排開。蓮退到外側，留出當天沒人肯讓的路。|Five drivers line up among the cedars. Ren leaves the lane no one yielded that day.|收音機傳來老對手的聲音。「今天換我在終點等你。」|His old rival calls. “My turn to wait at the finish.”',
'1 win|晚到的對手|Right on time|蓮裝回當年拆下的尾翼。「你替他把這一場跑完。」|Ren bolts his old wing back on. “Finish his race for him.”|兩人在終點交換安全帽。蓮把車停到你那一側。|They trade helmets at the line. Ren parks his car in your bay.'
],
[
'10 clean|濕掉的秒表|Frozen hands|星野凜把濕透的計時卡攤在暖風口。紙還沒乾，先穩穩跑完雪嶺。|Rin dries a timing card over the heater. Keep the car steady on the snowy pass.|原本黏在一起的兩張紙慢慢分開。|Two sheets peel apart.',
'5 speed|兩種輪胎聲|Second set|兩張卡只差九秒。凜要你通過霧灣的測速線，算出追車的速度。|The slips are nine seconds apart. Rin needs speed readings to reconstruct the pursuit.|後車根本追不上。錄音裡有第三輛車。|The second car was too slow. There was a third car on the tape.',
'13 zone|雪水下坡|Meltwater|凜換上雨胎。沿紫色彎道甩尾，重現錄音裡那聲短促的輪胎尖叫。|Rin fits wet tires. Drift the marked hairpins to recreate the short squeal on the tape.|聲音來自維修車。凜認出父親的喇叭。|It was a service car. Rin recognizes her father’s horn.',
'10 win|報平安|Home safe|凜第一次請父親到場計時。搶在她的四驅車前衝線，替這次重跑留下紀錄。|Her father holds the clock for the first time. Beat her all-wheel-drive car to the line.|卡片背面多了一行字。「兩名車手，平安抵達。」|Her father writes on the back. “Both drivers home safe.”'
],
[
'2 boost|弟弟的起跑燈|Green light|Ethan 在車頂裝了一顆舊燈泡。弟弟當年就是盯著這盞燈贏了他。|Ethan wires a lamp to the roof. His brother beat him off this very light.|燈一亮，他早了兩秒把氮氣用完。|The lamp flashes. Ethan empties the bottle two seconds too early.',
'6 speed|第二口氣|Second wind|他改用兩段增壓。把氮氣分開使用，連續通過港區測速點。|Ethan tries a two-stage boost. Split your nitro across the harbor traps.|第二段速度終於高過弟弟留下的數字。|His second split finally beats his brother’s mark.',
'12 podium|空白的一欄|Missing split|弟弟寄來一張空白成績單，請他這次別只看起跑。你們得從車群追上去。|A blank timing sheet arrives. His brother wants to see a comeback from the back of the pack.|Ethan 在終點等到最後一個人，才把時間填上。|Ethan waits for the last finisher before writing a time.',
'2 win|借來的燈|Borrowed light|弟弟負責熄燈，Ethan 負責守住直線。這次要贏的是整場。|His brother works the lights. Ethan guards the straight. Win the whole race.|他把燈拆給弟弟，車留給你。「下回我從最後起跑。」|His brother gets the lamp. You get the car. “I’ll start last next time.”'
],
[
'3 gate|胡桃木方向盤|Walnut wheel|Sofia 的祖父在方向盤內緣刻了幾道短線。跟著它們穿過白石城的拱門。|Sofia’s grandfather cut notches into a walnut steering wheel. Follow them through the city gates.|第一道刻痕對著他以前的修車廠。|The first notch lines up with his old workshop.',
'4 clean|木頭記得|Muscle memory|方向機有一小段虛位。Sofia 要你用最少的修正跑完松林。|There’s play in the rack. Sofia wants a clean run through the pines with small corrections.|木圈下的鉛筆字寫著一個不曾上場的車號。|A race number never entered is penciled under the rim.',
'5 podium|未出賽的五十號|Number fifty|祖父為照顧家人退出比賽。Sofia 替他拿回五十號，請你陪她跑進前三。|Her grandfather withdrew to care for family. Sofia enters his number fifty and asks you to reach the podium.|她把五十號噴在兩側車門。|She paints fifty on both doors.',
'3 win|最後一道刻痕|One more notch|那把木頭方向盤已經修好。祖父坐在看台第一排，看你們爭奪最後一道彎。|The walnut wheel is restored. Her grandfather takes the front row for your last corner.|祖父在方向盤上多刻了一道，記下你們今天的路線。|He cuts one more notch for the line you shared today.'
],
[
'4 finish|讀取失敗|Read error|Lukas 從手套箱找出一張彎曲的記憶卡。測試車還記得哪一圈？|Lukas finds a bent memory card. Which lap does the test car still remember?|只剩一個檔名，時間剛好在停賽通知之前。|One filename survives, just before the suspension notice.',
'6 gate|備份路徑|Mirror route|他把殘存座標投到閘門上。依序穿越，補回被刪掉的路線。|He maps the surviving coordinates to gates. Cross them to recover the erased route.|備份裡有兩份互相矛盾的煞車報告。|The backup contains two conflicting brake reports.',
'7 speed|校準日|Calibration|Lukas 把感應器換到車外。極光谷的測速器能替這兩份報告作證。|Lukas mounts a sensor outside the car. The valley speed traps can settle the dispute.|原始測試記錄了故障，送審版本卻寫正常。|The original recorded a fault. The submitted copy read clear.',
'4 win|唯讀副本|Read only|Lukas 把原檔鎖進兩台車的行車記錄器。先抵達的人把它交給許岑。|Both recorders carry the original. The first driver home delivers it to Cen.|他把檔案設成唯讀。「這次不會再有人改掉它。」|He seals the copy. “No one gets to change it this time.”'
],
[
'5 gate|少了兩頁|Two pages short|Oliver 的領航筆記被海風吹散，剩下的頁碼正好對應路邊的燈。|The sea wind scattered Oliver’s notes. The surviving page numbers match the roadside lights.|他記起第一個口令是「慢左」。|He remembers the first call. “Slow left.”',
'9 zone|只聽風聲|By ear|車載電台只剩雜音。他改用短促喇叭提示入彎，在標示區留下甩尾痕。|Radio static forces Oliver to signal by horn. Leave drift marks through the marked sectors.|輪胎的兩道黑線接上了斷掉的鉛筆線。|Twin tire marks join the broken pencil line.',
'1 clean|搭檔的筆跡|Other hand|找回的那頁是搭檔寫的。沿著筆記跑，盡量別碰護欄。|His co-driver wrote the loose page. Follow it with as little contact as possible.|紙背寫著「封路，救護車通過」。|A warning on the back reads “Road closed for ambulance.”',
'5 win|兩個人的路書|Two signatures|Oliver 讓搭檔重新坐回副駕。兩人都在等你率先穿過霧線。|Oliver welcomes his co-driver back. Beat both of them through the fog.|他們各簽了半邊封面。新路書放在你剛贏的車裡。|They sign opposite corners of the new book and leave it in your car.'
],
[
'6 boost|遞來的筆|The pen|Maya 的冠軍合約只剩簽名。她用夾子把筆固定在儀表板，說要先試一次全增壓。|Maya clips a pen to the dash. One full boost before she signs the champion’s contract.|回來時筆已斷成兩截，合約仍是空白。|The pen snaps. The contract stays blank.',
'14 speed|附帶條件|Fine print|贊助商只獎勵測速成績。Maya 要知道，車手為此得冒多大的險。|The sponsor pays for speed readings alone. Maya wants to see what it costs a driver.|小字規定，測速前不得因黃旗放慢。|The fine print forbids lifting for yellow flags.',
'2 podium|退出名單|Strike my name|她退出車隊，借了小車廠的底盤。和她一起從車群中搶上頒獎台。|Maya leaves the team and borrows a privateer chassis. Race for a podium beside her.|三間小車廠願意一起分攤賽費。|Three small workshops offer to share the entry fee.',
'6 win|沒有商標的車|Blank panels|Maya 把所有廣告撕掉，只留下九十號。「贏下來，就能決定車門上寫什麼。」|Only a number remains on Maya’s doors. “Win, and you decide what goes on them.”|車門內側寫滿了修車師傅的名字。|Inside the doors she has written every mechanic’s name.'
],
[
'7 podium|空手上台|Empty hands|Adrian 空手走上頒獎台的照片傳遍聯賽。他請你先跑進前三，再解釋原因。|Adrian stood empty-handed on the podium. Reach it and he’ll tell you why.|獎盃底下刻的是一整組救援隊的名字。|The trophy base names an entire rescue crew.',
'4 clean|玻璃櫃|Glass case|車裡放著當年的獎盃。Adrian 請你選平穩的線，別把玻璃震碎。|The old trophy rides in a glass case. Adrian asks for the smoothest line home.|杯底有維修站的領物單，簽收人是 Viktor。|A collection slip underneath bears Viktor’s signature.',
'5 gate|送回原位|Return route|領物單的章戳連成一串站點。跟著路標走，把獎盃送回救援站。|Stamps on the slip trace a route. Take the trophy back through the gates.|救援隊留了一個空位，給那晚帶路的車。|There is an empty bay for the car that led them in.',
'7 win|空位的主人|Lead car|Adrian 開上那台領路車。「如果你能帶我跑完，我就放心交班了。」|Adrian takes the lead car out. “Show me you can bring us home.”|獎盃留在救援站，領路車交給你。|The crew keeps the trophy. You take the lead car.'
],
[
'8 finish|退回的信封|Returned purse|Viktor 把獎金原封退回。跟著他繞過島上的舊維修區，查明收款人。|Viktor returns an unopened prize envelope. Follow him past the island pits to find the payee.|信封上印著一間不存在的測試公司。|The testing firm on the envelope never existed.',
'6 speed|假公司的車隊|Paper fleet|發票上列的測試極速高得離譜。試著在港區測速點重現那晚的車況。|The invoice claims an impossible test speed. Take readings on the harbor straight.|發票記載時間，正好是賽道封閉的時段。|The invoice covers a period when the course was closed.',
'14 podium|金庫的主人|The vault|Viktor 把保險箱鑰匙掛在後視鏡。黑峰的車手要在市區把他攔下。|The vault key swings from his mirror. Apex drivers close in across the city. Reach the podium.|他把原始匯款單鎖進狹長的金屬盒。|He locks the original payment slip in a long tin case.',
'8 win|當面點交|In person|他只信任能超過自己的人。守住最後一段直線，先一步到達交接點。|Viktor trusts only a driver who can pass him. Take the last straight and reach the handoff first.|盒子裡還有一張支票，抬頭已改成事故救援基金。|A replacement check in the case names the rescue fund.'
],
[
'1 drift|白線之外|Outside edge|Reina 回到第一次失控的髮夾彎。讓車尾滑出去，再跟她一起收回來。|Reina returns to the hairpin where she first spun. Swing the tail out and catch it with her.|她記得打滑前一刻，路邊有人舉著黃旗。|She remembers a yellow flag before the spin.',
'13 gate|黃旗的位置|Flag posts|照著她的回憶，穿過林道上的旗站。她要從每個站位確認視線。|Trace the flag posts through the cedars. She wants the sightline from each one.|最後一站被新架的廣告牌擋住了。|The last post was hidden by a new billboard.',
'10 zone|反手救車|Catch the tail|她拆下高尾翼換小翼，在雪嶺的甩尾區教你提早反打。|Reina tries a smaller wing. Catch the tail early in the snow drift zones.|舊廣告牌的安裝單上留著她的隊章。|The installation order carried her own team’s stamp.',
'1 win|看得見的旗|A clear flag|廣告牌拆了。Reina 戴好手套，邀你再跑一次當年的彎。|The billboard comes down. Reina pulls on her gloves for one more run.|她親手把黃旗交還旗手。「這次我看得見你了。」|She hands the flag back. “I can see you now.”'
],
[
'3 boost|圖紙上的火痕|Scorched plans|Dante 帶來一張燒焦的齒輪圖。短暫開氮氣，聽換檔時有沒有異音。|Dante unfolds a scorched gear drawing. Boost briefly and listen through a shift.|焦痕蓋住了控制器的零件號。|The burn obscures the controller part number.',
'11 speed|換錯的盒子|Wrong box|他用備品重裝測試車。通過吊臂下的測速線，讓新舊資料對得起來。|He reinstalls a spare controller. Take speed readings under the cranes to compare both units.|峰值對上了。當晚裝的是另一台車的控制器。|The peaks match. The original controller belonged to another car.',
'12 clean|手寫更換單|In his hand|Dante 承認自己換過盒子。沿著橋面跑一趟乾淨的測試，排除碰撞干擾。|Dante admits he swapped the box. Make a clean bridge run to rule out impact damage.|車子仍然失去一次換檔訊號。他在更換單上簽名。|A shift signal still drops out. He signs the service order.',
'8 win|原件歸位|Restored|原控制器已經裝回車上。Dante 要你先到車庫，親自打開測試記錄。|The correct unit is back in. Beat Dante to the garage and open the log yourself.|圖紙背面有他的自白，旁邊是改良後的接線圖。|His confession and a revised wiring diagram share the back of the plan.'
],
[
'8 finish|無線電靜默|Radio silence|代號 Zero 的領航員摘下耳機。這一圈，他只讓你看尾燈。|The scout called Zero sets his headset down. Follow his taillights for a lap.|他在車窗畫出三道短線，一道長線。|He draws three short marks and one long mark on the glass.',
'5 gate|燈號表|Flash code|短線代表側門，長線代表中門。依霧灣燈號重跑當天的疏散路線。|Short flashes mean side gates, long ones the center. Trace the evacuation route through Mist Bay.|燈號比指揮台的通知早了整整九秒。|The light signal led race control by nine seconds.',
'7 clean|沒有說出口|Unheard|Zero 說頻道當時被占用。保持車身穩定，讓車上的接收機重新掃描。|Zero says the channel was busy. Keep the receiver steady as it scans the valley.|耳機裡重複的是他自己的求救聲。|The headset plays back his own distress call.',
'8 win|把頻道還給我|Clear channel|他接回耳機。「別把我和零號車手搞混。這次換你領航。」|He plugs back in. “I’m the scout, not driver 000. Lead this time.”|衝線後，Zero 親口確認有人延遲轉發了警報。|At the finish Zero confirms that someone delayed the warning.'
],
[
'14 podium|空著的簽名欄|Unsigned|Selena 把那份合約丟到副駕座。擠進前三，才有機會翻到最後一頁。|Selena tosses the contract onto your passenger seat. Reach the podium to read its last page.|她的名字印好了，卻沒簽字。|Her name is printed. The signature is missing.',
'9 gate|副本的去向|Follow the copy|她曾用合約換走備份。沿海岸的交接門，追查檔案最後落在誰手裡。|She once traded a contract for a backup. Follow its handoffs along the coast.|最後一張收據上有許岑的指紋。|Cen’s fingerprint is on the last receipt.',
'11 speed|兩張收據|Twin receipts|Selena 讓兩台車相隔九秒通過吊臂。測速照會把交接過程拍下來。|Selena staggers two cars by nine seconds. Trigger the harbor cameras to reconstruct the drop.|影像證明她把另一份備份送回了車隊。|The images show she returned a second copy to the team.',
'14 win|撕掉的條款|Torn clause|她把封口條款劃掉，留下最後一條。「誰先衝線，誰就把合約公開。」|She crosses out the gag clause. “First across the line publishes the contract.”|Selena 按下傳送。收件匣裡出現一封來自軒割的邀請。|Selena hits send. An invitation from Xuan arrives.'
],
[
'8 gate|金色頭盔|Gold helmet|軒割取出封存十年的頭盔。沿著舊賽道門，回到他第一次接手黑峰的那一晚。|Xuan opens the helmet case after ten years. Follow the old gates back to his first night in charge.|內襯縫著一枚金色腕錶的保養吊牌。|A service tag for a gold watch is sewn inside.',
'1 zone|早了半秒|Half a second|「第三個彎，你還是早踩了半秒。」他在甩尾區亮出當年偷看的遙測曲線。|“Still half a second early at turn three.” He shows the telemetry he secretly watched. Drift the marked bends.|曲線底下有一道紅字，許岑要求立刻停賽。|Beneath the trace is Cen’s order to stop racing.',
'14 podium|九秒的代價|Nine seconds|黑峰幹部堵住環線。軒割把指揮台錄音接進你的車裡，帶著它跑進前三名。|Apex officers close ranks on the ring. Take the race-control recording to the podium.|「那九秒是我扣住的。」錄音裡，軒割命令封存報告。|“I held it for nine seconds.” On tape Xuan orders the report sealed.',
'8 win|零號的證詞|Testimony 000|軒割把腕錶放在起跑線。「我欠她一個公開的答案。贏過我，今晚由你發問。」|Xuan leaves the watch on the grid. “I owe her an answer in public. Beat me and ask it.”|他摘下金盔，對著鏡頭還許岑清白。零號的黑金改裝車留在你的起跑格。|Xuan clears Cen’s name on camera. His black and gold 000 waits on your grid.'
]
]

// Warm paint + second trim, wheel, wing and graphic are independent of the player's upgrades.
// AI parameters: lane, apex bias, look-ahead, drift threshold, brake threshold, nitro window, fuel reserve, primary stat.
const teams=[
 ['複寫的簽名','Carbon signature','PIT 19 Relay','street','ceefe6','12616b',2,1,1,'提早點煞','Early braking','先點煞車再切彎心，出彎才補氮氣。','Brakes early, clips the apex, boosts on exit.',-1.1,1.9,.46,16,10,'exit',22,3],
 ['二手車的主人','Second owner','Sunbreak 86','r01','ff572c','ffecb4',1,3,3,'長甩尾','Long slide','從外側提早起甩，拉長出彎角度。','Starts wide and holds a long slide.',.8,-1.6,.42,3.4,22,'exit',12,4],
 ['晚到的約定','Overdue','Kuro 23 R','gt','362f5f','fcb04a',3,2,2,'晚煞搶彎','Late apex','壓到彎前才收油，走內線搶先反打。','Lifts late and countersteers on the inside.',1.4,2.8,.18,6.2,17,'pass',14,2],
 ['第三輛車','Third car','Mistwalker 42','r02','8acfff','313c87',2,2,3,'雨線抓地','Wet line','雨天避開內線積水，提早回正。','Avoids a wet apex and straightens early.',-1.2,-2.6,.55,14,13,'short',27,3],
 ['第二段加速','Second wind','Titan 08 Force','r03','ed9b28','130f22',3,1,1,'起步突圍','Launch','起跑就用第一段氮氣，長直線再開第二段。','Boosts off the grid and again on long straights.',2.1,.5,.32,12,16,'launch',8,1],
 ['祖父的五十號','Number fifty','Aria 50 Legno','street','b52248','ffe59b',1,1,2,'平順弧線','Smooth arc','走中線，提前收油，少用甩尾。','Centers the car, lifts early and limits slip.',.1,1.2,.58,25,9,'cruise',35,2],
 ['兩份報告','Two reports','Vector 77 Prüfer','gt','d2e62c','232c41',3,2,3,'分段計時','Split time','照固定路段間隔短噴，入彎立刻收油。','Fires measured pulses at fixed distance intervals.',-2.,1.1,.40,11,12,'split',17,0],
 ['風裡的路書','Wind notes','Gale 33 Scout','r02','137d80','effbda',2,1,1,'預讀連彎','Look ahead','看得遠，從第一個彎就替下一彎留位置。','Sets up the next corner before leaving the first.',1.9,-1.35,.71,7.9,14,'exit',31,3],
 ['無字合約','Blank contract','Havoc 90 Pulse','r03','c839ff','032a3e',1,3,2,'尾流追擊','Slipstream','壓低風阻跟車，蓄滿尾流後切出加速。','Follows in the draft, then pulls out to boost.',-.65,1.55,.33,7.1,15,'draft',10,5],
 ['獎盃的去處','Custodian','Crown 28 Beacon','r01','e8eff6','26508b',3,3,1,'後段衝刺','Closer','前半段節省氮氣，把直線留到最後。','Saves the bottle for the last stretch.',-2.7,1.95,.36,9.4,16,'finish',4,0],
 ['原封退回','Return to sender','Regent 05 Vault','gt','802b2b','ffbc49',1,3,1,'高速外拋','Wide sweep','帶著速度走寬弧線，在長直線拉開距離。','Carries wide arcs into long straight runs.',2.7,-1.95,.28,11.6,20,'long',12,0],
 ['黃旗那一側','Yellow flag','Fox 11 Counter','r02','713fdf','66eaff',2,1,3,'短甩反打','Snap drift','彎心前短甩，轉向反打後再踩油門。','Slides briefly and counters before the apex.',-.9,2.45,.35,4.5,19,'snap',16,4],
 ['焦黑的圖紙','Scorched plans','Ifrit 66 Switch','r03','fc284d','262634',3,2,2,'換檔補壓','Shift boost','換檔後立刻補氮氣，減少動力空檔。','Adds boost as the next gear engages.',-1.75,.7,.24,7.6,14,'shift',9,1],
 ['消失的九秒','Missing seconds','Null 13 Echo','r01','c6cdde','293348',3,2,1,'無聲換線','Late switch','入彎守外側，接近出口才突然換線。','Stays outside before a late change of line.',.7,-1.8,.30,5.5,20,'switch',18,2],
 ['合約的背面','Other side','Serpent 07 Ink','gt','163a35','c7ff69',2,3,3,'守住內線','Inside guard','後車靠近就守彎心，直線才讓出空間。','Defends the inside under pressure.',1.05,2.95,.38,9.1,17,'guard',21,3],
 ['零號的證詞','Testimony 000','X-00 AUREUS','apex','161a24','ffc45d',1,3,2,'交替攻勢','Alternating attack','長彎持續甩尾，短彎壓內線，最後一段全力衝刺。','Slides through sweepers, cuts short turns, attacks late.',.15,2.25,.50,4.1,19,'emperor',7,5]
]
const pad=n=>String(n).padStart(2,'0')
export function chronicles(cars,npc,missions){
 const roster=teams.map((row,person)=>{
  const [z,e,name,body,color,accent,wheel,wing,stripe,sz,se,tz,te,line,apex,read,slide,brake,burst,reserve,favored]=row
  const key='legend'+pad(person),code=person===15?'000':pad(npc[person].number)
  const ids=scripts[person].map((_,j)=>'d'+pad(person)+(j+1))
  const act=Math.floor(person/4),base=person===15?978:({'r01':738,'r02':772,'street':702,'gt':858,'r03':896}[body])+person*3
  const target=[86,88,89,88,86,89].map((v,i)=>v+((person*7+i*5)%8)+(i===favored?9:0)+act)
  const kit=[0,wheel,wing,2,stripe]
  // Grip builds get their floor first. Power builds get an early wing.
  // Drift builds test a different wheel and rear balance before the final spec.
  const path=favored===4?[[0,1+wheel%3,0,0,1],[0,wheel,wing===1?2:1,0,2]]:
   favored===3||favored===2?[[0,0,0,1,1],[0,wheel,0,2,2]]:
   [[0,0,wing===1?2:1,0,1],[0,wheel,wing,1,3]]
  const forms=[[0,0,0,0,0],...path,kit].map((parts,j)=>({
   kit:parts,pi:Math.round(base*[.54,.69,.85,1][j]),stats:target.map((v,i)=>v-(3-j)*(i===favored?5:3)),
   skill:Math.min(97,52+act*4+j*10+(person===15?5:0)),miss:[14,10,6,3][j]
  }))
  const tactic={line,apex,read,slide:slide/1000,brake:brake/1000,burst,reserve,favored}
  const badge=npc[person].alias
  npc[person].career={key,forms,tactic,code}
  cars[key]={id:key,name,body,color,accent,model:36+person,tier:base>=820?4:3,source:'legend',owner:person,kit,number:npc[person].number,mark:badge,pi:base,stats:target}
  scripts[person].forEach((data,j)=>{
   const [spec,zh,en,hz,he,rz,re]=data.split('|')
   const [which,goal]=spec.split(' '),ch=+which
   const seed=ch>=9?[3702,7408,9690,12402,13807,14422][ch-9]:1013+person*31+j*47
   const length=[1280,1580,1820,2080][j]+(person%4)*56
   const idsInGrid=j===3?[person]:[person,...Array.from({length:j===1?2:4},(_,i)=>(person+(i+1)*3)%16)]
   const m={id:ids[j],person,kind:'chronicle',ch,seed,stage:j,title:[zh,en],story:[hz,he],radio:[rz,re],
    goal,pi:forms[j].pi,skill:forms[j].skill-8,miss:forms[j].miss+3,rivals:idsInGrid,rain:[5,10,13].includes(ch),team:-1,
    length,prize:j===3?key:null,bonus:[1100,1550,2150,3900][j],requires:j?ids[j-1]:null}
   if(['gate','speed','zone'].includes(goal)){
    const zones=design({track:ch,length,seed}).bends.filter(b=>Math.abs(b[3])>.45&&b[0]+b[1]<length-15).map(([start,n])=>[start+7,start+n-7])
    const points=[270,484,738,986,1210,1450,1660].filter(x=>x<length-35)
    const lanes=[-3,0,3,0,3,-3,0]
    const marks=goal==='zone'?zones:points.map((x,i)=>[x,goal==='gate'?lanes[(person+j+i)%lanes.length]:0])
    m.challenge={goal,marks,radius:2.9,speed:145+5*act+5*j,target:goal==='zone'?90+j*30:2+(j===2?1:0),place:0}
   }
   missions.push(m)
  })
  return {act,person,key,code,title:[z,e],style:[sz,se],tip:[tz,te],ids,need:[0,2,5,8][act]}
 })
 return {roster,acts:[['起跑線的目擊者','Witnesses'],['維修站的證物','Workshop files'],['合約裡的名字','Signatories'],['黑峰的證詞','Testimony']]}
}
