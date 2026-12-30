// SPDX-License-Identifier: AGPL-3.0-only
// The wire catalog retains its released titles and IDs. Test only the display layer.
import {test} from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'

const read=name=>readFileSync(new URL('../app/'+name,import.meta.url),'utf8').replaceAll('\r','')
const menu=read('menu.gd'), main=read('main.gd'), kit=read('kit.gd')
const words=JSON.parse(read('world_words.gd').split('const WORDS=')[1])
const modes=JSON.parse(menu.match(/const FREE=(\{[\s\S]+?\n\})/)[1])
const catalog=JSON.parse(read('data/catalog.json'))

test('free races share titles in all five locales, including results and track changes',()=>{
 assert.deepEqual(Object.keys(modes),['play0','play5','play3','play4'])
 assert.deepEqual(modes.play0,['六車競速','Six-car race'])
 const names=Object.entries(modes).map(([id,[zh,en]])=>{
  assert.ok(catalog.missions.some(x=>x.id===id&&x.kind==='open'))
  const titles=[zh,en,...words[zh]]
  assert.ok(titles.length===5&&titles.every(t=>t.trim()))
  return titles
 })
 for(let i=0;i<5;i++)assert.equal(new Set(names.map(row=>row[i])).size,4)
 assert.match(menu,/l\(FREE\["play0"\]\)/)
 assert.match(main,/menu\.race_title\(m\)/)
 assert.equal(menu.match(/k\.frame\(race_title\(g\.m\)/g)?.length,2)
 assert.equal(menu.match(/t\("換賽道","Change track"\),change_track/g)?.length,2)
 assert.match(menu,/if FREE\.has\(g\.m\.id\):free_id=g\.m\.id/)
})
test('the driving briefing and ticket labels use racing and garage terminology',()=>{
 const hans=Object.values(words).map(row=>row[2]).join('\n')
 assert.doesNotMatch(hans,/前方导入主线|演示文稿|部件券|存盘|脱机|座标|入帐/)
 assert.equal(words['前方匯入主線'][2],'前方汇入主线')
 assert.equal(words['用配件券（%d 張）'][2],'用配件券（%d 张）')
 assert.match(hans,/金色扫描门.*左边.*右边.*赛前简报/)
})
test('the tutorial and wrap gallery use the shared minimum touch height',()=>{
 assert.ok(Number(kit.match(/const HIT=(\d+)/)[1])>=48)
 assert.match(main,/meta\.coach_skip=kit\.place\([^\n]*,kit\.HIT\)/)
 assert.match(kit,/b\.custom_minimum_size=Vector2\(HIT,maxf\(HIT,h\)\)/)
 assert.match(read('yard.gd'),/k\.key\(wcol,[^\n]+print_album,"on",15\)/)
})
