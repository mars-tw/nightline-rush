import {createPreview} from '../server/preview.mjs'
import {spawn} from 'node:child_process'
import {resolve} from 'node:path'
const api=createPreview()
api.server.listen(0,'127.0.0.1',()=>{
 const child=spawn(process.env.GODOT,['--headless','--max-fps','60','--audio-driver','Dummy','--path','app','--script','../tests/black21-wire.gd','--log-file',resolve('.cache/c21/link.log'),'--quit-after','13900','--','url=http://127.0.0.1:'+api.server.address().port,'token='+api.token('bp-session')],{stdio:'inherit',windowsHide:true})
 child.once('exit',code=>{api.close();process.exitCode=code})
})
