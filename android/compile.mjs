import {buildSync} from 'esbuild'
if (!process.argv[2]) throw new Error('Missing output path')
buildSync({entryPoints:['android/engine.mjs'],bundle:true,outfile:process.argv[2],globalName:'NL',format:'iife',target:['chrome80'],minify:true,legalComments:'none',charset:'ascii'})
