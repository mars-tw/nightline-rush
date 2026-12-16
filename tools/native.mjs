import {buildSync} from 'esbuild'
import {readFileSync,writeFileSync} from 'node:fs'
import {join} from 'node:path'
const dir=process.argv[2]||'release/ios'
const folder=join(dir,'NightlineRush')
const env=process.env
const ad=JSON.parse(readFileSync('store/admob.json','utf8'))
const internal=process.argv.includes('--testflight')
if(internal&&process.argv.includes('--store'))throw Error('Select TestFlight or App Store, not both')
const settings=[['NightlineEndpoint',env.NIGHTLINE_API||''],['GADApplicationIdentifier',env.ADMOB_APP_ID||ad.applicationId],['NightlineAdUnit',internal?'ca-app-pub-3940256099942544/1712485313':env.ADMOB_REWARDED||ad.unit]]
if(settings[0][1]&&!/^https:\/\/[a-z0-9.-]+$/.test(settings[0][1]))throw Error('Use an HTTPS origin')
if(settings.slice(1).some(([,v])=>v&&!/^ca-app-pub-\d+[~/]\d+$/.test(v)))throw Error('Invalid ad identifier')
if(process.argv.includes('--store')&&(!env.NIGHTLINE_API||!ad.ssvConfigured||!ad.applicationId||!ad.unit||settings.some(([,v])=>v.includes('3940256099942544'))))throw Error('Missing production configuration')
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
const info=join(folder,'NightlineRush-Info.plist')
const ids=JSON.parse(read('store/skadnetwork.json'))
if(!ids.includes('cstr6suwn9.skadnetwork')||ids.some(x=>! /^[a-z0-9]{10}\.skadnetwork$/.test(x)))throw Error('Invalid ad network list')
const adKeys='<key>GADDelayAppMeasurementInit</key><true/>\n<key>SKAdNetworkItems</key><array>'+ids.map(x=>'<dict><key>SKAdNetworkIdentifier</key><string>'+x+'</string></dict>').join('')+'</array>\n'
const plist=read(info).replace(/<key>NightlineTestFlight<\/key><true\/>\n?/g,'').replace(/<key>GADDelayAppMeasurementInit<\/key><true\/>\n<key>SKAdNetworkItems<\/key><array>[\s\S]*?<\/array>\n/,'').replace(/<key>(?:NightlineEndpoint|GADApplicationIdentifier|NightlineAdUnit)<\/key><string>[^<]*<\/string>\n?/g,'')
writeFileSync(info,plist.replace(/<\/dict>\s*<\/plist>/,(internal?'<key>NightlineTestFlight</key><true/>\n':'')+adKeys+settings.map(([k,v])=>'<key>'+k+'</key><string>'+v+'</string>').join('\n')+'\n</dict>\n</plist>'))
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
console.log('Xcode project prepared:',dir,'simulation bytes',js.length,'service',env.NIGHTLINE_API?'configured':'offline practice only')
