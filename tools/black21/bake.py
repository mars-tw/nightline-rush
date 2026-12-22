# SPDX-License-Identifier: AGPL-3.0-only
"""Append the eight Black Apex field maps with the same 4096 Fibonacci directions on CPU.
Run after Blender -b --factory-startup --python tools/coachwork.py -- bp01 ... bp08.
Existing Fleet 18 bakes are preserved. No local GPU use."""
from pathlib import Path
import hashlib,json,sys,math
import numpy as np
from numba import njit,prange,set_num_threads,get_num_threads
root=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(root/'tools/baking'))
from geometry import pack,CARS
dest=root/'skins/source/baked'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
set_num_threads(min(get_num_threads(),3))
@njit(parallel=True,fastmath=True)
def trace(solid,ids,rays):
    out=np.empty((len(ids),3),np.uint32)
    for i in prange(len(ids)):
        key=int(ids[i])
        x=key%128+.5;y=key//128%96+.5;z=key//12288+.5
        a=0.;sky=0.
        for k in range(len(rays)):
            amount=1.
            for step in range(32):
                t=1.65+step*.715
                u=math.floor(x+rays[k,0]*t);v=math.floor(y+rays[k,1]*t);w=math.floor(z+rays[k,2]*t)
                if u<0 or u>=128 or v<0 or v>=96 or w<0 or w>=256:break
                if v<3 or solid[(w*96+v)*128+u]:
                    decay=1.-step*.715/22.88
                    amount-=decay*decay*(3.-2.*decay)*(.6 if v<3 else 1.)
                    break
            a+=amount;sky+=amount*max(rays[k,1],0.)
        out[i,0]=key;out[i,1]=min(255,round(a*255/len(rays)));out[i,2]=min(255,round(sky*1020/len(rays)))
    return out
def run():
    fields=dest/'accessibility.npz'
    doc=dest/'fields.json'
    spec=json.loads(doc.read_text('utf8'))
    assert sha(fields)==spec['archive']
    with np.load(fields,allow_pickle=False)as f:maps={k:f[k] for k in f.files}
    n=spec['raysPerSample']
    k=np.arange(n);h=1.-2*(k+.5)/n;r=np.sqrt(1-h*h);a=k*2.399963229728653
    rays=np.column_stack((r*np.cos(a),h,r*np.sin(a)))
    for i in range(1,9):
        cid='bp%02d'%i
        p=CARS/(cid+'.glb')
        if cid in maps and spec['cars'][cid]['source']==sha(p):continue
        raw,count=pack(p)
        g,t=np.split(np.unpackbits(np.frombuffer(raw,dtype=np.uint8),bitorder='little'),2)
        table=trace(g,np.flatnonzero(t),rays)
        assert len(table)==count and np.std(table[:,1])>10
        maps[cid]=table
        spec['cars'][cid]=dict(source=sha(p),field=hashlib.sha256(table.tobytes()).hexdigest(),cells=count,meanAmbient=round(table[:,1].mean()/255,5),meanSky=round(table[:,2].mean()/255,5),engine='CPU 21')
        print(cid,count,flush=True)
    assert len(maps)==95
    spec['extension']={'version':21,'source':'tools/black21/bake.py','sha256':sha(Path(__file__)),'originalInputAndResult':'Fleet 18 only'}
    spec['samples']=sum(len(x)for x in maps.values());spec['rays']=spec['samples']*n
    np.savez_compressed(fields,**maps)
    spec['archive']=sha(fields)
    doc.write_bytes((json.dumps(spec,indent=2,ensure_ascii=False)+'\n').encode())
if __name__=='__main__':run()
