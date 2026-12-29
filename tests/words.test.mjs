// SPDX-License-Identifier: AGPL-3.0-only
// 製作用語、系統代號和沒取名的測試關，不能再出現在玩家看得到的地方。雲端建置會跑這份。
// 逐頁打開畫面讀字的完整檢查在 tests/words.mjs，需要 Godot。
import assert from 'node:assert/strict'
import test from 'node:test'
import {readFileSync,readdirSync} from 'node:fs'
import {join} from 'node:path'
import {banned} from './words-list.mjs'
const root=process.env.WORDS_ROOT||'.',read=f=>readFileSync(join(root,f),'utf8').replaceAll('\r','')
const scripts=readdirSync(join(root,'app')).filter(f=>f.endsWith('.gd'))
// 實驗室和 TestFlight 專用的區塊在零售版會整段移除，玩家看不到。
const lab=/^func (beta_\w+|request_beta_draw|lab_readout|lab_driver|sim_capture|run_movie|qa_\w+)\([\s\S]*?(?=^func |^#|^var |(?![\s\S]))/gm
const words=text=>[...text.replace(lab,'').replace(/^\s*#.*$/gm,'').matchAll(/"((?:[^"\\\n]|\\.)*)"/g)].map(m=>m[1])
const C=JSON.parse(read('app/data/catalog.json'))
test('no production words or system codes in anything the game prints',()=>{
 for(const f of [...scripts.map(f=>'app/'+f),'ios/Nightline.swift'])for(const line of words(read(f)))for(const w of banned)assert(!line.includes(w),f+' 還有「'+w+'」：'+line)
 for(const f of ['app/data/catalog.json','server/public.mjs'])for(const w of banned.slice(0,11))assert(!read(f).includes(w),f+' 還有「'+w+'」')
})
test('stored codes are translated before they reach the screen',()=>{
 const main=read('app/main.gd')
 assert(!/\.source\.to_upper|\+\s*z\.src|\.alias\b/.test(main))
 for(const s of new Set(Object.values(C.cars).map(c=>c.source)))assert.match(main,new RegExp('"'+s+'":\\["[^"A-Za-z]+","[^"]+"\\]'),'車輛來源 '+s+' 沒有中文說法')
})
test('no unpainted model or wrap sheet view is reachable',()=>{
 for(const f of scripts)assert(!/\b(primer|clay|showing_print|kit_white)\b/.test(read('app/'+f).replace(/c\.get\("(clay|primer)",false\)/g,'')),f)
})
test('every race has a name of its own instead of a test number',()=>{
 for(const m of C.missions){
  assert(!/測試 ?\d|齒比測試|天候測試/.test(m.title[0])&&!/\btest \d|Gear test|Weather test/i.test(m.title[1]),m.id+' '+m.title)
  assert(!/[\u3400-\u9fff]/.test(m.title[1]+m.story[1]),m.id+' 英文版混了中文')
 }
 const tech=C.missions.filter(m=>m.kind==='tech')
 assert.equal(tech.length,27)
 for(const lang of [0,1])assert.equal(new Set(tech.map(m=>m.title[lang])).size,27)
})
test('native errors are reason codes with wording in both languages',()=>{
 const main=read('app/main.gd'),codes=[...read('ios/Nightline.swift').matchAll(/message\("([^"]+)"\)/g)].map(m=>m[1])
 assert(codes.length>=3)
 for(const c of codes)assert.match(main,new RegExp('"'+c+'":\\["[^"A-Za-z]+","[A-Z][^"]+"\\]'),c)
 for(const [,zh] of main.matchAll(/"(?:save|funds|tickets|locked|cooldown|expired|offline)":\["([^"]+)"/g))assert.match(zh,/[\u3400-\u9fff]/)
})
