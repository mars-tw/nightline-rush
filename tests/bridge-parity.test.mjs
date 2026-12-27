// 兩個平台的原生橋接不能在這台電腦實跑，這裡守住最容易弄丟成績的幾條規則。
import test from 'node:test';import assert from 'node:assert/strict';import {readFileSync,existsSync} from 'node:fs'
const swift=readFileSync(process.env.NL_SWIFT||'ios/Nightline.swift','utf8'),game=readFileSync(process.env.NL_GAME||'app/main.gd','utf8'),path=process.env.NL_JAVA||'android/NightlineBridge.java',java=existsSync(path)?readFileSync(path,'utf8'):null
const body=(text,start)=>{const i=text.indexOf(start);assert.notEqual(i,-1,start);let depth=0;for(let k=text.indexOf('{',i);k<text.length;k++){if(text[k]==='{')depth++;if(text[k]==='}'&&!--depth)return text.slice(i,k+1)}}
test('leaving a race keeps saved results and ad events',()=>{
 const stop=body(swift,'func stop()');assert.doesNotMatch(stop,/pending\s*=\s*\[\]/);assert.match(stop,/pending\.removeAll \{ raceTypes/)
 assert.match(swift,/raceTypes: Set<String> = \["state", "start", "replay", "error"\]/)
 if(java){const s=body(java,'private void stop()');assert.doesNotMatch(s,/pending\.clear/);assert.match(s,/pending\.removeIf\(packet -> packet\.kind != KEEP\)/)}
})
test('every request the game sends is handled on both platforms',()=>{
 const scripts=['main','menu','yard','tour','black21','driver_book','photos35','events35'].map(f=>readFileSync('app/'+f+'.gd','utf8')).join('\n'),ops=new Set([...scripts.matchAll(/native\(\{"op":"(\w+)"/g)].map(m=>m[1]))
 for(const op of ['config','deviceCareer','race','input','pause','hold','stop','prepareAd','ad','privacy','shareShot'])assert.ok(ops.has(op),op)
 for(const op of ops){assert.match(swift,new RegExp('case "'+op+'"'),'iPhone '+op);if(java)assert.match(java,new RegExp('case "'+op+'"'),'Android '+op)}
})
test('pausing stops the race clock and leaving clears it, on both platforms',()=>{
 assert.match(swift,/case "pause": paused = true/);assert.match(swift,/!self\.waitingForScene,!self\.paused else \{return\}/);assert.match(body(swift,'func stop()'),/paused=false/)
 if(java){assert.match(java,/stepping \|\| paused\) return;/);assert.match(body(java,'private void stop()'),/paused = false/)}
})
test('the game runs without any server: no sign-in, no matchmaking, no requests of its own',()=>{
 const all=swift+['main','menu','yard','tour','kit','black21','driver_book','body_atlas','photos35','events35'].map(f=>readFileSync('app/'+f+'.gd','utf8')).join('\n')+(java||'')
 for(const word of ['GameKit','GKMatch','GKLocalPlayer','Game Center','HTTPRequest','WebSocket','URLSession','HttpURLConnection','ServerSideVerification','/api"'])assert(!all.includes(word),word)
 assert.match(readFileSync('app/export_presets.cfg','utf8'),/entitlements\/game_center=false/)
})
test('nothing about ads starts before the player asks for one',()=>{
 assert.equal((swift.match(/requestConsentInfoUpdate/g)||[]).length,1);assert.equal((swift.match(/refreshConsent\(\)/g)||[]).length,3)
 assert(!/refreshConsent|prepareAd\(\)|MobileAds/.test(body(swift,'func install()')))
 assert.equal((swift.match(/"op":"adReward"/g)||[]).length,1);assert.match(body(swift,'func showAd()'),/lastBonus==receipt[\s\S]*lastBonus=nil[\s\S]*"op":"adReward"/)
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
test('requests queue behind an unread one',()=>{assert.match(body(game.replace(/func send_one\(\):([^]*?)\nfunc /,'func send_one(){$1}\nfunc '),'func send_one()'),/FileAccess\.file_exists\(REQUEST\)/)})
test('iPhone 的比賽運算、存檔和收發不佔主執行緒',()=>{
 assert.match(swift,/let work = DispatchQueue\(label: "nightline\.bridge"/)
 assert.doesNotMatch(swift,/RunLoop\.main|Timer\(timeInterval/)
 assert.equal((swift.match(/makeTimerSource\(queue: (self\.)?work\)/g)||[]).length,2)
 // 廣告在主執行緒，送事件一律走 post，存檔回到佇列做
 const ads=swift.slice(swift.indexOf('// The consent status'),swift.indexOf('func invoke('));assert.doesNotMatch(ads,/[^.]\bemit\(/);assert.match(ads,/self\.work\.async \{ self\.deviceCareer/)
 for(const op of ['prepareAd','showAd','privacyOptions'])assert.match(swift,new RegExp('DispatchQueue\\.main\\.async \\{ self\\.'+op))
})
test('iPhone 的載入畫面在引擎編著色器前就掛好，準備好才收',()=>{
 const prep=readFileSync('tools/native.mjs','utf8')
 assert.match(swift,/@_cdecl\("nightline_curtain"\)/);assert.match(prep,/__attribute__\(\(constructor\)\)[^;]*nightline_curtain\(\)/)
 // 交出動畫之後主執行緒才會被佔住，所以一定要先送出
 const raise=body(swift,'func raise(');assert(raise.indexOf('page.play(')<raise.indexOf('CATransaction.flush()'));assert.match(raise,/Task\.sleep\(nanoseconds: 30_000_000_000\)[^]*?shared\.lower\(\)/)
 assert.match(swift,/case "shown":[^]*?LaunchCurtain\.shared\.lower\(\)/)
 assert.match(game,/func watch_shown\(\):[^]*?shown_frames>2:tell_shown\(\)/)
})
