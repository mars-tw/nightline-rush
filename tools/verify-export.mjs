import {readFileSync,existsSync,statSync} from 'node:fs'
import {join} from 'node:path'
import {createHash} from 'node:crypto'
import {runInNewContext} from 'node:vm'
import assert from 'node:assert/strict'
import {C} from '../server/domain.mjs'
const base=process.argv[2]||'release/ios'
const read=path=>readFileSync(join(base,path),'utf8')
const pb=read('NightlineRush.xcodeproj/project.pbxproj')
const ad=JSON.parse(readFileSync('store/admob.json'))
const plist=read('NightlineRush/NightlineRush-Info.plist')
const swift=read('NightlineRush/dummy.swift')
assert.match(pb,/PRODUCT_BUNDLE_IDENTIFIER = org.example.nightlinerush;/)
assert.match(pb,/MARKETING_VERSION = 1\.0\.1;/)
const phase=pb.match(/isa = PBXSourcesBuildPhase;[^}]*/)[0]
for(const name of ['dummy.swift','dummy.cpp']){
 const record=pb.split('\n').find(x=>x.includes(name+' in Sources')&&x.includes('isa = PBXBuildFile'))
 assert(record&&phase.includes(record.trim().slice(0,24)),name)
}
for(const name of ['GoogleMobileAds','GoogleUserMessagingPlatform'])assert(pb.includes('productName = '+name+';'))
assert.equal(pb.match(/\/\* Nightline SPM \*\//g).length,1)
const beta=process.argv.includes('--testflight')
assert.equal(plist.includes('<key>NightlineTestFlight</key><true/>'),beta)
assert(plist.includes(beta?'ca-app-pub-3940256099942544/1712485313':ad.unit)&&plist.includes(ad.applicationId))
assert.match(read('NightlineRush/NightlineRush.entitlements'),/<key>com.apple.developer.game-center<\/key>\s*<true\/>/)
assert.match(read('NightlineRush/dummy.cpp'),/void godot_apple_embedded_plugins_initialize\(\) \{\s+nightline_init\(\);/)
const compiled=Buffer.from(swift.match(/compiledSimulation = "([A-Za-z0-9+/=]+)"/)[1],'base64').toString()
const ctx={}
runInNewContext(compiled,ctx,{timeout:5000})
if(beta){
 const init=ctx.NL.betaGarage()
 assert.equal(init.tickets,0)
 const target=init.targets[0]
 for(let i=0;i<8;i++){assert.equal(ctx.NL.betaCredit().tickets,1);assert.equal(ctx.NL.betaDraw(target).tickets,0)}
 assert(ctx.NL.betaGarage().cars.includes(target))
 assert.equal(ctx.NL.car(target).id,target)
}
const trial=ctx.NL.guest()
assert.deepEqual([...trial.allowed],['play0'])
const start=ctx.NL.start({mid:'play0',track:0,grid:[{spec:ctx.NL.car()}]})
assert.equal(start.grid.length,6)
let tick
for(let i=0;i<6000;i++){tick=ctx.NL.advance([0]);if(tick.end)break}
assert(tick.end&&tick.inputs.length>0)
assert.equal(C.missions.length,517)
assert.equal(C.places.length,18)
const career=ctx.NL.deviceAction('',{op:'profile'},'read',Date.now())
assert.equal(career.payload.p.wallet[0],100)
const run=ctx.NL.deviceAction(career.data,{op:'start',id:'tour11',loan:true,motion:3,tour:1},'sim',Date.now())
assert.equal(run.payload.out.transport,'solo')
const tour=ctx.NL.start({mid:'tour11',track:9,grid:[{spec:run.payload.out.spec}]})
assert.equal(tour.cfg.challenge.goal,'gate')
assert.equal(tour.initial.cars[0].length,29)
const icon=readFileSync(join(base,'NightlineRush/Images.xcassets/AppIcon.appiconset/Icon-1024.png'))
assert.equal(icon.readUInt32BE(16),1024);assert.equal(icon.readUInt32BE(20),1024)
const files=['NightlineRush.pck','NightlineRush.xcframework/ios-arm64/libgodot.a','NightlineRush/dummy.swift','NightlineRush.xcodeproj/project.pbxproj'].map(f=>join(base,f))
assert.equal(C.black21.stages.length,80)
assert.equal(C.black21.parts.length,24)
assert.equal(Object.keys(C.cars).length,95)
const desktop=base.endsWith('ios-21')?'release/NightlineRush-Black21.exe':base.endsWith('ios-19')?'release/NightlineRush-Modular.exe':base.endsWith('ios-17')?'release/NightlineRush-Detail.exe':base.endsWith('ios-16')?'release/NightlineRush-Paint.exe':base.endsWith('ios-15')?'release/NightlineRush-Studio.exe':base.endsWith('ios-14')?'release/NightlineRush-Chronicles.exe':base.endsWith('ios-13')?'release/NightlineRush-Rivals.exe':/ios-(11|12)$/.test(base)?'release/NightlineRush-Sound.exe':base.endsWith('ios-10')?'release/NightlineRush-Pro.exe':'release/NightlineRush-Night.exe'
if(existsSync(desktop))files.push(desktop)
for(const f of files)assert(statSync(f).size>1000)
console.log(JSON.stringify({verified:'export files and JS replay only',swiftCompiled:false,deviceTest:false,adDeliveryTest:false,offlineTestTicks:tick.state.tick,sha256:Object.fromEntries(files.map(f=>[f,createHash('sha256').update(readFileSync(f)).digest('hex')]))},null,2))
