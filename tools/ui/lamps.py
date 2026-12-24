# SPDX-License-Identifier: AGPL-3.0-only
"""量每台車引擎蓋上那組頭燈的位置，寫成 app/data/lamps.json。
模型裡的燈片比車殼高 1.2 公分、燈條高到 4 公分，又沒有側邊，低角度看會像浮在引擎蓋上。遊戲照這份位置把燈具往下貼回車殼（motors/coach.gd）。
python tools/ui/lamps.py"""
import json,struct,glob,os,numpy as np
T={5126:'<f4',5123:'<u2',5125:'<u4',5122:'<i2',5120:'i1',5121:'u1'};C={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def load(path,mesh='Coachwork'):
    b=open(path,'rb').read();n=struct.unpack('<I',b[12:16])[0];j=json.loads(b[20:20+n]);d=b[28+n:]
    def acc(i):a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];c=C[a['type']];return np.frombuffer(d,T[a['componentType']],a['count']*c,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
    node=next(x for x in j['nodes'] if x.get('name')==mesh);return {j['materials'][p['material']]['name']:(acc(p['attributes']['POSITION']).astype(float),acc(p['indices']).ravel()) for p in j['meshes'][node['mesh']]['primitives']}
def wires():
    """比賽用車模的後擋除霧線：直徑 3 公釐以下的橫線。鏡頭在 5 公尺外，一個像素約 1 公分，畫出來只剩一節一節的虛線，所以比賽時收掉。
    每條記 [z,最低 y,最高 y]。只收和別的零件不共用位置的線。"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    res={};clash=0
    for f in sorted(glob.glob('app/motors/platform/Race/*.glb')):
        car=os.path.basename(f)[:-4]
        if car=='hardware':continue
        m=load(f,'RoadBody')
        if 'trim' not in m:continue
        v,i=m['trim'];q,inv=np.unique(np.round(v,4),axis=0,return_inverse=True);t=inv.ravel()[i.reshape(-1,3)];e=np.r_[t[:,[0,1]],t[:,[1,2]]];l=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(q),)*2),False)[1];rows=[];mine=np.zeros(len(q),bool)
        for g in np.unique(l):
            pts=q[l==g];tt=q[t[l[t[:,0]]==g]]
            if not len(tt):continue
            s=pts.max(0)-pts.min(0);wide=np.linalg.norm(np.cross(tt[:,1]-tt[:,0],tt[:,2]-tt[:,0]),axis=1).sum()/2/max(s[0],1e-6)/3.14
            if s[0]>.45 and s[2]<.02 and wide<.0045 and pts[:,1].mean()>.8 and pts[:,2].mean()>0:rows.append([round(float(pts[:,2].mean()),4),round(float(pts[:,1].min())-.003,3),round(float(pts[:,1].max())+.003,3)]);mine|=l==g
        rows=[list(x) for x in sorted({tuple(r) for r in rows})]
        for z,a,b in rows:clash+=int((~mine&(abs(q[:,2]-z)<.007)&(q[:,1]>a)&(q[:,1]<b)).sum())
        if rows:res[car]=rows
    print('除霧線',len(res),'台，最多',max(map(len,res.values())),'條，會誤傷的點',clash);return res
def height(tri,p):
    a,b,c=tri[:,0],tri[:,1],tri[:,2];d=(b[:,2]-c[:,2])*(a[:,0]-c[:,0])+(c[:,0]-b[:,0])*(a[:,2]-c[:,2]);ok=np.abs(d)>1e-12;d=np.where(ok,d,1);u=((b[:,2]-c[:,2])*(p[0]-c[:,0])+(c[:,0]-b[:,0])*(p[2]-c[:,2]))/d;v=((c[:,2]-a[:,2])*(p[0]-c[:,0])+(a[:,0]-c[:,0])*(p[2]-c[:,2]))/d;w=1-u-v;h=ok&(u>=-1e-6)&(v>=-1e-6)&(w>=-1e-6);y=(u*a[:,1]+v*b[:,1]+w*c[:,1])[h];return y.max() if len(y) else None
SINK=('lens','reflector','optic','day','drl')
def parts(v,i):
    """連在一起的一塊算一個零件，回傳每塊的點。"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    q,inv=np.unique(np.round(v,4),axis=0,return_inverse=True);t=inv.ravel()[i.reshape(-1,3)];e=np.r_[t[:,[0,1]],t[:,[1,2]]];l=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(q),)*2),False)[1];return [q[l==g] for g in np.unique(l)]
out={};bad=[]
for f in sorted(glob.glob('app/motors/platform/Showroom/*.glb')):
    car=os.path.basename(f)[:-4]
    if car=='hardware':continue
    m=load(f)
    if 'lens' not in m:continue
    tri=np.concatenate([m[k][0][m[k][1].reshape(-1,3)] for k in ('paint','accent','trim') if k in m]);tri=tri[tri[:,:,2].min(1)<-.8];hood=[];other=[]
    for k in SINK:
        if k not in m:continue
        for g in parts(*m[k]):
            if g[:,0].mean()<0 or g[:,2].mean()>-.5:continue
            step=g[::max(1,len(g)//12)];d=[(height(tri,q),q[1]) for q in step];d=[y-h if h is not None else 9 for h,y in d]
            # 整塊都貼著引擎蓋（離車殼 0.4 到 6 公分）才算引擎蓋上的燈
            (hood if np.mean([.004<x<.06 for x in d])>.85 else other).append(g)
    if sum(map(len,hood))<40:continue
    H=np.concatenate(hood);O=np.concatenate(other) if other else np.zeros((0,3));lo,hi=H.min(0)-.004,H.max(0)+.004
    # 範圍框，再加一片順著引擎蓋斜的平面，把前保桿那組隔在外面
    A=np.c_[H[:,0],H[:,2],np.ones(len(H))];w=np.linalg.lstsq(A,H[:,1],rcond=None)[0];w[2]+=(H[:,1]-A@w).min()-.004
    inside=lambda q:((q>=lo)&(q<=hi)).all(1)&(q[:,1]>=q[:,0]*w[0]+q[:,2]*w[1]+w[2])
    assert inside(H).all();hit=int(inside(O).sum()) if len(O) else 0
    if hit:bad.append((car,hit));continue
    out[car]=[round(float(x),4) for x in (*lo,*hi,*w)]
print(len(out),'台有引擎蓋頭燈；分不開所以不動的',bad)
json.dump({'lamps':out,'wires':wires()},open('app/data/lamps.json','w',newline='\n'),separators=(',',':'))
