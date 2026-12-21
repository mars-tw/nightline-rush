# SPDX-License-Identifier: AGPL-3.0-only
"""Generate catalogue proof renders directly from the delivered glTF files using Blender 5.2."""
import bpy, os, sys, math, json
from pathlib import Path
from mathutils import Vector
args=sys.argv[sys.argv.index('--')+1:]
base=Path(args[0]).resolve()
dest=Path(args[1]).resolve()
dest.mkdir(parents=True,exist_ok=True)
cars=json.loads((base/'library.json').read_text('utf8'))['cars']
bpy.ops.wm.read_factory_settings(use_empty=True)
s=bpy.context.scene
s.render.engine='CYCLES'
tier=os.getenv('NIGHTLINE_VIEW','Showroom')
assert tier in ('Showroom','Race')
use_cuda=os.getenv('NIGHTLINE_CUDA')=='1'
s.cycles.device='GPU' if use_cuda else 'CPU'
if use_cuda:
    prefs=bpy.context.preferences.addons['cycles'].preferences
    for api in ['OPTIX','CUDA']:
        try:
            prefs.compute_device_type=api
            prefs.get_devices()
            if any(d.type==api for d in prefs.devices):break
        except TypeError:continue
    selected=[]
    for device in prefs.devices:
        device.use=device.type==api
        if device.use:selected.append(device.name)
    assert selected,'A compatible GPU is required'
    print('RENDER DEVICE',api,selected,flush=True)
s.cycles.samples=(32 if tier=='Showroom' else 16) if use_cuda else 4
s.cycles.max_bounces=4
s.cycles.diffuse_bounces=1
s.cycles.glossy_bounces=3
s.cycles.use_denoising=True
s.cycles.denoiser='OPENIMAGEDENOISE'
s.cycles.denoising_use_gpu=False
s.render.resolution_percentage=100
s.render.resolution_x=1600 if use_cuda else 832
s.render.resolution_y=900 if use_cuda else 468
s.render.image_settings.file_format='JPEG'
s.render.image_settings.quality=95
s.view_settings.view_transform='AgX'
s.view_settings.look='AgX - Medium High Contrast'
s.world=bpy.data.worlds.new('Dusk studio')
s.world.color=(.10,.125,.17)
def aim(o,to):o.rotation_euler=(Vector(to)-o.location).to_track_quat('-Z','Y').to_euler()
def light(name,pos,wh,power,color,to=(0,0,.48)):
    p=bpy.data.lights.new(name,'AREA');p.shape='RECTANGLE';p.size,p.size_y=wh
    p.energy=power;p.color=color
    a=bpy.data.objects.new(name,p);s.collection.objects.link(a)
    a.location=pos;aim(a,to)
light('Overhead strip',(-1.7,1.1,5.6),(1.8,6.1),720,(.79,.88,1))
light('Fascia',(1.9,5.5,2.65),(5.4,1.17),395,(1,.90,.79))
light('Highlights',(4.85,-2.,2.7),(5.1,.66),555,(.82,.92,1))
light('Rim',(-3.5,-4.,2.8),(.72,4.4),1000,(.45,.68,1))
light('Edge',(-4.8,1.,1.08),(3.1,.32),275,(1,.56,.27))
bpy.ops.mesh.primitive_plane_add(size=120,location=(0,0,-.002))
floor=bpy.context.object
m=bpy.data.materials.new('Titanium grey stage');m.use_nodes=True
bs=m.node_tree.nodes.get('Principled BSDF')
bs.inputs['Base Color'].default_value=(.027,.038,.058,1.)
bs.inputs['Roughness'].default_value=.29
bs.inputs['Metallic'].default_value=.42
floor.data.materials.append(m)
cam=bpy.data.cameras.new('Catalogue')
co=bpy.data.objects.new('Camera',cam);s.collection.objects.link(co);s.camera=co
keep=set(s.objects)
for c in cars:
    code=c['id']
    if args[2:] and code not in args[2:]:continue
    file=dest/(('race' if tier=='Race' else '')+code+'.jpg')
    if file.exists():continue
    print('OPEN',code,flush=True)
    check=bpy.ops.import_scene.gltf(filepath=str(base/c[tier]['path']),import_pack_images=False)
    assert 'FINISHED' in check
    parts=set(s.objects)-keep
    assert len(parts)>=15 and sum(1 for x in parts if 'Caliper_' in x.name)>=4
    assert any(mat.name.startswith('illustration') for mat in bpy.data.materials)
    co.location=(6.88,6.75,2.62)
    cam.lens=60*(440/c['body']['length'])**.68
    aim(co,(0,.03,.627))
    s.render.filepath=str(file)
    bpy.ops.render.render(write_still=True)
    print('OK',code,len(parts),file.stat().st_size,flush=True)
    bpy.data.batch_remove(list(parts))
    bpy.data.orphans_purge(do_recursive=True)
