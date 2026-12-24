// SPDX-License-Identifier: AGPL-3.0-only
// 每一場都要有自己的話，不能再靠拼句。
import assert from 'node:assert/strict'
import test from 'node:test'
import {readFileSync} from 'node:fs'
const C=JSON.parse(readFileSync('app/data/catalog.json'))
const shared=['tour','contract','chronicle']
test('every race has its own briefing in both languages and keeps side stories with their own driver',()=>{
 const own=C.missions.filter(m=>!shared.includes(m.kind))
 for(const lang of [0,1])assert.equal(new Set(own.map(m=>m.story[lang])).size,own.length)
 // 八十字以內，手機上最多三行。實際排版另外用無頭 Godot 檢查。
 for(const m of own)assert(m.story[0].length<=80,m.id)
 for(const m of C.missions.filter(m=>m.kind==='side'))assert(m.story[0].includes(C.npc[m.person].name[0].split(' ')[0])||m.title[0].startsWith(C.npc[m.person].name[0]),m.id)
})
test('restoration goals on the card use the same order as the rule that scores them',()=>{
 const card=readFileSync('app/black21.gd','utf8'),rule=readFileSync('server/black21.mjs','utf8')
 assert(rule.includes("['speed','brake','drift','grip'][j%4]"))
 assert(card.includes('[index%10%4]'))
})
