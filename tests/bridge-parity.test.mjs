// 兩個平台的原生橋接不能在這台電腦實跑，這裡守住最容易弄丟成績的幾條規則。
import test from 'node:test';import assert from 'node:assert/strict';import {readFileSync,existsSync} from 'node:fs'
const swift=readFileSync(process.env.NL_SWIFT||'ios/Nightline.swift','utf8'),game=readFileSync(process.env.NL_GAME||'app/main.gd','utf8'),path=process.env.NL_JAVA||'android/NightlineBridge.java',java=existsSync(path)?readFileSync(path,'utf8'):null
const body=(text,start)=>{const i=text.indexOf(start);assert.notEqual(i,-1,start);let depth=0;for(let k=text.indexOf('{',i);k<text.length;k++){if(text[k]==='{')depth++;if(text[k]==='}'&&!--depth)return text.slice(i,k+1)}}
test('leaving a race keeps saved results and ad events',()=>{
 const stop=body(swift,'func stop()');assert.doesNotMatch(stop,/pending\s*=\s*\[\]/);assert.match(stop,/pending\.removeAll \{ raceTypes/)
 assert.match(swift,/raceTypes: Set<String> = \["state", "start", "replay", "wait", "practice", "error"\]/)
 if(java){const s=body(java,'private void stop()');assert.doesNotMatch(s,/pending\.clear/);assert.match(s,/pending\.removeIf\(packet -> packet\.kind != KEEP\)/)}
})
test('every request the game sends is handled on both platforms',()=>{
 const ops=new Set([...game.matchAll(/native\(\{"op":"(\w+)"/g)].map(m=>m[1])),online=new Set(['auth','pair','betaGarage','betaDraw','report'])
 assert.ok(ops.has('hold')&&ops.has('stop')&&ops.has('race'))
 for(const op of ops){if(op==='report')continue;assert.match(swift,new RegExp('case "'+op+'"'),'iPhone '+op);if(java&&!online.has(op))assert.match(java,new RegExp('case "'+op+'"'),'Android '+op)}
})
test('a full phone is reported as such, never as a broken save',()=>{
 assert.match(body(swift,'func deviceCareer('),/catch \{\s*emit\(\["type":"deviceResult","payload":\["error":"space"\]\]\)/)
 if(java)assert.match(body(java,'private void runCareer('),/careerError\("space"\)/)
 assert.match(game,/"space":\[/)
})
test('one career request at a time on Android, and only the ad callback may credit a ticket',()=>{
 assert.match(swift,/action\["op"\] as\? String != "adReward"/)
 if(!java)return
 assert.match(body(java,'private void nextCareer()'),/if \(saving \|\| jobs\.isEmpty\(\)\) return;/);assert.match(java,/"adReward"\.equals\(action\.optString\("op"\)\)\) failCareer\("invalid"\)/)
})
test('requests queue behind an unread one',()=>{assert.match(body(game.replace(/func flush_outbox\(\):([^]*?)\nfunc /,'func flush_outbox(){$1}\nfunc '),'func flush_outbox()'),/FileAccess\.file_exists\(REQUEST\)/)})
