// SPDX-License-Identifier: AGPL-3.0-only
// 要測匯出包裡的運算核心就給 dummy.swift 的路徑，沒給就用現在的程式現場打包，不靠舊的匯出資料夾。
import {readFileSync} from 'node:fs'
import {buildSync} from 'esbuild'
export function compiledEngine(path){
 if(path)return readFileSync(path,'utf8')
 const js=buildSync({entryPoints:['ios/engine.mjs'],bundle:true,write:false,globalName:'NL',format:'iife',target:'safari16',minify:true}).outputFiles[0].contents
 return 'compiledSimulation = "'+Buffer.from(js).toString('base64')+'"'
}
