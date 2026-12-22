import {createPreview} from '../server/preview.mjs'
import {spawn} from 'node:child_process'
import {mkdirSync} from 'node:fs'
import {resolve} from 'node:path'
if(process.platform!=='linux'||process.env.GITHUB_ACTIONS!=='true')throw Error('Hosted virtual display only')
const f=resolve('gallery')
mkdirSync(f,{recursive:true})
const host=createPreview()
host.server.listen(0,'127.0.0.1',()=>{
 const args=['--audio-driver','Dummy','--resolution','1440x810','--rendering-method','mobile','--rendering-driver','vulkan','--path','app','--script','../tests/black21-shots.gd','--quit-after','950','--','url=http://127.0.0.1:'+host.server.address().port,'token='+host.token('gallery'),f]
 const test=spawn(process.env.GODOT_BIN,args,{stdio:'inherit'})
 test.once('exit',code=>{host.close();process.exitCode=code})
})
