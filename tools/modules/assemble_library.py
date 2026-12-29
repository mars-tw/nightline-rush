# SPDX-License-Identifier: AGPL-3.0-only
from pathlib import Path
import json,os,shutil,sys,hashlib,zipfile,subprocess
from modules import build,read,dump,save
from compose import compose
src=Path(sys.argv[1]);out=Path(sys.argv[2])
build(src,out)
plan=read(out/'modules.json')
white=out/'White'
for tier in ('Showroom','Race'):
    shutil.copytree(out/'platform'/tier,white/tier,ignore=shutil.ignore_patterns('hardware.glb'),dirs_exist_ok=True)
for cid in plan['cars']:
    save(white/'Built'/(cid+'.glb'),compose(white,{'base':cid}))
for cid,donor,rim in [('legend15','legend02',3),('c01','c05',1),('w01','w09',2),('r02','r03',4)]:
    name='exploded_'+cid
    opts=dict(base=cid,wing_from=donor,wing=3,rim=rim,aero=2,stripe=-1,exploded=True)
    save(white/'Examples'/(name+'.json'),dump(opts))
    save(white/'Examples'/(name+'.glb'),compose(white,opts))
for name in ['compose.py','modules.py']:shutil.copyfile(Path(__file__).parent/name,white/name)
print('ASSEMBLED',len(plan['cars']),flush=True)
