// SPDX-License-Identifier: AGPL-3.0-only
// 中文版允許出現的英文：車名、外籍車手的名字、品牌、單位、級數。其他一律當成沒翻譯。
import {readFileSync} from 'node:fs'
const C=JSON.parse(readFileSync(new URL('../app/data/catalog.json',import.meta.url)))
const split=s=>s.match(/[A-Za-z][A-Za-z0-9'’]*/g)||[]
const names=new Set([...Object.values(C.cars).flatMap(c=>split(c.name)),...C.npc.flatMap(n=>split(n.name[0])),...C.weeks.flatMap(w=>w.parts.flatMap(p=>split(p.name)))])
const plain=new Set('NIGHTLINE RUSH Nightline Rush Game Center Google AdMob Gemini Lyria OpenAI Godot Engine MIT Noto Sans CJK TC Barlow Condensed SIL Open Font License github com mars tw nightline rush EN km h S SS A B C D E P V II App Language English GM'.split(' '))
export const allowed=text=>split(text).filter(w=>!names.has(w)&&!plain.has(w))
// 只要出現在畫面字串裡就是漏改：製作用語、系統代號、沒取名的關卡。
export const banned=['白模','素色看','素色模式','彩繪原圖','效能紀錄','看實色','HTTP ','Request failed','Practice unavailable','Privacy options unavailable','Server not configured',
 'LV. ',' LIVE   ','DEVICE   /','WORLD SERIES','LOST TAPES','RANKED','SPEC    /','SPEC  /','STARPORT','MISTLINE','BAYSIDE','DAMP','NPC PI','PI %d','PI   ','PI  ','PI 600','EVO  ','EXHIBITION','N I T R O','EXIT BOOST','SLIPSTREAM','NX-R      /','+10 MAT','BADGE','WEEKLY','DAILY','TAPE   ','TRAP  ',
 '排位','Ranked','Online rank','籌備中','coming later','改色材料','調校材料','Pigment']
