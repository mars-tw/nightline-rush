// Keep the stable district names used by saves and sector gantries.
const districts=[
 ['碼頭東路|燈巷折返|跨港高架|防波堤彎|外港長堤','East Pier|Lantern Alley|Port Viaduct|Breakwater|Outer Quay'],
 ['山腳坡道|雙髮夾|山腰稜線|林間急降|谷底出口','Foothills|Double Hook|Ridgeline|Forest Drop|Lower Pass'],
 ['南岸|岬灣連彎|迎風大道|沙洲回旋|北岸','South Beach|Cape Esses|Windward|Sandbank|North Beach'],
 ['城郊|白牆小徑|石橋長廊|屋簷彎|西廊出口','Outskirts|White Walls|Stone Bridge|Eaves Bend|West Gallery'],
 ['松林口|樹影交錯|林場直道|針葉迴旋|下坡林道','Pine Gate|Shaded Esses|Mill Road|Needle Eye|Descent'],
 ['霧岸|船塢窄彎|岸邊堤道|潮汐彎|灣口','Fog Bank|Dry Dock|Seawall|Tidal Hook|Bay Mouth'],
 ['西碼頭|匝道群|天際高架|貨場切彎|貨運幹道','West Pier|Interchange|Skyway|Freight Hook|Trunk Road'],
 ['冰河谷|冷杉連彎|谷地公路|極光折線|北坡','Glacier|Fir Esses|Valley Road|Aurora Chute|North Slope'],
 ['黑峰山腳|暗礁急彎|山脊快線|夜鷹彎|峰頂稜線','Lower Apex|Reef Switch|Ridge Sprint|Nighthawk|Summit'],
 ['南崖|浪蝕彎|海天直線|斷層連彎|北岬','South Cliff|Surf Bend|Horizon|Fault Line|North Cape'],
 ['雪谷|背風連彎|高地直線|冰壁彎|雪線出口','Snow Basin|Lee Esses|High Plateau|Ice Wall|Snowline'],
 ['南貨場|吊臂連彎|貨櫃長巷|船塢髮夾|七號泊位','South Yard|Crane Alley|Container Row|Slipway|Berth Seven'],
 ['南錨地|風切匝道|跨海長橋|弦月彎|北引道','Anchorage|Crosswind|Long Span|Crescent|North Ramp'],
 ['杉林口|霧林折線|林脊快道|樹隙彎|山谷出口','Cedar Gate|Mist Trail|Canopy Ridge|Clearing|Glen Exit'],
 ['街口|招牌巷|午夜高架|霓虹急彎|東區大道','Crossroads|Sign Alley|Midnight Rise|Neon Hook|East Avenue'],
 ['港池|螺旋引道|星港長橋|橋塔彎|星港北岸','Inner Port|Spiral Ramp|Star Span|Pylon Bend|Far Shore'],
 ['崖底|斷崖連彎|霧中稜線|回聲彎|離岸長坡','Cliff Base|Sheer Esses|Mist Crest|Echo Turn|Long Grade'],
 ['沿灣路|隧道入口|海底快線|環灣切彎|出海口','Bayside|Portal|Subsea Express|Bay Cut|Estuary']
]
// Hand-authored route books, one per saved location. Dimensions are metres.
// [approach straight, arc length, unwrapped exit bearing in degrees, optional
//  fork setback]. The fork rejoins after the same setback on the next straight.
// Each grade vertex is [distance, elevation]. Bends use the two-metre grid in
// highway.gd. Never wrap the angles, including consecutive 180 degree turns.
const plans=[
 {seconds:60,kind:'street',signature:4,
  grade:[[0,0],[520,11],[950,1],[1870,27],[2340,7],[3720,4],[4250,0]],
  line:[[358,192,38],[96,148,-14],[44,150,-48],[178,244,78,70],[140,230,5],[608,144,-36],[40,180,32],
        [110,306,-90,72],[120,200,-9],[326,186,18],[126,124,0]]},
 {seconds:60,kind:'mountain',signature:3,
  grade:[[0,14],[460,45],[770,36],[2250,-92],[2920,-62],[3520,-95],[3740,-91]],
  line:[[272,172,-72],[156,194,90],[132,162,-83],[120,148,95],[146,150,-85],[132,170,71],[84,242,-55,72],
        [158,220,16],[54,150,-48],[92,128,-84],[86,258,45,76],[106,208,-4]]},
 {seconds:60,kind:'coast',signature:3,
  grade:[[0,1],[635,11],[1110,0],[1740,19],[3110,5],[3730,21],[4430,3]],
  line:[[450,244,58],[102,316,-61,76],[144,300,20],[94,266,76],[138,212,28],[366,252,-34],[84,118,-67],
        [158,242,59,88],[112,196,122],[104,164,76],[206,162,44]]},
 {seconds:60,kind:'street',signature:5,
  grade:[[0,0],[1140,39],[1560,19],[2140,33],[3160,-10],[4100,0]],
  line:[[338,172,-90],[296,182,0],[150,250,125,70],[154,164,35],[42,200,124],[110,184,34],[244,236,-90,76],
        [82,156,-8],[94,138,-78],[52,180,8],[224,140,56],[186,126,9]]},
 {seconds:60,kind:'mountain',signature:6,
  grade:[[0,0],[530,32],[980,15],[1420,48],[2470,-41],[2970,-57],[3520,-31],[3870,-45]],
  line:[[254,194,42],[54,202,-17],[128,238,110,76],[122,198,23],[70,130,-44],[98,172,113],[76,166,-52],
        [152,156,123],[102,152,-50],[82,230,79,72],[354,158,-4],[54,122,55],[74,132,6]]},
 {seconds:60,kind:'coast',signature:2,
  grade:[[0,-3],[830,12],[1320,-6],[2130,19],[2730,1],[3860,3],[4260,-4]],
  line:[[314,232,-72],[334,276,48,78],[108,222,119],[162,186,62],[20,150,16],[40,110,75],[94,240,-54,84],
        [144,198,-3],[196,278,-68],[248,244,-4],[322,142,32]]},
 {seconds:120,kind:'speed',signature:7,
  grade:[[0,0],[1150,26],[2440,4],[3200,37],[4780,18],[6640,34],[7600,6],[8750,14]],
  line:[[772,344,62],[212,308,-59,80],[174,260,-5],[212,322,24],[2546,428,-45],[96,206,-92],[152,310,29,82],
        [232,286,98],[88,250,48],[74,202,10],[530,272,44],[194,280,4]]},
 {seconds:120,kind:'mountain',signature:12,
  grade:[[0,7],[620,37],[1650,3],[2180,45],[3120,14],[3790,68],[5810,-110],[6430,-100],[7290,-126]],
  line:[[316,158,-61],[76,206,10],[130,280,-109,76],[232,186,-187],[102,206,-122],[120,172,-171],[660,292,-226],
        [228,224,-272],[222,190,-118],[190,168,-276],[152,162,-104],[198,156,-277],[148,146,-101],[102,158,-279],
        [94,222,-152,80],[120,190,-186],[62,160,-131],[190,218,-206],[216,238,-162]]},
 {seconds:180,kind:'extreme',signature:13,
  grade:[[0,0],[1150,43],[2020,10],[3100,78],[3490,51],[4040,94],[6800,-144],[7630,-80],[8350,-108],[9280,-36],[10160,-78],[10800,-42]],
  line:[[318,220,68],[172,208,-25],[58,180,51],[272,258,176,78],[146,184,96],[82,250,33],[76,158,93],
        [34,150,33],[592,218,-38],[208,174,-100],[150,190,55],[162,198,-106],[196,158,64],[208,148,-116],
        [174,154,60],[172,166,-114],[186,154,58],[144,140,-122],[174,182,-32],[294,224,67],[78,186,14],
        [66,154,-50],[142,236,76,76],[176,174,138],[478,204,86],[132,170,13],[58,124,76],[168,190,34],
        [134,166,109],[88,144,58]]},
 {seconds:60,kind:'coast',signature:6,
  grade:[[0,2],[770,43],[980,28],[1730,71],[2050,49],[2960,17],[3380,42],[4010,10]],
  line:[[294,258,67],[94,224,-56,78],[106,236,22],[40,126,-11],[18,110,29],[16,84,-20],[62,174,-102],
        [206,256,28,78],[106,190,-47],[440,220,23],[60,158,-53],[26,158,36],[180,168,12]]},
 {seconds:120,kind:'mountain',signature:9,
  grade:[[0,0],[950,70],[1440,53],[2760,143],[5000,-56],[5740,-2],[6310,-47],[7050,-5],[7440,-32]],
  line:[[310,186,58],[90,234,-70,76],[142,184,10],[46,212,83],[118,162,18],[88,138,70],[496,212,145],
        [198,184,-11],[180,166,151],[216,156,-27],[150,176,140],[162,182,-32],[194,164,118],[154,260,-5,70],
        [156,212,53],[60,152,-14],[112,162,61],[46,162,-12],[408,202,15],[80,164,55],[154,210,1]]},
 {seconds:60,kind:'street',signature:7,
  grade:[[0,-1],[1210,9],[1940,2],[2470,10],[3210,1],[4210,1]],
  line:[[312,166,86],[218,174,1],[84,216,-127,78],[110,186,-43],[254,150,-135],[150,148,-49],[188,168,-143],
        [174,188,22],[118,250,-103,82],[124,156,-21],[304,132,53],[92,148,-9]]},
 {seconds:60,kind:'speed',signature:7,
  grade:[[0,0],[418,14],[1070,4],[1460,20],[2340,41],[3160,21],[3870,8],[4280,20],[4660,1]],
  line:[[304,232,-62],[112,276,56,88],[144,194,-3],[1344,214,-42],[78,190,5],[70,224,69],[96,280,-53,76],
        [144,198,-118],[148,180,-64],[86,146,-29]]},
 {seconds:60,kind:'extreme',signature:5,
  grade:[[0,1],[397,32],[770,18],[1110,52],[2810,-92],[3040,-77],[3470,-110],[3750,-90]],
  line:[[270,204,75],[90,240,-49,68],[92,148,-102],[96,164,49],[116,158,-111],[92,142,69],[148,144,-109],
        [118,134,68],[152,158,-99],[74,212,29,70],[154,166,-52],[44,118,7],[18,94,-52],[46,158,14]]},
 {seconds:60,kind:'street',signature:2,
  grade:[[0,0],[830,32],[1180,14],[1980,37],[3070,4],[3640,28],[4200,12]],
  line:[[302,208,84],[74,164,0],[56,182,87],[106,252,211,70],[160,174,127],[56,138,192],[70,176,108],
        [366,174,169],[86,230,44,80],[202,158,111],[120,164,31],[138,178,104],[46,220,52]]},
 {seconds:180,kind:'speed',signature:7,
  grade:[[0,0],[1130,34],[2480,12],[3220,45],[4200,20],[5810,47],[7080,28],[9010,14],[9790,41],[11020,10],[12300,23]],
  line:[[508,268,77],[204,308,-39,78],[202,274,-116],[126,250,-49],[72,202,7],[160,230,75],[3470,272,104],
        [1196,374,42],[90,202,-7],[106,298,118,76],[232,232,188],[134,186,128],[88,136,174],[460,338,131],
        [174,276,72],[88,244,119],[592,308,86]]},
 {seconds:120,kind:'mountain',signature:10,
  grade:[[0,0],[1040,63],[1920,25],[2510,80],[4630,-72],[5820,-41],[6610,-109],[7320,-87]],
  line:[[288,178,78],[72,148,21],[48,124,71],[24,108,18],[104,238,-108,78],[140,204,-20],[312,230,-93],
        [86,164,-28],[130,194,125],[222,174,-33],[226,152,139],[232,176,-20],[302,192,138],[106,210,57],
        [84,152,121],[42,128,49],[170,226,-80,76],[132,158,-15],[60,174,-87],[246,200,-22],[256,168,21],
        [198,142,-30]]},
 {seconds:60,kind:'coast',signature:5,
  grade:[[0,1],[840,18],[1740,-42],[2140,-38],[2950,14],[3590,-18],[4290,2]],
  line:[[534,284,-112,82],[150,188,-170],[204,208,-208],[94,160,-153],[38,148,-205],[310,304,-283],[142,284,-163,82],
        [86,246,-232],[54,220,-301],[134,212,-258],[148,142,-311]]}
]
const labels={
 street:['街道','Street'],coast:['海岸','Coast'],speed:['高速','High speed'],
 mountain:['技術山道','Technical'],extreme:['超難','Extreme']
}
const clamp=(x,l,h)=>Math.max(l,Math.min(x,h))
function layout({seconds,kind,signature:apex,grade,line},track){
 const [zh,en]=districts[track],names=en.split('|')
 const rows=[],bends=[],cuts=[]
 let length=0,bearing=0,signature,straight=[0,0]
 for(const [i,[gap,span,angle,pad]] of line.entries()){
  if(gap>straight[1])straight=[length,gap]
  const start=length+gap,delta=angle-bearing
  rows.push([gap,span,angle])
  bends.push([start,span,bearing*Math.PI/180,delta*Math.PI/180])
  if(i===apex)signature=[start,span,Math.sign(delta)]
  if(pad){
   if(gap<pad||!(line[i+1]?.[0]>=pad))throw Error('no room for fork on '+track)
   cuts.push([start-pad,span+2*pad,Math.sign(delta)])
  }
  bearing=angle;length=start+span
 }
 if(grade.at(-1)[0]!==length||!signature||cuts.length!==2)throw Error('road book '+track)
 const sectors=zh.split('|').map((s,i)=>({at:i*length/5,name:[s,names[i]]}))
 return {length,seconds,kind,difficulty:labels[kind],grade,sectors,signature,straight,cuts,cut:cuts[0],rows,bends}
}
const all=plans.map(layout)
export const roads={lengths:all.map(r=>r.length),pick:all.map((_,i)=>i),layouts:all.map(r=>r.rows),
 routes:all.map(({rows,bends,...r})=>r)}
export function course(track){return all[track]}
export function longDesign(cfg){
 const road=course(cfg.track)
 if(!road)throw Error('unknown circuit')
 const {grade,sectors,signature,straight,cut,cuts,seconds,kind,difficulty}=road
 return {...cfg,arcade:2,grade,bends:road.bends.filter(b=>b[0]<cfg.length+220),
  ...(cfg.length===road.length&&!cfg.story31?{sectors,signature,straight,cut,cuts,seconds,kind,difficulty}:{})}
}
// Guard against unrealistically fast sweep speeds without imposing the old
// two-minute minimum. The five sectors allow a faster middle straight.
// Survival is a timed elimination, with the last knockout at 150 seconds.
export const pace=[1.04,.94,1.12,.94,.99]
export function speedLimit(q,d){
 if(q.story31)return q.length/40.5
 if(!q.sectors)return 130
 if(q.black21?.mode==='survive')return q.length/160
 const sector=clamp(Math.floor(d*5/q.length),0,4)
 return q.length*pace[sector]/(.95*(q.seconds??course(q.track).seconds))
}
export function extendCalendar(data){
 const free=data.missions.find(m=>m.id==='play0')
 free.title[1]='Free practice'
 data.missions.find(m=>m.id==='play3').story=[
  '撞亮箱拿道具，點圖示使用。最多存兩個，甩尾、衝跳台和走密道還能拿到特別道具。',
  'Hit glowing crates. Tap an item to use it. Hold two, and earn specials from drifts, jumps and shortcuts.'
 ]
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
  m.length=story?3170+((m.stage+2*m.ch)%7)*30:road.length
  m.seconds=story?50:road.seconds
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
 data.missions.push({...free,id:'play6',title:['衝刺賽','Sprint'],story:['約 45 秒，一口氣衝過終點。','One quick dash, about 45 seconds.'],length:3250,seconds:45,oldLength:3250,timeLimit:90})
}
