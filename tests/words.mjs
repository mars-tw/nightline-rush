// SPDX-License-Identifier: AGPL-3.0-only
// 把每一頁打開，讀出玩家真的看得到的字：中文版不能露出英文代號，字也不能被切掉。
// GODOT=<Godot 執行檔> node tests/words.mjs [app 資料夾] [輸出資料夾]
import {writeFileSync,readFileSync,mkdirSync} from 'node:fs'
import {resolve,join} from 'node:path'
import {spawnSync} from 'node:child_process'
import {C,byId,profile} from '../server/domain.mjs'
import {deviceAction,start,advance} from '../ios/engine.mjs'
import {allowed} from './words-list.mjs'
const app=resolve(process.argv[2]||'app'),out=resolve(process.argv[3]||'.cache/words');mkdirSync(out,{recursive:true})
const base={tour:1,series:1,chronicle:1,hull:1,handling:20}
let now=Date.now(),save='',serial=0
const act=(a,s=save)=>{now+=125000;const r=deviceAction(s,{...base,...a},'k'+(++serial),now);if(r.error)throw Error(a.op+' '+(a.id??a.index??'')+' '+r.error);save=r.data;return r.payload}
const fresh=structuredClone(act({op:'profile'}))
act({op:'draw',pool:0,count:100,target:'',week:fresh.clock.cycle});const drawn=structuredClone(act({op:'draw',pool:2,count:1,target:'',week:fresh.clock.cycle}))
// 什麼都有的存檔：每台車、每個關卡、每張貼紙，才打得開全部頁面。
const p=JSON.parse(save);p.cars=Object.keys(C.cars);p.decals=Object.keys(C.decals);p.wins=Object.fromEntries(C.missions.map(m=>[m.id,3]));p.gold=1234567;p.metal=9999;p.xp=49500;p.wallet=[0,88,88,8]
Object.assign(p,{cursor:80,team:0,ex:12,endings:[0,4,8],points:176,trust:80,rating:1180})
p.badges=['engine','signature'];p.tour=Object.fromEntries(C.tour.flatMap(t=>t.ids).map(id=>[id,{stars:3,score:12,tries:14,fastest:48.123}]))
p.equip=Object.fromEntries([...new Map(p.parts.map(v=>[v.slot,v.id]))])
C.black21.parts.slice(0,4).forEach((v,i)=>p.parts.push({id:900+i,t:4,slot:v.slot,src:'black21',model:'relic'+i,mods:v.mods,level:v.level}))
const d=p.campaign21;for(let i=0;i<80;i++)d.stars[i]=3
for(let i=0;i<8;i++){d.choice[i]=1+i%2;d.built.push(i);d.evidence.push(i)}
d.imperator=true;d.collection=[3,7,9];d.cosmetics=[1,2];save=JSON.stringify(p)
const rich=structuredClone(act({op:'profile'}))
const packs=[]
const race=(label,run,training=0)=>{const s=start({mid:run.mid,track:run.track,grid:[run]});s.you=0;const frames=[];for(let i=0;i<260;i++){const v=advance([i%60<44?0:16+(i%2?8:1)]);if(v.state&&i%13===0)frames.push(v.state);if(v.end)break}packs.push({label,id:run.mid,track:run.track,training,start:s,frames})}
const spec=ch=>({handling:20,motion:3,series:1,hull:1,era:'0'.repeat(16),id:'c01',stats:C.cars.c01.stats,pi:231,tour:1})
for(const [id,track,training] of [['play0',0],['play0',15],['play0',16],['play0',17],['play3',3],['play5',0,1],['play5',4,2],['m01',0],['tour11',9],['tour13',9],['tour21',10],['heat0',12],['d002',9],['d033',13]])race(id+'@'+track+(training?'#'+training:''),{mid:id,track,spec:spec()},training)
for(const i of [0,10,20,30,40,50,51,52,53,70,79]){const run=act({op:'bp',type:'start',index:i,loan:true,first:'c01',second:'c04'}).out;race('bp'+i,run)}
writeFileSync(join(out,'fixture.json'),JSON.stringify({fresh,drawn,rich,packs}))
const godot=process.env.GODOT;if(!godot)throw Error('GODOT 沒有設定')
const run=spawnSync(godot,['--headless','--audio-driver','Dummy','--path',app,'--script',resolve('tests/words.gd'),'--','url=http://127.0.0.1:9',out.replaceAll('\\','/')],{encoding:'utf8',windowsHide:true,timeout:1100000,maxBuffer:1e8})
writeFileSync(join(out,'godot.log'),run.stdout+run.stderr)
const errors=[...(run.stdout+run.stderr).matchAll(/SCRIPT ERROR.*|Parse Error.*/g)].map(x=>x[0]);if(errors.length)console.log(errors.slice(0,12).join('\n'))
const rows=JSON.parse(readFileSync(join(out,'words.json'),'utf8'))
const issues=[],seen=new Set()
for(const r of rows){
 const bad=r.lang===0?allowed(r.text):[]
 if(bad.length)issues.push(['英文',r.page,bad.join(' '),r.text])
 if(r.lang===1&&/[\u3400-\u9fff]/.test(r.text)&&!['繁中'].includes(r.text))issues.push(['中文混進英文版',r.page,'',r.text])
 if(r.fill>1)issues.push(['切字',r.page,r.fill.toFixed(2),r.text])
}
const list=issues.filter(x=>{const k=x[0]+x[3].replace(/\d+/g,'0');if(seen.has(k))return false;seen.add(k);return true})
writeFileSync(join(out,'issues.json'),JSON.stringify(list,null,1))
console.log('頁面',new Set(rows.map(r=>r.lang+r.page)).size,'文字',rows.length,'問題',list.length,'最滿',Math.max(...rows.map(r=>r.fill)).toFixed(3),'結束碼',run.status)
for(const x of list.slice(0,Number(process.env.SHOW||60)))console.log(x.join(' | '))
process.exitCode=list.length||errors.length||run.status?1:0
