import {writeFileSync} from 'node:fs'
import {resolve} from 'node:path'
import {spawn} from 'node:child_process'
import {createPreview} from '../server/preview.mjs'
import {profile,setup} from '../server/domain.mjs'
import {act21,init21} from '../server/black21.mjs'
import {start,advance} from '../ios/engine.mjs'
import {drive21} from './black21-pilot.mjs'
const now=Date.now()
const p=profile(),d=init21(p,now)
for(let i=0;i<80;i++){d.stars[i]=3;d.choice[i%8]=1}
const clips=[]
for(const i of [0,7,10,20,30,40,50,60,70,79]){
 if(i===79)d.series.n79=2
 const run=act21(p,{type:'start',index:i}, {},now,'test',setup)
 const sim=start({mid:run.mid,track:run.track,grid:[run]})
 const {res,inputs}=drive21(run,-3.3)
 const frames=[]
 for(const [v,n] of inputs)for(let j=0;j<n;j++){
   const data=advance([v])
   if(data.state.tick%40===0||data.end||data.state.black21.switch===24)frames.push(data.state)
 }
 clips.push({start:{...sim,you:0},frames,summary:{...res,index:i,stars:2,gold:1000,metal:2,ok:res.bp.ok,first:true}})
}
const f=resolve('.cache/c21/fixtures.json')
writeFileSync(f,JSON.stringify(clips))
const api=createPreview()
api.server.listen(0,'127.0.0.1',()=>{
 const t=api.token('test')
 const child=spawn(process.env.GODOT,['--headless','--audio-driver','Dummy','--path','app','--log-file',resolve('.cache/c21/ui-engine.log'),'--quit-after','1350','--script','../tests/black21-ui.gd','--','url=http://127.0.0.1:'+api.server.address().port,'token='+t,f],{stdio:'inherit',windowsHide:true})
 child.once('exit',code=>{api.close();process.exitCode=code})
})
