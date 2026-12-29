# SPDX-License-Identifier: AGPL-3.0-only
"""Pack a stock car with its own wheel subset and PNG. Uses only the Python standard library."""
import argparse,json,struct
from pathlib import Path

def convert(path):
    path=Path(path).resolve()
    parent=path.parent.parent
    def read(uri):
        f=(path.parent/uri).resolve()
        if not f.is_relative_to(parent):raise ValueError('resource outside the vehicle library')
        return f.read_bytes()
    doc=json.loads(path.read_text('utf8'))
    src=[read(x['uri']) for x in doc['buffers']]
    output=bytearray()
    def add(data):
        start=len(output)
        output.extend(data)
        output.extend(b'\0'*(-len(output)%4))
        return start
    for view in doc['bufferViews']:
        data=src[view['buffer']]
        start=view.get('byteOffset',0)
        part=data[start:start+view['byteLength']]
        if len(part)!=view['byteLength']:raise ValueError('missing mesh data')
        view.update(buffer=0,byteOffset=add(part))
    for image in doc['images']:
        data=read(image.pop('uri'))
        assert data[:8]==b'\x89PNG\r\n\x1a\n'
        image.update(bufferView=len(doc['bufferViews']),mimeType='image/png')
        doc['bufferViews'].append(dict(buffer=0,byteOffset=add(data),byteLength=len(data)))
    doc['buffers']=[dict(byteLength=len(output))]
    desc=json.dumps(doc,ensure_ascii=False,separators=(',',':')).encode('utf8')
    desc+=b' '*(-len(desc)%4)
    return struct.pack('<4sIII4s',b'glTF',2,28+len(desc)+len(output),len(desc),b'JSON')+desc+struct.pack('<I4s',len(output),b'BIN\0')+output

if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('vehicle',type=Path,help='a .gltf or folder containing library.json')
    ap.add_argument('destination',type=Path,nargs='?')
    args=ap.parse_args()
    p=args.vehicle
    if p.is_file():
        if p.suffix!='.gltf':ap.error('Choose an exported .gltf')
        target=args.destination or p.with_suffix('.glb')
        if target.suffix.lower()!='.glb':ap.error('Destination must be a .glb')
        with target.open('xb') as f:f.write(convert(p))
        print(target)
    else:
        manifest=json.loads((p/'library.json').read_text('utf8'))
        dest=args.destination or p/'Embedded'
        for v in sorted(manifest['cars'],key=lambda x:(x['livery']['panel'],x['id'])):
            panel=v['livery']['panel']
            for tier in ['Showroom','Race']:
                d=dest/tier;d.mkdir(parents=True,exist_ok=True)
                out=d/('%02d_%s_%s.glb'%(panel,v['id'],tier))
                out.write_bytes(convert(p/v[tier]['path']))
        print(len(manifest['cars'])*2,'portable GLBs')
