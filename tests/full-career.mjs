// SPDX-License-Identifier: AGPL-3.0-only
// 從空存檔用遊戲自己的規則一路跑到最後：每一場都真的模擬、真的結算，途中領任務、看廣告、抽卡、換車、組車。
// node tests/full-career.mjs <存檔輸出資料夾> [engine 所在的專案，預設這一份] [只到第幾場主線] [free]
// 最後加 free 就完全不看廣告、不抽卡、不領任務，能借車的每一場都只開借來的車。
import {mkdirSync,writeFileSync} from 'node:fs';import {join,resolve} from 'node:path';import {pathToFileURL} from 'node:url'
import {drive,chase} from './arcade-pilot.mjs';import {drive21} from './black21-pilot.mjs';import {C,byId} from '../server/domain.mjs'
const [out='.cache/career',from='.',upto='80',mode='']=process.argv.slice(2),free=mode==='free';mkdirSync(out,{recursive:true})
const E=await import(pathToFileURL(resolve(from,'ios/engine.mjs')).href)
const base={tour:1,series:1,chronicle:1,hull:1,handling:20}
let save='',now=Date.UTC(2026,11,23,4),n=0,races=0,lost=0,payload;const seen={},stuck=[]
const act=(a,must=true)=>{const r=E.deviceAction(save,{...base,...a},'c'+(++n),now);if(r.error){if(must)throw Error(a.op+' '+(a.id??a.index??'')+' '+r.error);return null}save=r.data;payload=r.payload;return payload}
const lanes=[0,-4.55,4.55,-2.4,2.4,-1.2,1.2,3.4]
function run(id,loans=[true,false]){
 const m=byId[id];if(free&&loans[0])loans=[true]
 for(let k=0;k<lanes.length*loans.length;k++){
  const loan=loans[k%loans.length]&&['main','apex','tech','side','event','special','tour'].includes(m.kind);now+=130000
  const r=act({op:'start',id,loan,track:m.ch,motion:3}).out,lane=lanes[Math.floor(k/loans.length)],v=k%4<2?drive(m,{spec:r.spec,lane,track:r.track,film:k%5===4}):chase(m,r.spec,r.track,lane*.65);now+=v.res.time*1000+4000;races++
  const z=act({op:'finish',key:r.key,inputs:v.inputs,proofs:[]}).out;seen[m.kind]=(seen[m.kind]||0)+1;if(z.ok)return z;lost++
 }
 stuck.push(id);return null
}
const check=(name)=>{writeFileSync(join(out,name+'.json'),save);console.log(name.padEnd(8),'主線',payload.p.cursor-1,'車',payload.p.cars.length,'黑峰',Object.keys(payload.p.campaign21.stars).length,'場次',races,'重跑',lost,'金幣',payload.p.gold)}
act({op:'profile'});check('new')
if(!free)act({op:'draw',pool:0,count:100,target:'',week:payload.clock.cycle})
// 主線
while(payload.p.cursor<=Number(upto)&&payload.p.cursor<=80){
 if(payload.p.cursor===21&&payload.p.team<0){act({op:'team',id:0});check('team')}
 const m=C.missions.find(m=>m.kind==='main'&&payload.allowed.includes(m.id));if(!m){stuck.push('主線沒有下一場 '+payload.p.cursor);break}
 if(m.goal==='choice'){stuck.push(m.id+' 是選擇題');break}
 if(!run(m.id))break
 if(!free)for(let i=0;i<8;i++)act({op:'claim',id:i},false)
 if(!free&&payload.p.ads.n<5)act({op:'adReward'},false)
 if(payload.p.cursor===6)check('early')
}
// 黑峰
const stage=(i,elite=false)=>{for(let t=0;t<10;t++){now+=130000;const r=act({op:'bp',type:'start',index:i,elite,loan:true,first:'c01',second:'c04'}).out,v=drive21(r,[0,2.2,-2.2,3.6,-3.6][t%5]);now+=v.res.time*1000+4000;races++;const z=act({op:'finish',key:r.key,inputs:v.inputs,proofs:[]}).out;if(z.next){t=-1;continue}if(z.ok)return z;lost++}stuck.push('bp'+i+(elite?'精英':''));return null}
const last=Number(upto)>=80?80:35
for(let i=0;i<last;i++){if(!stage(i))break;if(i%10===4)act({op:'bp',type:'choice',index:i,option:1});if(i%10===9)act({op:'bp',type:'build',index:i})}
check('mid')
if(Number(upto)>=80){
 act({op:'end',id:2});for(const t of C.tour)for(const id of t.ids)run(id)
 for(const a of C.league.classes)for(const id of a.ids)run(id,[false])
 let guard=0;while(payload.p.ex<14&&guard++<20){if(payload.p.ex===10)act({op:'decision',id:1});else if(payload.p.ex===13){act({op:'legacy',id:0})}else if(!run('ex'+String(payload.p.ex).padStart(2,'0')))break}
 for(let pass=0;pass<4;pass++)for(const r of C.stories.roster)for(const id of r.ids)if(payload.allowed.includes(id)&&!payload.p.wins[id])run(id,[false])
 for(const i of [3,7,9])stage(i,true)
 act({op:'bp',type:'ending',option:0});check('late')
 console.log('列傳',C.stories.roster.filter(r=>r.ids.every(id=>payload.p.wins[id])).length,'/16  結局',payload.p.endings,'軒割關',payload.p.ex)
}
if(free)console.log('看過的廣告',payload.p.ads.n,'抽過',JSON.stringify(payload.p.pity));console.log('重跑',lost,'次');console.log('過不了的',stuck.length?stuck.join(' '):'沒有','場次',JSON.stringify(seen));process.exitCode=stuck.length?1:0
