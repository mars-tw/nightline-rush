// Each row is a point-to-point road book. Bearings are absolute, in degrees.
// Five districts measured along the centreline. The signed apex sets the
// direction of the tight line. No mission seed can shorten a district.
const books=[
 [10800, 64,'碼頭東路|燈巷折返|跨港高架|防波堤彎|外港長堤','East Pier|Lantern Alley|Port Viaduct|Breakwater|Outer Quay',[17,-29,34,-18,6]],
 [10950,-71,'山腳坡道|雙髮夾|山腰稜線|林間急降|谷底出口','Foothills|Double Hook|Ridgeline|Forest Drop|Lower Pass',[-22,33,6,-31,8]],
 [11100, 58,'南岸|岬灣連彎|迎風大道|沙洲回旋|北岸','South Beach|Cape Esses|Windward|Sandbank|North Beach',[28,9,-30,19,-8]],
 [10750,-63,'城郊|白牆小徑|石橋長廊|屋簷彎|西廊出口','Outskirts|White Walls|Stone Bridge|Eaves Bend|West Gallery',[-9,-30,18,36,-12]],
 [10850, 70,'松林口|樹影交錯|林場直道|針葉迴旋|下坡林道','Pine Gate|Shaded Esses|Mill Road|Needle Eye|Descent',[14,-34,-11,29,10]],
 [11050,-66,'霧岸|船塢窄彎|岸邊堤道|潮汐彎|灣口','Fog Bank|Dry Dock|Seawall|Tidal Hook|Bay Mouth',[-26,7,31,-28,18]],
 [11200, 61,'西碼頭|匝道群|天際高架|貨場切彎|貨運幹道','West Pier|Interchange|Skyway|Freight Hook|Trunk Road',[35,-7,-25,14,-14]],
 [10700,-73,'冰河谷|冷杉連彎|谷地公路|極光折線|北坡','Glacier|Fir Esses|Valley Road|Aurora Chute|North Slope',[-34,26,12,-14,24]],
 [10900, 74,'黑峰山腳|暗礁急彎|山脊快線|夜鷹彎|峰頂稜線','Lower Apex|Reef Switch|Ridge Sprint|Nighthawk|Summit',[8,37,-17,-29,7]],
 [11000,-68,'南崖|浪蝕彎|海天直線|斷層連彎|北岬','South Cliff|Surf Bend|Horizon|Fault Line|North Cape',[-17,38,-6,13,-24]],
 [10750, 72,'雪谷|背風連彎|高地直線|冰壁彎|雪線出口','Snow Basin|Lee Esses|High Plateau|Ice Wall|Snowline',[25,-14,-32,23,12]],
 [11250,-57,'南貨場|吊臂連彎|貨櫃長巷|船塢髮夾|七號泊位','South Yard|Crane Alley|Container Row|Slipway|Berth Seven',[-12,26,14,-38,9]],
 [11300, 60,'南錨地|風切匝道|跨海長橋|弦月彎|北引道','Anchorage|Crosswind|Long Span|Crescent|North Ramp',[19,12,-24,35,-11]],
 [10800,-69,'杉林口|霧林折線|林脊快道|樹隙彎|山谷出口','Cedar Gate|Mist Trail|Canopy Ridge|Clearing|Glen Exit',[-28,-9,37,-6,22]],
 [10950, 67,'街口|招牌巷|午夜高架|霓虹急彎|東區大道','Crossroads|Sign Alley|Midnight Rise|Neon Hook|East Avenue',[12,-35,24,9,-19]],
 [11150,-62,'港池|螺旋引道|星港長橋|橋塔彎|星港北岸','Inner Port|Spiral Ramp|Star Span|Pylon Bend|Far Shore',[-30,16,27,-19,4]],
 [10700, 73,'崖底|斷崖連彎|霧中稜線|回聲彎|離岸長坡','Cliff Base|Sheer Esses|Mist Crest|Echo Turn|Long Grade',[32,-22,9,-37,13]],
 [11050,-65,'沿灣路|隧道入口|海底快線|環灣切彎|出海口','Bayside|Portal|Subsea Express|Bay Cut|Estuary',[-18,34,-26,7,17]]
]
const clamp=(x,l,h)=>Math.max(l,Math.min(x,h))
function layout([length,apex,zh,en,bias],track){
 const width=length/5, sign=Math.sign(apex), names=en.split('|')
 const sectors=zh.split('|').map((s,i)=>({at:i*width,name:[s,names[i]]}))
 // Different rhythm for the approach, linked bends, high-speed run,
 // late apex and closing sweeper. Vary gaps and radii with the terrain.
 const lines=[
  [12,-16,25,4,-27,13,0],
  [27,-25,31,-19,24,-31,21,-14,0],
  [-13,14,0,0,21,-9,0],
  [15,-24,12,-38*sign,apex,-16*sign,18,0],
  [-24,29,-14,18,-8,0]
 ]
 const rows=[], bends=[]
 let d=0,prev=0,signature,straight,cut
 for(const [j,line] of lines.entries()){
  const spans=line.map((n,i)=>{
   const wiggle=((track*31+i*43+j*17)%35)-17
   if(j===2&&i===3)return [535+track*3,0,0]
   if(j===3&&i===4)return [34,177+wiggle,apex]
   let yaw=clamp(bias[j]+n*sign+(wiggle*.38),-57,57)
   if(i===line.length-1)yaw=0
   if(j===3&&i===3)yaw=-sign*(29+track%9)
   return [j===1?37+wiggle:65+wiggle,145+wiggle,Math.round(yaw)]
  })
  const stretch=width/spans.reduce((s,[a,b])=>s+a+b,0)
  for(const [i,[a,b,angle]] of spans.entries()){
   const gap=Math.round(a*stretch),span=i===spans.length-1?(j+1)*width-d-gap:Math.round(b*stretch)
   if(j===2&&i===3){straight=[d,gap];d+=gap;continue}
   const extra=j===2&&i===4?straight[1]:0
   rows.push([gap+extra,span,angle])
   d+=gap
   if(j===3&&i===4)signature=[d,span,sign]
   if(j===1&&i===2)cut=[d,span,Math.sign(angle-prev)]
   bends.push([d,span,prev*Math.PI/180,(angle-prev)*Math.PI/180])
   d+=span;prev=angle
  }
 }
 if(d!==length||!cut[2])throw Error('road book '+track)
 return {length,sectors,signature,straight,cut,rows,bends}
}
const all=books.map(layout)
export const roads={lengths:all.map(r=>r.length),pick:all.map((_,i)=>i),layouts:all.map(r=>r.rows),
 routes:all.map(({rows,bends,...r})=>r)}
export function course(track){return all[track]}
export function longDesign(cfg){
 const road=course(cfg.track)
 if(!road)throw Error('unknown circuit')
 const {sectors,signature,straight,cut}=road
 return {...cfg,arcade:2,bends:road.bends.filter(b=>b[0]<cfg.length+220),
  ...(cfg.length>=8000?{sectors,signature,straight,cut}: {})}
}
// Ceiling is applied to swept road distance, including inside lines, draft,
// nitro and exit boosts. Faster sectors compensate for the technical ones.
// A crossing tick is assigned to the sector in which it started.
export const pace=[1,.92,1.15,.88,1.09]
export function speedLimit(q,d){
 if(q.story31)return q.length/40.5
 if(!q.sectors)return 130
 const sector=clamp(Math.floor(d*5/q.length),0,4)
 const seconds=q.black21?.mode==='survive'?152:122
 return q.length*pace[sector]/seconds
}
export function extendCalendar(data){
 const free=data.missions.find(m=>m.id==='play0')
 free.title[1]='Free practice'
 for(const m of data.missions){
  if(m.goal==='choice')continue
  if(['m01','m02','m03','m04'].includes(m.id)){
   const i=m.order-1
   m.goal=['finish','drift','boost','finish'][i]
   m.title=[['港邊起步','First drive'],['彎中甩尾','Drift through a bend'],['出彎加速','Nitro exit'],['試試新配件','Test your build']][i]
   m.story=[['往左右滑動方向盤，開到終點。','Slide left or right to steer. Reach the finish.'],['轉彎時按住煞車，累計甩尾 30 公尺。','Hold Brake while turning. Drift 30 m in total.'],['出彎放開煞車，按一次氮氣。','Release Brake and use Nitro on the exit.'],['裝好引擎配件，再跑一場就能進飆車世界。','Fit an engine part and finish to enter Race World.']][i]
  }
  m.oldLength=m.length
  const road=all[m.ch]
  const story=m.kind==='main'||m.kind==='apex'
  if(story)m.story31=true
  m.length=story?3550+((m.stage+2*m.ch)%7)*50:road.length
  m.timeLimit=240
  const ratio=m.length/m.oldLength
  if(m.goal==='drift')m.driftGoal=Math.round((m.driftGoal??100)*ratio/10)*10
  if(m.id==='m02')m.driftGoal=30
  if(m.goal==='clean')m.cleanMax=Math.max(3,Math.round((m.cleanMax??2)*Math.sqrt(ratio)))
  const c=m.challenge
  if(!c)continue
  const old=c.marks
  if(c.goal==='zone'){
   const blocks=road.bends.filter(b=>Math.abs(b[3])>.56).map(([z,n])=>[z+8,z+n-8])
   const room=blocks.reduce((sum,[a,b])=>sum+b-a,0)
   c.target=Math.round(Math.min(c.target*ratio,room*.47)/10)*10
   c.marks=blocks
  }else{
   const count=Math.max(12,Math.round(old.length*ratio*.56))
   const candidates=road.bends.map(([z,n],i,arr)=>[z,(arr[i+1]?.[0]??m.length)-(z+n)])
   const straight=candidates.filter(([z,gap])=>gap>52&&z>300)
   if(c.goal==='speed'){
    c.marks=straight.map(([z,gap],i)=>[Math.max(200,Math.round(z+road.bends.find(b=>b[0]===z)[1]+gap*.8)),0])
   }else{
    c.marks=Array.from({length:count},(_,i)=>[Math.round(m.length*(i+1)/(count+1)),old[i%old.length][1]])
   }
   c.target=Math.max(1,Math.ceil(c.marks.length*Math.min(.8,c.target/old.length)))
  }
 }
 for(const d of data.tour)d.bends=all[d.ch].bends
 data.missions.push({...free,id:'play6',title:['衝刺賽','Sprint'],story:['約 45 秒，一口氣衝過終點。','One quick dash, about 45 seconds.'],length:3250,oldLength:3250,timeLimit:90})
}
