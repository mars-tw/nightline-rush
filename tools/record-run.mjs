import {profile,byId,C,setup} from '../server/domain.mjs'
import {drive} from '../tests/arcade-pilot.mjs'
import {makeRace,replay} from '../server/race.mjs'
import {writeFileSync,mkdirSync} from 'node:fs'
import {join} from 'node:path'
import assert from 'node:assert/strict'
const [dir='.cache/film',id='play0',car='c01',lane='-5.2',course]=process.argv.slice(2)
const m=byId[id],p=profile()
p.car=car
const spec=setup(p),track=Number(course??m.ch)
const {res,frames,inputs,grid,cfg,hits}=drive(m,{spec,lane:Number(lane),film:true,track})
assert.deepEqual(replay(makeRace(m,[{...spec,motion:2}],C.npc,track),inputs),res)
const packet={type:'start',you:0,initial:frames[0],delay:0,players:1,ranked:false,grid,cfg}
mkdirSync(dir,{recursive:true})
writeFileSync(join(dir,'run.json'),JSON.stringify({id,packet,frames}))
writeFileSync(join(dir,'inputs.json'),JSON.stringify({id,track,spec:{...spec,motion:2},inputs,res}))
console.log(res,hits)
for(const f of frames.filter(x=>x.tick%10===0&&x.tick<300)){
 const k=f.cars[0]
 console.log(f.tick/20,Math.round(k[0]),k[1],Math.round(k[2]*3.6),k[4],k[16],k[11],f.order.indexOf(0)+1)
}
