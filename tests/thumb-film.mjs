// Record device races with two-thumb input. The Godot replay replays the gestures
// and rejects any mismatch between touch_drive.gd and these 20 Hz masks.
import {compiledEngine} from './compiled-engine.mjs'
import {readFileSync,writeFileSync} from 'node:fs'
import {runInNewContext} from 'node:vm'
import {curvature} from '../server/arcade.mjs'
import assert from 'node:assert/strict'
const swift=compiledEngine(process.argv[2])
const dir=process.argv[3]||'.cache/tour'
const sim={}
runInNewContext(Buffer.from(swift.match(/compiledSimulation = "([A-Za-z0-9+/=]+)"/)[1],'base64').toString(),sim)
const N=sim.NL,old=JSON.parse(readFileSync(dir+'/fixture.json')).finished.p
const video=[],proof=[]
let saved=JSON.stringify({...old,grants:[],run:null}),now=Date.UTC(2026,11,22)
function act(a){
 const x=N.deviceAction(saved,a,'drive'+now,now)
 assert(!x.error,x.error);saved=x.data;return x.payload
}
for(const track of [9,10,11,0,1,2,3,4,5,6,7,8]){
 const id='play5',car=['r01','r02','r03'][track-9]||'c01'
 const profile=act({op:'drive',id:car})
 const spec=act({op:'start',id,track,loan:false,motion:3,tour:1}).out.spec
 const packet=N.start({mid:id,track,grid:[{spec}]})
 packet.you=0;packet.delay=0
 const q=packet.cfg,frames=[],grip=(.84+.002*91)*(q.wet?.91:1)
 let tick,state=packet.initial,hold=0,slide=false,turn=0,exits=0,transfers=0,action=0
 while(state.tick<4200){
  const [d,x,v,side,slip,fuel]=state.cars[0]
  const ahead=curvature(q,d+v*.13),flow=Math.max(-9.6,Math.min(9.6,ahead*v*v*.23/grip))
  const target=d<58?-1.25:Math.max(-3.3,Math.min(3.3,curvature(q,d+23)*355))
  const request=(target-x)*.27-side*.048+flow/(14.6*(1-.23*Math.abs(slip)))
  if(state.tick%2===0)turn=Math.max(-4,Math.min(4,Math.round(request*4)))
  const corner=Math.abs(ahead)>.0026&&v>22
  const previous=action
  action=corner?1:(d>-5&&d<69||d>159&&Math.abs(ahead)<.0026)&&fuel>=4?2:0
  if(action===1){
   hold++
   if(v<14)slide=false
   else if(hold>=2&&Math.abs(turn)>=2&&v>=16)slide=true
  }else {hold=0;slide=false}
  if(previous===1&&action===2)transfers++
  const mask=(turn===0?0:(turn<0?1:2)+((4-Math.abs(turn))<<6))+(action===1?(slide?8:4):action===2?16:0)
  frames.push({...state,turn,action,mask})
  tick=N.advance([mask])
  if(state.cars[0][21]===0&&tick.state.cars[0][21]>0)exits++
  state=tick.state
  if(tick.end)break
 }
 assert.ok(tick.end&&tick.inputs.length)
 frames.push({...state,turn:0,action:0,mask:0})
 const key='drive'+now
 now+=90000
 const result=act({op:'finish',inputs:tick.inputs,key}).out
 assert.ok(Math.abs(result.time-state.cars[0][13])<.01)
 video.push({profile,id,packet,frames,track})
 proof.push({track,car,time:result.time,hits:result.hits,drift:result.drift,place:result.place,exits,transfers,ticks:state.tick,inputs:tick.inputs})
}
writeFileSync(dir+'/thumb-film.json',JSON.stringify(video))
writeFileSync(dir+'/thumb-inputs.json',JSON.stringify(proof))
console.table(proof.map(({inputs,...fields})=>fields))
