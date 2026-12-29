// SPDX-License-Identifier: AGPL-3.0-only
// 每一頁在每種螢幕上量過：字級、按鈕大小、間隔、重疊、出界、切字，還有中文版漏出的英文。
// GODOT=<執行檔> node tests/layout.mjs [輸出資料夾] [尺寸,尺寸]
import {mkdtempSync,mkdirSync,readFileSync,writeFileSync,rmSync} from 'node:fs'
import {join,resolve} from 'node:path';import {tmpdir} from 'node:os';import {spawnSync} from 'node:child_process'
import {C} from '../server/domain.mjs'
import {deviceAction,start,advance} from '../ios/engine.mjs'
import {allowed,banned} from './words-list.mjs'
const out=resolve(process.argv[2]||mkdtempSync(join(tmpdir(),'nl-layout-'))),sizes=process.argv[3]||'';mkdirSync(out,{recursive:true})
const base={tour:1,series:1,chronicle:1,hull:1,handling:20};let now=Date.now(),serial=0
const act=(save,a)=>{now+=125000;const r=deviceAction(save,{...base,...a},'k'+(++serial),now);if(r.error)throw Error(a.op+' '+r.error);return r}
// 三種存檔：剛開始、中段、什麼都有
const fresh=JSON.parse(act('',{op:'profile'}).data);fresh.xp=100
const mid=JSON.parse(readFileSync('tests/saves-22/mid.json','utf8')),rich=JSON.parse(readFileSync('tests/saves-22/late.json','utf8'))
rich.cars=Object.keys(C.cars);rich.decals=Object.keys(C.decals);rich.wins=Object.fromEntries(C.missions.map(m=>[m.id,3]));Object.assign(rich,{gold:12345678,metal:99999,xp:49500,wallet:[88,88,88,8],cursor:80,team:0,ex:12,endings:[0,4,8],trust:80,points:176})
rich.tour=Object.fromEntries(C.tour.flatMap(t=>t.ids).map(id=>[id,{stars:3,score:12,tries:14,fastest:48.123}]))
const d=rich.campaign21;for(let i=0;i<80;i++)d.stars[i]=3;for(let i=0;i<8;i++){d.choice[i]=1+i%2;if(!d.built.includes(i))d.built.push(i);if(!d.evidence.includes(i))d.evidence.push(i)}
d.collection=[3,7,9];d.cosmetics=[1,2];d.imperator=true
const packs={};for(const [k,v] of Object.entries({fresh,mid,rich}))packs[k]=act(JSON.stringify(v),{op:'profile'}).payload
packs.drawn=act(JSON.stringify({...fresh,wallet:[100,9,9,9]}),{op:'draw',pool:0,count:100,target:'',week:packs.fresh.clock.cycle}).payload
const races=[],spec={handling:20,motion:3,series:1,hull:1,era:'0'.repeat(16),id:'c01',stats:C.cars.c01.stats,pi:231,tour:1}
const race=(label,run,training=0)=>{const s=start({mid:run.mid,track:run.track,grid:[run]});s.you=0;const frames=[];for(let i=0;i<240;i++){const v=advance([i%60<44?0:16+(i%2?8:1)]);if(v.state&&i%20===0)frames.push(v.state);if(v.end)break}races.push({label,id:run.mid,track:run.track,training,start:s,frames})}
for(const [id,track,training] of [['play0',0],['play0',15],['play3',3],['play5',0,1],['play5',4,2],['m01',0],['tour11',9],['tour13',9],['tour21',10],['heat0',12],['d033',13]])race(id+'@'+track,{mid:id,track,spec},training)
for(const i of [0,10,20,30,40,50,51,52,53,70,79]){const save=JSON.stringify({...rich,run:null});race('bp'+i,act(save,{op:'bp',type:'start',index:i,loan:true,first:'c01',second:'c04'}).payload.out)}
writeFileSync(join(out,'fixture.json'),JSON.stringify({packs,races}))
const home=join(out,'user');const run=spawnSync(process.env.GODOT,['--headless','--audio-driver','Dummy','--path','app','--script',resolve(process.env.TAPS?'tests/taps.gd':'tests/layout.gd'),'--','--out='+out.replaceAll('\\','/'),'--guard='+(process.env.GUARD||''),'--sizes='+sizes],{encoding:'utf8',windowsHide:true,timeout:1500000,maxBuffer:1e8,env:{...process.env,APPDATA:home}})
const log=run.stdout+run.stderr;writeFileSync(join(out,'godot.log'),log)
if(process.env.TAPS){console.log(log.split('\n').filter(l=>/^(連點|過|沒過|SCRIPT ERROR|Parse Error)/.test(l)).join('\n'));if(!process.argv[2])rmSync(out,{recursive:true,force:true});process.exit(run.status||/SCRIPT ERROR|Parse Error/.test(log)?1:0)}
const errors=[...log.matchAll(/SCRIPT ERROR.*\n.*|Parse Error.*|SHADER ERROR.*/g)].map(x=>x[0]);const r=JSON.parse(readFileSync(join(out,'layout.json'),'utf8'))
const words=[],seen=new Set();for(const w of r.words){if(seen.has(w.lang+w.text))continue;seen.add(w.lang+w.text)
 if(w.lang===0){const x=allowed(w.text);if(x.length)words.push(['中文版露出英文',w.page,x.join(' '),w.text])}
 if(w.lang===1&&/[\u3400-\u9fff]/.test(w.text)&&!w.text.includes('繁體中文'))words.push(['英文版混了中文',w.page,'',w.text])
 for(const b of banned)if(w.text.includes(b))words.push(['不該出現的字',w.page,b,w.text])}
const list=new Map();for(const x of r.issues){const k=[x.kind,x.page.replace(/\d+/g,'0'),x.size,x.text.replace(/\d+/g,'0')].join('|');if(!list.has(k))list.set(k,x)}
console.log('尺寸',r.sizes.join('、'));console.log('畫面',r.pages,'按鈕',r.buttons,'文字',r.labels,'最小字',r.least_font,'點，最小按鈕',r.least_button.map(v=>v.toFixed(1)).join('×'),'點，最小間隔',r.least_gap.toFixed(1),'點')
console.log('首頁能按的',r.home,'個');console.log('問題',list.size+words.length,'腳本錯誤',errors.length)
for(const x of [...list.values()].slice(0,Number(process.env.SHOW||50)))console.log(' ',x.kind,'|',x.size,'|',x.page,'|',x.text.replaceAll('\n','／').slice(0,90),'|',x.more)
for(const x of words.slice(0,30))console.log(' ',x.join(' | ').replaceAll('\n','／').slice(0,220));for(const e of [...new Set(errors)].slice(0,12))console.log(e)
if(!process.argv[2])rmSync(out,{recursive:true,force:true})
process.exitCode=list.size||words.length||errors.length||run.status?1:0
