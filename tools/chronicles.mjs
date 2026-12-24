// SPDX-License-Identifier: AGPL-3.0-only
// Each row is a playable scene. Track, objective, chapter title, briefing and finish radio.
import {design} from '../server/arcade.mjs'
const scripts=[
[
'0 finish|漏油的千斤頂|Jack stand|許岑把耳朵貼在輪拱上。「右前輪在講話，我聽不太清楚。你繞港開一趟，讓它講大聲一點。」|Cen presses her ear to the wheel arch. “The front right’s trying to tell me something. Take it round the port so it speaks up.”|她從輪拱裡夾出一截鉛封，上面打著三年前的日期。「難怪一直叫，卡了三年欸。」|She picks a lead seal out of the arch, dated three years ago. “No wonder it’s been complaining. Three years of that.”',
'9 gate|第二本簿子|Carbon copy|複寫本上有三排數字，是當年維修站的位置。「跟著發光的門，一站一站給我對。漏一站，我會知道。」|The carbon copy lists the old service stops. “Check them gate by gate. Skip one and I’ll know.”|每一站的時間都對，只有簽名那欄被人挖掉。許岑把那個洞拿去對著光。「挖得還真整齊。」|Every time matches. Only the signature has been cut out. Cen holds the hole up to the light. “Neat work.”',
'13 clean|沒蓋的章|No clearance|許岑換好新煞車，要你在雨裡開，少碰護欄。「那晚我根本沒有准車子上場。這句話，我講了三年。」|Cen fits new brakes and sends you out in the rain. Stay off the rails. “I never cleared that car. I’ve been saying so for three years.”|油污底下透出兩個字：停賽。她拿抹布慢慢擦，擦到每一筆都看得清楚。|Two words show through the grease. Stop racing. She wipes it slowly until every stroke is clear.',
'0 win|她的名字|Sign here|許岑把正本壓在工具箱下面。「贏我，我就親手把名字簽回去。不准放水，我聽得出來。」|Cen has the original pinned under her toolbox. “Beat me and I’ll sign my name again. Don’t go easy. I’ll hear it.”|她在停賽建議上簽下名字，手一點都沒抖，然後把筆和車鑰匙一起塞給你。「拿去。工錢免。」|She signs, hand perfectly steady, then gives you the pen and her keys. “Take them. No charge.”'
],
[
'12 boost|後照鏡的標價|For sale|林曜那台二手車的後照鏡上，還掛著售價牌。「不是忘記拿，是捨不得啦。」橋塔前噴一次氮氣，看舊渦輪還行不行。|Yao’s used car still wears its price tag. “I’m sentimental.” Boost before the tower and see if the old turbo has it.|牌子背面有一串編號，是拆車場的。「所以我買到拼裝車？傻眼。可是更愛它了。」|There’s a salvage yard number on the back. “So I bought a car made of other cars? Unbelievable. I love it even more.”',
'0 speed|轉速表不說謊|Red needle|他照著編號找到一顆轉速表，裝上去，指針自己在跳舞。「它是在哈囉？」跑過測速線，幫他抓差多少。|He finds a rev counter with that number. The needle dances by itself. “Is it saying hi?” Run the traps and check it.|時速過一百，指針永遠慢半拍。林曜說這跟他一樣，反應慢，但是很老實。|Above a hundred the needle is always half a beat late. Just like me, says Yao. Slow, but honest.',
'1 zone|遲半拍的彎|Half a beat|林曜換上短齒比，決定不看表了。在紫色路段甩尾，用耳朵記轉速。「凜教我的，學費一杯奶茶。」|Yao gives up on the dial. Drift the violet sectors and learn the revs by ear. “Rin taught me, for one bubble tea.”|表殼內側刻著黑峰試車組的縮寫。林曜難得安靜了三秒。「……這台車，以前到底去過哪裡？」|Inside the dial are the Apex test crew’s initials. Yao is quiet for three seconds. “...Where has this car been?”',
'12 win|售價零元|No charge|標價牌掛回後照鏡，林曜發動車子。「今天不鬧。最後一座橋塔前不要鬆油，我不會讓喔。」|The tag goes back on the mirror and Yao starts up. “No jokes today. Stay on it past the last tower. I’m not letting you by.”|林曜在標價上畫了一個零，把鑰匙丟給你。「不賣了啦。你帶它去下一站，它很會認路。」|Yao writes a zero on the tag and throws you the keys. “Not for sale. Take it to the next stop. It knows the way.”'
],
[
'1 finish|等了三年|Three winters|每年冬天，神谷蓮都來這條山路，等一輛沒有來的車。今晚他側身讓開。「請先走。我再等一會兒。」|Every winter Ren comes to this road to wait for a car that never arrives. Tonight he steps aside. “Please, go ahead. I will wait a little longer.”|終點的木牌後面，釘著另一個人的起跑號碼。釘子每年都換新的。|Pinned behind the finish board is another man’s start number. The nails are new every year.',
'10 gate|空著的起跑格|Empty grid|號碼卡背面畫著左右記號。「起霧的時候，我們都這樣傳話。」照著記號，一道一道穿過去。|Left and right marks are drawn on the back of the card. “In fog, this was how we talked.” Follow them, gate by gate.|最後一個記號指向救援車道。神谷蓮把車停下，朝那個方向點了點頭。|The last mark points to the rescue lane. Ren stops his car and bows in that direction.',
'13 podium|讓出一條線|Leave a lane|五台車在林道排開，神谷蓮退到外側。「那天沒有人肯讓路。今天，我先讓。」跟上來，跑進前三。|Five cars line up. Ren takes the outside. “That day no one gave way. Today I will.” Finish top three.|無線電傳來老對手的聲音。「喂，今天換我在終點等你。」神谷蓮按了三次，才按到回話鍵。|His old rival’s voice. “Hey. My turn to wait at the finish.” It takes Ren three tries to find the reply button.',
'1 win|晚到的對手|Right on time|神谷蓮把當年拆下的尾翼裝回去，螺絲一顆一顆鎖好。「他來了。請您替他，把那場跑完。」|Ren refits the wing he took off back then, one bolt at a time. “He is here. Please finish that race on his behalf.”|兩人在終點交換安全帽，都說對方的比較重。神谷蓮把車停進你的車位。「以後，請多指教。」|They swap helmets, each saying the other’s is heavier. Ren parks in your bay. “I am in your care.”'
],
[
'10 clean|濕掉的碼表|Frozen hands|星野凜把濕透的計時卡攤在暖風口。「還沒乾，不要晃。」穩穩開過雪嶺，少碰護欄，讓她把字看完。|Rin dries a soaked timing card on the heater. “Don’t shake it.” Drive steadily, off the rails, so she can read.|黏在一起的紙慢慢分開，原來是兩張。「我一直以為，只有一張。」|The paper slowly peels apart. Two cards. “I always thought there was only one.”',
'5 speed|兩種輪胎聲|Second set|兩張卡只差九秒。通過霧灣的測速線，幫星野凜算追車的速度。「給我數字就好，不用講感想。」|The two cards are nine seconds apart. Run the traps so Rin can work it out. “Just numbers. No feelings.”|後面那台根本追不上。她把錄音倒回去，又聽了一次。「不對。還有第三台。」|The second car could never have caught up. She rewinds the tape and listens again. “No. There’s a third.”',
'13 zone|雪水下坡|Meltwater|星野凜換上雨胎。「錄音裡有一聲很短的胎叫，你甩一次給我聽。」沿著紫色彎道甩，她自己會比對。|Rin fits wet tyres. “There’s one short squeal on the tape. Make it for me.” Drift the violet bends and she’ll do the comparing.|第三台是維修車。她認得那聲喇叭，小時候爸爸來接她，都是按那麼一下。|It was a service truck. She knows that horn. Her father beeped just like that when he picked her up as a child.',
'10 win|報平安|Home safe|星野凜第一次請爸爸來終點計時。「他按碼表很慢，所以你要真的贏我，才算。」搶在她前面衝線。|Rin has asked her father to hold the watch. “He’s slow on the button, so really beat me.” Get home before her.|卡片背面多了一行很醜的字：「兩名車手，平安抵達。」她看完，把帽子拉得很低。|There’s a new line on the card in ugly handwriting. “Both drivers home safe.” She reads it and pulls her hood down low.'
],
[
'2 boost|弟弟的起跑燈|Green light|Ethan 在車頂裝了一顆舊燈泡。「我弟當年就是看這顆燈贏我的！今天我要看回來！」燈一亮，開氮氣。|Ethan has an old lamp wired to his roof. “My brother beat me off this light! Today I’m winning it back!” When it glows, hit the nitro.|燈一亮，他早了兩秒把氮氣噴光。「……剛剛那次不算。兄弟，不算。」|The lamp glows, and he’s emptied the bottle two seconds early. “...That one didn’t count. Bro, it didn’t count.”',
'6 speed|第二口氣|Second wind|「我想通了！氮氣可以分兩次噴！」全隊只有他現在才知道。分開用，連續衝過高架的測速點。|“I’ve got it! You can use nitro twice!” Everyone else knew. Split your boost and run the traps on the viaduct.|第二段的速度，終於高過弟弟留下的數字。Ethan 截圖了三張，一張都沒有傳出去。|His second split finally beats his brother’s. Ethan takes three screenshots and sends none.',
'12 podium|空白的一欄|Missing split|弟弟寄來一張空白成績單，附一句「這次不要只看起跑」。「他在教我欸！」從後面一台一台追，跑進前三。|A blank time sheet arrives. “It’s not all about the start.” “My brother’s coaching me!” Come from the back to the top three.|Ethan 站在終點，等到最後一台車進來，才把自己的時間填上去。這次他沒有喊。|Ethan stands at the line until the last car is home before writing in his own time. He doesn’t shout about it.',
'2 win|借來的燈|Borrowed light|弟弟負責熄燈，Ethan 負責衝。「我以前只想贏前一百公尺，今天我要整場！」別讓他如願。|His brother runs the lights. “I only used to care about the start. Today I want all of it!” Don’t let him have it.|他把燈還給弟弟，鑰匙丟給你。「下次我從最後一個起跑！等我追你！」|The lamp goes back to his brother and the keys fly to you. “Next time I start last! Wait for me to catch you!”'
],
[
'3 gate|胡桃木方向盤|Walnut wheel|祖父在方向盤內緣刻了幾道短線，像食譜旁邊的小記號。「照著它轉，親愛的。」穿過白石城一道一道的門。|Her grandfather notched the wheel, like notes on a recipe. “Turn where it says, darling.” Follow the gates of Pietra.|第一道刻痕，正對著祖父以前的修車廠。現在那裡賣冰淇淋，Sofia 說還不錯吃。|The first notch lines up with her grandfather’s old garage. It sells gelato now. Not bad, says Sofia.',
'4 clean|木頭記得|Muscle memory|方向機有一點鬆。「不要一直修，湯越攪越濁。」用最少的動作開完松林，少碰護欄。|The steering has some play. “Don’t keep stirring. It clouds the broth.” Small moves, off the rails, through the pines.|木圈底下有一行鉛筆字，寫著一個車號。沒有人看過這個號碼上場。|There’s a number pencilled under the wooden rim. Nobody has ever seen it race.',
'5 podium|未出賽的五十號|Number fifty|祖父那年為了照顧家人，把五十號退掉了。今天 Sofia 貼著它上場。「陪我進前三，晚餐他下廚。」|Her grandfather gave up number fifty for his family. Today Sofia wears it. “Reach the podium with me. He’s cooking.”|她把五十號噴在兩邊車門，有一點歪。「不要修，這樣才像我們家。」|She sprays fifty on both doors, slightly crooked. “Leave it. Now it looks like family.”',
'3 win|最後一道刻痕|One more notch|方向盤修好了，祖父坐在看台第一排。Sofia 先朝他揮手，再看你。「今天這道菜很貴，你要自己贏。」|Her grandfather is in the front row. Sofia waves to him, then looks at you. “Today’s dish is expensive. Earn it.”|祖父在方向盤上多刻了一道。「今天這條線，是你們兩個一起走的。」|Her grandfather cuts one more notch. “Today’s line, you two drew together.”'
],
[
'4 finish|讀取失敗|Read error|手套箱裡有一張折彎的記憶卡。Lukas：「讀取失敗，十二次。第十三次，需要車子在跑。」開完全程，讓它想起來。|A bent memory card. “Read error, twelve times,” says Lukas. “Attempt thirteen needs a moving car.” Finish the course.|只救回一個檔名，時間就在停賽通知前面。Lukas 核對了兩遍。「數量，一。夠了。」|He recovers one filename, timed just before the notice to stop. He checks it twice. “Quantity, one. Sufficient.”',
'6 gate|備份路徑|Mirror route|他把殘存的座標投在閘門上。「依序通過。不要跳號，我會睡不著。」一道一道，補回被刪掉的路線。|He maps what’s left of the coordinates onto gates. “In order, please. If you skip one I will not sleep.” Restore the deleted route.|備份裡有兩份煞車報告，結論相反。Lukas 翻到最後一頁。「兩份都有簽名。所以有一個人，簽了謊話。」|The backup holds two brake reports that disagree. “Both are signed,” says Lukas. “So one person signed a lie.”',
'7 speed|校準日|Calibration|Lukas 把感應器裝到車外，手凍紅了也不戴手套，說會影響精度。用極光谷的測速線，替兩份報告作證。|Lukas mounts a sensor outside, hands red. Gloves affect precision. Let the valley’s traps judge the two reports.|原始測試寫著故障，送審的版本寫著正常。「更正。誤差不會剛好把兩個字改掉，人才會。」|The original says fault. The submitted one says normal. “Correction. Errors do not swap words. People do.”',
'4 win|唯讀副本|Read only|原檔鎖在兩台車的行車記錄器裡。「先到的人交給許岑。我希望是你，但我不會放水，那會污染數據。」|“First one home gives the original to Cen. I hope it is you. I will not go easy. That contaminates the data.”|他把檔案設成唯讀，按了三次確認。「這次，誰都改不了。」然後他請你喝了一杯咖啡。|He sets the file to read only and confirms it three times. “No one can change it now.” Then he buys you a coffee.'
],
[
'5 gate|少了兩頁|Two pages short|筆記被海風吹走一半。Oliver 說：「剩下的頁碼，剛好對得上路邊的燈。運氣這麼好，我有點不安。」照著燈號穿過去。|The wind took half his notes. “What’s left matches the roadside lamps. Luck like that makes me nervous.” Follow the lights.|他想起第一句口令了。「慢左。」講完，自己先笑出來。「對，就是慢左。我怎麼會忘記。」|He remembers the first call. “Slow left.” Then he laughs at himself. “Of course. Slow left. However did I forget?”',
'9 zone|只聽風聲|By ear|電台只剩雜音，Oliver 改按喇叭提示。「短的是彎，長的是抱歉。」在標示的路段留下甩尾的胎痕。|The radio is static, so Oliver uses the horn. “Short is a bend. Long is sorry.” Leave drift marks in the marked sectors.|路上兩道黑色的胎痕，剛好接上地圖斷掉的鉛筆線。「請不要告訴別人，這是巧合。」|Your two black lines join up the broken pencil line on his map. “Please don’t tell anyone that was a coincidence.”',
'1 clean|搭檔的筆跡|Other hand|找回來的那一頁，是他搭檔的筆跡。照著跑，盡量別碰護欄。Oliver 今天唸得特別慢。|The page that came back is in his co-driver’s hand. Follow it, off the rails. Oliver reads very slowly today.|紙背寫著：「封路，救護車通過。」Oliver 把那一頁摺好，收進外套最裡面的口袋。|On the back it says “Road closed for ambulance.” Oliver folds the page and puts it in his innermost pocket.',
'5 win|兩個人的路書|Two signatures|搭檔坐回副駕，兩個人互相道歉了三分鐘。「好了，請您不用客氣。我們也不會。」在霧裡超過他們。|His co-driver is back. They apologize to each other for three minutes. “Right. Don’t hold back. We shan’t.” Pass them.|新路書的封面，他們一人簽一半。書放在你剛贏來的車上，翻開第一頁，寫著：慢左。|They each sign half the cover of the new book and leave it in the car you’ve just won. Page one says “slow left.”'
],
[
'6 boost|遞來的筆|The pen|冠軍合約只剩簽名。Maya 把筆夾在儀表板上。「先全力噴一次氮氣，我再看我想不想簽。」|The contract only needs a signature. Maya clips the pen to the dash. “One full boost. Then I’ll see if I feel like it.”|回來的時候，筆斷成兩截，合約還是空的。「看吧，連筆都不想簽。」|The pen comes back in two pieces and the contract blank. “See? Even the pen didn’t want to.”',
'14 speed|附帶條件|Fine print|贊助商看測速成績給錢。「快一公里多少錢，寫得清清楚楚。出事誰負責，一個字都沒有。」衝過測速線看看。|The sponsor pays by top speed. “Every kilometre has a price. Not a word on who pays for a crash.” Run the traps.|小字藏在最後一頁：測速之前，不得因黃旗放慢。Maya 把那頁揉掉，又攤平收好。「證據。」|In small print: no slowing for yellow flags before a trap. Maya crumples it, then smooths it out. “Evidence.”',
'2 podium|退出名單|Strike my name|Maya 退隊了，跟小車廠借了一副底盤。「沒有贊助，沒有妝髮，超爽。」跟她一起從車群裡搶進前三。|Maya quit and borrowed a chassis from a small shop. “No sponsor. No makeup call. Bliss.” Reach the podium with her.|三間小車廠說要一起分攤報名費，帳算在外送袋背面。Maya 說，這是她看過最乾淨的合約。|Three small shops split the fee, worked out on a takeaway bag. The cleanest contract I’ve ever seen, says Maya.',
'6 win|沒有商標的車|Blank panels|車上的廣告全撕了，只剩九十號。「少來那套謙虛。贏我，車門上要寫什麼，你說了算。」|Every ad is gone. Only the number ninety is left. “Don’t be modest with me. Win, and you say what goes on the doors.”|打開車門，內側寫滿了修車師傅的名字，連掃地的阿姨都有。「這些才是贊助商。」|Inside the doors are the names of every mechanic, and the lady who sweeps up. “These are my sponsors.”'
],
[
'7 podium|空手上台|Empty hands|Adrian 空手站上頒獎台的照片，整個聯賽都看過。「先喝水。你跑進前三，我就跟你說那天怎麼回事。」|Everyone’s seen the photo of Adrian empty-handed on the podium. “Drink some water. Finish top three and I’ll explain.”|獎盃底座刻著一整組救援隊的名字，沒有他的。「我只是幫忙保管啦，保管得有點久。」|The base lists an entire rescue crew. His name isn’t there. “I’m only looking after it. It’s been a while.”',
'4 clean|玻璃櫃|Glass case|獎盃裝在玻璃櫃裡，放在副駕座，還扣了安全帶。「它第一次坐我的車，開穩一點。」少碰護欄。|The trophy rides up front in a glass case, buckled in. “It’s never been in my car before. Gently now.” Keep off the rails.|杯底有一張維修站的領物單，簽收人是 Viktor。「原來是他幫我收的。」Adrian 把單子摺好。「下次請他喝水。」|Under the cup is a slip signed by Viktor. “So he kept it for me.” Adrian folds it. “I owe him a drink. Of water.”',
'5 gate|送回原位|Return route|領物單上的章，連起來是一條路線。「一站一站送回去，每一站都要說謝謝。」跟著路標走。|The stamps on the slip make a route. “We’ll take it back stop by stop, and say thank you at each one.” Follow the gates.|救援隊的車庫空著一格，地上寫著「留給那晚帶路的車」。一直沒有人停過。|One bay in the rescue garage is empty. The floor says “for the car that led us in.” No one has parked there.',
'7 win|空位的主人|Lead car|Adrian 開著那台領路車來了。「我帶人帶很久了，今天換你帶我。你帶得動，我就放心交班。」|Adrian has brought the lead car. “I’ve been showing people the way for years. Today you lead me. If you can, I can hand over.”|獎盃留在救援站，鑰匙放到你手上。「安全帶要扣。水要喝。還有，不要學我講笑話。」|The trophy stays with the crew. The keys go to you. “Belt on. Drink water. And don’t copy my jokes.”'
],
[
'8 finish|退回的信封|Returned purse|獎金原封退回。「不是我的。」Viktor 只講這四個字，就上車了。跟著他繞過島上的舊維修區，看這筆錢是誰的。|The prize goes back unopened. “Not mine,” is all Viktor says. Follow him past the old pits and find out whose it is.|信封上印著一間測試公司。Viktor 查過了，電話是空號，地址是一塊草地。|There’s a testing company printed on the envelope. Viktor has checked. The number is dead and the address is a field.',
'6 speed|假公司的車隊|Paper fleet|發票上寫的測試極速，高得離譜。「你去跑。跑得出來，我就信。」高架上的測速點，一個一個過。|The top speed on the invoice is absurd. “You run it. If it can be done, I will believe it.” Take the traps on the viaduct one by one.|跑不出來，誰都跑不出來。而且發票上的那個時間，那條路是封閉的。|It can’t be done. Not by anyone. And at the time on the invoice, that road was closed.',
'14 podium|金庫的主人|The vault|保險箱鑰匙掛在 Viktor 的後照鏡上。「他們會來搶。讓他們來。」黑峰的車在市區攔他，跟著他跑進前三。|The vault key hangs from Viktor’s mirror. “They will come for it. Let them.” Stay with him and finish top three.|他把原始匯款單鎖進一個細長的鐵盒，是他女兒的鉛筆盒。「放這裡，最安全。」|He locks the original payment slip in a long tin box. “My daughter’s pencil case,” he says. “Nothing is safer.”',
'8 win|當面點交|In person|「我只交給跑得贏我的人。」Viktor 守著最後一段直線，不閃燈，也不多話。比他先到交接點。|“I hand it only to someone who can beat me.” Viktor holds the last straight. No flashing, no talk. Get to the handover first.|盒子裡還有一張支票，抬頭已經改好了：事故救援基金。「拿去。這才是它該去的地方。」|There’s a cheque in the box, made out to the crash rescue fund. “Take it. That is where it belongs.”'
],
[
'1 drift|白線之外|Outside edge|Reina 回到她第一次失控的髮夾彎。「看好，車尾這樣出去，再這樣回來。甩得醜，就當我沒教過你。」|The hairpin where Reina first spun. “Watch. The tail goes out, then back. If yours is ugly, I never taught you.”|「打滑之前，路邊有人舉黃旗。」她講得很小聲，不像平常的她。|“Before I spun, someone at the roadside had a yellow flag up.” She says it quietly. It isn’t like her.',
'13 gate|黃旗的位置|Flag posts|她要你把旗站一個一個跑過去。「我要知道，那天是我沒看，還是根本看不到。」|She wants you to drive past every flag post. “I need to know if I didn’t look that day, or if I couldn’t have seen.”|最後一站，被一塊新的廣告牌擋住了。Reina 站著看，蹲著看，都一樣。「所以，是看不到。」|The last post is hidden behind a new billboard. Reina tries standing, then crouching. “So I couldn’t have seen it.”',
'10 zone|反手救車|Catch the tail|她把高尾翼換成小的。「靠翅膀才會飛的，不算厲害。」在雪嶺的甩尾區，跟她學早一點反打。|She fits a smaller wing. “Anyone can fly with wings.” Countersteer sooner in the snow pass drift zones.|廣告牌的安裝單上，蓋的是她自己車隊的章。她把手套脫下來，又戴回去，一句話都沒說。|The billboard’s work order bears her own team’s stamp. She takes her gloves off, puts them back on, and says nothing.',
'1 win|看得見的旗|A clear flag|廣告牌拆了，彎口一片乾淨。Reina 戴好白手套。「再陪我跑一次。這次沒有藉口，你也是。」|The billboard is down. Reina pulls on her white gloves. “Again, with me. No excuses this time. That includes you.”|她把黃旗親手交還給旗手。「這次，我看得見你。」旗手哭了，她把手帕遞過去。「手套不借。」|She returns the yellow flag. “This time I can see you.” The marshal cries. She offers a handkerchief. “Not the gloves.”'
],
[
'3 boost|圖紙上的火痕|Scorched plans|「今日獨家！燒焦的齒輪圖，全球唯一，有點掉渣！」Dante 要你噴一次氮氣，聽換檔有沒有怪聲。|“Today’s exclusive! A scorched gear drawing, one of a kind, slightly crumbly!” Boost once and listen to the shift.|燒焦的地方，剛好蓋住控制器的零件號。「剛好喔？」Dante 還在笑，但是沒有再講下去。|The burn covers exactly the controller’s part number. “How convenient.” Dante is still smiling, but he doesn’t go on.',
'11 speed|換錯的盒子|Wrong box|他用備品把測試車裝回去。「來，過測速線！讓新舊資料見個面，看它們尷不尷尬！」|He rebuilds the test car with a spare. “Through the traps! Let’s see if the old data and the new find it awkward!”|峰值對上了。那天晚上，車上裝的是別台車的控制器。這次，Dante 沒有插播。|The peaks match. That night the car was carrying another car’s controller. This time Dante doesn’t interrupt.',
'12 clean|手寫更換單|In his hand|「盒子是我換的。」Dante 說完，把麥克風關了。在橋上跑一趟乾淨的，證明不是撞壞的。|“I swapped the box.” Dante turns off his microphone. Do a clean run on the bridge to prove it wasn’t crash damage.|換檔訊號還是斷了一次。他拿起筆，在更換單上簽了真名。原來他的字很端正。|The shift signal still drops out. He signs the work order with his real name. His handwriting is surprisingly neat.',
'8 win|原件歸位|Restored|對的控制器裝回去了。「最後一集，沒有下集預告。先到車庫的人，自己打開紀錄看。」|The right controller is back in. “Final episode. No teaser for the next. Whoever gets to the garage first opens the log.”|圖紙背面是他的自白，旁邊附了改良過的接線圖。最後一行寫著：以上，沒有一句是廣告。|His confession is on the back, with a better wiring diagram. The last line reads “None of this was an ad.”'
],
[
'8 finish|無線電靜默|Radio silence|領航員 Zero 摘下耳機，指了指自己的尾燈，再指指你的眼睛。意思是，看就好。跟他跑一趟。|Zero, the scout, takes off his headset. He points at his tail lights, then at your eyes. Meaning, just watch. Follow him for a run.|他在起霧的車窗上畫了三短一長。畫完，擦掉，又畫了一次。|On the fogged glass he draws three short marks and one long one. He wipes them off, then draws them again.',
'5 gate|燈號表|Flash code|「短燈側門，長燈中門。」他寫在你手上，就這八個字。照霧灣的燈號，重跑那天的疏散路線。|“Short, side gate. Long, centre gate.” He writes it on your hand. Follow the lights along that day’s evacuation route.|燈號比指揮台的通知早了九秒。Zero 伸出九根手指，然後慢慢握成拳頭。|The lights came nine seconds before race control’s call. Zero holds up nine fingers, then slowly closes them into a fist.',
'7 clean|沒有說出口|Unheard|「那晚，頻道有人占著。」Zero 把旋鈕轉到那一格，就不動了。車身保持平穩，讓接收機重新掃描。|“That night. Someone held the channel.” Zero turns the dial to it and leaves it there. Keep the car steady while the receiver scans.|耳機裡一直重複的，是他自己的求救聲。他聽完，把音量轉大，遞給你。|What keeps repeating in the headphones is his own call for help. He listens to the end, turns it up, and passes them to you.',
'8 win|把頻道還給我|Clear channel|他接回耳機。「我是領航，不是零號。」然後把前面的位置讓出來。「今天，你帶路。」|He plugs his headset back in. “I’m the scout. Not driver zero.” He gives up his place in front. “Today, you lead.”|衝線之後，Zero 對著麥克風，清清楚楚講了一次：「那晚的警報，有人延後轉發。」這次，大家都聽到了。|After the line Zero says it once, clearly. “Someone held back the warning that night.” This time everybody hears.'
],
[
'14 podium|空著的簽名欄|Unsigned|Selena 把合約丟到你的副駕座。「第一條，跑進前三。第二條，跑進了，才准翻最後一頁。」|Selena drops the contract on your passenger seat. “Clause one, finish top three. Clause two, only then may you turn to the last page.”|最後一頁印著她的名字，沒有簽字。「我方當時有疑慮。」她把「我方」兩個字講得特別小聲。|Her name is printed on the last page, unsigned. “Our side had doubts at the time.” She says “our side” very quietly.',
'9 gate|副本的去向|Follow the copy|她拿合約換走過一份備份。「文件離手，就要追蹤簽收。」沿著海岸的交接門，看它最後到了誰手裡。|She once traded a contract for a backup. “You always track a document.” Follow the handover gates and see who got it.|最後一張收據上有許岑的指紋，還有機油。Selena 把它拿遠一點。「本件證據，氣味明確。」|Cen’s fingerprint is on the last receipt, in engine oil. Selena holds it further away. “Exhibit identified by smell.”',
'11 speed|兩張收據|Twin receipts|兩台車隔九秒，通過吊臂下的測速照相。「請不要閃躲鏡頭。這次，我需要你被拍到。」|Two cars, nine seconds apart, past the speed cameras. “Do not avoid them. This time I need you to get caught.”|影像證明，她把另一份備份送回了車隊。「為什麼沒講？因為沒有人問。」她把收據收好。|The footage proves she gave the team a second copy. “Why didn’t I mention it? No one asked.” She files the receipt.',
'14 win|撕掉的條款|Torn clause|她劃掉封口條款，只留一條：誰先衝線，誰把合約公開。「我會盡全力。不然這條不公平。」|She strikes the gag clause. First across publishes the contract. “I will give it everything, or it isn’t fair.”|Selena 按下傳送，沒有再讀第二遍。收件匣跳出一封新信，寄件人：軒割。|Selena presses send without reading it twice. A new message appears in her inbox. The sender is Xuan.'
],
[
'8 gate|金色頭盔|Gold helmet|軒割取出封存十年的頭盔。「那一晚，我第一次接手黑峰。」沿著舊賽道的門，一道一道走回去。|Xuan takes out a helmet sealed away for ten years. “That was my first night in charge.” Follow the gates of the old course back to it.|頭盔內襯縫著一枚保養吊牌，是那只金色腕錶的。經手人那一欄，寫著許岑。|Sewn into the lining is a service tag for the gold watch. The name under “serviced by” is Cen’s.',
'1 zone|早了半秒|Half a second|「第三個彎，你還是早踩了半秒。」軒割亮出他當年偷看的遙測曲線。在甩尾區，踩給他看。|“Turn three. Still half a second early.” Xuan shows you the telemetry he watched in secret. Drift the marked bends and prove him wrong.|曲線底下有一行紅字，是許岑寫的：立刻停賽。軒割的手指停在那裡，沒有移開。|There’s a line in red beneath the trace, in Cen’s hand. Stop the race now. Xuan’s finger rests on it and doesn’t move.',
'14 podium|九秒的代價|Nine seconds|黑峰的人堵住環線。軒割把指揮台的錄音接進你車裡。「帶著它，跑進前三。路上，不要關掉。」|Apex drivers block the ring. Xuan plays the race control tape in your car. “Take it to the podium. Leave it on.”|「那九秒，是我扣住的。」錄音裡，他的聲音比現在年輕。下一句是：把報告封起來。|“I held it for nine seconds.” His voice on the tape is younger. The next sentence is “seal the report.”',
'8 win|零號的證詞|Testimony 000|軒割把錶放在起跑線上。「我欠她一個公開的答案。贏過我，今晚由你發問。」|Xuan sets the watch on the start line. “I owe her an answer in public. Beat me, and tonight you ask the questions.”|他摘下頭盔，對著鏡頭說：「許岑沒有錯。」零號的黑金車，留在你的起跑格上。|He takes off his helmet and faces the camera. “Cen did nothing wrong.” The black and gold 000 stays on your grid slot.'
]
]

// Warm paint + second trim, wheel, wing and graphic are independent of the player's upgrades.
// AI parameters: lane, apex bias, look-ahead, drift threshold, brake threshold, nitro window, fuel reserve, primary stat.
const teams=[
 ['複寫的簽名','Carbon signature','PIT 19 Relay','street','ceefe6','12616b',2,1,1,'提早點煞','Early braking','她進彎前先點煞車，切過彎心，出彎才噴氮氣。','She brakes early, clips the apex and boosts on exit.',-1.1,1.9,.46,16,10,'exit',22,3],
 ['二手車的主人','Second owner','Sunbreak 86','r01','ff572c','ffecb4',1,3,3,'長甩尾','Long slide','他從外側提早起甩，把出彎的角度拉得很長。','He starts wide and holds a long slide.',.8,-1.6,.42,3.4,22,'exit',12,4],
 ['晚到的約定','Overdue','Kuro 23 R','gt','362f5f','fcb04a',3,2,2,'晚煞搶彎','Late apex','他到彎前才收油，走內線，搶先反打。','He lifts late and countersteers on the inside.',1.4,2.8,.18,6.2,17,'pass',14,2],
 ['第三輛車','Third car','Mistwalker 42','r02','8acfff','313c87',2,2,3,'雨線抓地','Wet line','下雨天她會避開內線的積水，提早回正。','She avoids a wet apex and straightens early.',-1.2,-2.6,.55,14,13,'short',27,3],
 ['第二段加速','Second wind','Titan 08 Force','r03','ed9b28','130f22',3,1,1,'起步突圍','Launch','他起跑就噴第一次氮氣，長直線再噴第二次。','He boosts off the grid and again on long straights.',2.1,.5,.32,12,16,'launch',8,1],
 ['祖父的五十號','Number fifty','Aria 50 Legno','street','b52248','ffe59b',1,1,2,'平順弧線','Smooth arc','她走中線，提早收油，很少甩尾。','She keeps to the middle, lifts early and rarely slides.',.1,1.2,.58,25,9,'cruise',35,2],
 ['兩份報告','Two reports','Vector 77 Prüfer','gt','d2e62c','232c41',3,2,3,'分段計時','Split time','他每隔固定距離短噴一次氮氣，一入彎就收油。','He fires short bursts at fixed distances and lifts for every bend.',-2.,1.1,.40,11,12,'split',17,0],
 ['風裡的路書','Wind notes','Gale 33 Scout','r02','137d80','effbda',2,1,1,'預讀連彎','Look ahead','他看得很遠，第一個彎就在替下一個彎留位置。','He sets up the next corner before he leaves the first.',1.9,-1.35,.71,7.9,14,'exit',31,3],
 ['無字合約','Blank contract','Havoc 90 Pulse','r03','c839ff','032a3e',1,3,2,'尾流追擊','Slipstream','她躲在前車後面擋風，尾流蓄滿了才切出來加速。','She sits in the draft, then pulls out and boosts.',-.65,1.55,.33,7.1,15,'draft',10,5],
 ['獎盃的去處','Custodian','Crown 28 Beacon','r01','e8eff6','26508b',3,3,1,'後段衝刺','Closer','他前半段省著氮氣，全部留到最後的直線。','He saves the whole bottle for the last stretch.',-2.7,1.95,.36,9.4,16,'finish',4,0],
 ['原封退回','Return to sender','Regent 05 Vault','gt','802b2b','ffbc49',1,3,1,'高速外拋','Wide sweep','他帶著速度走大弧線，到長直線才拉開距離。','He carries speed through wide arcs and pulls away on the straights.',2.7,-1.95,.28,11.6,20,'long',12,0],
 ['黃旗那一側','Yellow flag','Fox 11 Counter','r02','713fdf','66eaff',2,1,3,'短甩反打','Snap drift','她在彎心前短短甩一下，反打之後才踩油門。','She slides briefly and counters before the apex.',-.9,2.45,.35,4.5,19,'snap',16,4],
 ['焦黑的圖紙','Scorched plans','Ifrit 66 Switch','r03','fc284d','262634',3,2,2,'換檔補壓','Shift boost','他一換完檔就補氮氣，中間不留空檔。','He adds boost the moment the next gear engages.',-1.75,.7,.24,7.6,14,'shift',9,1],
 ['消失的九秒','Missing seconds','Null 13 Echo','r01','c6cdde','293348',3,2,1,'無聲換線','Late switch','他入彎守外側，快出彎才突然換線。','He stays outside, then switches line late.',.7,-1.8,.30,5.5,20,'switch',18,2],
 ['合約的背面','Other side','Serpent 07 Ink','gt','163a35','c7ff69',2,3,3,'守住內線','Inside guard','你一靠近，她就守住彎心，到直線才讓出空間。','Get close and she shuts the inside. She only gives room on the straights.',1.05,2.95,.38,9.1,17,'guard',21,3],
 ['零號的證詞','Testimony 000','X-00 AUREUS','apex','161a24','ffc45d',1,3,2,'交替攻勢','Alternating attack','長彎他一路甩尾，短彎壓內線，最後一段全力衝刺。','He slides the long bends, cuts the short ones and attacks at the end.',.15,2.25,.50,4.1,19,'emperor',7,5]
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
