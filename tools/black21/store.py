# SPDX-License-Identifier: AGPL-3.0-only
"""In a disposable checkout only, compile the retail target without the device lab.
The retail bundle identifier, website and production ad IDs are set locally before signing.
EDITS holds (source sha256, result sha256, [(first line, end line, replacement lines)]).
"""
import hashlib,sys,os,plistlib
from pathlib import Path
HOOKS=('NightlineFrameProbe','NightlineTestFlight','NightlineDeviceLab','NightlineLabPasses','betaGarage','betaCredit','betaDraw','lab_driver','sim_shots','device_lab','beta_','meter.lab','example.invalid','3940256099942544','--capture-sprint','GameLoopResults')
EDITS={'app/main.gd': ('4fd7ac3dd750baf0d8c68773a996c51494fcd73bac3734d5f18900993dd852e1',
                 '73689620ac43cfe8d8a14c95ba5dd43c3a2a4becde52dacf2602365f5352ba37',
                 [(4, 5, []),
                  (8, 18, []),
                  (19, 20, []),
                  (23, 28, []),
                  (92, 93, []),
                  (94, 96, []),
                  (123, 124, []),
                  (129, 130, ['var public_site=""']),
                  (169, 170, []),
                  (204, 219, []),
                  (529, 530, ['\t\tif reason=="unauthorized":']),
                  (567, 568, ['\tnative({"op":"guest","track":track,"car":"c01"})']),
                  (575, 577, ['\twelcome()']),
                  (580, 581, []),
                  (587, 588, ['\t\tbtn(76,600,355,61,tr2("隱私權政策","Privacy policy"),func():OS.shell_open(public_site+"/privacy"))']),
                  (591, 595, []),
                  (608, 658, []),
                  (684, 688, []),
                  (689, 700, []),
                  (793, 804, []),
                  (809, 810, ['\tbtn(856,470,370,72,tr2("完整隱私權政策","Privacy policy"),func():OS.shell_open(public_site+"/privacy"))']),
                  (1133,
                   1138,
                   ['\t\tif device_save&&!device_ads:text=tr2("連線車庫限定","Online garage only")',
                    '\t\tbtn(405,552,570,76,text+"    ·    %d / 5"%p.ads.n,ad_dialog if (!device_save||device_ads)&&p.ads.n<5&&!ad_loading else '
                    'null,Color("243348"),21,GOLD)']),
                  (1231, 1233, ['\t\twelcome()']),
                  (1307, 1308, ['\ttxt(62,107,220,36,"%d LIVE   %d AI"%[packet.players,packet.grid.size()-packet.players],20,AQUA,true)']),
                  (1445, 1446, []),
                  (1449, 1458, []),
                  (1459, 1460, []),
                  (1574, 1578, []),
                  (1579, 1580, ['\tif device_save&&a.op=="report":OS.shell_open(public_site+"/support");return']),
                  (1595, 1598, ['\t\t\turl=msg.url;public_site=msg.url']),
                  (1602, 1615, []),
                  (1618, 1619, []),
                  (1628, 1644, []),
                  (1646, 1653, []),
                  (1660, 1663, []),
                  (1667, 1671, []),
                  (1674, 1678, ['\t\t\tad_poll=0', '\t\t\trefresh_ad()']),
                  (1681, 1819, []),
                  (2286, 2306, [])]),
 'ios/Nightline.swift': ('c4291bb59f1802eb173f1a407d5f64c1466eb511b25bb9e90cb4f176921963da',
                         'e6daaef7b90e91ea91e92d1f678b1f6e72a1963ef666e5dc46448f828cc777f5',
                         [(25, 26, []),
                          (55, 57, []),
                          (64, 91, []),
                          (119,
                           125,
                           ['            emit(["type":"config","url":endpoint,"deviceAds":careerAds])', '            if !endpoint.isEmpty { updateConsent() }']),
                          (131, 137, []),
                          (142, 143, ['        case "ad": if let proof=a["intent"] as? String, !proof.isEmpty { showAd(proof) }']),
                          (222, 223, ['            let unit = configuredUnit']),
                          (224, 225, []),
                          (229, 230, []),
                          (243, 244, ['        if intent != "device" {']),
                          (247, 248, ['        }']),
                          (256,
                           259,
                           ['                if intent == "device" { self.deviceCareer(["op":"adReward"],done:["type":"reward","intent":intent]) }',
                            '                else { self.emit(["type":"reward","intent":intent]) }']),
                          (295, 296, ['        let car=invoke("car",["c01"])']),
                          (382, 383, ['            emit(["type":"practice","payload":profile,"start":begin])'])]),
 'ios/engine.mjs': ('f4e8c441d56b1f39294c2bd0f49678e0f388bd7f47884d2cddc15ba5f567fcf9',
                    '1925452e5c1633657a9f5bf9995b122574d0f9ee682c0460136d8ce892532f8d',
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
