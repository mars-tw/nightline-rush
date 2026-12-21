# SPDX-License-Identifier: AGPL-3.0-only
"""Pack original glTF surfaces for the CUDA integrator, no account data or texture inputs.
Run from the project root with Python, NumPy and Numba. Units in metres, Y up.
"""
from pathlib import Path
import json, struct, lzma, sys
import numpy as np
from numba import njit

ROOT=Path(__file__).resolve().parents[2]
CARS=ROOT/'app/motors/cars'
DIMS=(128,96,256)
STEP=.023
CENTRE=np.array([64.,3.,128.])
def glb(file):
    b=file.read_bytes()
    assert b[:4]==b'glTF' and len(b)==struct.unpack_from('<I',b,8)[0]
    off=20+struct.unpack_from('<I',b,12)[0]
    j=json.loads(b[20:off])
    assert b[off+4:off+8]==b'BIN\0'
    return j,b[off+8:]

def array(g,data,i):
    a=g['accessors'][i]
    v=g['bufferViews'][a['bufferView']]
    t={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']]
    cols={'VEC3':3,'SCALAR':1,'VEC4':4}[a['type']]
    assert v.get('byteStride',np.dtype(t).itemsize*cols)==np.dtype(t).itemsize*cols
    return np.frombuffer(data,t,count=a['count']*cols,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,cols)

def surfaces(g,buf):
    for node in g['nodes']:
        if node['name'] not in ('Coachwork','RoadBody'):continue
        assert not any(key in node for key in ('matrix','translation','scale','rotation'))
        for prim in g['meshes'][node['mesh']]['primitives']:
            pos=array(g,buf,prim['attributes']['POSITION'])
            face=array(g,buf,prim['indices']).reshape(-1,3)
            yield node['name'],g['materials'][prim['material']]['name'],prim,pos,face

def coords(p):
    c=p.astype('float64')/STEP+CENTRE
    q=np.floor(c).astype('int32')
    if np.any(q<0) or np.any(q>=DIMS):raise ValueError('outside bake bounds')
    return (q[:,2]*96+q[:,1])*128+q[:,0]

@njit(cache=False)
def raster(grid,p,f):
    # Sweep the longest edge of each triangle. Sample the perpendicular
    # segments at less than one grid cell to avoid a porous silhouette.
    for i in range(f.shape[0]):
        a,b,c=f[i,0],f[i,1],f[i,2]
        ab=ac=bc=0.
        for k in range(3):
            ab+=(p[a,k]-p[b,k])**2
            ac+=(p[a,k]-p[c,k])**2
            bc+=(p[b,k]-p[c,k])**2
        if ab>ac and ab>bc: b,c=c,b
        elif bc>ac: a,b=b,a
        # ac is the longest edge. bc should be the shorter of the two other edges.
        r=0.
        for k in range(3):r+=(p[b,k]-p[c,k])**2-(p[a,k]-p[b,k])**2
        if r>0:a,c=c,a
        steps=1+int(1.55*max(ab,ac,bc)**.5)
        side=0.
        for k in range(3):side+=(p[b,k]-p[c,k])**2
        for u in range(steps+1):
            t=u/steps
            j=1+int(side**.5*t*1.55)
            for v in range(j+1):
                s=t*v/j
                x=int(p[a,0]*(1.-t)+p[b,0]*(t-s)+p[c,0]*s)
                y=int(p[a,1]*(1.-t)+p[b,1]*(t-s)+p[c,1]*s)
                z=int(p[a,2]*(1.-t)+p[b,2]*(t-s)+p[c,2]*s)
                grid[(z*96+y)*128+x]=1

def pack(file):
    g,data=glb(file)
    n=int(np.prod(DIMS))
    solid=np.zeros(n,'u1')
    targets=np.zeros(n,'u1')
    for lod,mat,prim,pos,face in surfaces(g,data):
        targets[coords(pos)]=1
        if lod=='Coachwork':raster(solid,pos.astype('float64')/STEP+CENTRE,face)
    # Wheel swept volumes keep the well dark without baking the spoke position or optional body kits.
    for node in g['nodes']:
        if node['name'] in ['FrontL','RearL','FrontR','RearR']:
            x,y,z=node['translation']
            x+=np.sign(x)*.018
            a,b,c=np.ogrid[:256,:96,:128]
            mask=(((a+.5-128)*STEP-z)**2+((b+.5-3)*STEP-y)**2<=.355**2)&(np.abs((c+.5-64)*STEP-x)<.132)
            solid[mask.ravel()]=1
    return np.packbits(solid,bitorder='little').tobytes()+np.packbits(targets,bitorder='little').tobytes(),int(targets.sum())

def prepare(dest):
    dest.mkdir(parents=True,exist_ok=True)
    entries=[]
    names=sorted(CARS.glob('*.glb'))
    for j,file in enumerate(names):
        raw,n=pack(file)
        entries.append((file.stem,n))
        with (dest/'surfaces.bin').open('ab' if j else 'wb') as f:f.write(raw)
        if (j+1)%10==0:print('packed',j+1,flush=True)
    (dest/'cells.json').write_text(json.dumps(entries),encoding='utf8')
    with lzma.open(dest/'surfaces.xz','wb',preset=4) as compressed:
        compressed.write((dest/'surfaces.bin').read_bytes())
    print('surfaces',len(names),'points',sum(t[1]for t in entries),'bytes',(dest/'surfaces.xz').stat().st_size)

if __name__=='__main__':prepare(Path(sys.argv[1]))
