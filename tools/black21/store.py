# SPDX-License-Identifier: AGPL-3.0-only
"""In a disposable checkout only, compile the retail target without the device lab.
The retail bundle identifier, website and production ad IDs are set locally before signing.
EDITS holds (source sha256, result sha256, [(first line, end line, replacement lines)]).
"""
import hashlib,sys,os,plistlib
from pathlib import Path
HOOKS=('NightlineFrameProbe','NightlineTestFlight','NightlineDeviceLab','NightlineLabPasses','betaGarage','betaCredit','betaDraw','lab_driver','sim_shots','device_lab','beta_','meter.lab','example.invalid','3940256099942544','--capture-sprint','GameLoopResults')
EDITS={'app/main.gd': ('845c15ed5347e187bb3696a43dd959d216a54ff5e13af428d5415be9dd534b28',
                 '0d2d0226f2ae91a69612a2bb6625445e62ed971981ca4205ac6214de6b981960',
                 [(4, 5, []),
                  (8, 18, []),
                  (19, 20, []),
                  (23, 28, []),
                  (96, 97, []),
                  (98, 100, []),
                  (125, 126, []),
                  (131, 132, ['var public_site=""']),
                  (189, 190, []),
                  (224, 239, []),
                  (581, 582, ['\t\tif reason=="unauthorized":']),
                  (645, 646, ['\tnative({"op":"guest","track":track,"car":"c01"})']),
                  (653, 655, ['\twelcome()']),
                  (658, 659, []),
                  (665, 666, ['\t\tbtn(76,600,355,61,tr2("隱私權政策","Privacy policy"),func():OS.shell_open(public_site+"/privacy"))']),
                  (669, 673, []),
                  (686, 736, []),
                  (763, 767, []),
                  (768, 779, []),
                  (876, 887, []),
                  (898, 899, ['\tbtn(856,470,370,72,tr2("完整隱私權政策","Privacy policy"),func():OS.shell_open(public_site+"/privacy"))']),
                  (1223,
                   1228,
                   ['\t\tif device_save&&!device_ads:text=tr2("連線車庫限定","Online garage only")',
                    '\t\tbtn(405,552,570,76,text+"    ·    %d / 5"%p.ads.n,ad_dialog if (!device_save||device_ads)&&p.ads.n<5&&!ad_loading else '
                    'null,Color("243348"),21,GOLD)']),
                  (1334, 1336, ['\t\twelcome()']),
                  (1553, 1554, []),
                  (1557, 1566, []),
                  (1567, 1568, []),
                  (1683, 1687, []),
                  (1688, 1689, ['\tif device_save&&a.op=="report":OS.shell_open(public_site+"/support");return']),
                  (1727, 1730, ['\t\t\turl=msg.url;public_site=msg.url']),
                  (1734, 1747, []),
                  (1750, 1751, []),
                  (1758, 1774, []),
                  (1776, 1783, []),
                  (1790, 1793, []),
                  (1797, 1801, []),
                  (1804, 1808, ['\t\t\tad_poll=0', '\t\t\trefresh_ad()']),
                  (1822, 1960, []),
                  (2425, 2445, [])]),
 'ios/Nightline.swift': ('68c38c28e2706a955d66b1086db522fadadbf9eeeab1cffef644c3340588676d',
                         'e4b2a7beca7e80ac616cf58a4507d010073b07f3820eeaf63b3cf1cd339f045d',
                         [(28, 29, []),
                          (58, 60, []),
                          (67, 94, []),
                          (124,
                           130,
                           ['            emit(["type":"config","url":endpoint,"deviceAds":careerAds])',
                            '            if !endpoint.isEmpty { updateConsent() }']),
                          (136, 142, []),
                          (147, 148, ['        case "ad": if let proof=a["intent"] as? String, !proof.isEmpty { showAd(proof) }']),
                          (236, 237, ['            let unit = configuredUnit']),
                          (238, 239, []),
                          (243, 244, []),
                          (257, 258, ['        if intent != "device" {']),
                          (261, 262, ['        }']),
                          (270,
                           273,
                           ['                if intent == "device" { self.deviceCareer(["op":"adReward"],done:["type":"reward","intent":intent]) }',
                            '                else { self.emit(["type":"reward","intent":intent]) }']),
                          (310, 311, ['        let car=invoke("car",["c01"])']),
                          (397, 398, ['            emit(["type":"practice","payload":profile,"start":begin])'])]),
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
