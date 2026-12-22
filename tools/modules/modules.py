# SPDX-License-Identifier: AGPL-3.0-only
"""Construct modular unpainted GLBs from the two V18 LODs and their source fittings.
Run on a studio worker: python3 modules.py input output
The builder takes only mechanical and coating metadata. It has no network dependency.
"""
import hashlib,json,math,struct,sys,zipfile
from pathlib import Path
from collections import defaultdict

AXLES=['FrontL','FrontR','RearL','RearR']
DECALS=['Bonnet','Door','Canopy','Trunk']
LAYERS=['Wing0','Wing1','Wing2','Wing3','Aero1','Aero2','Stripe1','Stripe2','Stripe3']
WHITE={'baseColorFactor':[.76,.77,.78,1],'metallicFactor':0,'roughnessFactor':.52}
def read(p):return json.loads(p.read_text(encoding='utf8'))
def dump(d):return json.dumps(d,ensure_ascii=False,separators=(',',':')).encode('utf8')
def save(p,b):p.parent.mkdir(exist_ok=True,parents=True);p.write_bytes(b)
def sha(b):return hashlib.sha256(b).hexdigest()
def vecadd(a,b):return [round(i+j,6) for i,j in zip(a,b)]
class Source:
    def __init__(self,p):
        if p.suffix=='.gltf':
            self.g=read(p)
            self.b=[(p.parent/x['uri']).read_bytes() for x in self.g['buffers']]
        else:
            b=p.read_bytes()
            assert b[:4]==b'glTF'
            stop=20+struct.unpack_from('<I',b,12)[0]
            self.g=json.loads(b[20:stop]);self.b=[b[stop+8:]]
        self.nodes={v['name']:v for v in self.g['nodes']}
    def decode(self,i):
        a=self.g['accessors'][i]
        v=self.g['bufferViews'][a['bufferView']]
        fmt={5126:'f',5125:'I',5123:'H',5121:'B',5120:'b'}[a['componentType']]
        n={'VEC3':3,'VEC4':4,'SCALAR':1,'VEC2':2}[a['type']]
        fmt='<'+fmt*n
        sz=struct.calcsize(fmt)
        start=v.get('byteOffset',0)+a.get('byteOffset',0)
        stride=v.get('byteStride',sz)
        data=self.b[v['buffer']][start:start+stride*a['count']]
        return list(struct.iter_unpack(fmt+'x'*(stride-sz),data))
    def mesh(self,name):
        node=self.nodes[name]
        for prim in self.g['meshes'][node['mesh']]['primitives']:
            k=self.g['materials'][prim['material']]['name']
            if k=='illustration':continue # Applied at runtime using the replaceable V18 PNG panel.
            a=prim['attributes']
            p=self.decode(a['POSITION']); n=self.decode(a['NORMAL'])
            if self.g['accessors'][a['NORMAL']]['componentType']==5120:
                n=[tuple(x/math.sqrt(max(1,sum(y*y for y in v))) for x in v) for v in n]
            ao=[v[0]/255. for v in self.decode(a['COLOR_0'])] if 'COLOR_0'in a else [1.]*len(p)
            idx=[x[0]for x in self.decode(prim['indices'])]
            yield k,p,n,ao,idx

class White:
    def __init__(self,kind):
        self.g={'asset':{'version':'2.0','generator':'Nightline Modular Studio 19','copyright':'Nightline Rush / mars-tw | CC BY-SA 4.0'},
                'scene':0,'scenes':[{'nodes':[]}],'nodes':[],'materials':[],'meshes':[],'bufferViews':[],'accessors':[],
                'extras':{'source':'Fleet 18','variant':kind,'units':'m','forward':'-Z','up':'+Y'}}
        self.b=bytearray();self.mats={}
    def field(self,values,fmt,size,typ,tag,bounds=False):
        start=len(self.b)
        count=len(values)
        if size==1:raw=struct.pack('<%d%s'%(count,fmt),*values)
        else:
            pack=struct.Struct('<'+fmt*size).pack
            raw=b''.join(pack(*v) for v in values)
        self.b.extend(raw);self.b.extend(bytes(-len(self.b)%4))
        arr={'componentType':typ,'type':'SCALAR' if size==1 else 'VEC'+str(size),'bufferView':len(self.g['bufferViews']),'count':count}
        if bounds:
            arr['min']=list(map(min,zip(*values)));arr['max']=list(map(max,zip(*values)))
        self.g['bufferViews'].append(dict(buffer=0,byteOffset=start,byteLength=len(raw),target=tag))
        self.g['accessors'].append(arr)
        return len(self.g['accessors'])-1
    def marker(self,name,p):
        self.g['scenes'][0]['nodes'].append(len(self.g['nodes']))
        self.g['nodes'].append(dict(name=name,translation=p))
    def add(self,name,mesh,offset=None,loc=None,combine=False):
        groups=defaultdict(lambda:[[],[],[],[]])
        for key,p,n,ao,ix in mesh:
            # The low-poly hardware uses one surface per rotating element. UV.x is a material code.
            code={'tire':1,'disc':2,'rim':3,'milled':4,'barrel':5,'caliper':6,'groove':7,'bead':1,'emboss':15}.get(key,0)
            target='rolling' if combine and code else key
            pos,norm,uv,idx=groups[target]
            base=len(pos);idx.extend(a+base for a in ix)
            pos.extend(p if not offset else [(a-offset[0],b-offset[1],c-offset[2]) for a,b,c in p])
            norm.extend(n);uv.extend([(code/32.,value) for value in ao])
        primitives=[]
        for key,(pos,norm,uv,idx) in groups.items():
            if key not in self.mats:
                self.mats[key]=len(self.g['materials'])
                self.g['materials'].append(dict(name=key,pbrMetallicRoughness=WHITE,doubleSided=True))
            short=len(pos)<65535
            primitives.append(dict(attributes=dict(POSITION=self.field(pos,'f',3,5126,34962,True),
                               NORMAL=self.field(norm,'f',3,5126,34962),TEXCOORD_0=self.field(uv,'f',2,5126,34962)),
                               indices=self.field(idx,'H' if short else 'I',1,5123 if short else 5125,34963),
                               material=self.mats[key]))
        self.marker(name,loc if loc else [0,0,0])
        self.g['nodes'][-1]['mesh']=len(self.g['meshes'])
        self.g['meshes'].append({'name':name,'primitives':primitives})
    def pack(self):
        self.g['buffers']=[dict(byteLength=len(self.b))]
        j=dump(self.g);j+=b' '*(-len(j)%4)
        return struct.pack('<4sIII4s',b'glTF',2,len(j)+len(self.b)+28,len(j),b'JSON')+j+struct.pack('<I4s',len(self.b),b'BIN\0')+self.b

def build(src,out):
    lib=read(src/'library.json')
    assert lib['version']==18 and lib['ambientBake'] and len(lib['cars']) in (87,95)
    recipe={'version':19,'source':18,'license':'CC-BY-SA-4.0','cars':{},'rimOptions':list(range(8))}
    for tier,suffix in [('Showroom',''),('Race','_run')]:
        gear=Source(src/('running_gear'+suffix+'.glb'))
        rig=White(tier)
        for label in AXLES+['Caliper']+['Rim'+str(j) for j in range(8)]:
            mesh=list(gear.mesh(label))
            rig.add(label,mesh,combine=tier=='Race')
            if tier=='Showroom':
                loose=White('loose hardware');loose.add(label,mesh)
                save(out/'White'/'Hardware'/(label+'.glb'),loose.pack())
        save(out/'platform'/tier/'hardware.glb',rig.pack())
    for c in lib['cars']:
        cid=c['id'];native=Source(src/'cars'/(cid+'.glb'))
        fit={'id':cid,'name':c['model'],'surface':c['livery'],'kit':c['kit'],'rim':c['rim'],'sockets':{},'parts':{},'body':c['body']}
        for tier,label in [('Showroom','Coachwork'),('Race','RoadBody')]:
            path=src/c[tier]['path']
            original=Source(path)
            part=White(tier)
            body=list(original.mesh(label))
            assert any(min(p[3])<.9 for p in body)
            part.add(label,body)
            for name in DECALS+['Plate','Script','Number','LampL','LampR','JetL','JetR']+AXLES:
                p=original.nodes[name]['translation']
                if name in AXLES:assert abs(p[1]-.355)<1e-4
                fit['sockets'][name]=p
                part.marker(name,p)
            if tier=='Race' and 'Driver' in native.nodes:
                part.add('Driver',native.mesh('Driver'))
            part.g['extras']['sourceSha256']=sha(path.read_bytes()+original.b[0])
            payload=part.pack()
            fit[tier]={'source':part.g['extras']['sourceSha256'],'hash':sha(payload),'triangles':sum(len(p[-1])//3 for p in body)}
            save(out/'platform'/tier/(cid+'.glb'),payload)
        fittings=White('interchangeable')
        for label in LAYERS:
            if label not in native.nodes:raise RuntimeError(cid+' '+label)
            mesh=list(native.mesh(label))
            # Store each accessory about a local mount, retaining its vehicle-space bind pose.
            points=[p for s in mesh for p in s[1]]
            lo=list(map(min,zip(*points)));hi=list(map(max,zip(*points)))
            anchor=[(x+y)*.5 for x,y in zip(lo,hi)]
            if label.startswith('Wing'):anchor[1]=lo[1]
            fit['parts'][label]={'origin':anchor,'extent':[y-x for x,y in zip(lo,hi)]}
            fittings.add(label,mesh,anchor,anchor)
            single=White('loose accessory')
            single.add(label,mesh,anchor)
            single.g['extras'].update(socket=label,bind=anchor,vehicle=cid)
            save(out/'White'/'Parts'/cid/(label+'.glb'),single.pack())
        fit['decalZones']={name:{'origin':fit['sockets'][name],'normal':[1,0,0] if name=='Door' else [0,1,0],
                                     'size':[min(1.45,c['body']['base']*.005),.46] if name=='Door' else [.77,.54]}for name in DECALS}
        fit['decalZones']['DoorL']={**fit['decalZones']['Door'],'normal':[-1,0,0],'origin':[-fit['sockets']['Door'][0],*fit['sockets']['Door'][1:]]}
        save(out/'platform'/'Parts'/(cid+'.glb'),fittings.pack())
        save(out/'White'/'Plans'/(cid+'.json'),json.dumps(fit,ensure_ascii=False,indent=2).encode())
        recipe['cars'][cid]=fit
        print('BUILT',cid,flush=True)
    save(out/'modules.json',dump(recipe))
    print('MODULES',len(recipe['cars']),len(list((out/'White').rglob('*.glb'))),flush=True)

if __name__=='__main__':build(Path(sys.argv[1]),Path(sys.argv[2]))
