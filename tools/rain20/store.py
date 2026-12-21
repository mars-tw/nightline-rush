# SPDX-License-Identifier: AGPL-3.0-only
"""In a disposable checkout only, compile the retail target without the device lab.
The retail bundle identifier, website and production ad IDs are set locally before signing.
"""
import hashlib,sys,os,plistlib
from pathlib import Path
def edit(name,digest,drops,replacements):
    path=Path(name)
    source=path.read_text('utf8')
    if hashlib.sha256(source.encode()).hexdigest()!=digest:raise ValueError('Source changed: '+name)
    code='\n'.join(replacements.get(n,line) for n,line in enumerate(source.splitlines(),1)
       if not any(start<=n<=end for start,end in drops))+'\n'
    for token in ('NightlineFrameProbe','NightlineTestFlight','NightlineDeviceLab','NightlineLabPasses','betaGarage','betaCredit','betaDraw','lab_driver','sim_shots','device_lab','beta_','meter.lab','example.invalid','3940256099942544','--capture-sprint','GameLoopResults'):
        if token in code:raise ValueError('Unexpected test hook '+name+' '+token)
    path.write_bytes(code.encode())
def prepare():
    edit('ios/Nightline.swift','2c38bfa86fe776659f0373822549543726c7abcff47067ae6df2635dadd19fc6',
        [(26,26),(56,57),(62,88),(117,119),(122,122),(128,133),(220,220),(225,225),(239,239),(243,243),(252,252)],{
        120:'            emit(["type":"config","url":endpoint])',
        121:'            if !endpoint.isEmpty { updateConsent() }',
        139:'        case "ad": if let proof=a["intent"] as? String, !proof.isEmpty { showAd(proof) }',
        218:'            let unit = configuredUnit',
        253:'                self.emit(["type":"reward","intent":intent])',
        290:'        let car=invoke("car",["c01"])',
        377:'            emit(["type":"practice","payload":profile,"start":begin])'})
    edit('ios/engine.mjs','16cae85099aaded502658a994883ff31f045d14557b2de1e6b9544ef5af75ca6',[(33,55),(57,57)],{})
    edit('app/main.gd','5e050c6b84f11de8f360cda44afd1a58d74ed73610cf478d14bb94848e5a0afc',
        [(5,5),(9,18),(20,20),(24,28),(93,93),(95,96),(123,123),(168,168),(203,217),
         (569,569),(574,574),(585,588),(603,652),(678,681),(683,693),(785,795),
         (1121,1122),(1124,1124),(1216,1216),(1424,1424),(1428,1436),(1438,1438),
         (1537,1540),(1559,1560),(1563,1575),(1579,1579),(1589,1604),(1607,1613),
         (1619,1621),(1626,1629),(1633,1634),(1640,1777),(2245,99999)],{
        128:'var public_site=""',
        527:'\t\tif reason=="unauthorized":',
        561:'\tnative({"op":"guest","track":track,"car":"c01"})',
        570:'\twelcome()',
        581:'\t\tbtn(76,600,355,61,tr2("隱私權政策","Privacy policy"),func():OS.shell_open(public_site+"/privacy"))',
        801:'\tbtn(856,470,370,72,tr2("完整隱私權政策","Privacy policy"),func():OS.shell_open(public_site+"/privacy"))',
        1123:'\t\tif device_save:text=tr2("連線車庫限定","Online garage only")',
        1125:'\t\tbtn(405,552,570,76,text+"    ·    %d / 5"%p.ads.n,ad_dialog if !device_save&&p.ads.n<5&&!ad_loading else null,Color("243348"),21,GOLD)',
        1217:'\t\twelcome()',
        1289:'\ttxt(62,107,220,36,"%d LIVE   %d AI"%[packet.players,packet.grid.size()-packet.players],20,AQUA,true)',
        1542:'\tif device_save&&a.op=="report":OS.shell_open(public_site+"/support");return',
        1558:'\t\t\turl=msg.url;public_site=msg.url',
        1635:'\t\t\tad_poll=0',1636:'\t\t\trefresh_ad()'})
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
