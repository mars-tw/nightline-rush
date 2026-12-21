import {dirname,join} from 'node:path'
import {runInNewContext} from 'node:vm'
import {readFileSync,writeFileSync} from 'node:fs'
import assert from 'node:assert/strict'
const swift=readFileSync(process.argv[2]||'release/ios-8/NightlineRush/dummy.swift','utf8')
const source=Buffer.from(swift.match(/compiledSimulation = "([A-Za-z0-9+/=]+)"/)[1],'base64').toString()
const engine={}
runInNewContext(source,engine,{timeout:5000})
const N=engine.NL
const a=N.betaGarage(),target=a.targets[0],clone=x=>JSON.parse(JSON.stringify(x))
const r={initial:clone(a),credit:clone(N.betaCredit()),target}
r.draw=clone(N.betaDraw(target))
for(let i=0;i<7&&!N.betaGarage().cars.includes(target);i++){N.betaCredit();r.draw=clone(N.betaDraw(target))}
assert(N.betaGarage().cars.includes(target))
const car=N.car(target)
assert.equal(car.id,target)
const grid=N.start({mid:'play0',track:0,grid:[{spec:car}]})
r.practice={type:'practice',payload:N.guest(),start:{...grid,you:0}}
r.frames=[]
for(let i=0;i<170;i++){
 const key=i<9?1:i<38?16:i<61?0:i<75?138:i<95?74:16
 r.frames.push(N.advance([key]).state)
}
const session=N.deviceAction('',{op:'profile'},'first',Date.now())
r.device=session.payload
const attempt=N.deviceAction(session.data,{op:'start',id:'tour11',motion:3,tour:1,loan:true},'test',Date.now())
r.deviceRun=attempt.payload
r.tourStart={...N.start({mid:'tour11',track:9,grid:[{spec:attempt.payload.out.spec}]}),you:0}
writeFileSync(process.argv[3]||'.cache/frames7.json',JSON.stringify(r))
function careerRouteCount(){return session.payload.series===1?15:12}
const routes=Array.from({length:careerRouteCount()},(_,track)=>N.start({mid:'play0',track,grid:[{spec:N.car()}]}).cfg)
writeFileSync(join(dirname(process.argv[3]||'.cache/frames7.json'),'sections.json'),JSON.stringify(routes))
