# SPDX-License-Identifier: AGPL-3.0-only
"""車庫車模的車頭有幾條歪扭的燈帶，穿過圓頭燈後面，或蓋在格柵上，近看是一截一截的白線。
把那幾塊的三角形收成一個點，圓燈、燈條和側燈都不動。車模重新產生後跑一次，再跑 node tools/skin-hashes.mjs。
python tools/ui/strokes.py"""
import json,struct,glob,os,hashlib,numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
DT={5126:'<f4',5123:'<u2',5125:'<u4'};N={'SCALAR':1,'VEC3':3}
cars=cut=0
for f in sorted(glob.glob('app/motors/platform/Showroom/*.glb')):
    if f.endswith('hardware.glb'):continue
    b=bytearray(open(f,'rb').read());n=struct.unpack('<I',b[12:16])[0];j=json.loads(b[20:20+n]);base=28+n;hit=0
    def view(k):
        a=j['accessors'][k];v=j['bufferViews'][a['bufferView']];assert 'byteStride' not in v or v['byteStride']==N[a['type']]*np.dtype(DT[a['componentType']]).itemsize
        return np.frombuffer(b,DT[a['componentType']],a['count']*N[a['type']],base+v.get('byteOffset',0)+a.get('byteOffset',0))
    for m in j['meshes']:
        for p in m['primitives']:
            if m['name']!='Coachwork' or j['materials'][p['material']]['name']!='day':continue
            P=view(p['attributes']['POSITION']).reshape(-1,3);I=view(p['indices']);q,inv=np.unique(np.round(P,5),axis=0,return_inverse=True);t=inv.ravel()[I.reshape(-1,3)]
            e=np.r_[t[:,[0,1]],t[:,[1,2]]];l=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(q),len(q))),directed=False)[1][inv.ravel()]
            for g in np.unique(l):
                V=P[l==g];sv=np.linalg.svd(V-V.mean(0),compute_uv=False);ribbon=len(V) in(102,66,60,45) and sv[1]/sv[0]<.6
                plate=len(V)==12 and V[:,1].max()<.5 and sv[1]/sv[0]<.4
                if V[:,2].mean()>-1.2 or not(ribbon or plate):continue
                T=I.reshape(-1,3);T[l[T[:,0]]==g]=T[l[T[:,0]]==g][:,:1];hit+=1
    if hit:
        old=hashlib.sha256(open(f,'rb').read()).hexdigest();open(f,'wb').write(b);cars+=1;cut+=hit;D=open('app/data/modules.json',encoding='utf8').read()
        assert D.count(old)==1;open('app/data/modules.json','w',encoding='utf8',newline='\n').write(D.replace(old,hashlib.sha256(b).hexdigest()))   # 車模登記的雜湊
print('改了',cars,'台，收掉',cut,'塊')
