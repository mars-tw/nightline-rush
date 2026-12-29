# SPDX-License-Identifier: CC-BY-SA-4.0
"""Original Black Apex workshop drivetrain. Blender background mesh assembly only."""
import bpy,math
from mathutils import Vector
from pathlib import Path
from math import pi,sin,cos
out=Path(__file__).resolve().parents[3]/'app/motors/workshop21.glb'
bpy.ops.wm.read_factory_settings(use_empty=True)
for name,col,metal in [('Steel',(.18,.23,.28),.8),('Titanium',(.56,.62,.66),.88),('Bronze',(.71,.32,.065),.66),('Carbon',(.027,.039,.061),.4),('Valve',(.75,.042,.022),.5),('Ocean',(.016,.59,.68),.61)]:
 m=bpy.data.materials.new(name);m.diffuse_color=(*col,1);m.metallic=metal;m.roughness=.25
def tube(a,b,r,metal='Steel',r2=None,sides=16):
 a,b=Vector(a),Vector(b);delta=b-a
 bpy.ops.mesh.primitive_cone_add(vertices=sides,radius1=r,radius2=r2 if r2!=None else r,depth=delta.length,location=(a+b)*.5)
 o=bpy.context.object;o.rotation_mode='QUATERNION';o.rotation_quaternion=delta.to_track_quat('Z','Y')
 o.data.materials.append(bpy.data.materials[metal])
 for f in o.data.polygons:f.use_smooth=len(f.vertices)==4
 group.append(o)
def cover(pos,dims,mat):
 bpy.ops.mesh.primitive_cube_add(size=1,location=pos)
 o=bpy.context.object;o.dimensions=dims;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 mod=o.modifiers.new('Machine edge','BEVEL');mod.width=.022;mod.segments=3
 bpy.ops.object.modifier_apply(modifier=mod.name);o.data.materials.append(bpy.data.materials[mat]);group.append(o)
def merge(num):
 bpy.ops.object.select_all(action='DESELECT')
 for v in group:v.select_set(True)
 bpy.context.view_layer.objects.active=group[0]
 bpy.ops.object.join()
 o=bpy.context.object;o.name='Install%d'%num
 bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
 group.clear()
group=[]
for s in [-1,1]:
 for y in [-1.45,1.45]:
  tube((s*.65,y,.23),(s*.62,y*.6,.37),.037)
  tube((s*.62,y*.6,.37),(s*.72,y*.51,.19),.04)
  tube((s*.72,y*.51,.19),(-s*.72,0,.19),.026,'Titanium')
  tube((s*.65,y,.23),(-s*.65,y,.23),.043)
  tube((s*.62,y*.6,.37),(-s*.62,y*.6,.37),.036)
 tube((s*.72,-.74,.19),(s*.72,.74,.19),.053,'Carbon')
 tube((s*.62,-.87,.37),(s*.62,.87,.37),.037)
merge(1)
cover((0,.95,.43),(.64,.69,.35),'Carbon')
for s in [-1,1]:
 cover((s*.235,1,.635),(.257,.72,.094),'Valve')
 for x in range(4):
  y=.77+x*.156
  tube((s*.19,y,.56),(s*.36,y,.705),.071,'Titanium',.054)
  tube((s*.36,y,.705),(s*.47,y,.48),.043,'Bronze')
  tube((s*.47,y,.48),(s*.42,.52,.28),.036,'Bronze')
  tube((s*.24,y,.678),(s*.24,y,.71),.024,'Steel',sides=6)
for x in range(-3,4):tube((x*.026,.7,.66),(x*.026,1.29,.66),.011,'Titanium')
merge(2)
for s in [-1,1]:
 tube((s*.43,1.13,.46),(s*.43,1.35,.46),.133,'Steel',.086,32)
 tube((s*.43,1.35,.46),(s*.43,1.47,.46),.076,'Ocean',.111,32)
 tube((s*.43,1.472,.46),(s*.43,1.49,.46),.085,'Carbon')
 for n in range(12):
  a=n*pi/6
  tube((s*.43,1.492,.46),(s*.43+cos(a)*.078,1.50,.46+sin(a)*.078),.008,'Titanium')
merge(3)
tube((0,.65,.36),(0,.24,.31),.19,'Titanium',.067,32)
tube((0,.26,.31),(0,-1.25,.31),.061,'Carbon')
for n in range(6):tube((0,.62-n*.062,.36),(0,.606-n*.062,.36),.196-n*.019,'Steel')
tube((-.61,-1.29,.31),(.61,-1.29,.31),.063,'Steel')
tube((0,-1.13,.31),(0,-1.43,.31),.14,'Titanium',.09)
merge(4)
for s in [-1,1]:
 for y in [-1.3,1.3]:
  tube((s*.715,y,.18),(s*.715,y,.67),.032,'Titanium')
  for h in range(60):
   a=h*.65
   tube((s*.715+.065*cos(a),y+.065*sin(a),.25+h*.006),(s*.715+.065*cos(a+.65),y+.065*sin(a+.65),.256+h*.006),.012,'Ocean',sides=8)
  for t in [-1,1]:
   tube((s*.28,y+t*.28,.23),(s*.805,y,.29),.027,'Steel')
merge(5)
for s in [-1,1]:
 for y in [-1.3,1.3]:
  tube((s*.752,y,.355),(s*.79,y,.355),.17,'Titanium',sides=40)
  tube((s*.79,y,.355),(s*.826,y,.355),.069,'Steel')
  cover((s*.791,y+.128,.36),(.087,.09,.189),'Valve')
merge(6)
bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',export_yup=True,export_animations=False,export_materials='EXPORT')
