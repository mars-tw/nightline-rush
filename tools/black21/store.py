# SPDX-License-Identifier: AGPL-3.0-only
"""Check, in a disposable checkout only, that the retail sources carry no test or server hooks, then finish the export.
The bundle identifier, website and production ad IDs are set locally before signing.
"""
import sys,os,plistlib
from pathlib import Path
HOOKS=('NightlineFrameProbe"] =','NightlineTestFlight','NightlineDeviceLab','NightlineLabPasses','betaGarage','betaCredit','betaDraw','lab_driver','device_lab','beta_','meter.lab','3940256099942544','--capture-sprint','GameLoopResults','GameKit','GKMatch','GKLocalPlayer','HTTPRequest','WebSocketPeer','URLSession','workers.dev/api')
def sources():return [*Path('app').glob('*.gd'),Path('ios/Nightline.swift'),Path('ios/engine.mjs')]
def prepare():
    for path in sources():
        code=path.read_text('utf8')
        for token in HOOKS:
            if token in code:raise ValueError('Unexpected hook '+path.as_posix()+' '+token)
    print('Retail sources clean:',len(sources()))
def finish():
    root=Path('release/ios/NightlineRush')
    path=root/'NightlineRush-Info.plist'
    info=plistlib.loads(path.read_bytes())
    assert info.get('NightlineSite')==''
    assert info.pop('GADApplicationIdentifier').startswith('ca-app-pub-3940256099942544')
    assert not any(k.startswith(('MarsLab','NightlineLab','NightlineDevice','NightlineTest','NightlineFrame','NightlineEndpoint','NightlineAdUnit')) for k in info)
    assert b'game-center' not in next(root.glob('*.entitlements')).read_bytes()
    info['ITSAppUsesNonExemptEncryption']=False
    path.write_bytes(plistlib.dumps(info))
if __name__=='__main__':
    if os.environ.get('NIGHTLINE_DISPOSABLE')!='1':sys.exit('Clean CI checkout only')
    if sys.argv[1]=='stage':prepare()
    elif sys.argv[1]=='finish':finish()
    else:raise ValueError()
