import {readFileSync,writeFileSync} from 'node:fs'
const split=s=>s.split('|'), pair=(z,e)=>[z,e], pad=n=>String(n).padStart(2,'0')
const teams=[['赤弦','Crimson Chord'],['蒼穹','Skyline Works'],['逆光','Afterlight']]
const places=[['台灣・基隆港','Keelung'],['日本・榛山','Haruna Ridge'],['澳洲・金岸','Gold Coast'],['義大利・白石城','Pietra'],['德國・松林環道','Pine Ring'],['英國・霧灣','Mist Bay'],['美國・港區高架','West Harbor'],['加拿大・極光谷','Aurora Valley'],['黑峰島','Black Apex']]
const npc=split('許岑|林曜|神谷蓮|星野凜|Ethan Cole|Sofia Rossi|Lukas Weber|Oliver Reed|Maya Brooks|Adrian Vale|Viktor|Reina|Dante|Zero|Selena|軒割').map((n,i)=>({
 name:[n,split('Cen Hsu|Yao Lin|Ren Kamiya|Rin Hoshino')[i]|| (i===15?'XUAN':n)],
 alias:split('PIT|SUN|REN|LUNA|COLE|ROSSI|WEBER|REED|HAVOC|VALE|KING|QUEEN|DEVIL|GHOST|VIPER|EMPEROR')[i],
 car:['c01','c02','c03','c04','c05','c06','c07','c08','c09','c10','boss1','boss2','boss3','boss4','boss5','zero'][i],
 style:['line','drift','brake','rain','speed','line','grip','rain','nitro','grip','speed','drift','nitro','line','block','all'][i]
}))
for(const driver of npc){
 const base=[84,84,84,84,84,84]
 const key=['speed','brake','line','rain','drift','nitro'].indexOf(driver.style)
 if(key>=0)base[key]+=6
 driver.stats=driver.alias==='EMPEROR'?[108,106,105,104,107,105]:base
}
const slots=[['引擎','Engine'],['渦輪','Turbo'],['變速箱','Gears'],['輪胎','Tyres'],['煞車','Brakes'],['懸吊','Springs'],['空力套件','Aero'],['輕量化','Mass'],['氮氣','Nitro']]
const tiers=['C','B','A','S','SS']
const cars={},missions=[],weeks=[]
const colors=split('f95332|00dcb8|eb3755|8ea7ff|ffb638|9067ef|b9da24|e1e7ee|ff4b97|3c86fa|20deef|ffbf56')
function car(id,name,tier,model,source,pi,color,stats){
 const seed=[...id].reduce((s,x)=>s*3+x.charCodeAt(0),model)
 cars[id]={id,name,tier,model,source,pi,color:color||colors[seed%12],
 stats:stats||Array.from({length:6},(_,j)=>64+((seed*(7+j)+13*j)%22)+tier*3)}
}
split('Kestrel R|Vortex 86R|Kuro GT|Luna RS|Titan V8|Aria Veloce|Apex R9|Crown GT|Havoc XR|Zenith SS|Pulse ST|Orchid S|Vector 22|Echo R|Onyx Z|Alto VX|Tempest|Solstice|Cinder 5|Vela GT|Fenix R|Aster V|Mistral|Nadir').forEach((name,i)=>{
 const t=[0,1,2,2,3,3,3,3,4,4,0,0,0,0,1,1,1,1,2,2,2,2,3,4][i]
 car('c'+pad(i+1),name,t,i,'standard',[245,330,438,619,788][t]+(i*17%43)-14,colors[i%12])
})
car('n1','夜鷹 NX-R',4,2,'rookie',822,'7849eb',[82,86,94,88,98,78])
car('n2','赤焰 V12',4,8,'rookie',840,'ff3821',[98,96,76,80,74,94])
car('n3','雪狼 AWD',4,4,'rookie',830,'d8eeff',[86,90,88,98,80,84])
;['Ferry 72','Redline RX','Nimbus GT','Halo Works','Midnight S'].forEach((n,i)=>car('story'+i,n,[1,2,2,2,4][i],i+10,'story',[375,508,508,508,848][i]))
;['King V','Fox RX','Ifrit','Null R','Serpent'].forEach((n,i)=>car('boss'+(i+1),n,4,14+i,'rival',955+i*6,colors[10-i]))
car('zero','X-00 EMPEROR',4,23,'apex',850,'191c24',[100,100,100,100,100,100])
const themes=split('夜櫻|潮汐|雨燕|霓虹|流星|深潛|雪狐|黑曜|紅蓮|幻翼|極光|日蝕')
const words=split('Sakura|Tide|Swift|Neon|Comet|Abyss|Frost|Obsidian|Lotus|Mirage|Aurora|Eclipse')
const decals={}
for(let i=0;i<12;i++){
 const w=i+1, fleet=[],parts=[],stickers=[]
 for(let j=0;j<2;j++){
  const k=i*2+j,id='w'+pad(k+1)
  car(id,words[i]+(j?' Strada':' Phantom'),4,(7*k+3)%24,'weekly',844,colors[(i+3*j)%12])
  cars[id].week=w;cars[id].retired=(w>=8&&w%4===0&&j===0);fleet.push(id)
  parts.push({id:'p'+pad(k+1),slot:k%9,name:words[i]+(j?' R':' X')})
 }
 for(let j=0;j<6;j++){const id='d'+pad(6*i+j+1);decals[id]={name:[themes[i]+' '+(j+1),words[i]+' '+(j+1)],color:colors[(i+j)%12],shape:j,theme:i};stickers.push(id)}
 weeks.push({id:w,theme:[themes[i],words[i]],fleet,parts,stickers})
}
for(const [i,title] of ['Nightfall','Monsoon','Solar'].entries())car('season'+i,title,4,4+i,'season',838)
const storyline=[
['港邊的計時器','Dockside timer','許岑把修好的車交給你。港區選拔只剩最後一個名額，林曜已經在起跑線等你。','Cen hands you the keys. One berth remains in the harbor trials. Yao is already on the grid.','一張沒署名的支票，剛好夠你們去日本。','An unsigned cheque covers the exact fare to Japan.'],
['空白的榜首','The missing name','神谷蓮指著山頂的計時板。十年前的第一名沒有名字，只有三個零。','Ren points to a ten-year record. No name, just three zeroes.','三份合約同時送到，信封都蓋著黑色山峰。','Three offers arrive, all sealed with a black peak.'],
['無燈試跑','After hours','海岸試車結束後，一輛黑金跑車又把紀錄縮短兩秒。車隊要你查出他走哪條線。','After closing, a black coupe takes two seconds off the record. Trace its line.','攝影機拍到一隻暗金色腕錶。','The only clear frame shows a gold watch.'],
['贊助人的晚宴','The patron','贊助商軒割看了一眼你的成績。「第三個彎，你早踩了半秒煞車。」他怎麼知道？','Xuan glances at your slip. “You braked half a second early at turn three.” How could he know?','許岑認出他手上的那只錶。','Cen recognizes the watch on his wrist.'],
['缺頁的報告','The missing page','Lukas 找出三年前的測試檔。許岑記得自己簽過停賽建議，這份報告裡卻少了一頁。','Lukas brings out the old test log. The page where Cen asked to suspend the race is gone.','頁尾的 BLACK APEX 印章和合約上的一模一樣。','The BLACK APEX stamp matches the seal on your offer.'],
['雨中的隊友','Rain check','Selena 要用明年的合約換走備份。隊友在雨裡等你的答覆。','Selena offers a contract for the backup. Your teammate waits in the rain.','隊友留下副本。事故車從沒通過最後一項測試。','Your teammate saves a copy. The car never passed its final test.'],
['第零號席位','Grid zero','Maya 帶你翻看往屆名冊。每位冠軍都在賽後收到同一座島的座標。','Maya opens the archives. Every champion received coordinates for the same island.','衛冕冠軍說：「到那裡，記得帶自己的車。」','The champion smiles. “Take your own car to the island.”'],
['最後一圈','The final lap','決賽前，許岑把完整報告放進你的頭盔。「這回，你自己選要替誰跑。」','Cen slips the full report inside your helmet. “This time choose who you race for.”','車庫燈熄了。軒割摘下頭盔。「我是零號，也是 BLACK APEX 的首領。明晚十二點，帶上你最好的車。」','Lights out. Xuan removes his helmet. “I am Zero Zero Zero. I lead BLACK APEX. Midnight tomorrow. Bring your best car.”']
]
const stages=split('試車日|齒比測試|地方挑戰|六車排位|隊友領航|天候測試|合約抉擇|積分衝刺|宿敵之戰|分站決賽')
const stageEN=split('Shakedown|Gear test|Local rival|Qualifying|Team run|Weather test|The offer|Points race|Rival duel|Final')
const goals=split('finish|boost|podium|podium|clean|finish|drift|podium|win|win')
const teamText=[['赤弦要把彎道紀錄留在車隊。','Crimson wants the corner record.'],['蒼穹要求照原廠設定跑完測試。','Complete the factory test for Skyline.'],['逆光的輪胎只夠跑這一場，別擦牆。','Afterlight has tyres for one run. Stay off the walls.']]
function mission(id,kind,ch,stage,title,story,goal,extras={}){
 const seed=[...id].reduce((a,b)=>(a*37+b.charCodeAt())%65521,13)
 const pi=[250,320,400,490,580,670,760,850,940][ch]+Math.round([70,80,90,90,90,90,90,100,45][ch]*(stage%10)/9)
 const skill=[40,50,58,65,72,80,87,93,95][ch]
 const miss=[18,15,12,10,8,6,4,3,2][ch]
 const rivals=Array.from({length:5},(_,i)=>(seed+i*3)%10)
 missions.push({id,kind,ch,stage,title,story,goal,seed,pi,skill,miss,rivals,rain:stage===5||ch===5,
   length:Math.min(5200,1450+ch*310+stage*105),team:-1,...extras})
}
for(let ch=0;ch<8;ch++)for(const t of (ch>=2&&ch<=5?[0,1,2]:[-1]))for(let j=0;j<10;j++){
 const [z,e,sz,se,fz,fe]=storyline[ch],idx=ch*10+j+1
 const desc=j===9?[fz,fe]:[sz,se]
 const goal=t>=0&&[1,4,6].includes(j)?['drift','boost','clean'][t]:goals[j]
 mission('m'+pad(idx)+(t<0?'':'abc'[t]),'main',ch,j,[z+' · '+stages[j],e+' · '+stageEN[j]],desc.map((x,i)=>x+(t<0?'':' '+teamText[t][i])),goal,{team:t,order:idx,...(j===8?{rivals:[[1,2,4,5,6,7,8,9][ch]]}:{})})
}
const xz=split('黑金邀請函|無聲的追逐|毒蛇的陷阱|燃燒的直線|女王的山道|王者的領域|遺失的測試紀錄|黑手團六車決戰|十年前的紀錄|最後的車庫|帝王試駕|零號之巔')
const xe=split('Black invitation|Silent pursuit|Viper trap|Burning straight|Queen of the pass|King territory|Lost test log|Black Apex grid|Ten years ago|Last garage|Emperor trial|Summit zero')
const xstory=split('渡輪在午夜靠岸。驗票員只看你手裡的黑金卡。|Zero 關掉通訊。唯一的提示是他入彎前閃過的尾燈。|Selena 擋在內線。過了她，才能進檔案室。|Dante 承認替換過測試車的控制器。他留下最後一條直線。|Reina 想知道你能否在髮夾彎穩住車尾。|Viktor 把保險箱鑰匙押在終點。|五份分段成績拼出了當晚的停賽建議。|五名幹部同時到場。最先到港的人，可以進零號車庫。|重跑三年前事故之前，軒割親手留下的十年紀錄。|軒割承認封存了報告。他保住了聯賽，許岑卻替他背了三年責任。|「你的車很快，但你的膽量還跟不上它。」|「世界冠軍？那只是取得挑戰我的資格。」')
const xeng=split('The ferry docks at midnight. Your black card gets you in.|Zero cuts the radio. Read his taillights.|Selena blocks the inside. The archive lies beyond her.|Dante admits he changed the controller. One straight remains.|Reina wants to see your rear tyres slide through the hairpins.|Viktor puts the vault key on the finish line.|Five splits reconstruct the warning that was buried.|All five officers line up. First to port gets the garage key.|Beat the record Xuan set a decade ago.|Xuan admits he buried the report to keep the league alive. Cen took the blame.|“Your car is fast. Your nerve has yet to catch up.”|“World champion? That only earns you a shot at me.”')
for(let i=0;i<12;i++)mission('ex'+pad(i+1),'apex',8,i,[xz[i],xe[i]],[xstory[i],xeng[i]],split('finish|win|win|win|drift|win|podium|win|win|choice|finish|win')[i],{
 rivals:[[1,3,5,6,9],[13],[14],[12],[11],[10],[10,11,12,13,14],[10,11,12,13,14],[15],[],[15],[15]][i],...(i>=10?{skill:98,pi:1060,miss:2}:{})})
const secrets=split('許岑當年留下的第二本維修簿|林曜的第一台二手車|神谷蓮在山道上等了三年的對手|星野凜藏在雨衣裡的舊計時卡|Ethan 輸給弟弟的那場比賽|Sofia 祖父修復的方向盤|Lukas 刪除前拷貝的資料|Oliver 遺失的領航筆記|Maya 拒絕的冠軍合約|Adrian 沒帶上台的獎盃|Viktor 退回的獎金|Reina 跑過的第一個髮夾彎|Dante 手寫的變速箱圖紙|Zero 拿掉耳機的原因|Selena 沒簽名的合約|軒割十年前封存的金色頭盔')
const secretEN=split('The second service book|The first used car|A rival three years late|The wet timing card|The loss to a brother|Grandfather’s steering wheel|The archived backup|A missing pace book|An offer refused|The trophy left behind|Prize money returned|The first hairpin|A gearbox drawn by hand|Silence on the radio|An unsigned contract|The sealed gold helmet')
for(let i=0;i<16;i++)for(let j=0;j<3;j++){
 const name=npc[i].name
 mission('s'+pad(i)+j,'side',Math.min(7,Math.floor(i/2)),j+1,[name[0]+' · '+['相遇','追跡','約定'][j],name[1]+' · '+['Encounter','Trace','Promise'][j]],
 [secrets[i]+['，藏著一段從未公開的計時紀錄。','，讓你們在雨夜重回那條舊路。','，今天終於交到了你手裡。完成最後一戰。'][j],secretEN[i]+['. Follow the old timing record.','. Return to the course in the rain.','. One last race for a promise.'][j]],['finish','clean','win'][j],{person:i,rivals:j===2?[i]:[i,(i+1)%10,(i+3)%10].filter((x,k,a)=>a.indexOf(x)===k),rain:j===1})
}
for(let i=0;i<9;i++)for(let j=0;j<3;j++)mission('t'+i+j,'tech',i%8,j,slots[i].map((x,k)=>x+(k?' test ':' 測試 ')+(j+1)),['許岑：「這趟留意煞車點和出彎速度，回來我替你調車。」','Cen: Track your exits. We will tune it back at the garage.'],['boost','drift','clean'][j],{slot:i})
for(const c of Object.values(cars).filter(c=>['rookie','weekly'].includes(c.source)))for(let j=0;j<3;j++)
 mission('v'+c.id+j,'car',(c.model+j)%8,j,[c.name+' · '+['初識','熟練','精通'][j],c.name+' · '+['Debut','Flow','Master'][j]],['駕駛指定車款，解鎖聲浪、套件與專屬稱號。','Drive this car to unlock its sound, body kit and title.'],['finish','drift','win'][j],{car:c.id})
for(const w of weeks)for(let j=0;j<8;j++)mission('a'+pad(w.id)+j,'event',[1,2,5,7][(w.id-1)%4],j,
 w.theme.map((x,k)=>x+' · '+(k?['Trials','Challenge','Boss']:['活動賽','高手賽','首領賽'])[j===7?2:j>=5?1:0]+' '+(j+1)),
 ['完成本週指定賽事，累積賽季積分。最後一場挑戰黑峰車手。','Earn season points. Face the Black Apex driver in the final.'],['finish','podium','boost','drift','clean','win','clean','win'][j],{week:w.id,...(j===7?{rivals:[10+w.id%6]}:{})})
for(const [i,t] of ['Sprint','Duel','Grid','Items','Trial'].entries())mission('play'+i,'open',i,0,[['自由練習','山道決戰','巔峰排位','道具狂飆','零號計時'][i],t],['自由選擇車款。','Choose your car.'],'finish',{rivals:i===1?[2]:i===4?[15]:[1,2,3,4,5],length:2300})
mission('play5','open',0,0,['同級追逐','Spec challenge'],['六車統一 PI 600 與配件規格。跟緊前車蓄積氮氣，在出彎前選好超車路線，搶進前三名。','All six cars have the same PI 600 tune. Draft to build nitro and choose your passing line before the exit. Finish in the top three.'],'podium',{rivals:[2,1,4,3,15],length:2100,pi:600,skill:91,miss:6})
const endings=split('世界漂移冠軍|雙王牌車隊|獨立挑戰者|原廠首席車手|世界車隊總冠軍|創立新車隊|平民車隊奇蹟|重建傳奇車隊|下一代車隊經理|帝王繼承者|自由的車手|真相重現').map((z,i)=>[z,split('Drift champion|Twin aces|Independent|Factory lead|Team champion|New garage|Miracle team|Legacy restored|Next manager|Heir to the throne|Free driver|Truth uncovered')[i]])
// One extra championship, two weekly trials, a monthly officers' race and the anniversary.
const specials=[
 ['軒割的試煉','Xuan’s trials','「車借你。最後一個長彎，不許鬆油。」','“Use mine. Keep it pinned on the final sweeper.”','drift',[15]],
 ['帝王計時賽','Emperor clock','零號的紀錄車已就位。比他更早通過終點。','Beat Zero to the line on the same layout.','win',[15]],
 ['黑手團集結','Five officers','五位幹部在內港集合。Viktor 把獎盃放在碼頭的盡頭。','All five officers are waiting on the pier. Win their trophy.','win',[10,11,12,13,14]],
 ['軒割盃','Xuan Cup','跑完黑峰島計時賽，只有你本季最快的成績會進榜。','Run the island course. Only your best time this season counts.','finish',[15]],
 ['零號紀念祭','Founders Festival','許岑帶來第一代的黑金車貼。完成紀念賽，留下你的紀念章。','Cen has saved the first black and gold design. Finish to earn the anniversary badge.','finish',[0,1,2,5,15]]
]
specials.forEach(([z,e,sz,se,goal,rivals],j)=>mission('x'+j,'special',8,j,[z,e],[sz,se],goal,{rivals,pi:1000,skill:98,miss:2}))
const storyBeats=[
 ['在維修區找到你的號碼，跑完勘路圈。','Pick up your number and finish the sighting run.'],
 ['許岑在終點等著讀數，記得測試氮氣。','Cen needs a clean boost reading.'],
 ['兩個晉級名額已經有人拿走，搶下第三席。','Two places are taken. Claim the third.'],
 ['把起跑順位往前挪，下一場才有機會佔到內線。','Qualify up front for a better line.'],
 ['幫隊友找一條能帶回維修區的乾淨路線。','Find a clean route for your teammate.'],
 ['一場暴雨把剛才留下的胎痕沖掉了。重新找煞車點。','Rain washed away your marks. Find a new braking point.'],
 ['車隊要看你怎麼救回打滑的車尾。','The team wants a controlled slide.'],
 ['積分榜只差一個位置。領先集團已經出發了。','One podium would move the team up a spot.'],
 ['對手要你單獨上場，這次沒有人能替你擋車。','Your rival wants a duel. No teammates on this grid.'],
 ['工程師打開無線電，今天只剩這次機會。','The radio clicks on. This is the last chance.']
]
for(const m of missions.filter(m=>m.kind==='main'&&m.stage>0&&m.stage<9)){
 const branch=m.team>=0&&[1,4,6].includes(m.stage)
 const rival=npc[m.rivals[0]].name
 m.story=m.story.map((_,lang)=>rival[lang]+'   /   '+(branch?teamText[m.team][lang]:storyBeats[m.stage][lang])+' '+(branch?storyline[m.ch][lang+2]:(m.team>=0?teamText[m.team][lang]:'')))
}
// Tour-only vehicles are appended after generating standard and weekly pools.
car('r01','Tidebreak RS',2,30,'tour',482,'20d8c6',[84,91,90,88,79,85])
car('r02','Snowfinch 4R',3,31,'tour',658,'e3e9fc',[83,83,95,102,101,78])
car('r03','Dockside GT-7',4,32,'tour',862,'ff6528',[101,91,82,87,85,101])
import {tourData} from './tour.mjs'
const tour=tourData(places,missions)
const scenery=Object.fromEntries(['ridge','coast','dock','fir','surfaces'].map(name=>[name,JSON.parse(readFileSync(new URL('../skins/source/'+name+'.json',import.meta.url))).parameters]))
import {rivals} from './rivals.mjs'
const league=rivals(places,missions,cars,npc)
import {chronicles} from './chronicles.mjs'
const stories=chronicles(cars,npc,missions)
// New circuits append only. Save files and records retain every older index.
places.push(['高雄・星港跨海橋','Kaohsiung · Starport'],['花蓮・斷崖霧線','Hualien · Mistline'],['大阪・環灣隧道','Osaka · Bayside'])
import {fleet21} from './black21/fleet.mjs'
fleet21(cars)
const blueprints=JSON.parse(readFileSync(new URL('../skins/source/coachwork.json',import.meta.url))).cars
if(Object.keys(blueprints).length!==Object.keys(cars).length)throw Error('missing body profiles')
// The physical atlas layout is editable in the source files. Never assign wraps by catalogue order.
const originals=new Map()
const claimed=new Set()
for(let panel=0;panel<=24;panel++){
 if(panel===4)continue // four optional, recolourable workshop finishes
 const page=JSON.parse(readFileSync(new URL('../skins/source/panel'+panel+'.json',import.meta.url)))
 if(page.file!=='app/art/lacquer/panel'+panel+'.png'||page.strips?.length!==4)throw Error('Invalid sheet '+panel)
 page.strips.forEach(({id,name,focus},row)=>{
  if(panel===22&&row===3&&id===null)return
  const car=cars[id]
  if(!car||originals.has(id)||claimed.has(name[0]))throw Error('Invalid or duplicate livery '+id)
  if((panel<4)!==(car.source==='legend')||panel<4&&car.owner!==4*panel+row)throw Error('Driver identity mismatch '+id)
  if(!Array.isArray(focus)||focus.length!==2||!focus.every(x=>Number.isFinite(x)&&x>0&&x<1))throw Error('Missing focus '+id)
  originals.set(id,{panel,row,name,focus})
  claimed.add(name[0])
 })
}
for(const c of Object.values(cars)){
 const plan=blueprints[c.id]
 c.livery=originals.get(c.id)
 if(!c.livery)throw Error('Original art required for '+c.id)
 if(!plan)throw Error('unknown body '+c.id)
 c.body=c.id
 c.shell={belt:plan.belt,hood:plan.base*.5+plan.fore+plan.windshield,name:plan.name,shape:plan.shape,base:plan.base,fore:plan.fore,aft:plan.aft,width:plan.width,height:plan.height,length:plan.base+plan.fore+plan.aft,head:plan.head,tail:plan.lamps,feature:plan.feature}
}
import {campaign} from './black21/story.mjs'
const data={black21:campaign(),stories,league,teams,places,slots,tiers,cars,missions,weeks,decals,npc,endings,tour,scenery}
writeFileSync(new URL('../app/data/catalog.json',import.meta.url),JSON.stringify(data,null,1)+'\n')
console.log('missions',missions.length,'cars',Object.keys(cars).length)

