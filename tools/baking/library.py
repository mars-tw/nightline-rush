# SPDX-License-Identifier: AGPL-3.0-only
"""Build the stand-alone Nightline Rush vehicle library. No rendering or credentials required."""
import argparse, hashlib, json, shutil
from pathlib import Path
import numpy as np
from geometry import ROOT,CARS,glb,array,coords

C=json.loads((ROOT/'app/data/catalog.json').read_text('utf8'))
SOURCE=ROOT/'app/art/lacquer'
HUBS=('FrontL','FrontR','RearL','RearR')
FINISH={
 'black':('060810',.08,.63),'trim':('151924',.16,.53),'carbon':('202633',.46,.4),
 'glass':('132338',.34,.125),'mirror':('bacde0',.95,.11),'brushed':('8793a7',.86,.36),
 'brake':('730919',.5,.3),'led':('d70b21',.23,.27),'day':('bedefa',.13,.17),'signal':('ff6814',.24,.21),
 'tow':('ff3515',.32,.33),'drl':('92cfff',.21,.14),'cherry':('7b0d1b',.44,.19),
 'optic':('1f3b54',.51,.17),'lens':('0c182a',.34,.14),'reflector':('afbed3',.88,.14),
 'tire':('191b21',0.,.8),'bead':('25262b',.04,.64),'emboss':('575b63',.02,.59),
 'groove':('07090d',0.,.95),'barrel':('262a33',.64,.44),'milled':('bac8d4',.89,.21),
 'disc':('555964',.72,.36),'caliper':('db2817',.41,.27),'rim':('8f9ba4',.84,.26),
 'accent':('2d3744',.58,.25),'paint':('999999',.39,.215),'illustration':('ffffff',.265,.238)}
EMISSION={'led':[.86,.006,.018],'signal':[.91,.18,.015],'day':[.64,.83,1.],'drl':[.32,.63,.94]}
def casting(c):
    kit=c.get('kit',[0]*5)
    if kit[1]:return kit[1]
    shape=c['shell']['shape']
    for i,v in enumerate([('prototype','crown','bridge','mid','longnose'),('hatch','brake','estate','kamm','box'),('arc','barchetta','wedge','targa'),('saloon','muscle','fast')],4):
        if shape in v:return i
    return 0

def pigment(c,key):
    color,metal,rough=FINISH[key]
    kit=c.get('kit',[0]*5)
    model=int(c['model'])
    if key=='paint':
        color=C['league']['palette'][kit[0]] if kit[0] else {'c01':'ff411a','zero':'171922'}.get(c['id'],c['color'])
    if key=='accent':
        color=c.get('accent','efb447' if c['id']=='zero' else ['f1efe3','94f5ef','fa2944','ffbf34','f6fa63','161d27'][model%6] if c['tier']>=4 or c['source']=='rival' else '202331')
        if c['source']=='tour':color={'r01':'15304d','r02':'3672ce','r03':'ffe975'}[c['id']]
        if kit[0]:color=C['league']['trims'][kit[0]]
    if key=='rim':
        color='c99448' if c['id']=='zero' else ['b78f5b','919eac','595e69','a88154'][model%4]
        if c['source']=='tour':color={'r01':'c8eaff','r02':'e3aa42','r03':'363c56'}[c['id']]
        if kit[1]:color=['','d29647','e4ecff','384359'][kit[1]]
    if key=='caliper':
        if c['id']=='zero' or c['shell']['shape'] in ('prototype','crown','bridge'):color='ef991b'
        elif c['shell']['shape'] in ('estate','saloon'):color='2472c5'
    rgb=[(n/255)**2.2 for n in bytes.fromhex(color)]
    pbr=dict(baseColorFactor=[*rgb,1.],metallicFactor=metal,roughnessFactor=rough)
    if key=='illustration':pbr['baseColorTexture']={'index':0}
    m=dict(name=key,pbrMetallicRoughness=pbr,doubleSided=True)
    if key=='illustration':m['alphaMode']='BLEND'
    if key in EMISSION:m['emissiveFactor']=EMISSION[key]
    if key in ('paint','glass','illustration','caliper','cherry','optic','lens'):
        m['extensions']={'KHR_materials_clearcoat':dict(clearcoatFactor=.93,clearcoatRoughnessFactor=.132 if key in ('paint','illustration') else .09)}
    return m

def uv_for(c,p):
    # Match the game's meter-based paint stations with fixed glTF UVs.
    spec=c['shell'];ink=c['livery']; span=spec['base']*.005
    x,y,z=p.T
    flank=np.abs(x)/(spec['width']*.005)
    belt=spec['belt']*.01
    h=(z+span+spec['fore']*.01)/(spec['hood']*.01)
    fx,fy=ink['focus']
    if c['source']=='legend':
        u=.47+z/((belt-.065)*4.1)
        v=.49-(y-(belt*.5+.072))/(belt-.045)
        hx=.465-x*.371
        hy=1.08-1.19*h
    else:
        height=np.clip(belt-.11,.56,.87)
        d=z/(height*4)
        u=fx+d/np.sqrt(1+(d/np.where(d>0,1-fx,fx))**2)
        v=fy-(y-(belt*.5+.081))/height
        hx=fx-x/(4.*max(.5,spec['hood']*.0078))
        hy=fy+(.49-h)*1.09
    return np.c_[u,v],np.c_[hx,hy],flank,h

def divide(c,p,faces):
    # Keep an opaque base under each print. Fade at the sill, shoulder and hood returns.
    yield faces,'paint',None
    side,hood,x,h=uv_for(c,p)
    def feather(t,a,b):
        k=np.clip((t-a)/(b-a),0.,1.)
        return k*k*(3.-2.*k)
    u,v=side.T
    belt=c['shell']['belt']*.01
    lateral=feather(x,.60,.73)*feather(p[:,1],.10,.20)*(1.-feather(p[:,1],belt-.08,belt+.035))
    lateral*=feather(np.minimum(u,1.-u),.035,.145)*feather(np.minimum(v,1.-v),.022,.105)
    deck=feather(h,.09,.28)*(1.-feather(h,.74,.9))*(1.-feather(x,.47,.652))*feather(p[:,1],.32,.53)
    deck*=feather(np.minimum(hood[:,1],1-hood[:,1]),.015,.115)
    for uv,opacity,axis in [(side,lateral,0),(hood,deck,1)]:
        mask=opacity[faces].max(1)>.008
        if not mask.any():continue
        tex=uv.clip([.014,.048],[.986,.952])
        tex[:,1]=(tex[:,1]+c['livery']['row'])*.25
        positions=p.copy()
        positions[:,axis]+=.0012*np.sign(positions[:,axis])
        yield faces[mask],'illustration',(tex,opacity,positions)

class Bin:
    def __init__(self):self.raw=bytearray()
    def add(self,a):
        start=len(self.raw)
        self.raw.extend(a.tobytes())
        self.raw.extend(bytes(-len(self.raw)%4))
        return start

def encode(stream,position,normal,faces,mat,uv=None,ao=None):
    # Remove unreferenced and zero-area triangles and repack dense 16-bit indices.
    tri=position[faces]
    nz=(np.linalg.norm(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]),axis=1)>1e-10)
    faces=faces[nz]
    if not len(faces):return None
    keep,idx=np.unique(faces.ravel(),return_inverse=True)
    p=(uv[2] if uv is not None else position)[keep].astype('<f4')
    n=normal[keep].copy()
    mag=np.linalg.norm(n,axis=1)
    n[mag<1e-6]=[0,1,0]
    n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-6)
    normals=np.zeros((len(n),4),dtype='i1')
    normals[:,:3]=(n*127).round().astype('i1')
    indices=idx.astype('<u2' if len(keep)<65535 else '<u4')
    fields={}
    def field(key,a,ctype,dim,**extras):
        fields[key]=(stream.add(a),a.nbytes,dict(componentType=ctype,count=len(a),type=dim,**extras))
    field('POSITION',p,5126,'VEC3',min=p.min(axis=0).tolist(),max=p.max(axis=0).tolist())
    field('NORMAL',normals,5120,'VEC3',normalized=True)
    if uv is not None:field('TEXCOORD_0',(uv[0][keep]*65535).round().astype('<u2'),5123,'VEC2',normalized=True)
    if ao is not None or uv is not None:
        # Preserve lamp radiance: this multiplier belongs only to the reflective base.
        rgba=np.full((len(keep),4),255,'u1')
        if ao is not None:rgba[:,:3]=(ao[keep,None]*255).round().clip(0,255).astype('u1')
        if uv is not None:rgba[:,3]=(uv[1][keep]*255).round().clip(0,255).astype('u1')
        field('COLOR_0',rgba,5121,'VEC4',normalized=True)
    field('index',indices,5123 if indices.dtype.itemsize==2 else 5125,'SCALAR')
    return mat,fields

def parts(g,b,n,stream,c=None,shade=None):
    index=next(j['mesh'] for j in g['nodes'] if j['name']==n)
    out=[]
    for v in g['meshes'][index]['primitives']:
        mat=g['materials'][v['material']]['name']
        pos=array(g,b,v['attributes']['POSITION'])
        normal=array(g,b,v['attributes']['NORMAL'])
        faces=array(g,b,v['indices']).reshape(-1,3)
        a=shade(pos) if shade and mat not in EMISSION else None
        if a is not None:
            # Average neighbourhoods on each material separately to suppress grid banding.
            i,j,k=faces.T
            src=np.concatenate((i,j,k,j,k,i));dst=np.concatenate((j,k,i,i,j,k))
            degree=np.maximum(1,np.bincount(src,minlength=len(pos)))
            for _ in range(2):
                avg=np.bincount(src,weights=a[dst],minlength=len(pos))/degree
                a=.57*a+.43*avg
        for ff,mm,tex in (divide(c,pos,faces) if c and mat=='paint' and n in ('Coachwork','RoadBody') else [(faces,mat,None)]):
            d=encode(stream,pos,normal,ff,mm,tex,a)
            if d:out.append(d)
    return out


def get_shading(directory):
    if directory is None:return {}
    # The compact product stores sorted cell numbers and two 8-bit light channels per car.
    spec=json.loads((directory/'fields.json').read_text('utf8'))
    if hashlib.sha256((directory/'accessibility.npz').read_bytes()).hexdigest()!=spec['archive']:
        raise ValueError('bake archive changed')
    cache=np.load(directory/'accessibility.npz',allow_pickle=False)
    def readfield(k):
        data=cache[k]
        if hashlib.sha256((CARS/(k+'.glb')).read_bytes()).hexdigest()!=spec['cars'][k]['source']:
            raise ValueError('model needs a new bake: '+k)
        def result(p):
            loc=coords(p)
            q=np.searchsorted(data[:,0],loc)
            if np.any(data[q,0]!=loc):raise ValueError('bake geometry mismatch: '+k)
            ambient,sky=data[q,1:].astype('float32').T/255.
            return np.clip(.42+.58*np.minimum(1.,ambient*1.48)+.07*(sky-.54),.42,1.)
        return result
    return {k:readfield(k) for k in C['cars']}

def generate(base,baked):
    base.mkdir(parents=True,exist_ok=True)
    aod=get_shading(baked)
    (base/'paint').mkdir(exist_ok=True)
    entries={}
    for detail,node_name,ext in [('Showroom','Coachwork',''),('Race','RoadBody','_run')]:
        folder=base/detail
        folder.mkdir(exist_ok=True)
        common=Bin()
        gear,raw=glb(CARS.parent/('running_gear'+ext+'.glb'))
        hardware={n['name']:parts(gear,raw,n['name'],common) for n in gear['nodes'] if 'mesh' in n}
        (folder/'hardware.bin').write_bytes(common.raw)
        for item in C['cars'].values():
            id=item['id']
            g,data=glb(CARS/(id+'.glb'))
            nodes={n['name']:n for n in g['nodes']}
            panel=item['livery']['panel']
            bitmap='panel%d.png'%panel
            if not (base/'paint'/bitmap).exists():shutil.copyfile(SOURCE/bitmap,base/'paint'/bitmap)
            kit=item.get('kit',[0]*5)
            body=Bin()
            gl=dict(asset=dict(version='2.0',generator='Nightline Rush / Factory Library',copyright='Nightline Rush / mars-tw (CC BY-SA 4.0, licensable rights only)'),
                scene=0,scenes=[dict(name=item['name'],nodes=[0])],
                extensionsUsed=['KHR_materials_clearcoat','KHR_mesh_quantization'],extensionsRequired=['KHR_mesh_quantization'],
                buffers=[],bufferViews=[],accessors=[],meshes=[],materials=[],nodes=[],
                images=[dict(uri='../paint/'+bitmap)],textures=[dict(source=0,sampler=0)],samplers=[dict(wrapS=33071,wrapT=33071,minFilter=9987,magFilter=9729)])
            materials={}
            metrics=dict(triangles=0,vertices=0,draws=0)
            refs={}
            def attach(name,parent,geometry=None,**data):
                n=dict(name=name,**data)
                if geometry is not None:
                    mesh,prims,slot=geometry
                    for mat,fields in prims:
                        metrics['triangles']+=fields['index'][2]['count']//3
                        metrics['vertices']+=fields['POSITION'][2]['count']
                        metrics['draws']+=1
                    if mesh not in refs:
                        refs[mesh]=len(gl['meshes'])
                        record=dict(name=mesh,primitives=[])
                        gl['meshes'].append(record)
                        for mat,fields in prims:
                            if mat not in materials:
                                materials[mat]=len(gl['materials'])
                                gl['materials'].append(pigment(item,mat))
                            prim=dict(attributes={},material=materials[mat])
                            for key,(off,size,a) in fields.items():
                                view=dict(buffer=slot,byteOffset=off,byteLength=size,target=34963 if key=='index' else 34962)
                                if key=='NORMAL':view['byteStride']=4
                                idx=len(gl['accessors'])
                                gl['accessors'].append(dict(a,bufferView=len(gl['bufferViews'])))
                                gl['bufferViews'].append(view)
                                if key=='index':prim['indices']=idx
                                else:prim['attributes'][key]=idx
                            record['primitives'].append(prim)
                    n['mesh']=refs[mesh]
                index=len(gl['nodes'])
                gl['nodes'].append(n)
                if parent is not None:gl['nodes'][parent].setdefault('children',[]).append(index)
                return index
            root=attach(id,None,extras=dict(variant=detail,units='metre',front='-Z',livery=item['livery']['name'],baked=bool(aod)))
            shell=attach('SprungBody',root)
            selected=[node_name,'Wing'+str(kit[2]),'Aero'+str(kit[3]),'Stripe'+str(kit[4])]
            for name in selected:
                if name not in nodes:
                    if name not in ('Aero0','Stripe0'):raise KeyError((id,name))
                    continue
                ps=parts(g,data,name,body,item,aod.get(id) if name==node_name else None)
                attach(name,shell,(name,ps,0))
            for key,n in nodes.items():
                if 'mesh' not in n and key not in HUBS:attach(key,shell,translation=n.get('translation',[0.,0.,0.]))
            rim='Rim'+str(casting(item))
            for hub in HUBS:
                x,y,z=nodes[hub]['translation']
                x+=.018 if x>0 else -.018
                stand=attach(hub,root,translation=[x,y,z],extras={'steerAxis':'Y' if hub.startswith('Front') else 'fixed'})
                turn=attach('Spin_'+hub,stand,(hub,hardware[hub],1),extras={'spinAxis':'X'})
                attach(rim+'_'+hub,turn,(rim,hardware[rim],1),**({'rotation':[0,1,0,0]} if x<0 else {}))
                size=.91 if hub.startswith('Rear') else 1.
                attach('Caliper_'+hub,stand,('Caliper',hardware['Caliper'],1),scale=[-1 if x<0 else 1,size,-size if z>0 else size])
            gl['buffers']=[dict(uri=id+'.bin',byteLength=len(body.raw)),dict(uri='hardware.bin',byteLength=len(common.raw))]
            (folder/(id+'.bin')).write_bytes(body.raw)
            text=json.dumps(gl,separators=(',',':'),ensure_ascii=False).encode()
            (folder/(id+'.gltf')).write_bytes(text)
            meta=entries.setdefault(id,dict(id=id,model=item['name'],category=item['source'],tier=C['tiers'][item['tier']],livery=item['livery'],kit=kit,rim=casting(item),body=item['shell']))
            meta[detail]=dict(**metrics,path=detail+'/'+id+'.gltf',uniqueBytes=len(text)+len(body.raw))
        print(detail,len(entries),sum(m[detail]['triangles']for m in entries.values()),'triangles',flush=True)
    total={k:sum(m[k]['uniqueBytes'] for m in entries.values())+(base/k/'hardware.bin').stat().st_size for k in ('Showroom','Race')}
    models=list(entries.values())
    assert len(models)==len(C["cars"]) and all(m['Race']['triangles']<m['Showroom']['triangles'] for m in models)
    manifest=dict(title='Nightline Rush · 車輛素材庫',version=18,author='Nightline Rush / mars-tw',license='CC-BY-SA-4.0',ambientBake=bool(aod),bytesExcludingPaint=total,cars=models)
    (base/'library.json').write_text(json.dumps(manifest,indent=2,ensure_ascii=False)+'\n','utf8')
    print('shared paint sheets',len(list((base/'paint').glob('*.png'))),'file sizes',total,flush=True)
    return manifest

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('dest',type=Path)
    parser.add_argument('--bake',type=Path,help='Directory containing accessibility.npz')
    args=parser.parse_args()
    generate(args.dest,args.bake)
