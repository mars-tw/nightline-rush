# SPDX-License-Identifier: AGPL-3.0-only
"""In a disposable checkout only, compile the retail target without the device lab.
The retail bundle identifier, website and production ad IDs are set locally before signing.
EDITS holds (source sha256, result sha256, [(first line, end line, replacement lines)]).
"""
import hashlib,sys,os,plistlib
from pathlib import Path
HOOKS=('NightlineFrameProbe','NightlineTestFlight','NightlineDeviceLab','NightlineLabPasses','betaGarage','betaCredit','betaDraw','lab_driver','sim_shots','device_lab','beta_','meter.lab','example.invalid','3940256099942544','--capture-sprint','GameLoopResults')
EDITS={'app/main.gd': ('21857a4b08c37aa70c3a0a8bb1cc9f6906edb5d1d1fee830fc7b568f3fba65de',
                 '3fd6b2dac68cc126af3401031919ea5d888c7b7887ec4549f4385f2f59bb2c01',
                 [(4, 5, []),
                  (8, 18, []),
                  (19, 20, []),
                  (23, 28, []),
                  (92, 93, []),
                  (94, 96, []),
                  (123, 124, []),
                  (128, 129, ['var public_site=""']),
                  (168, 169, []),
                  (203, 218, []),
                  (528, 529, ['\t\tif reason=="unauthorized":']),
                  (566, 567, ['\tnative({"op":"guest","track":track,"car":"c01"})']),
                  (574, 576, ['\twelcome()']),
                  (579, 580, []),
                  (586, 587, ['\t\tbtn(76,600,355,61,tr2("隱私權政策","Privacy policy"),func():OS.shell_open(public_site+"/privacy"))']),
                  (590, 594, []),
                  (607, 657, []),
                  (683, 687, []),
                  (688, 699, []),
                  (792, 803, []),
                  (808, 809, ['\tbtn(856,470,370,72,tr2("完整隱私權政策","Privacy policy"),func():OS.shell_open(public_site+"/privacy"))']),
                  (1132,
                   1137,
                   ['\t\tif device_save:text=tr2("連線車庫限定","Online garage only")',
                    '\t\tbtn(405,552,570,76,text+"    ·    %d / 5"%p.ads.n,ad_dialog if !device_save&&p.ads.n<5&&!ad_loading else null,Color("243348"),21,GOLD)']),
                  (1227, 1229, ['\t\twelcome()']),
                  (1303, 1304, ['\ttxt(62,107,220,36,"%d LIVE   %d AI"%[packet.players,packet.grid.size()-packet.players],20,AQUA,true)']),
                  (1441, 1442, []),
                  (1445, 1454, []),
                  (1455, 1456, []),
                  (1570, 1574, []),
                  (1575, 1576, ['\tif device_save&&a.op=="report":OS.shell_open(public_site+"/support");return']),
                  (1591, 1594, ['\t\t\turl=msg.url;public_site=msg.url']),
                  (1596, 1609, []),
                  (1612, 1613, []),
                  (1622, 1638, []),
                  (1640, 1647, []),
                  (1652, 1655, []),
                  (1659, 1663, []),
                  (1666, 1670, ['\t\t\tad_poll=0', '\t\t\trefresh_ad()']),
                  (1673, 1811, []),
                  (2278, 2298, [])]),
 'ios/Nightline.swift': ('2c38bfa86fe776659f0373822549543726c7abcff47067ae6df2635dadd19fc6',
                         '325f86508eff6a8c6debffbeee4251dca64a7ebd09898c4e0a5c64dd17b639e5',
                         [(25, 26, []),
                          (55, 57, []),
                          (61, 88, []),
                          (116, 122, ['            emit(["type":"config","url":endpoint])', '            if !endpoint.isEmpty { updateConsent() }']),
                          (127, 133, []),
                          (138, 139, ['        case "ad": if let proof=a["intent"] as? String, !proof.isEmpty { showAd(proof) }']),
                          (217, 218, ['            let unit = configuredUnit']),
                          (219, 220, []),
                          (224, 225, []),
                          (238, 239, []),
                          (242, 243, []),
                          (251, 253, ['                self.emit(["type":"reward","intent":intent])']),
                          (289, 290, ['        let car=invoke("car",["c01"])']),
                          (376, 377, ['            emit(["type":"practice","payload":profile,"start":begin])'])]),
 'ios/engine.mjs': ('cc8dcd1991d5b8265d42bd8e7b0018b0943bef713b24fe41be7f1f765098380e',
                    '3334984aa4641d3e0540241599e6b8e1ec6e5b97b0c2933d01860973608e2b7d',
                    [(32, 55, []), (56, 57, [])])}
def digest(s):return hashlib.sha256(s.encode()).hexdigest()
def prepare():
    for name,(before,after,ops) in EDITS.items():
        path=Path(name)
        source=path.read_text('utf8')
        if digest(source)!=before:raise ValueError('Source changed: '+name)
        rows=source.split('\n')
        for first,end,lines in reversed(ops):rows[first:end]=lines
        code='\n'.join(rows)
        for token in HOOKS:
            if token in code:raise ValueError('Unexpected test hook '+name+' '+token)
        if digest(code)!=after:raise ValueError('Unexpected retail source: '+name)
        path.write_bytes(code.encode())
def finish():
    root=Path('release/ios/NightlineRush')
    path=root/'NightlineRush-Info.plist'
    info=plistlib.loads(path.read_bytes())
    assert info.get('NightlineEndpoint')==''
    for key in ('GADApplicationIdentifier','NightlineAdUnit'):
        assert info.pop(key).startswith('ca-app-pub-3940256099942544')
    assert not any(k.startswith(('MarsLab','NightlineLab','NightlineDevice','NightlineTest','NightlineFrame')) for k in info)
    info['ITSAppUsesNonExemptEncryption']=False
    path.write_bytes(plistlib.dumps(info))
if __name__=='__main__':
    if os.environ.get('NIGHTLINE_DISPOSABLE')!='1':sys.exit('Clean CI checkout only')
    if sys.argv[1]=='stage':prepare()
    elif sys.argv[1]=='finish':finish()
    else:raise ValueError()
