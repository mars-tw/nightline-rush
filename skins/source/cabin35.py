# SPDX-License-Identifier: AGPL-3.0-only
"""Refit Nightline Rush / mars-tw parts (CC BY-SA 4.0), in Blender 5.2.
Run with blender -b --factory-startup --python-exit-code 1 -P skins/source/cabin35.py
All faces come from the production C12. No primitive stand-ins. Coordinates are
in the showroom's right-handed, Y-up frame until the Blender mesh edit.
"""
from pathlib import Path
import json
import sys
import bpy
import bmesh
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/modules'))
from modules import Source

app = ROOT / 'app'
donor = Source(app / 'motors/platform/Showroom/c12.glb')
components = {}
for label, pos, normal, ao, index in donor.mesh('Coachwork'):
    triangles = np.array(index).reshape(-1, 3)
    parent = list(range(len(pos)))
    def find(i):
        while i != parent[i]:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    for a, b, c in triangles:
        parent[find(c)] = parent[find(b)] = find(a)
    groups = np.array([find(a) for a in triangles[:, 0]])
    for k in np.unique(groups):
        ids, faces = np.unique(triangles[groups == k], return_inverse=True)
        v = np.array(pos)[ids]
        center = .5 * (v.max(0) + v.min(0))
        tag = (label, len(faces.ravel()) // 3, *np.rint(center * 100).astype(int))
        components[tag] = (v, np.array(ao)[ids], faces.reshape(-1, 3))

def take(label, count, x, y, z):
    hit = [v for k, v in components.items() if k[:2] == (label, count)
           and np.all(np.abs(np.array(k[2:]) - [x, y, z]) < 2)]
    assert len(hit) == 1, (label, count, x, y, z)
    return hit[0]

head = take('carbon', 140, 32, 112, 30)
rest = take('trim', 140, 32, 94, 26)
bottom = take('trim', 256, 32, 84, 10)
wheel = take('carbon', 440, -32, 93, -9)
spoke = take('trim', 140, -32, 92, -9)
bezel = take('reflector', 160, 39, 40, -202)
projector = take('optic', 160, 39, 40, -202)
illuminator = take('day', 120, 39, 40, -202)

bpy.ops.wm.read_factory_settings(use_empty=True)
coat = bpy.data.materials.new('stitched35')
vertices, faces, codes = [], [], []

def fit(part, role, target, scale, *, taper=0, rise=0, lean=0, sink=0):
    p, ao, index = part
    t = (p - p.min(0)) / np.ptp(p, axis=0) - .5
    q = t * scale
    q[:, 0] *= 1. + taper * t[:, 1]
    q[:, 1] += rise * t[:, 0]
    q[:, 2] += lean * t[:, 1] + sink * t[:, 0] ** 2
    q += target
    i = len(vertices)
    vertices.extend(np.column_stack([q[:, 0], -q[:, 2], q[:, 1]]).tolist())
    faces.extend((index + i).tolist())
    codes.extend((role / 16., .57 + .42 * float(a)) for a in ao)

def finish(name):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.materials.append(coat)
    texture = mesh.uv_layers.new(name='Finish')
    for loop in mesh.loops:
        role, shade = codes[loop.vertex_index]
        texture.data[loop.index].uv = (role, 1.-shade)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for face in bm.faces:
        face.smooth = True
    for edge in bm.edges:
        edge.smooth = edge.calc_face_angle(0) < .82
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    print(name, len(mesh.polygons), flush=True)
    vertices.clear()
    faces.clear()
    codes.clear()

# Width, recline and shoulder return follow the donor's two original buckets.
for sign in (-1, 1):
    x = sign * .316
    fit(bottom, 0, (x, .070, .105), (.490,.172,.574), sink=-.040)
    fit(rest, 0, (x, .186, .258), (.403,.381,.120), taper=-.19, lean=.063, sink=-.158)
    fit(head, 1, (x, .357, .303), (.221,.162,.128), taper=-.19, sink=-.060)
finish('Buckets')

for sign in (-1, 1):
    x = sign * .316
    for side in (-1, 1):
        fit(rest, 1, (x+side*.164,.185,.171), (.085,.333,.161),
            taper=.22, lean=.095, sink=-.032)
        fit(rest, 2, (x+side*.163,.193,.101), (.030,.290,.032), taper=.27, lean=.095)
        fit(rest, 2, (x+side*.082,.213,.142), (.047,.273,.022), taper=-.18, lean=.109)
        fit(head, 3, (x+side*.084,.243,.146), (.053,.033,.022), lean=.004)
        fit(head, 1, (x+side*.084,.243,.137), (.036,.018,.017), lean=.004)
    fit(head, 1, (x,.365,.241), (.154,.110,.036), taper=-.21, sink=-.041)
    fit(head, 3, (x,.366,.219), (.096,.036,.016), taper=-.15, sink=-.021)
finish('Harness')

fit(wheel, 1, (-.325,.166,.110), (.310,.310,.038))
fit(spoke, 3, (-.325,.161,.110), (.230,.041,.039))
finish('Steering')

# Column, shift lights, steering boss, recessed instruments and sill pad.
fit(head, 1, (-.325,.163,.024), (.140,.120,.159), taper=.38)
fit(head, 3, (-.325,.166,.123), (.133,.092,.036), taper=.28)
fit(head, 0, (-.325,.167,.139), (.116,.078,.023), taper=.27)
fit(illuminator, 2, (-.325,.168,.153), (.037,.037,.009))
fit(head, 1, (0.,.076,-.058), (1.126,.116,.178), taper=.15, sink=.13)
fit(spoke, 2, (0.,.104,.030), (1.063,.017,.017), sink=.134)
for j in range(-1, 2):
    x = -.325 + .114*j
    d = .136 if j == 0 else .096
    fit(bezel, 3, (x,.169,-.007), (d,d,.026))
    fit(projector, 1, (x,.169,.003), (d*.78,d*.78,.018))
    fit(illuminator, 4, (x,.169,.012), (d*.41,d*.41,.013))
for j in range(6):
    fit(illuminator, 4 if j<4 else 2, (-.40+.03*j,.111,.132), (.017,.011,.007))
finish('Cluster')

bpy.ops.export_scene.gltf(filepath=str(app / 'motors/cabin35.glb'), export_format='GLB',
    export_copyright='Nightline Rush / mars-tw | CC BY-SA 4.0', export_yup=True,
    export_animations=False, export_cameras=False, export_lights=False)
shells = json.loads((ROOT/'skins/source/coachwork.json').read_text('utf8'))['cars']
assert set(shells)==set(json.loads((app/'data/catalog.json').read_text('utf8'))['cars'])
anchors = {k:[v['header'],v['roofEnd'],v['roofWidth'],v['windshield']] for k,v in shells.items()}
(app/'data/cabin35.json').write_text(json.dumps(anchors,separators=(',',':'))+'\n','utf8',newline='\n')
