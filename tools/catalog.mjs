import {readFileSync,writeFileSync} from 'node:fs'
import {duels34} from './duels34.mjs'
const split=s=>s.split('|'), pair=(z,e)=>[z,e], pad=n=>String(n).padStart(2,'0')
const teams=[['赤弦','Crimson Chord'],['蒼穹','Skyline Works'],['逆光','Afterlight']]
const places=[['台灣・基隆港','Keelung'],['日本・榛山','Haruna Ridge'],['澳洲・金岸','Gold Coast'],['義大利・白石城','Pietra'],['德國・松林環道','Pine Ring'],['英國・霧灣','Mist Bay'],['美國・港區高架','West Harbor'],['加拿大・極光谷','Aurora Valley'],['黑峰島','Black Apex']]
const npc=split('許岑|林曜|神谷蓮|星野凜|Ethan Cole|Sofia Rossi|Lukas Weber|Oliver Reed|Maya Brooks|Adrian Vale|Viktor|Reina|Dante|Zero|Selena|軒割').map((n,i)=>({
 name:[n,split('Cen Hsu|Yao Lin|Ren Kamiya|Rin Hoshino')[i]|| (i===15?'Xuan':n)],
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
const slots=[['引擎','Engine'],['渦輪','Turbo'],['變速箱','Gears'],['輪胎','Tyres'],['煞車','Brakes'],['懸吊','Springs'],['空力套件','Aero'],['輕量化','Weight'],['氮氣','Nitro']]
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
 for(let j=0;j<6;j++){
  const idx=6*i+j,id='d'+pad(idx+1)
  decals[id]={name:[themes[i]+' '+(j+1),words[i]+' '+(j+1)],color:colors[(i+j)%12],shape:j,theme:i,stat:(i+j)%6}
  stickers.push(id)
 }
 weeks.push({id:w,theme:[themes[i],words[i]],fleet,parts,stickers})
}
// 72 款痛貼拆分：28 款走任務（約四成，保證拿得到），44 款進痛貼抽卡獎池（稀有 24、史詩 14、傳說 6）。
const taskSpecs=[
 ...Array.from({length:8},(_,i)=>({kind:'chapter',target:i+1,label:['主線過完第 '+(i+1)+' 章','Clear story chapter '+(i+1)]})),
 ...[5,10,15,25,35,50].map(n=>({kind:'trust',target:n,label:['對手信任達 '+n+' 點','Reach '+n+' driver trust']})),
 ...[500,2000,5000,12000,25000].map(n=>({kind:'drift',target:n,label:['累計甩尾 '+n+' 公尺','Drift '+n+' m total']})),
 ...[2,5,8,12].map(n=>({kind:'streak',target:n,label:['達成 '+n+' 連勝','Reach a '+n+'-win streak']})),
 ...[1,3,6,10,15].map(n=>({kind:'weekly',target:n,label:['完成 '+n+' 場每週挑戰','Clear '+n+' weekly races']}))
]
const decalIds=Object.keys(decals)
const gachaRare=[],gachaEpic=[],gachaLegendary=[]
decalIds.forEach((id,idx)=>{
 const d=decals[id]
 if(idx<taskSpecs.length){
  d.via='task';d.rarity=1;d.pct=0.011;d.task=taskSpecs[idx]
 }else{
  d.via='gacha'
  const gIdx=idx-taskSpecs.length
  if(gIdx<24){d.rarity=1;d.pct=0.010;gachaRare.push(id)}
  else if(gIdx<38){d.rarity=2;d.pct=0.014;gachaEpic.push(id)}
  else{d.rarity=3;d.pct=0.020;d.adTier=true;gachaLegendary.push(id)}
 }
})
const gachaDecal={
 rates:[70,22,7,1],
 tenPullMinRarity:1,
 legendaryPity:60,
 shardYield:[2,10,25,60],
 shardCost:[0,30,80,150],
 common:[
  {id:'cm_coin500',kind:'gold',amount:500,name:['夜市零錢袋（500 金幣）','Night Market Pouch (500 cr)'],art:'icon_draws_on',tint:'ffcd6b'},
  {id:'cm_coin800',kind:'gold',amount:800,name:['加油站紅包（800 金幣）','Fuel Station Envelope (800 cr)'],art:'star',tint:'ffcd6b'},
  {id:'cm_mat3',kind:'metal',amount:3,name:['扳手備料組（3 份材料）','Wrench Spare Kit (3 mat.)'],art:'icon_garage_on',tint:'75ecfa'},
  {id:'cm_mat5',kind:'metal',amount:5,name:['車廠螺絲盒（5 份材料）','Shop Bolt Box (5 mat.)'],art:'icon_tasks_on',tint:'d5fa43'},
  {id:'cm_mini_cat',kind:'mini',stat:2,pct:0.005,name:['夜市貓掌小貼','Alley Cat Paw Sticker'],art:'check',tint:'ff9ec4'},
  {id:'cm_mini_gull',kind:'mini',stat:0,pct:0.005,name:['港灣海鷗小貼','Harbor Gull Sticker'],art:'road',tint:'75ecfa'},
  {id:'cm_mini_volt',kind:'mini',stat:1,pct:0.005,name:['閃電警示小貼','High-Volt Warning Sticker'],art:'flare',tint:'ffe066'},
  {id:'cm_mini_flag',kind:'mini',stat:4,pct:0.005,name:['終點方格小貼','Checkered Flag Sticker'],art:'finish',tint:'e8eef8'},
  {id:'cm_plate_carbon',kind:'plate',stat:3,pct:0.006,name:['碳纖黑車牌框','Carbon Plate Frame'],art:'plate_on',tint:'8da2be'},
  {id:'cm_plate_neon',kind:'plate',stat:5,pct:0.006,name:['霓虹青車牌框','Neon Cyan Plate Frame'],art:'key',tint:'55eeff'},
  {id:'cm_plate_port',kind:'plate',stat:2,pct:0.006,name:['基隆港紀念框','Keelung Port Frame'],art:'pin',tint:'ffcd6b'},
  {id:'cm_horn_port',kind:'horn',stat:1,pct:0.005,pitch:0.86,name:['港灣雙音喇叭','Harbor Twin Horn'],art:'lamp',tint:'75ecfa'},
  {id:'cm_horn_track',kind:'horn',stat:0,pct:0.005,pitch:1.18,name:['賽道電子喇叭','Circuit Synth Horn'],art:'knob_on',tint:'d5fa43'},
  {id:'cm_horn_retro',kind:'horn',stat:4,pct:0.005,pitch:1.04,name:['復古跑車嗶嗶','Retro Coupe Beep'],art:'icon_races_on',tint:'ff9b6b'},
  {id:'cm_nitro_sakura',kind:'nitroColor',stat:5,pct:0.006,color:'ff6eb8',name:['櫻粉氮氣焰','Sakura Pink Flame'],art:'nitro_go',tint:'ff6eb8'},
  {id:'cm_nitro_lime',kind:'nitroColor',stat:1,pct:0.006,color:'c8ff3d',name:['萊姆綠氮氣焰','Lime Volt Flame'],art:'nitro_on',tint:'c8ff3d'}
 ],
 rare:gachaRare,
 epic:gachaEpic,
 legendary:gachaLegendary
}
const bonuses={
 starterCar:'c06',
 partSlotStat:[0,1,1,3,3,2,0,4,5],
 freeCosmeticCap:0.05,
 adPowerCap:0.08,
 adPartExtraPct:0.025,
 adDecalPct:0.020,
 basicWraps:[5,1,2],
 paint:[
  {stat:-1,pct:0},{stat:0,pct:0.010},{stat:3,pct:0.010},{stat:2,pct:0.010},{stat:1,pct:0.010},
  {stat:5,pct:0.010},{stat:4,pct:0.010},{stat:0,pct:0.006,stat2:2,pct2:0.006},{stat:1,pct:0.006,stat2:5,pct2:0.006},{stat:4,pct:0.006,stat2:3,pct2:0.006}
 ],
 wheel:[{stat:-1,pct:0},{stat:1,pct:0.010},{stat:2,pct:0.010},{stat:3,pct:0.010},
  {stat:0,pct:0.010},{stat:4,pct:0.010},{stat:1,pct:0.005,stat2:3,pct2:0.005}],
 wing:[{stat:-1,pct:0},{stat:4,pct:0.010},{stat:3,pct:0.012},{stat:0,pct:0.008,stat2:3,pct2:0.008},
  {stat:0,pct:0.014},{stat:2,pct:0.008,stat2:4,pct2:0.008},{stat:3,pct:0.010,stat2:2,pct2:0.006}],
 aero:[{stat:-1,pct:0},{stat:2,pct:0.010},{stat:0,pct:0.010,stat2:1,pct2:0.005},
  {stat:3,pct:0.015},{stat:0,pct:0.015},{stat:4,pct:0.010,stat2:2,pct2:0.005},{stat:3,pct:0.010,stat2:0,pct2:0.005}],
 exhaust:[{stat:-1,pct:0},{stat:1,pct:0.010},{stat:0,pct:0.010},{stat:5,pct:0.010},
  {stat:0,pct:0.005,stat2:1,pct2:0.005},{stat:1,pct:0.005,stat2:4,pct2:0.005},{stat:1,pct:0.005,stat2:5,pct2:0.005}],
 hood:[{stat:-1,pct:0},{stat:1,pct:0.010},{stat:3,pct:0.010},{stat:2,pct:0.010},
  {stat:0,pct:0.010},{stat:4,pct:0.010},{stat:0,pct:0.005,stat2:5,pct2:0.005}],
 stripe:[{stat:-1,pct:0},{stat:1,pct:0.008},{stat:0,pct:0.008},{stat:2,pct:0.008}],
 film:[
  {stat:0,pct:0.012,basic:false,name:['車款痛繪','Signature Wrap']},
  {stat:4,pct:0.010,basic:true,name:['墨潮基本塗裝','Breaker Basic']},
  {stat:5,pct:0.010,basic:true,name:['閃電基本塗裝','Voltage Basic']},
  {stat:2,pct:0.012,basic:false,name:['花枝彩繪','Plum Bloom']},
  {stat:3,pct:0.012,basic:false,name:['銀鱗彩繪','Silver Scale']},
  {stat:-1,pct:0,basic:true,name:['原廠純色烤漆','Factory Solid']}
 ],
 founder:{stat:0,pct:0.008,stat2:2,pct2:0.008,name:['初代車手塗裝套組','Founder Edition Look']},
 kitSetMatchedPct:0.012,
 kitSetMixedPct:0.008,
 partSet4Pct:0.010,
 partSet6Pct:0.015
}
for(const [i,title] of ['Nightfall','Monsoon','Solar'].entries())car('season'+i,title,4,4+i,'season',838)
const storyline=[['港邊的計時器','Dockside timer'],['空白的榜首','The missing name'],['無燈試跑','After hours'],['贊助人的晚宴','The patron'],['缺頁的報告','The missing page'],['雨中的隊友','Rain check'],['第零號席位','Grid zero'],['最後一圈','The final lap']]
// Words live in briefings.txt, one hand-written line per race. Nothing here joins sentences together.
const briefings=new Map()
for(const row of readFileSync(new URL('./briefings.txt',import.meta.url),'utf8').split(/\r?\n/)){
 if(!row.trim()||row[0]==='#')continue
 const [id,...cells]=row.split('|'),text=cells.map(x=>x.split('~'))
 if(briefings.has(id)||![1,2].includes(text.length)||text.some(x=>x.length!==2||!x.every(v=>v.trim())))throw Error('Invalid briefing '+id)
 briefings.set(id,{story:text.at(-1),title:text.length>1?text[0]:null})
}
// 空的兩格每一關都有自己的關名，寫在 briefings.txt。
const stages=split('試車日||地方挑戰|六車資格賽|隊友領航||合約抉擇|積分衝刺|宿敵之戰|分站決賽')
const stageEN=split('Shakedown||Local rival|Qualifying|Team run||The offer|Points race|Rival duel|Final')
const goals=split('finish|boost|podium|podium|clean|finish|drift|podium|win|win')
function mission(id,kind,ch,stage,title,goal,extras={}){
 const brief=briefings.get(id)
 if(!brief)throw Error('Missing briefing '+id)
 const seed=[...id].reduce((a,b)=>(a*37+b.charCodeAt())%65521,13)
 const pi=[565,625,675,725,775,820,865,910,940][ch]+Math.round([60,50,50,50,45,45,45,50,45][ch]*(stage%10)/9)
 const skill=[54,60,66,72,78,83,88,93,95][ch]
 const miss=[13,11,9,8,6,5,4,3,2][ch]
 const rivals=Array.from({length:5},(_,i)=>(seed+i*3)%10)
 if(!brief.title&&!title?.every(s=>s&&!s.endsWith('· ')))throw Error('Missing title '+id)
 missions.push({id,kind,ch,stage,title:brief.title||title,story:brief.story,goal,seed,pi,skill,miss,rivals,rain:stage===5||ch===5,
   length:Math.min(5200,1450+ch*310+stage*105),team:-1,...extras})
}
for(let ch=0;ch<8;ch++)for(const t of (ch>=2&&ch<=5?[0,1,2]:[-1]))for(let j=0;j<10;j++){
 const [z,e]=storyline[ch],idx=ch*10+j+1
 const goal=t>=0&&[1,4,6].includes(j)?['drift','boost','clean'][t]:goals[j]
 const early=idx<=12?{length:2950+(idx-1)*30,...(goal==='clean'?{cleanMax:3}:{}),...(goal==='drift'?{driftGoal:125}:{})}:{}
 mission('m'+pad(idx)+(t<0?'':'abc'[t]),'main',ch,j,[z+' · '+stages[j],e+' · '+stageEN[j]],goal,{team:t,order:idx,...early,...(j===8?{rivals:[[1,2,4,5,6,7,8,9][ch]]}:{})})
}
const xz=split('黑金邀請函|無聲的追逐|毒蛇的陷阱|燃燒的直線|女王的山道|王者的領域|遺失的測試紀錄|黑手團六車決戰|十年前的紀錄|最後的車庫|帝王試駕|零號之巔')
const xe=split('Black invitation|Silent pursuit|Viper trap|Burning straight|Queen of the pass|King territory|Lost test log|Black Apex grid|Ten years ago|Last garage|Emperor trial|Summit zero')
for(let i=0;i<12;i++)mission('ex'+pad(i+1),'apex',8,i,[xz[i],xe[i]],split('finish|win|win|win|drift|win|podium|win|win|choice|finish|win')[i],{
 rivals:[[1,3,5,6,9],[13],[14],[12],[11],[10],[10,11,12,13,14],[10,11,12,13,14],[15],[],[15],[15]][i],...(i>=10?{skill:98,pi:1060,miss:2}:{})})
for(let i=0;i<16;i++)for(let j=0;j<3;j++){
 mission('s'+pad(i)+j,'side',Math.min(7,Math.floor(i/2)),j+1,npc[i].name,['finish','clean','win'][j],{person:i,rivals:j===2?[i]:[i,(i+1)%10,(i+3)%10].filter((x,k,a)=>a.indexOf(x)===k),rain:j===1})
}
const english=s=>s.replace('赤焰','Blaze').replace('夜鷹','Night').replace('雪狼','Wolf')
for(let i=0;i<9;i++)for(let j=0;j<3;j++)mission('t'+i+j,'tech',i%8,j,null,['boost','drift','clean'][j],{slot:i})
for(const c of Object.values(cars).filter(c=>['rookie','weekly'].includes(c.source)))for(let j=0;j<3;j++)
 mission('v'+c.id+j,'car',(c.model+j)%8,j,[c.name+' · '+['初識','熟練','精通'][j],english(c.name)+' · '+['Debut','Flow','Master'][j]],['finish','drift','win'][j],{car:c.id})
for(const w of weeks)for(let j=0;j<8;j++)mission('a'+pad(w.id)+j,'event',[1,2,5,7][(w.id-1)%4],j,
 w.theme.map((x,k)=>x+' · '+(k?['Trials','Challenge','Boss']:['活動賽','高手賽','首領賽'])[j===7?2:j>=5?1:0]+' '+(j+1)),
 ['finish','podium','boost','drift','clean','win','clean','win'][j],{week:w.id,...(j===7?{rivals:[10+w.id%6]}:{})})
for(const [i,t] of ['Sprint','Duel','Six-car race','Items','Trial'].entries())mission('play'+i,'open',i,0,[['自由練習','山道決戰','六車賽','道具狂飆','零號計時'][i],t],'finish',{rivals:i===1?[2]:i===4?[15]:[1,2,3,4,5],length:2300})
mission('play5','open',0,0,['同級追逐','Spec challenge'],'podium',{rivals:[2,1,4,3,15],length:2100,pi:600,skill:91,miss:6})
const endings=split('世界甩尾冠軍|雙王牌車隊|獨立挑戰者|原廠首席車手|世界車隊總冠軍|創立新車隊|平民車隊奇蹟|重建傳奇車隊|下一代車隊經理|帝王繼承者|自由的車手|真相重現').map((z,i)=>[z,split('Drift champion|Twin aces|Independent|Factory lead|Team champion|New garage|Miracle team|Legacy restored|Next manager|Heir to the throne|Free driver|Truth uncovered')[i]])
// One extra championship, two weekly trials, a monthly officers' race and the anniversary.
const specials=[
 ['軒割的試煉','Xuan’s trials','drift',[15]],
 ['帝王計時賽','Emperor clock','win',[15]],
 ['黑手團集結','Five officers','win',[10,11,12,13,14]],
 ['軒割盃','Xuan Cup','finish',[15]],
 ['零號紀念祭','Founders Festival','finish',[0,1,2,5,15]]
]
specials.forEach(([z,e,goal,rivals],j)=>mission('x'+j,'special',8,j,[z,e],goal,{rivals,pi:1000,skill:98,miss:2}))
if(briefings.size!==missions.length)throw Error('Unused briefing '+[...briefings.keys()].filter(id=>!missions.some(m=>m.id===id)))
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
// The route map on the briefing pages draws the same bends the race uses. The rules live in server/arcade.mjs.
import {roads,extendCalendar} from '../server/routes31.mjs'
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
import {paddock} from './paddock.mjs'
const guests=paddock(weeks,missions,decals,gachaDecal)
const data={black21:campaign(),guests,stories,league,roads,teams,places,slots,tiers,cars,missions,weeks,decals,gachaDecal,bonuses,npc,endings,tour,scenery,duels34}
extendCalendar(data)
writeFileSync(new URL('../app/data/catalog.json',import.meta.url),JSON.stringify(data,null,1)+'\n')
console.log('missions',missions.length,'cars',Object.keys(cars).length)

