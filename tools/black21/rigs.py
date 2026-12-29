# SPDX-License-Identifier: AGPL-3.0-only
"""Build the 21 modular cars from original Blender geometry and baked visibility fields."""
from pathlib import Path
import hashlib,sys,json
root=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(root/'tools/modules'),str(root/'tools/baking')]
from modules import AXLES,DECALS,LAYERS,Source,White,save,sha,dump,read
from library import get_shading,casting
import numpy as np
app=root/'app'
motors=app/'motors'
plan=read(app/'data/modules.json')
c=read(app/'data/catalog.json')['cars']
fields=get_shading(root/'skins/source/baked')
for k,car in c.items():
    if car['source']!='black21':continue
    path=motors/'cars'/(k+'.glb')
    src=Source(path)
    row=dict(id=k,name=car['name'],surface=car['livery'],kit=car['kit'],rim=car['kit'][1],sockets={},parts={},body=car['shell'])
    for tier,name in [('Showroom','Coachwork'),('Race','RoadBody')]:
        white=White(tier)
        mesh=list(src.mesh(name))
        for j,(material,pos,normal,_,ix) in enumerate(mesh):
            ao=fields[k](np.asarray(pos,dtype=np.float32))
            mesh[j]=(material,pos,normal,ao.tolist(),ix)
        white.add(name,mesh)
        for label in DECALS+['Plate','Script','Number','LampL','LampR','JetL','JetR']+AXLES:
            loc=src.nodes[label]['translation']
            row['sockets'][label]=loc
            white.marker(label,loc)
        if tier=='Race' and 'Driver' in src.nodes:white.add('Driver',src.mesh('Driver'))
        source=sha(path.read_bytes()+tier.encode())
        white.g['extras'].update(sourceSha256=source,source='Black Apex 21')
        b=white.pack()
        row[tier]=dict(source=source,hash=sha(b),triangles=sum(len(x[-1])//3 for x in mesh))
        save(motors/'platform'/tier/path.name,b)
    kit=White('interchangeable')
    for label in LAYERS:
        mesh=list(src.mesh(label))
        points=[p for part in mesh for p in part[1]]
        lo=list(map(min,zip(*points)));hi=list(map(max,zip(*points)))
        pivot=[(x+y)*.5 for x,y in zip(lo,hi)]
        if label.startswith('Wing'):pivot[1]=lo[1]
        kit.add(label,mesh,pivot,pivot)
        row['parts'][label]=dict(origin=pivot,extent=[y-x for x,y in zip(lo,hi)])
    save(motors/'platform/Parts'/path.name,kit.pack())
    row['decalZones']={name:dict(origin=row['sockets'][name],normal=[1,0,0] if name=='Door' else [0,1,0],size=[min(1.45,car['shell']['base']*.005),.46] if name=='Door' else [.77,.54]) for name in DECALS}
    row['decalZones']['DoorL']={**row['decalZones']['Door'],'normal':[-1,0,0],'origin':[-row['sockets']['Door'][0],*row['sockets']['Door'][1:]]}
    plan['cars'][k]=row
    print(k,row['Showroom']['triangles'],row['Race']['triangles'])
assert len(plan['cars'])==95
plan['extension']=21
save(app/'data/modules.json',dump(plan))
