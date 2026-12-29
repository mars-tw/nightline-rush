// SPDX-License-Identifier: AGPL-3.0-only
import {readFileSync,writeFileSync} from 'node:fs'
const c=JSON.parse(readFileSync('app/data/catalog.json'))
const {acts,stages,parts,pieces,endings,prologue}=c.black21
const cars=acts.map(a=>c.cars[a.car])
const cast=c.npc.map(n=>[n.name[0],n.alias])
const routes=c.places.map(p=>p[0]),slots=c.slots.map(p=>p[0])
const audit=JSON.parse(readFileSync('release/black21/mission-audit.json'))
const story={acts,stages,parts,pieces,endings,prologue,cars,cast,routes,slots,tests:audit.rows}
const html=readFileSync(new URL('./guide.html',import.meta.url),'utf8')
writeFileSync('release/black21/index.html',html.replace('/*DATA21*/',()=>JSON.stringify(story).replaceAll('<','\\u003c')))
