"""Blender 5.x -b -t 4 -P skins/source/quarters29.py
Edit the atlas in app/street24/quarters29.png and the measured profiles here.
Local coordinates are metres; UV rectangles use a single tile as their unit.
The wrinkled surface and balcony ledges are baked into four-vertex faces, as
in street24. No image processing or texture generation at build or run time.
"""
import bpy
import json
import struct
import array
from pathlib import Path

APP = Path(__file__).resolve().parents[2] / 'app'
DATA = APP / 'data'
bpy.ops.wm.read_factory_settings(use_empty=True)
photo = bpy.data.images.load(str(APP / 'street24/quarters29.png'))
mat = bpy.data.materials.new('Blue hour')
mat.use_nodes = True
image = mat.node_tree.nodes.new('ShaderNodeTexImage')
image.image = photo
mat.node_tree.links.new(image.outputs['Color'], mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
blob = bytearray()
index = {}
houses = {}
# Left edge, centre and right edge of individual bays, normalized measured
# coordinates. Depth is positive towards the street.
profiles = [
    (12.3, 13.9, [(.058,.335),(.373,.626),(.676,.935)], [(.247,.278,.31),(.483,.529,.47),(.725,.758,.36)]),
    (11.6, 13.7, [(.038,.33),(.36,.646),(.685,.968)], [(.166,.229,.62),(.411,.484,.61),(.649,.72,.64),(.783,.878,1.16)]),
    (14.2, 15.8, [(.072,.30),(.373,.625),(.70,.921)], [(.222,.257,.32),(.451,.495,.31),(.718,.762,.45)]),
    (15.2, 14.6, [(.078,.317),(.397,.627),(.703,.934)], [(.708,.746,.42)]),
    (18.7, 15.8, [(.126,.342),(.383,.612),(.665,.898)], [(.046,.082,.26),(.296,.337,.3),(.518,.563,.34),(.708,.757,.52)]),
    (13.2, 15.0, [(.073,.317),(.355,.657),(.679,.937)], [(.145,.226,.79),(.385,.455,.79),(.608,.692,.79)]),
    (9.8, 11.6, [(.10,.329),(.378,.623),(.683,.91)], [(.001,.048,.53),(.233,.289,.76),(.469,.537,.66),(.704,.772,.9)]),
    (10.3, 14.1, [(.25,.857)], [(.193,.245,.31),(.423,.476,.22),(.668,.733,.32)]),
    (10.8, 13.0, [(.022,.221),(.27,.532),(.614,.93)], [(.222,.257,.27),(.45,.487,.28),(.667,.746,.58)])]

def store(name,xyz,uv,col):
    n=len(xyz)//3
    assert n%4==0 and len(uv)==2*n and len(col)==4*n
    index[name]={'solid':[len(blob),n]}
    for values in (xyz,uv,col):
        blob.extend(array.array('f',values).tobytes())

def build(i,level):
    w,h,bays,bands=profiles[i]
    name=f'q{i}_{level}'
    houses['q'+str(i)]={'w':w, 'slots':[]}
    # A second row of tall lofts, stepped back from the main frontage.
    far=level in (2,4)
    second=level>=3
    h*=1.15 if second else 1.
    width=w*(1.18 if second else 1.)
    depth=w*.78
    verts=[]; coords=[]; colours=[]
    def face(corners,tex,albedo=1.):
        for (x,y,z),(u,v) in zip(corners,tex):
            verts.append(((x-.5)*width,z,(1.-y)*h))
            coords.append(((i%3+.009+.982*u)/3.,1.-(i//3+.009+.982*v)/3.))
            value=albedo*(.26+.12*y)*(.74 if second else 1.)
            colours.extend((value*.97,value,1.08*value,1.))
    def uv(x0,y0,x1,y1):
        return [(x0,y0),(x1,y0),(x1,y1),(x0,y1)]
    def panel(x0,y0,x1,y1,a,b,lighting=1.):
        face([(x0,y0,a),(x1,y0,a),(x1,y1,b),(x0,y1,b)],uv(x0,y0,x1,y1),lighting)
    def relief(x,y,r,t,d,base=0.):
        panel(x,y,r,t,d,d)
        for u in [x,r]:
            face([(u,y,base),(u,y,d),(u,t,d),(u,t,base)],uv(u-.011,y,u+.011,t),.55)
        for v in [y,t]:
            face([(x,v,base),(r,v,base),(r,v,d),(x,v,d)],uv(x,v-.007,r,v+.007),.76 if v==y else .34)
    # Side walls wrap the same measured material around the corner. Sill plinth
    # descends below grade so a banked approach cannot expose the bottom.
    panel(0,0,1,1,0,0)
    face([(0,1,0),(1,1,0),(1,1+3/h,0),(0,1+3/h,0)],uv(0,.961,1,.99),.38)
    for x in (0,1):
        face([(x,0,0),(x,0,-depth),(x,1,-depth),(x,1,0)],uv(0,0,1,1),.65)
        face([(x,1,0),(x,1,-depth),(x,1+3/h,-depth),(x,1+3/h,0)],uv(0,.961,1,.99),.28)
    face([(0,0,0),(1,0,0),(1,0,-depth),(0,0,-depth)],uv(.1,.022,.9,.065),.34)
    if second:
        for floor in range(1,3 if i in (5,7) else 2):
            top=-floor*.71
            face([(0,top,0),(1,top,0),(1,top+.71,0),(0,top+.71,0)],uv(0,0,1,.71),.81)
            for x in (0,1):
                face([(x,top,0),(x,top,-depth),(x,top+.71,-depth),(x,top+.71,0)],uv(0,0,1,.71),.53)
    if not far:
        for y,t,d in bands:
            if i==1:
                for x,r in bays:
                    if y>.77:
                        panel(x,y,r,t,.08,d);relief(x,t,r,t+.018,d)
                    else:relief(x,y,r,t,d)
            else:relief(.002,y,.998,t,d)
        if level==0:
            # Stone and brick jambs; corrugated loading bays and fluorescent service channels.
            for j,(x,r) in enumerate(bays):
                if i in (0,2,3,4,5,6):
                    relief(x-.047,.028,x-.007,.995,.23 if i!=2 else .36)
                    if j==len(bays)-1:relief(r+.006,.028,r+.045,.995,.2)
                if i in (0,1,2,3,4,6):
                    for y in [.061,.309,.552]:
                        relief(x+.058,y,r-.058,y+.135,.047)
            if i==0:relief(.359,.423,.665,.518,.88)
            if i==5:relief(.87,.004,.934,.71,.86)
            if i==7:
                for x in (.026,.91):relief(x,.006,x+.059,.983,.52)
                for y in (.051,.293,.528):relief(.11,y,.21,y+.09,.59)
            if i==8:
                for y in (.158,.372,.604):relief(.739,y,.84,y+.087,.48)
                for j in range(3):
                    y=.018+j*.223
                    relief(.213,y+.156,.525,y+.216,.77)
                    face([(.221,y+.161,.79),(.443,y,.79),(.52,y,.79),(.296,y+.161,.79)],uv(.234,y,.516,y+.16),.78)
            for x in (0,1):
                for y,t,d in bands:
                    face([(x,y,-depth),(x,y,0),(x,t,d*.37),(x,t,-depth)],uv(.002,y,.996,t),.68)
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],[tuple(range(k,k+4)) for k in range(0,len(verts),4)])
    mesh.materials.append(mat)
    tex=mesh.uv_layers.new(name='Registration')
    for j,loop in enumerate(mesh.loops):tex.data[j].uv=coords[loop.vertex_index]
    assert not mesh.validate() and len(mesh.loops)==len(verts)
    mesh.update()
    xyz=[];uvs=[]
    for j,loop in enumerate(mesh.loops):
        x,y,z=mesh.vertices[loop.vertex_index].co
        u,v=tex.data[j].uv
        xyz.extend((x,z,-y));uvs.extend((u,1-v))
    store(name,xyz,uvs,colours)

for i in range(9):
    for tier in range(5):build(i,tier)
# Reuse the original port gantry and elevated roadway. Re-register steel sheet
# and warning-stripe samples in the new atlas so each section stays one pass.
old=json.loads((DATA/'street24.json').read_text('utf8'))
for track,parts in [('0',['crane_0']),('14',['viaduct_0','viaduct_cross'])]:
    base=old[track]
    data=(DATA/('street24_'+base['city']+'.bin')).read_bytes()
    for name in parts:
        start,n=base['index'][name]['solid']
        xyz=struct.unpack_from(f'<{n*3}f',data,start)
        colors=list(struct.unpack_from(f'<{n*4}f',data,start+20*n))
        co=[]
        for j in range(0,n,4):
            x,y=(.447,.58) if name=='crane_0' else (.692,.615)
            co.extend([x,y,x+.036,y,x+.036,y+.025,x,y+.025])
            for k in range(j*4,(j+4)*4):
                if k%4!=3:colors[k]=min(1.,colors[k]*1.9)
        store(name,xyz,co,colors)
(DATA/'street24_quarters29.bin').write_bytes(blob)
(DATA/'quarters29.json').write_bytes((json.dumps(dict(index=index,houses=houses),separators=(',',':'))+'\r\n').encode('utf8'))
print(len(index),'parts',len(blob),'bytes',tuple(photo.size))
