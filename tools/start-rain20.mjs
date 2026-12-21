// SPDX-License-Identifier: AGPL-3.0-only
// Invoked by the player only. The QA build and automated tests never run this launcher.
import {createPreview} from '../server/preview.mjs'
import {spawn} from 'node:child_process'
import {fileURLToPath} from 'node:url'
const host=createPreview(':memory:',Date.now,'tour-demo')
host.server.listen(0,'127.0.0.1',()=>{
 const token=host.token('player-0')
 const bin=fileURLToPath(new URL('../release/NightlineRush-Rain20.exe',import.meta.url))
 const game=spawn(bin,['--','url=http://127.0.0.1:'+host.server.address().port,'token='+token,'--tour','--arcade','--spec'],{stdio:'inherit'})
 game.once('error',err=>{console.error(err.message);process.exitCode=1})
 game.once('close',()=>host.close())
})
