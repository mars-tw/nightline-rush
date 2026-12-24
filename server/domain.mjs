import C from '../app/data/catalog.json' with {type:'json'}
export {C}
export const byId=Object.fromEntries(C.missions.map(m=>[m.id,m]))
export const guard=(ok,error='invalid')=>{if(!ok)throw Error(error)}
export const clamp=(v,a,b)=>Math.min(b,Math.max(a,v))
export const rand=()=>crypto.getRandomValues(new Uint32Array(1))[0]/4294967296
const day=86400000
const maxPi=[350,480,650,820,1000]
const bonus=[8,7,8,7,8,7,7,6,8]
const stats=[0,1,1,3,3,2,0,4,5]
const owned=(p,c)=>p.cars.includes(c)
const take=(a,r)=>a[Math.floor(r()*a.length)]
const list=(n,f)=>Array.from({length:n},(_,i)=>f(i))
export function clock(now,epoch){
 const d=Math.floor(now/day), cycle=Math.max(0,Math.floor((now-epoch)/(day*7)))
 // After the release calendar, rerun only non-retired drops.
 return {d,cycle,w:cycle%12+1,expiry:epoch+(cycle+1)*7*day,season:Math.floor(cycle/4),month:new Date(now).toISOString().slice(0,7),anniversary:cycle%52===0}
}
export function profile(){
 return {version:2,bodykits:{},tour:{},car:'c01',cars:['c01'],gold:5000,metal:20,xp:0,rating:1000,
  wallet:[100,3,5,0],pity:[0,0,0,0,0,0],draws:0,parts:[],serial:0,equip:{},paint:{},decals:[],
  wins:{},bests:{},trust:0,points:0,team:-1,cursor:1,ex:1,choice:0,endings:[],badges:[],
  ads:{d:-1,n:0,last:0},daily:{},weekly:{},season:{},grants:[],run:null}
}
function grant(p,id){if(!owned(p,id))p.cars.push(id);else p.metal+=12}
function badge(p,id){if(!p.badges.includes(id))p.badges.push(id)}
// SS+ parts (t 5) only come from ad tickets, so they roll exactly like SS parts.
function modifier(t,r){let lo=[0,1,3,3,4,4][t],hi=[0,3,5,7,9,9][t];return [Math.floor(r()*7),lo+Math.floor(r()*(hi-lo+1))]}
function part(p,t,slot,src,r,model=''){
 const id=++p.serial,mods=list([0,1,1,2,3,3][t],()=>modifier(t,r))
 const o={id,t,slot,src,model,mods,level:1}
 p.parts.push(o);return o
}
export function rotation(ctx){
 const a=C.weeks[ctx.w-1]
 if(ctx.cycle<12)return a
 return {...a,fleet:a.fleet.filter(x=>!C.cars[x].retired)}
}
// A phone clock can be turned back. Only a later day reopens the claims. A stored day far in the
// future means the clock used to be wrong: return to today and keep what was already claimed.
export function turn(was,now,slack=0){return !(was>=0)||now>was?'new':now<was-slack?'back':''}
export function refresh(p,c){
 p.tour??={};p.bodykits??={};p.version=2
 const ads=turn(p.ads.d,c.d,2),daily=turn(p.daily.d,c.d,2),weekly=turn(p.weekly.id,c.cycle,1),season=turn(p.season.id,c.season)
 if(ads==='new')p.ads={d:c.d,n:0,last:p.ads.last}
 if(ads==='back')p.ads={d:c.d,n:p.ads.n,last:Math.min(p.ads.last,c.d*day)}
 if(daily==='new')p.daily={d:c.d,n:0,drift:0,cars:[],online:0,claims:[]}
 if(daily==='back')p.daily.d=c.d
 if(weekly==='new')p.weekly={id:c.cycle,n:0,tracks:[],top:0,tech:0,claims:[],done:[]}
 if(weekly==='back')p.weekly.id=c.cycle
 if(season==='new')p.season={id:c.season,points:0}
 if(season==='back')p.season.id=c.season
 // Older builds paid missed draws in a pigment nothing could spend. Swap it for materials, one for one, and drop the field.
 if(p.ink>0)p.metal+=Math.floor(p.ink)
 delete p.ink
}
// A save that arrives as text can be cut short or edited. Accept it only when every field the game relies on makes sense.
export function restore(text){
 let p
 try{p=JSON.parse(text)}catch{throw Error('backup')}
 const ok=(v)=>guard(v,'backup'),whole=(v,hi=1e12)=>Number.isSafeInteger(v)&&v>=0&&v<=hi,plain=v=>!!v&&typeof v==='object'&&!Array.isArray(v)
 ok(plain(p));guard(!(p.version>2),'backup_new')
 ok([1,2].includes(p.version)&&Array.isArray(p.cars)&&p.cars.length>0&&p.cars.length<=Object.keys(C.cars).length&&new Set(p.cars).size===p.cars.length&&p.cars.every(id=>typeof id==='string'&&Object.hasOwn(C.cars,id))&&p.cars.includes(p.car))
 ok([p.gold,p.metal,p.xp,p.draws,p.serial,p.trust,p.points].every(v=>whole(v))&&whole(p.cursor,82)&&p.cursor>0&&whole(p.ex,14)&&Number.isInteger(p.team)&&p.team>=-1&&p.team<3)
 ok(Array.isArray(p.wallet)&&p.wallet.length===4&&p.wallet.every(v=>whole(v,1e6))&&Array.isArray(p.pity)&&p.pity.length===6&&p.pity.every(v=>whole(v,100)))
 ok(Array.isArray(p.parts)&&p.parts.length<20000&&p.parts.every(z=>plain(z)&&whole(z.id)&&whole(z.t,5)&&whole(z.slot,8)&&whole(z.level,10)&&z.level>0&&Array.isArray(z.mods)&&z.mods.length<=3&&z.mods.every(m=>Array.isArray(m)&&whole(m[0],6)&&whole(m[1],10)))&&new Set(p.parts.map(z=>z.id)).size===p.parts.length&&p.parts.every(z=>z.id<=p.serial))
 ok([p.wins,p.bests,p.equip,p.paint,p.ads,p.daily,p.weekly,p.season].every(plain)&&Object.entries(p.wins).every(([id,n])=>Object.hasOwn(byId,id)&&whole(n)))
 ok([p.decals,p.endings,p.badges,p.grants].every(Array.isArray)&&p.decals.every(id=>Object.hasOwn(C.decals,id)))
 // An unfinished race belongs to the other phone.
 p.run=null
 return p
}
export function adCredit(p,c,now,transaction){
 guard(typeof transaction==='string'&&transaction.length>0&&!p.grants.includes(transaction),'duplicate')
 guard(p.ads.n<5&&now-p.ads.last>=120000,'cooldown')
 p.ads.n++;p.ads.last=now;p.wallet[3]++;p.grants=[transaction,...p.grants.slice(0,19)]
}
// Ad-only cars and SS+ parts follow the same formula and ceiling as everything else.
// `ranked` and the zero `delta` stay for the online service and builds already installed.
export function setup(p,ranked=false,loan=0){
 const car=C.cars[p.car],s=(loan?[83,83,83,83,83,83]:car.stats).slice()
 let power=0
 if(!loan)for(const item of p.parts){
  const {id,slot,t,level,mods}=item
  if(p.equip[slot]!==id)continue
  const base=(bonus[slot]-[6,5,4,2,0,0][t])*(.5+level*.05)
  s[stats[slot]]+=base;power+=base
  for(const [k,v]of mods){
   const q= Math.min(v,9)*.1
   s[[1,1,3,2,3,5,4][k]]+=q;power+=q
  }
 }
 const cap=maxPi[car.tier], pi=Math.floor(loan||Math.min(cap,Math.round(car.pi+(cap-car.pi)*power/60)))
 return {id:loan?'loan':p.car,pi,base:pi,delta:0,stats:s.map(x=>+x.toFixed(3))}
}
// Only verified wins advance an opponent. Snapshot this on start so replay is stable.
export function storyProgress(p){
 return C.stories.roster.map(r=>r.ids.reduce((n,id,i)=>n===i&&p.wins[id]>0?n+1:n,0))
}
export function unlocked(p,m,c){
 if(!m)return false
 switch(m.kind){
 case 'main':return m.order===p.cursor&&(m.team<0||p.team===m.team)
 case 'side':return (m.person>=10?p.ex>m.person-8:p.cursor>1+Math.floor(m.person/2)*10||p.endings.length>0)
    &&(!m.stage||m.stage===1||p.wins['s'+String(m.person).padStart(2,'0')+(m.stage-2)])
 case 'tech':return !m.stage||p.wins['t'+m.slot+(m.stage-1)]
 case 'car':return owned(p,m.car)&&(!m.stage||(m.stage===1?p.wins['v'+m.car+0]>=3:p.wins['v'+m.car+1]))
 case 'special':return p.wins.ex12>0&&(m.stage!==4||c.anniversary)
 case 'event':return m.week===c.w
 case 'apex':return p.endings.some(x=>x<9)&&p.ex>=m.stage+1
 case 'chronicle':{
  if(m.requires)return p.wins[m.requires]>0
  if(p.wins[m.id]>0)return true
  const r=C.stories.roster[m.person]
  const n=storyProgress(p).filter(v=>v===4).length
  if(m.person===15)return p.ex>=10||n>=8&&[0,13,14].every(i=>p.wins[C.stories.roster[i].ids[3]]>0)
  return n>=r.need||(r.act===1&&p.cursor>20)||(r.act===2&&p.cursor>50)||(r.act===3&&p.ex>=2)
 }
 case 'contract':return !m.requires||p.wins[m.requires]>0
 case 'tour':return m.requires.every(id=>p.wins[id]>0)
 case 'open':return true
 }
}
function weighted(r,percentages){
 let n=r()*100
 for(const [i,pc]of percentages.entries()){n-=pc;if(n<0)return i}
 return percentages.length-1
}
export function draw(p,a,c,r=rand){
 const {pool:b,count:n,target}=a,slot=Math.min(3,b)
 guard(Number.isInteger(b)&&b>=0&&b<6&&([1,10].includes(n)||b===0&&n>0&&n<=100&&n===p.wallet[0])&&p.wallet[slot]>=n&&(b<3||n===1),'tickets')
 const week=rotation(c), results=[]
 p.wallet[slot]-=n
 for(let i=0;i<n;i++){
  p.pity[b]++
  if(b===0){
   p.draws++
   const idx=(!p.cars.some(k=>k[0]==='n')&&p.draws===30)?0:weighted(r,[2,5,10,13,5,15,25,25])
   if(idx>=4)results.push(part(p,8-idx,Math.floor(r()*9),'rookie',r))
   else{
    const id=idx===0?take(['n1','n2','n3'],r):take(Object.values(C.cars).filter(k=>k.source==='standard'&&k.tier===4-idx),r).id
    grant(p,id);results.push(id)
   }
   if(idx===0)p.pity[0]=0
  }else if(b<=2){
   const tier=p.pity[b]>=(b===1?60:30)?4:4-weighted(r,b===1?[1.5,6.5,22,40,30]:[3,12,30,35,20])
   if(tier===4)p.pity[b]=0
   if(b===2)results.push(part(p,tier,Math.floor(r()*9),'standard',r))
   else{const id=take(Object.values(C.cars).filter(k=>k.source==='standard'&&k.tier===tier),r).id;grant(p,id);results.push(id)}
  }else{
   const l=[week.fleet,week.parts.map(x=>x.id),week.stickers][b-3]
   guard(a.week===c.cycle&&l.includes(target),'rotation')
   if(p.pity[b]>=[8,4,2][b-3]||r()<[.12,.25,.5][b-3]){
    p.pity[b]=0
    if(b===3)grant(p,target)
    if(b===4){results.push(part(p,5,week.parts.find(x=>x.id===target).slot,'weekly',r,target));continue}
    if(b===5&&p.decals.includes(target)){p.metal+=5;results.push('metal5');continue}
    if(b===5)p.decals.push(target)
    results.push(target)
   }else if(b===4){p.metal+=5;results.push('metal5')}
   else{p.metal+=3;results.push('metal3')}
  }
 }
 return results
}
export function passed(m,res){
 if(m.challenge)return Number.isFinite(res.score)&&res.score>=m.challenge.target&&(!m.challenge.place||res.place<=m.challenge.place)
 return {finish:true,podium:res.place<=3,win:res.place===1,drift:res.drift>=100,clean:res.hits<=2,boost:res.boost>=1}[m.goal]===true
}
const uniq=(l,x)=>{if(!l.includes(x))l.push(x)}
export function finish(p,m,res,c,players=1,ranked=false,r=rand){
 guard(res.time>0&&res.place>=1&&res.place<=6)
 const {id,kind:k,stage:j}=m, first=!p.wins[id],ok=passed(m,res)
 let bonus=0,unlock='',earned=0,starGain=0,record=false
 if(k==='chronicle'){
  guard(unlocked(p,m,c)&&res.track===m.ch,'locked')
  if(ok&&first){
   bonus=m.bonus
   if(m.prize){
    grant(p,m.prize);unlock=m.prize
    badge(p,'driver-'+m.person)
   }
  }
 }
 if(k==='contract'){
  guard(unlocked(p,m,c)&&res.track===m.ch,'locked')
  if(ok&&first){
   bonus=j?3600:1400
   if(m.prize){
    grant(p,m.prize);unlock=m.prize;badge(p,'keys-'+m.person)
   }
  }
 }
 if(k==='tour'){
  guard(unlocked(p,m,c)&&res.track===m.ch&&Number.isInteger(res.score)&&res.score>=0,'locked')
  p.tour??={}
  const saved=p.tour[id]??={stars:0,score:0,tries:0,fastest:0}
  saved.tries++
  saved.score=Math.max(saved.score,res.score)
  if(ok){
   record=!saved.fastest||res.time<saved.fastest
   if(record)saved.fastest=res.time
   const clean=res.hits<=2
   const expert=m.goal==='zone'?res.score>=Math.ceil(m.challenge.target*1.4):res.score>=Math.min(m.challenge.marks.length,m.challenge.target+1)
   earned=1+Number(clean)+Number(expert)
   starGain=Math.max(0,earned-saved.stars)
   saved.stars=Math.max(saved.stars,earned)
   bonus=first?m.bonus:0
   p.metal+=starGain*3
   if(first){
    if(m.prize){grant(p,m.prize);unlock=m.prize;badge(p,'tape-'+m.district)}
    else part(p,Math.min(4,m.district+2),m.slot,'tour',r,id)
   }
  }
 }
 const factor=k!=='open'?1:players===1?.4:m.id==='play1'?1:.4+.1*players
 const gold=bonus+Math.round((800+(6-res.place)*120)*factor)
 p.gold+=gold;p.xp+=Math.round(100*factor);p.metal+=Math.ceil(4*factor)
 const d=p.daily,w=p.weekly
 d.n++;d.drift+=Math.floor(res.drift);uniq(d.cars,res.car||p.car);w.n++;uniq(w.tracks,res.track??m.ch)
 if(res.place<=3)w.top++
 if(p.offline&&res.hits<=2)d.clean=(d.clean||0)+1
 if(players>=2){d.online++;if(ranked)p.rating=Math.max(0,p.rating+Math.round(24*((players+1)/2-res.humanPlace)/(players-1)))}
 p.bests[id]=Math.min(p.bests[id]||1e6,res.time)
 if(ok){
  p.wins[id]=(p.wins[id]||0)+1
  if(k==='main'){
   p.cursor++;p.points+=res.place===1?3:res.place<=3?2:1
   if(first){
    p.wallet[2]++;if(j===9)p.wallet[1]+=3
    if(m.order===10)grant(p,'story0')
    if(m.order===30)grant(p,'story'+(p.team+1))
    if(m.order===70)grant(p,'story4')
    if(j===9)part(p,[1,2,2,3,3,3,4,4][m.ch],[1,5,2,4,0,3,8,6][m.ch],'story',r,'M'+m.order)
    if(m.order===60||m.order===80)badge(p,id)
   }
   if(j===9&&p.draws===100){const x=['n1','n2','n3'].find(v=>!owned(p,v));if(x)grant(p,x)}
  }
  if(k==='tech'){w.tech++;if(first){p.metal+=12;if(j===2)part(p,3,m.slot,'tech',r,id)}}
  if(k==='side'&&first){p.trust+=5;badge(p,id);if(j===3)part(p,3,m.person%9,'side',r,id)}
  if(k==='event'&&!w.done.includes(id)){w.done.push(id);p.season.points+=10;badge(p,'season-'+c.cycle+'-'+j)
   if(j===7)part(p,4,c.w%9,'event',r,'E'+c.cycle)
   if(p.season.points===160)grant(p,'season'+c.season%3)}
  if(k==='car'){if(j!==0||p.wins[id]>=3)badge(p,id)}
  if(k==='special'){
   const label='cup-'+j+'-'+(j<2?c.cycle:j===2?c.month:c.season)
   if(!p.badges.includes(label)){badge(p,label);p.gold+=5000;p.metal+=10}
   if(j===3)p.season.cup=Math.min(p.season.cup||1e6,res.time)
  }
  if(k==='apex'){
   if(j+1===p.ex)p.ex++
   if([0,5,7,8].includes(j))badge(p,id)
   if(j===11){
    if(first)grant(p,'zero')
    if(!res.hits)badge(p,'signature')
    if(p.wins[id]>=3)badge(p,'engine')
    if(p.badges.includes('engine')&&p.badges.includes('signature'))badge(p,'beyond')
   }
  }
 }
 if(k==='chronicle'&&ok&&first&&storyProgress(p).every(v=>v===4))badge(p,'full-grid')
 return {gold,ok,first:ok&&first,...res,...(k==='contract'||k==='chronicle'?{unlock,bonus}:{}),...(k==='tour'?{bonus,unlock,earned,starGain,record,fastest:p.tour[id].fastest}:{})}
}
export function apply(p,a,c,now,r=rand){
 const item=p.parts.find(x=>x.id===a.id)
 switch(a.op){
 case 'draw':return draw(p,a,c,r)
 case 'bodykit':{
  guard(owned(p,a.id)&&Object.hasOwn(C.cars,a.id),'car')
  guard(Array.isArray(a.kit)&&a.kit.length===C.league.slots.length&&C.league.slots.every((n,i)=>Number.isInteger(a.kit[i])&&a.kit[i]>=0&&a.kit[i]<n))
  if(a.film!==undefined){
   guard(Number.isInteger(a.film)&&a.film>=0&&a.film<=5)
   p.films??={}
   p.films[a.id]=a.film
  }
  p.bodykits??={}
  p.bodykits[a.id]=a.kit.slice()
  break
 }
 case 'drive':guard(owned(p,a.id));p.car=a.id;break
 case 'tune':{
  guard(item);const price=250*item.level
  if(a.mode==='equip')p.equip[item.slot]=item.id
  else if(a.mode==='upgrade'){guard(item.level<10&&p.gold>=price&&p.metal>=2,'funds');p.gold-=price;p.metal-=2;item.level++}
  else if(a.mode==='roll'){guard(item.src!=='black21','locked');guard(p.metal>=8&&item.mods.length&&Number.isInteger(a.lock)&&a.lock>=-1&&a.lock<item.mods.length,'funds')
   item.mods=item.mods.map((v,i)=>i===a.lock?v:modifier(item.t,r));p.metal-=8}
  else if(a.mode==='scrap'){guard(item.src!=='black21','locked');guard(p.equip[item.slot]!==item.id);p.metal+=2+item.t;p.parts=p.parts.filter(x=>x!==item)}
  else throw Error('mode')
  break
 }
 case 'paint':{
  const {position,x,scale,angle,slot,decal,mirror,alpha}=a
  guard(p.decals.includes(decal)&&[0,1,2,3,4].includes(slot)&&[0,1,2,3].includes(position))
  guard([x,scale,angle,alpha].every(Number.isFinite)&&Math.abs(x)<=1&&scale>=.4&&scale<=2&&Math.abs(angle)<=180&&alpha>=.2&&alpha<=1)
  const entry=p.paint[p.car]??={active:0,sets:{}}
  entry.active=slot;entry.sets[slot]={position,x,scale,angle,decal,mirror:!!mirror,alpha};break
 }
 case 'team':guard(p.cursor===21&&p.team<0&&[0,1,2].includes(a.id));p.team=a.id;break
 case 'decision':guard(p.ex===10&&[0,1].includes(a.id));p.choice=a.id;p.ex=11;p.wins.ex10=1;break
 case 'end':{
  guard(p.cursor===81&&[0,1,2].includes(a.id))
  guard(a.id===2||(a.id===0?p.points>=180:p.trust>=15),'locked')
  uniq(p.endings,p.team*3+a.id);p.cursor=82;badge(p,'invite');break
 }
 case 'replay':guard(p.cursor===82);p.cursor=21;p.team=-1;p.points=50;break
 case 'legacy':guard(p.ex===13&&[0,1,2].includes(a.id));uniq(p.endings,9+a.id);p.ex=14;break
 case 'rookie':{
  guard(p.draws===100&&['n1','n2','n3'].includes(a.id)&&!owned(p,a.id)&&Object.keys(p.wins).filter(x=>x.startsWith('t')).length>=3*p.cars.filter(x=>x[0]==='n').length,'locked');grant(p,a.id);break}
 case 'claim':{
  const {daily:d,weekly:w}=p, i=a.id,arr=i<4?d:w
  guard(Number.isInteger(i))
  guard([d.n>=3,d.drift>=1500,d.cars.length>=2,p.offline?d.clean>=1:d.online>=1,w.n>=15,w.tracks.length>=5,w.top>=5,w.tech>=1][i]&&!arr.claims.includes(i),'locked')
  arr.claims.push(i)
  if(!i)p.gold+=3000
  if(i===1||i===6)p.metal+=i===1?10:30
  if(i===2||i===5)p.wallet[2]+=i===2?1:5
  if(i===3||i===4)p.wallet[1]+=i===3?1:5
  if(i===7)badge(p,'tech-'+c.cycle)
  break
 }
 default:throw Error('unknown')
 }
 return []
}
