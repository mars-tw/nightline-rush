"""Public, unsigned instrumented target. No credentials or publishing operations."""
import sys,re,plistlib,ast,shutil
from pathlib import Path
qa=Path(__file__).resolve().parent
def text(p):return Path(p).read_text('utf-8')
def put(p,s):Path(p).write_bytes(s.encode())
def stage():
    main=text('app/main.gd')
    # This synthetic save exists only inside the unsigned Test Lab build.
    fixture=text(qa/'probe.mjs')
    js=text('ios/engine.mjs')
    assert js.count('export function car(')==1
    put('ios/engine.mjs', js[:js.index('export function car(')]+fixture+'\n'+js[js.index('// A permanent device career'):])
    main=main.replace('15 if meter.lab else track','13 if meter.lab else track')
    main=main.replace('var row=snap.cars[player]\n\tvar d=float(row[0])','var row=snap.cars[player]\n\tif snap.tick<12:\n\t\tpad.contact(42,pad.brake,true);return\n\tvar d=float(row[0])')
    src=ast.parse(text('tools/stage-capture.py'))
    markers={n.targets[0].id:n.value.value for n in src.body if isinstance(n,ast.Assign) and isinstance(n.value,ast.Constant)}
    assert main.count(markers['old'])==1
    capture=text('tools/lab-capture.gd.include')
    assert capture.count('var summary=')==1
    capture=capture.replace('var summary=', '''var raw_ticks=FileAccess.open(record_root+"/intervals.json",FileAccess.WRITE)
		if !raw_ticks:return
		raw_ticks.store_string(JSON.stringify({"microseconds":Array(meter.intervals)}))
		raw_ticks.close()
		measured["stage"]=int(packet.cfg.black21.i)
		measured["player_car"]=packet.grid[player].id
		measured["mode"]=packet.cfg.black21.mode
		measured["route"]=int(packet.cfg.track)
		measured["distance_m"]=pos[player][0]
		measured["drift_m"]=pos[player][10]
		measured["boost_ticks"]=pos[player][12]
		measured["contacts"]=pos[player][11]
		var summary=''').replace('var report=FileAccess','''meter.last_report["capture"]=true
		meter.last_report["device"]=OS.get_model_name()
		meter.last_report["mode"]=packet.cfg.black21.mode
		meter.last_report["stage"]=int(packet.cfg.black21.i)
		meter.last_report["player_car"]=packet.grid[player].id
		meter.last_report["route"]=int(packet.cfg.track)
		meter.last_report["drift_m"]=pos[player][10]
		meter.last_report["distance_m"]=pos[player][0]
		meter.last_report["contacts"]=pos[player][11]
		var report=FileAccess''')
    put('app/main.gd',main.replace(markers['old'],markers['new'])+'\n'+capture)
    put('app/frame_probe.gd',text('app/frame_probe.gd').replace('t>33334','t*30>1000000'))
def bridge():
    root=Path('release/ios/NightlineRush')
    target=root/'dummy.swift'
    pl=root/'NightlineRush-Info.plist'
    info=plistlib.loads(pl.read_bytes())
    assert info['NightlineEndpoint']=='' and info['NightlineAdUnit']=='ca-app-pub-3940256099942544/1712485313'
    assert info['GADApplicationIdentifier']=='ca-app-pub-3940256099942544~1458002511'
    info.update(CFBundleURLTypes=[dict(CFBundleURLSchemes=['firebase-game-loop'],CFBundleTypeRole='Editor')],NightlineFrameProbe=True,UIRequiredDeviceCapabilities=['arm64'],MarsLabOnly=True,MarsLabRequiresA12=True)
    pl.write_bytes(plistlib.dumps(info))
    code=text(target)
    assert code.count('case "stop": stop()')==1
    code=code.replace('case "stop": stop()', '''case "stop":
            stop()
            if files.fileExists(atPath:folder.appendingPathComponent("GameLoopResults/capture-index.json").path) {
                runChecks()
            }''')
    put(target,code+'\n'+text(qa/'Identity.swift')+'\n'+text(qa/'GameLoopMovie.swift')+'\n'+text(qa/'LabCheck.swift'))
if __name__=='__main__':
    if sys.argv[1]=='stage':stage()
    elif sys.argv[1]=='bridge':bridge()
    else:raise SystemExit(2)
