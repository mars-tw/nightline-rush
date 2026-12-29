import {buildSync} from 'esbuild'
import {readFileSync,writeFileSync,readdirSync,rmSync,copyFileSync} from 'node:fs'
import {join} from 'node:path'
const dir=process.argv[2]||'release/ios'
const folder=join(dir,'NightlineRush')
const env=process.env
const ad=JSON.parse(readFileSync('store/admob.json','utf8'))
// The game itself talks to no server. NightlineSite is only where the privacy and support links open.
const settings=[['NightlineSite',env.NIGHTLINE_SITE||''],['GADApplicationIdentifier',env.ADMOB_APP_ID||ad.applicationId]]
if(settings[0][1]&&!/^https:\/\/[a-z0-9.-]+$/.test(settings[0][1]))throw Error('Use an HTTPS origin')
if(settings[1][1]&&!/^ca-app-pub-\d+~\d+$/.test(settings[1][1]))throw Error('Invalid ad identifier')
const read=p=>readFileSync(p,'utf8')
const js=buildSync({entryPoints:['ios/engine.mjs'],bundle:true,write:false,globalName:'NL',format:'iife',target:'safari16',minify:true}).outputFiles[0].contents
const swift=join(folder,'dummy.swift')
writeFileSync(swift,read('ios/Nightline.swift')+'\nprivate let compiledSimulation = "'+Buffer.from(js).toString('base64')+'"\n')
const cpp=join(folder,'dummy.cpp')
let code=read(cpp)
if(!code.includes('nightline_init();')){
 const source='void godot_apple_embedded_plugins_initialize() {'
 if(!code.includes(source))throw Error('Missing initializer')
 code=code.replace(source,'extern "C" void nightline_init();\n'+source+'\n    nightline_init();')
 writeFileSync(cpp,code)
}
// 引擎一開始就會佔住主執行緒，載入畫面要在那之前掛好
if(!code.includes('nightline_curtain();')){
 code+='\nextern "C" void nightline_curtain();\n__attribute__((constructor)) static void nightline_boot() { nightline_curtain(); }\n'
 writeFileSync(cpp,code)
}
// 開場主視覺：系統的啟動畫面和載入畫面用同一張，接起來看不出換手
const splash=join(folder,'Images.xcassets/SplashImage.imageset'),board=join(folder,'Launch Screen.storyboard')
for(const f of readdirSync(splash))if(/\.(png|jpg)$/.test(f))rmSync(join(splash,f))
copyFileSync('ios/launch.jpg',join(splash,'launch.jpg'))
writeFileSync(join(splash,'Contents.json'),JSON.stringify({images:[{filename:'launch.jpg',idiom:'universal'}],info:{author:'xcode',version:1}},null,1))
let screen=read(board);const mode=/(<imageView[^>]*contentMode=")[^"]*(")/
if(!mode.test(screen))throw Error('Launch screen changed')
writeFileSync(board,screen.replace(mode,'$1scaleAspectFill$2'))
const info=join(folder,'NightlineRush-Info.plist')
const ids=JSON.parse(read('store/skadnetwork.json'))
if(!ids.includes('cstr6suwn9.skadnetwork')||ids.some(x=>! /^[a-z0-9]{10}\.skadnetwork$/.test(x)))throw Error('Invalid ad network list')
const languages='<key>CFBundleLocalizations</key><array><string>zh-Hant</string><string>en</string><string>ja</string><string>ko</string><string>zh-Hans</string></array>\n'
const adKeys=languages+'<key>GADDelayAppMeasurementInit</key><true/>\n<key>SKAdNetworkItems</key><array>'+ids.map(x=>'<dict><key>SKAdNetworkIdentifier</key><string>'+x+'</string></dict>').join('')+'</array>\n'
const plist=read(info).replace(/<key>CFBundleLocalizations<\/key><array>[\s\S]*?<\/array>\n?/g,'').replace(/<key>GADDelayAppMeasurementInit<\/key><true\/>\n<key>SKAdNetworkItems<\/key><array>[\s\S]*?<\/array>\n/,'').replace(/<key>(?:NightlineSite|GADApplicationIdentifier)<\/key><string>[^<]*<\/string>\n?/g,'')
writeFileSync(info,plist.replace(/<\/dict>\s*<\/plist>/,adKeys+settings.map(([k,v])=>'<key>'+k+'</key><string>'+v+'</string>').join('\n')+'\n</dict>\n</plist>'))
const project=join(dir,'NightlineRush.xcodeproj/project.pbxproj')
let pb=read(project)
function add(after,text){if(!pb.includes(after))throw Error(after);pb=pb.replace(after,after+'\n'+text)}
if(!pb.includes('/* Nightline SPM */')){
 let products=[],pkgs=[]
 const keys=[['GoogleMobileAds','ads','13.13.0'],['GoogleUserMessagingPlatform','user-messaging-platform','3.1.0']]
 keys.forEach(([name,path,ver],i)=>{
  const id='D13CF3E23B122D4084AD00'+i
  const ref=id+'A',prod=id+'B',file=id+'C'
  pkgs.push(ref);products.push(prod)
  add('/* Begin PBXBuildFile section */',file+' = {isa = PBXBuildFile; productRef = '+prod+'; };')
  const phase=pb.match(/isa = PBXFrameworksBuildPhase;[^]*?files = \(/)[0]
  add(phase,file+',')
  add('objects = {',ref+' = { isa = XCRemoteSwiftPackageReference; repositoryURL = "https://github.com/googleads/swift-package-manager-google-mobile-'+path+'.git"; requirement = { kind = exactVersion; version = '+ver+'; }; };\n'+prod+' = { isa = XCSwiftPackageProductDependency; package = '+ref+'; productName = '+name+'; };')
 })
 pb=pb.replace('google-mobile-user-messaging-platform','google-user-messaging-platform')
 add('isa = PBXNativeTarget;','packageProductDependencies = ('+products.join(',')+',);')
 add('isa = PBXProject;','/* Nightline SPM */ packageReferences = ('+pkgs.join(',')+',);')
 if(!/isa = PBXSourcesBuildPhase;[^}]*dummy.swift/.test(pb))throw Error('Swift not compiled')
 writeFileSync(project,pb)
}
console.log('Xcode project prepared:',dir,'simulation bytes',js.length)
