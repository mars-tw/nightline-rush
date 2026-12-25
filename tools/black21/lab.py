# SPDX-License-Identifier: AGPL-3.0-only
"""實機驗收包：正式遊戲程式原封不動，外面包一層 lab.gd 自動操作和錄影，Swift 只多一個「錄完了」的通知。不含帳號、廣告和上傳。
雲端：lab.py stage 改匯出前的 app，lab.py bridge 改匯出後的 Xcode 專案。本機驗收流程由 device-lab/scenario.py 呼叫同一套函式。
"""
import re,sys,plistlib,subprocess
from pathlib import Path
qa=Path(__file__).resolve().parent
def install(app):
    (app/'lab.gd').write_bytes((qa/'lab.gd').read_bytes())
    (app/'lab.tscn').write_text('[gd_scene load_steps=2 format=3]\n[ext_resource path="res://lab.gd" type="Script" id="1"]\n[node name="Lab" type="Node"]\nscript = ExtResource("1")\n','utf8',newline='\n')
    cfg=app/'project.godot';text=cfg.read_text('utf8');main='run/main_scene="res://main.tscn"'
    if text.count(main)!=1:raise ValueError('main scene changed')
    cfg.write_text(text.replace(main,'run/main_scene="res://lab.tscn"'),'utf8',newline='\n')
    # 幀率門檻用整數微秒比，和收件程式的算法一致
    probe=app/'frame_probe.gd';text=probe.read_text('utf8')
    if text.count('t>33334')!=1:raise ValueError('frame probe changed')
    probe.write_text(text.replace('t>33334','t*30>1000000'),'utf8',newline='\n')
def bridge_source(root):
    js=subprocess.check_output(['node','-e',"const e=require('esbuild');process.stdout.write(Buffer.from(e.buildSync({entryPoints:['ios/engine.mjs'],bundle:true,write:false,globalName:'NL',format:'iife',target:'safari16',minify:true}).outputFiles[0].contents).toString('base64'))"],cwd=root)
    swift=(root/'ios/Nightline.swift').read_text('utf8')
    # 驗收包不碰廣告 SDK，也不連網
    for name in ('GoogleMobileAds','UserMessagingPlatform'):swift=swift.replace('import '+name+'\n','')
    swift=swift.replace('private final class Nightline: NSObject, FullScreenContentDelegate {','private final class Nightline: NSObject {').replace('    var currentAd: RewardedAd?\n','')
    i=swift.index('    // The consent status is asked for only when');j=swift.index('    func invoke(_ name:String')
    swift=swift[:i]+'    func prepareAd() { post(["type":"adUnavailable"]) }\n    func showAd() { post(["type":"adUnavailable"]) }\n    func privacyOptions() { message("privacy_network") }\n'+swift[j:]
    if re.search(r'MobileAds|RewardedAd|ConsentInformation|ConsentForm',swift):raise ValueError('ad code left in the lab bridge')
    if swift.count('"frameProbe":false')!=1:raise ValueError('frame probe hook changed')
    swift=swift.replace('"frameProbe":false','"frameProbe":true')
    stop='case "stop": stop()'
    if swift.count(stop)!=1:raise ValueError('stop hook changed')
    swift=swift.replace(stop,'''case "stop":
            stop()
            // 錄完才有這個檔案，平常離開比賽不會觸發。
            let results=folder.appendingPathComponent("GameLoopResults")
            if files.fileExists(atPath:results.appendingPathComponent("capture-index.json").path) {
                let table=costs.mapValues { v in ["count":Double(v.count),"mean_ms":v.reduce(0,+)/Double(max(1,v.count)),"max_ms":v.max() ?? 0] }
                if let d=try? JSONSerialization.data(withJSONObject:table,options:[.sortedKeys]) { try? d.write(to:results.appendingPathComponent("native-cost.json")) }
                DispatchQueue.main.async {
                    do { try marsIdentify(results) } catch { print("Unable to save lab identity",error) }
                    finishRecordedGameLoop()
                }
            }''')
    # 原生端每種運算和寫檔花多久，驗收包才量
    for a,b in (('    func invoke(_ name:String,_ args:[Any])->Packet {\n','''    var costs: [String: [Double]] = [:]
    func clocked(_ name: String, _ from: UInt64) { costs[name, default: []].append(Double(DispatchTime.now().uptimeNanoseconds - from) / 1_000_000) }
    func invoke(_ name:String,_ args:[Any])->Packet {
        let from = DispatchTime.now().uptimeNanoseconds
        defer { clocked(name, from) }
'''),('            do { try d.write(to:output, options:.atomic); pending.removeFirst() } catch { return }\n','''            let from = DispatchTime.now().uptimeNanoseconds
            do { try d.write(to:output, options:.atomic); pending.removeFirst() } catch { return }
            clocked("write", from)
''')):
        if swift.count(a)!=1:raise ValueError('timing hook changed: '+a[:40])
        swift=swift.replace(a,b)
    # 啟動各階段落在第幾毫秒。平台會先開一次再開一次，所以每次開啟都存下來，收件時一起看
    marks=(('public func nightline_curtain() {\n','load'),('        window = curtain\n','curtain'),('    func install() {\n','engine_ready'),('        case "config":\n','script_ready'),('        case "shown":\n','first_page'))
    for hook,name in marks:
        if swift.count(hook)!=1:raise ValueError('launch mark changed: '+name)
        swift=swift.replace(hook,hook+'            LabMarks.mark("'+name+'")\n')
    table='let table=costs.mapValues'
    if swift.count(table)!=1:raise ValueError('cost table changed')
    swift=swift.replace(table,'let launches=LabMarks.all();if let d=try? JSONSerialization.data(withJSONObject:launches,options:[.prettyPrinted,.sortedKeys]) { try? d.write(to:results.appendingPathComponent("launch-marks.json")) }\n                '+table)
    swift+='''
private enum LabMarks {
    static let lock = NSLock()
    nonisolated(unsafe) static var rows: [String: Double] = [:]
    static let start = ProcessInfo.processInfo.systemUptime
    static let past = UserDefaults.standard.array(forKey: "lab.launches") as? [[String: Double]] ?? []
    static func mark(_ name: String) {
        lock.lock(); defer { lock.unlock() }
        let from = start
        guard rows[name] == nil else { return }
        rows[name] = (ProcessInfo.processInfo.systemUptime - from) * 1000
        // Saved at once, the platform may end the first launch at any moment.
        UserDefaults.standard.set(past + [rows], forKey: "lab.launches")
    }
    static func all() -> [[String: Double]] { lock.lock(); defer { lock.unlock() }; return past + [rows] }
}
'''
    return swift+'\nprivate let compiledSimulation = "'+js.decode()+'"\n'
def bridge():
    root=Path('release/ios/NightlineRush')
    pl=root/'NightlineRush-Info.plist'
    info=plistlib.loads(pl.read_bytes())
    assert info['NightlineSite']=='' and info.pop('GADApplicationIdentifier')=='ca-app-pub-3940256099942544~1458002511'
    info.update(CFBundleURLTypes=[dict(CFBundleURLSchemes=['firebase-game-loop'],CFBundleTypeRole='Editor')],NightlineFrameProbe=True,UIRequiredDeviceCapabilities=['arm64'],MarsLabOnly=True,MarsLabRequiresA12=True)
    pl.write_bytes(plistlib.dumps(info))
    parts=[bridge_source(Path('.')),(qa/'Identity.swift').read_text('utf8'),(qa/'GameLoopMovie.swift').read_text('utf8')]
    (root/'dummy.swift').write_text('\n'.join(parts),'utf8',newline='\n')
if __name__=='__main__':
    if sys.argv[1]=='stage':install(Path('app'))
    elif sys.argv[1]=='bridge':bridge()
    else:raise SystemExit(2)
