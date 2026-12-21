# SPDX-License-Identifier: AGPL-3.0-only
"""Map tightly packed CUDA results to the original per-vehicle grid cells."""
from pathlib import Path
import numpy as np
import lzma,json,sys,hashlib
from geometry import DIMS,STEP,CARS,ROOT

def sha(b):return hashlib.sha256(b).hexdigest()
def finish(source,out):
    out.mkdir(exist_ok=True,parents=True)
    records=json.loads((source/'cells.json').read_text('utf8'))
    raw=(source/'surfaces.bin').read_bytes()
    product=lzma.decompress((source/'light.bin.xz').read_bytes())
    stride=int(np.prod(DIMS))//8
    assert len(raw)==len(records)*stride*2
    assert len(product)==sum(x[1] for x in records)*2
    data={};metadata={};start=0
    for j,(code,count) in enumerate(records):
        block=raw[2*j*stride:(2*j+2)*stride]
        bits=np.unpackbits(np.frombuffer(block[stride:],dtype='u1'),bitorder='little')
        cells=np.flatnonzero(bits).astype('<u4')
        assert len(cells)==count
        scores=np.frombuffer(product,dtype='u1',count=count*2,offset=start).reshape(-1,2)
        assert np.std(scores[:,0])>10 and np.std(scores[:,1])>10
        data[code]=np.column_stack((cells,scores))
        metadata[code]=dict(source=sha((CARS/(code+'.glb')).read_bytes()),field=sha(data[code].tobytes()),
              cells=count,meanAmbient=round(float(scores[:,0].mean()/255),5),meanSky=round(float(scores[:,1].mean()/255),5))
        start+=2*count
    assert set(data)==set(x.stem for x in CARS.glob('*.glb'))
    assert len(set(x['field'] for x in metadata.values()))==len(records)
    np.savez_compressed(out/'accessibility.npz',**data)
    spec=dict(author='Nightline Rush / mars-tw',license='CC-BY-SA-4.0',shape=list(DIMS),step=STEP,
          channels=['linear cell index','ambient visibility U8','sky visibility U8'],
          raysPerSample=4096,samples=start//2,rays=(start//2)*4096,
          kernel=sha((ROOT/'tools/baking/visibility.cu').read_bytes().replace(b'\r\n',b'\n')),
          input=sha(raw),result=sha(product),archive=sha((out/'accessibility.npz').read_bytes()),cars=metadata)
    (out/'fields.json').write_text(json.dumps(spec,ensure_ascii=False,indent=2)+'\n','utf8')
    print('field',len(data),start//2,'samples',(out/'accessibility.npz').stat().st_size,'bytes')

if __name__=='__main__':finish(Path(sys.argv[1]),Path(sys.argv[2]))
