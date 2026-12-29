# SPDX-License-Identifier: AGPL-3.0-only
"""首頁導覽的圖示、金屬框、碳纖板、出發鍵和車燈光暈。Blender 背景算圖（CPU），車頭和輪圈用遊戲自己的車模。
blender -b -t 6 -P tools/ui/render.py -- <輸出資料夾> [只算哪幾張,用逗號] [取樣數]"""
import bpy,sys,math,os,numpy as np
from mathutils import Vector,Matrix
args=sys.argv[sys.argv.index('--')+1:];OUT=os.path.abspath(args[0]);only=[x for x in (args[1] if len(args)>1 else '').split(',') if x];SPP=int(args[2]) if len(args)>2 else 160
ROOT=os.path.abspath(os.path.join(os.path.dirname(__file__),'../..'));os.makedirs(OUT,exist_ok=True)
LIME=(.665,.956,.055);AQUA=(.178,.838,.956)
D=bpy.data
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s=bpy.context.scene;s.render.engine='CYCLES';s.cycles.device='CPU';s.cycles.samples=SPP;s.cycles.use_denoising=True;s.cycles.max_bounces=8;s.render.film_transparent=True
    s.view_settings.view_transform='Standard';s.view_settings.exposure=-.35;s.render.image_settings.file_format='PNG';s.render.image_settings.color_mode='RGBA'
    w=D.worlds.new('w');s.world=w;w.use_nodes=True;n=w.node_tree;bg=next(x for x in n.nodes if x.type=='BACKGROUND');e=n.nodes.new('ShaderNodeTexEnvironment');e.image=D.images.load(ROOT+'/app/art/garage.png')
    m=n.nodes.new('ShaderNodeMapping');c=n.nodes.new('ShaderNodeTexCoord');m.inputs['Rotation'].default_value=(math.radians(-62),0,math.radians(18));n.links.new(c.outputs['Generated'],m.inputs['Vector']);n.links.new(m.outputs['Vector'],e.inputs['Vector']);n.links.new(e.outputs['Color'],bg.inputs['Color']);bg.inputs['Strength'].default_value=1.5
    return s
def camera(s,w,h,px):
    c=D.objects.new('cam',D.cameras.new('cam'));s.collection.objects.link(c);c.data.type='ORTHO';c.data.ortho_scale=max(w,h);c.location=(0,0,12);s.camera=c;s.render.resolution_x=round(w*px);s.render.resolution_y=round(h*px);s.render.resolution_percentage=100
def area(s,at,size,power,color=(1,1,1),to=(0,0,0)):
    l=D.lights.new('a','AREA');l.size=size;l.energy=power;l.color=color;o=D.objects.new('a',l);o.location=at;o.rotation_euler=(Vector(to)-Vector(at)).to_track_quat('-Z','Y').to_euler();s.collection.objects.link(o);return o
def sun(s,to,power,color=(1,1,1),soft=.3):
    l=D.lights.new('s','SUN');l.energy=power;l.color=color;l.angle=soft;o=D.objects.new('s',l);o.rotation_euler=Vector(to).to_track_quat('-Z','Y').to_euler();s.collection.objects.link(o)
def mat(name,color,rough=.35,metal=0.,emit=0.,coat=0.,emit_color=None):
    m=D.materials.new(name);m.use_nodes=True;b=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED');b.inputs['Base Color'].default_value=(*color,1);b.inputs['Roughness'].default_value=rough;b.inputs['Metallic'].default_value=metal
    if coat:b.inputs['Coat Weight'].default_value=coat;b.inputs['Coat Roughness'].default_value=.06
    if emit:b.inputs['Emission Color'].default_value=(*(emit_color or color),1);b.inputs['Emission Strength'].default_value=emit
    return m
def brushed(name,color,rough=.3,angle=0.,streak=.16):
    """拉絲金屬：沿一個方向拉長的雜訊同時控制粗糙度和明暗。"""
    m=mat(name,color,rough,1.);t=m.node_tree;b=next(n for n in t.nodes if n.type=='BSDF_PRINCIPLED');c=t.nodes.new('ShaderNodeTexCoord');p=t.nodes.new('ShaderNodeMapping');p.inputs['Scale'].default_value=(2.2,90,1);p.inputs['Rotation'].default_value=(0,0,angle);z=t.nodes.new('ShaderNodeTexNoise');z.inputs['Detail'].default_value=4;r=t.nodes.new('ShaderNodeMapRange');r.inputs['To Min'].default_value=max(.05,rough-streak);r.inputs['To Max'].default_value=rough+streak
    t.links.new(c.outputs['Object'],p.inputs['Vector']);t.links.new(p.outputs['Vector'],z.inputs['Vector']);t.links.new(z.outputs['Fac'],r.inputs['Value']);t.links.new(r.outputs['Result'],b.inputs['Roughness']);u=t.nodes.new('ShaderNodeBump');u.inputs['Strength'].default_value=.12;u.inputs['Distance'].default_value=.01;t.links.new(z.outputs['Fac'],u.inputs['Height']);t.links.new(u.outputs['Normal'],b.inputs['Normal']);return m
def carbon(period=.24):
    """2×2 斜紋碳纖：每束纖維是半圓柱，法線圖用算的，外面再一層亮光漆。period 是四束的寬度。"""
    n=128;y,x=np.mgrid[0:n,0:n];cell=n//4;i,j=x//cell,y//cell;warp=((i+j)%4)<2;u=((x%cell)+.5)/cell*2-1;v=((y%cell)+.5)/cell*2-1;fx=np.where(warp,u*.82,0);fy=np.where(warp,0,v*.82);rng=np.random.default_rng(4);fine=rng.normal(0,.05,(2,n));fx=fx+np.where(warp,fine[0][x],0);fy=fy+np.where(warp,0,fine[1][y]);z=np.sqrt(np.clip(1-fx*fx-fy*fy,.05,1));a=np.stack([fx*.5+.5,fy*.5+.5,z*.5+.5,np.ones_like(z)],-1).astype(np.float32)
    im=D.images.new('twill',n,n,float_buffer=True,is_data=True);im.pixels.foreach_set(a.ravel());shade=np.where(warp,.030,.017);b=np.stack([shade*.93,shade,shade*1.12,np.ones_like(shade)],-1).astype(np.float32);al=D.images.new('tow',n,n,float_buffer=True,is_data=True);al.pixels.foreach_set(b.ravel())
    m=mat('carbon',(.02,.02,.025),.34,.35,coat=1.);t=m.node_tree;p=next(q for q in t.nodes if q.type=='BSDF_PRINCIPLED');c=t.nodes.new('ShaderNodeTexCoord');g=t.nodes.new('ShaderNodeMapping');g.inputs['Scale'].default_value=(1/period,)*3;t.links.new(c.outputs['Object'],g.inputs['Vector'])
    for image,socket in ((im,'Normal'),(al,'Base Color')):
        e=t.nodes.new('ShaderNodeTexImage');e.image=image;e.interpolation='Linear';t.links.new(g.outputs['Vector'],e.inputs['Vector'])
        if socket=='Normal':q=t.nodes.new('ShaderNodeNormalMap');q.inputs['Strength'].default_value=1.;t.links.new(e.outputs['Color'],q.inputs['Color']);t.links.new(q.outputs['Normal'],p.inputs['Normal'])
        else:t.links.new(e.outputs['Color'],p.inputs['Base Color'])
    return m
def shape(s,loops,depth,bevel,material,z=0.,res=4):
    """平面外框擠出厚度再倒角。loops 第一圈是外框，後面是洞。"""
    c=D.curves.new('shape','CURVE');c.dimensions='2D';c.fill_mode='BOTH';c.extrude=max(.0001,depth/2-bevel);c.bevel_depth=bevel;c.bevel_resolution=res;c.offset=-bevel
    for pts in loops:
        p=c.splines.new('POLY');p.points.add(len(pts)-1);p.use_cyclic_u=True
        for q,(x,y) in zip(p.points,pts):q.co=(x,y,0,1)
    o=D.objects.new('shape',c);o.location.z=z;s.collection.objects.link(o);c.materials.append(material);return o
def ring(s,outer,inner,depth,bevel,material,z=0.):
    """兩圈點數一樣的外框，直接接成實心的環再倒角。"""
    n=len(outer);v=[(x,y,h) for h in (depth/2,-depth/2) for loop in (outer,inner) for x,y in loop];f=[]
    for i in range(n):
        j=(i+1)%n;f+=[(i,n+i,n+j,j),(2*n+j,3*n+j,3*n+i,2*n+i),(2*n+i,i,j,2*n+j)[::-1],(n+i,3*n+i,3*n+j,n+j)[::-1]]
    m=D.meshes.new('ring');m.from_pydata(v,[],f);m.materials.append(material);o=D.objects.new('ring',m);o.location.z=z;s.collection.objects.link(o)
    import bmesh;b=bmesh.new();b.from_mesh(m);bmesh.ops.recalc_face_normals(b,faces=b.faces);b.to_mesh(m);b.free();w=o.modifiers.new('b','BEVEL');w.width=bevel;w.segments=4;w.limit_method='ANGLE';w.angle_limit=.6;m.shade_smooth();q=o.modifiers.new('n','WEIGHTED_NORMAL');q.keep_sharp=True;return o
def arc(cx,cy,r,a,b,n=24):return [(cx+r*math.cos(math.radians(a+(b-a)*i/n)),cy+r*math.sin(math.radians(a+(b-a)*i/n))) for i in range(n+1)]
def rounded(w,h,r,cx=0,cy=0):
    x,y=w/2-r,h/2-r;return arc(cx+x,cy+y,r,0,90,8)+arc(cx-x,cy+y,r,90,180,8)+arc(cx-x,cy-y,r,180,270,8)+arc(cx+x,cy-y,r,270,360,8)
def cut(w,h,a,b):
    """賽車面板：左上右下小切角，右上左下大切角。"""
    x,y=w/2,h/2;return [(-x+a,y),(x-b,y),(x,y-b),(x,-y+a),(x-a,-y),(-x+b,-y),(-x,-y+b),(-x,y-a)]
def tilt(objs,x=0,y=0,z=0):
    bpy.context.view_layer.update()
    m=Matrix.Rotation(math.radians(x),4,'X')@Matrix.Rotation(math.radians(y),4,'Y')@Matrix.Rotation(math.radians(z),4,'Z')
    for o in objs:o.matrix_world=m@o.matrix_world
def shoot(s,name):s.render.filepath=OUT+'/'+name+'.png';bpy.ops.render.render(write_still=True);print('NL_UI',name,flush=True)
def want(name):return not only or name in only or name.split('_')[0] in only

# ---- 圖示：一般是霧面金屬，選中時燈亮、邊緣有螢光綠背光 ----
def stage(on):
    s=reset();camera(s,2,2,192);area(s,(-3,3.4,5),2.6,300 if on else 210,(.93,.97,1));area(s,(3.6,-1.2,3.4),1.6,120 if on else 60,(.55,.86,1.));area(s,(0,-3.8,1.4),2.4,150 if on else 26,LIME if on else (.5,.62,.8));area(s,(0,3.8,.8),1.8,110 if on else 36,LIME if on else (.5,.62,.8));return s
def alloys(on):return dict(body=brushed('body',(.80,.83,.87) if on else (.42,.46,.53),.30,.4),dark=mat('dark',(.028,.034,.046),.42,.3,coat=.5),edge=mat('edge',(.92,.95,1) if on else (.58,.63,.7),.16,1.),glow=mat('glow',tuple(x*.4 for x in LIME),.3,emit=1.15,coat=.7,emit_color=LIME) if on else mat('glow',(.21,.27,.12),.35,.2,coat=.8))
def imported(path,scale,rot,keep=lambda n:True):
    before=set(D.objects);bpy.ops.import_scene.gltf(filepath=path);new=[o for o in D.objects if o not in before]
    for o in [x for x in new if x.type!='MESH' or not keep(x.name)]:
        if o.type=='MESH':D.objects.remove(o);new.remove(o)
    meshes=[o for o in new if o.type=='MESH' and o.name in D.objects]
    for o in meshes:
        w=o.matrix_world.copy();o.parent=None;o.matrix_world=w
    return meshes
PAINTS={'paint':((.40,.44,.50),.26,.75),'accent':((.10,.12,.15),.4,.5),'black':((.006,.008,.012),.4,.2),'tire':((.012,.013,.016),.62,0),'bead':((.02,.022,.026),.6,0),'groove':((.004,.004,.005),.8,0),'disc':((.33,.36,.40),.3,1),'carbon':((.02,.022,.028),.3,.4),'trim':((.012,.015,.022),.5,.2),'glass':((.008,.016,.03),.06,.2),'brushed':((.45,.49,.54),.3,1),'mirror':((.8,.85,.9),.08,1),'line':((.7,.7,.7),.4,.2),'cherry':((.2,.01,.02),.3,.2),'optic':((.05,.09,.13),.1,.5),'reflector':((.7,.75,.8),.1,1),'lens':((.012,.025,.05),.08,.3),'milled':((.72,.77,.84),.2,1),'barrel':((.05,.055,.07),.42,.8),'emboss':((.12,.13,.14),.6,0),'rim':((.52,.56,.63),.24,1)}
def repaint(meshes,on):
    made={}
    for o in meshes:
        for slot in o.material_slots:
            k=(slot.material.name if slot.material else 'trim').split('.')[0]
            if k not in made:
                if k in ('day','drl'):made[k]=mat(k,(.82,.93,1) if on else (.35,.42,.5),.2,emit=26 if on else .35,emit_color=(.86,.94,1))
                elif k in ('led','signal','tow'):made[k]=mat(k,(.5,.02,.02),.3)
                elif k=='caliper':made[k]=mat(k,LIME if on else (.24,.31,.09),.32,.1,emit=1.6 if on else 0,coat=1.)
                else:
                    c,r,m=PAINTS.get(k,((.3,.33,.38),.4,.5));up=1.5 if on and k in ('paint','rim','milled') else 1.;made[k]=mat(k,tuple(min(.95,x*up) for x in c),r,m,coat=1. if k=='paint' else 0.)
            slot.material=made[k]
def fit(meshes,width,at=(0,0,0)):
    bpy.context.view_layer.update()
    pts=[o.matrix_world@Vector(c) for o in meshes for c in o.bound_box];lo=Vector(min(p[i] for p in pts) for i in range(3));hi=Vector(max(p[i] for p in pts) for i in range(3));k=width/max(hi.x-lo.x,hi.y-lo.y);m=Matrix.Translation(Vector(at))@Matrix.Scale(k,4)@Matrix.Translation(-(lo+hi)/2)
    for o in meshes:o.matrix_world=m@o.matrix_world
def icon_home(s,on):
    # 自己的車，正面看，車燈亮。車模的車頭朝 -Z（匯入後是 +Y），轉成面向鏡頭。
    car=imported(ROOT+'/app/motors/platform/Showroom/r03.glb',1,0);bpy.context.view_layer.update();sock={}
    for o in D.objects:
        if o.type=='EMPTY':sock.setdefault(o.name.split('.')[0],o.matrix_world.translation.copy())
    for nm in ('FrontL','FrontR'):
        parts=imported(ROOT+'/app/motors/platform/Showroom/hardware.glb',1,0,lambda n,nm=nm:n.split('.')[0] in (nm,'Rim4'));at=sock.get(nm,Vector())
        for o in parts:o.matrix_world=Matrix.Translation(at)@Matrix(o.matrix_world.to_3x3().to_4x4())
        car+=parts
    repaint(car,on);tilt(car,z=180);tilt(car,x=-90+10);fit(car,1.90)
def icon_garage(s,on):
    w=imported(ROOT+'/app/motors/platform/Showroom/hardware.glb',1,0,lambda n:n.split('.')[0] in ('FrontR','Rim4','Caliper'))
    for o in w:o.matrix_world=Matrix(o.matrix_world.to_3x3().to_4x4())
    repaint(w,on);tilt(w,y=-90);tilt(w,x=-10,y=14);fit(w,1.80)
def icon_races(s,on):
    a=alloys(on);n=72;bpy.ops.mesh.primitive_grid_add(x_subdivisions=n,y_subdivisions=48,size=1);f=bpy.context.object
    for v in f.data.vertices:
        u,w=v.co.x+.5,v.co.y;t=u*6.6+w*1.4;v.co=(-.62+u*1.42,.30+w*.98-u*.10+.035*math.sin(t+.8),.155*math.sin(t)*(.25+u)+.05)
    sol=f.modifiers.new('s','SOLIDIFY');sol.thickness=.025;bpy.ops.object.shade_smooth();m=mat('cloth',(1,1,1),.55,0.,coat=.25);t=m.node_tree;b=next(q for q in t.nodes if q.type=='BSDF_PRINCIPLED');uv=t.nodes.new('ShaderNodeTexCoord');k=t.nodes.new('ShaderNodeMapping');k.inputs['Scale'].default_value=(6,4,1);c=t.nodes.new('ShaderNodeTexChecker');c.inputs['Scale'].default_value=1;c.inputs['Color1'].default_value=(.90,.93,.97,1) if on else (.50,.55,.62,1);c.inputs['Color2'].default_value=(.012,.016,.024,1)
    t.links.new(uv.outputs['UV'],k.inputs['Vector']);t.links.new(k.outputs['Vector'],c.inputs['Vector']);t.links.new(c.outputs['Color'],b.inputs['Base Color']);f.data.materials.append(m)
    bpy.ops.mesh.primitive_cylinder_add(radius=.052,depth=1.86,vertices=40,location=(-.66,-.02,.03),rotation=(math.radians(90),0,0));p=bpy.context.object;p.data.materials.append(a['body']);bpy.ops.object.shade_smooth()
    bpy.ops.mesh.primitive_uv_sphere_add(radius=.088,location=(-.66,.90,.03));q=bpy.context.object;q.data.materials.append(a['glow']);bpy.ops.object.shade_smooth();fit([f,p,q],1.72);tilt([f,p,q],z=-9)
def icon_draws(s,on):
    # 車鑰匙：抽到的車要用它發動。
    a=alloys(on)
    def oval(cx,cy,rx,ry,p=2.6,n=72):return [(cx+rx*math.copysign(abs(math.cos(q))**(2/p),math.cos(q)),cy+ry*math.copysign(abs(math.sin(q))**(2/p),math.sin(q))) for q in (2*math.pi*k/n for k in range(n))]
    hole=oval(-.78,0,.075,.17,3,40);shell=mat('shell',(.035,.043,.058) if on else (.03,.036,.047),.5,0.,coat=.35)
    o=[shape(s,[oval(-.48,0,.50,.50),hole],.26,.08,shell,0.),shape(s,[oval(-.48,0,.525,.525),oval(-.48,0,.465,.465)],.16,.035,a['edge'],0.),shape(s,[oval(-.78,0,.115,.21,3,40),hole],.30,.02,a['edge'],0.)]
    blade=[(-.02,.13),(.80,.13),(.93,.02),(.93,-.05),(.84,-.13),(.74,-.05),(.66,-.13),(.56,-.05),(.48,-.13),(.36,-.06),(.28,-.13),(-.02,-.13)]
    o+=[shape(s,[blade],.12,.028,a['body'],0.),shape(s,[rounded(.62,.045,.02,.36,.052)],.03,.008,shell,.055),shape(s,[oval(-.36,0,.20,.20,2),oval(-.36,0,.15,.15,2)],.06,.02,a['edge'],.135),shape(s,[oval(-.36,0,.135,.135,2)],.05,.02,a['glow'],.135)]
    tilt(o,z=38);tilt(o,x=-16,y=-10)
def icon_tasks(s,on):
    a=alloys(on);paper=mat('paper',(.80,.84,.88) if on else (.40,.44,.50),.6);o=[shape(s,[rounded(1.34,1.72,.13)],.10,.035,a['dark'],0.),shape(s,[rounded(1.42,1.80,.16),rounded(1.32,1.70,.12)],.13,.03,a['edge'],0.),shape(s,[rounded(1.10,1.36,.04,0,-.09)],.03,.006,paper,.075),shape(s,[rounded(.70,.22,.07,0,.80)],.20,.05,a['body'],.12),shape(s,[arc(0,.93,.13,0,360,32)[:-1],arc(0,.93,.07,0,360,32)[:-1]],.12,.03,a['edge'],.10)]
    ink=mat('ink',(.03,.04,.06),.6)
    for i in range(3):
        y=.30-.40*i;o.append(shape(s,[rounded(.46,.075,.035,.20,y)],.02,.004,ink,.10));o.append(shape(s,[[(-.42,y+.02),(-.36,y+.08),(-.29,y+.00),(-.14,y+.17),(-.08,y+.11),(-.29,y-.12)]],.06,.016,a['glow'] if i<2 or on else a['body'],.12))
    fit(o,1.86);tilt(o,z=7);tilt(o,x=-12,y=10)
ICONS=dict(home=icon_home,races=icon_races,garage=icon_garage,draws=icon_draws,tasks=icon_tasks)
for name,build in ICONS.items():
    for on in (False,True):
        n='icon_'+name+('_on' if on else '')
        if want(n) or name in only:s=stage(on);build(s,on);shoot(s,n)

# ---- 按鍵框：外圈拉絲鋁，裡面碳纖，選中時左邊燈條亮、碳纖被照亮。九宮格切 48 像素。 ----
def plate(name,w,h,on):
    s=reset();camera(s,w,h,100);sun(s,(.35,-.55,-1),1.5 if on else 1.1,(.90,.95,1.));sun(s,(-.6,.3,-1),.5,(.55,.8,1.));o=cut(w-.04,h-.04,.10,.26);i=cut(w-.17,h-.17,.075,.225)
    ring(s,o,i,.16,.032,brushed('frame',(.34,.38,.44) if not on else (.55,.60,.66),.34,.5),.02);shape(s,[cut(w-.12,h-.12,.09,.24)],.04,.004,carbon(),-.05)
    for x,y in ((-w/2+.155,h/2-.155),(w/2-.155,-h/2+.155)):
        shape(s,[arc(x,y,.052,0,360,28)[:-1]],.05,.014,mat('bolt',(.62,.66,.72),.22,1.),0.);shape(s,[[(x+.028*math.cos(math.radians(60*k+12)),y+.028*math.sin(math.radians(60*k+12))) for k in range(6)]],.02,.002,mat('hex',(.01,.012,.016),.6),.028)
    strip=mat('strip',tuple(x*.4 for x in LIME),.3,emit=1.3,emit_color=LIME) if on else mat('strip',(.10,.14,.06),.3,coat=1.)
    shape(s,[rounded(.052,h-.72,.024,-w/2+.145,0)],.05,.012,strip,.0)
    if on:
        area(s,(-w/2+.05,0,.55),.5,9,LIME,(.6,0,-.1));area(s,(0,-h/2+.05,.5),.6,5,LIME,(0,.6,-.1))
        for y in (-h/2+.12,h/2-.12):shape(s,[rounded(w-.8,.018,.006,0,y)],.02,.003,mat('line',LIME,.3,emit=1.1),-.015)
    shoot(s,name)
for name,on in (('plate',False),('plate_on',True)):
    if want(name):plate(name,2.16,1.92,on)
if want('key'):plate('key',2.16,1.44,False)
# ---- 導覽板底：可以無縫接的碳纖，和右邊一條銑過的鋁邊 ----
if want('weave'):
    s=reset();camera(s,.96,.96,100);sun(s,(.35,-.55,-1),1.0,(.80,.88,1.));bpy.ops.mesh.primitive_plane_add(size=4);bpy.context.object.data.materials.append(carbon());shoot(s,'weave')
if want('trim'):
    s=reset();camera(s,.24,.96,100);sun(s,(.35,-.2,-1),1.4,(.85,.92,1.));m=brushed('m',(.40,.44,.50),.3,math.pi/2)
    shape(s,[[(-.115,-3),(-.115,3),(.03,3),(.03,-3)]],.16,.04,m);shape(s,[[(.045,-3),(.045,3),(.075,3),(.075,-3)]],.10,.012,mat('led',LIME,.3,emit=1.));shoot(s,'trim')
# ---- 出發鍵：斜切的壓克力，裡面打光，外面一圈金屬 ----
if want('go'):
    w,h,k=4.8,2.64,.52;s=reset();camera(s,w,h,100);area(s,(-2,4,5),4,420,(1,1,1));area(s,(3,-3,4),2,120,(.8,1,.9))
    par=lambda g,t=0:[(-w/2+k+g+t*.0,h/2-g),(w/2-g*1.4,h/2-g),(w/2-k-g,-h/2+g),(-w/2+g*1.4,-h/2+g)]
    shape(s,[par(.05),par(.20)],.34,.06,brushed('frame',(.62,.66,.72),.28,.2),.06)
    m=mat('acrylic',tuple(x*.30 for x in LIME),.24,emit=.72,coat=1.,emit_color=LIME);t=m.node_tree;b=next(q for q in t.nodes if q.type=='BSDF_PRINCIPLED');c=t.nodes.new('ShaderNodeTexCoord');g=t.nodes.new('ShaderNodeSeparateXYZ');r=t.nodes.new('ShaderNodeMapRange');r.inputs['From Min'].default_value=-1.3;r.inputs['From Max'].default_value=1.3;r.inputs['To Min'].default_value=.58;r.inputs['To Max'].default_value=1.12;t.links.new(c.outputs['Object'],g.inputs['Vector']);t.links.new(g.outputs['Y'],r.inputs['Value']);t.links.new(r.outputs['Result'],b.inputs['Emission Strength'])
    shape(s,[par(.17)],.22,.07,m,0.);ink=mat('chev',(.012,.018,.012),.35,.4,coat=.6)
    for i in range(3):
        x=.62+i*.36;shape(s,[[(x-.17,.40),(x+.03,.40),(x+.27,0),(x+.03,-.40),(x-.17,-.40),(x+.07,0)]],.12,.03,ink,.12)
    shoot(s,'go')
# ---- 車燈光暈：真的拍一顆亮燈，用鏡頭眩光，不用圓形漸層 ----
if want('flare'):
    s=reset();s.world.node_tree.nodes['Background'].inputs['Strength'].default_value=0 if 'Background' in s.world.node_tree.nodes else 0;camera(s,4,4,64);s.render.film_transparent=False;s.view_settings.view_transform='Standard';s.view_settings.look='None'
    if 1:bpy.ops.mesh.primitive_uv_sphere_add(radius=.055);bpy.context.object.data.materials.append(mat('l',(1,1,1),emit=60))
    s.render.filepath=OUT+'/flare_raw.exr';s.render.image_settings.file_format='OPEN_EXR';bpy.ops.render.render(write_still=True);im=D.images.load(OUT+'/flare_raw.exr');n=im.size[0];a=np.empty(n*n*4,np.float32);im.pixels.foreach_get(a);a=a.reshape(n,n,4)[...,0];f=np.fft.fft2(a);y,x=np.mgrid[0:n,0:n];x=np.minimum(x,n-x);y=np.minimum(y,n-y);d=np.hypot(x,y)
    psf=.40*np.exp(-(d/6.)**2)/113+.45*np.exp(-d/17.)/1815+.20*np.exp(-np.abs(y)/1.5)*np.exp(-x/34.)/200;rays=0
    for ang in (20,80,140):q=np.radians(ang);xx=np.fft.fftfreq(n,1/n)[None,:].repeat(n,0);yy=np.fft.fftfreq(n,1/n)[:,None].repeat(n,1);al=xx*np.cos(q)+yy*np.sin(q);ac=-xx*np.sin(q)+yy*np.cos(q);rays=rays+np.exp(-np.abs(ac)/1.1)*np.exp(-np.abs(al)/20.)/900
    v=np.real(np.fft.ifft2(f*np.fft.fft2(psf+.45*rays)));v=v/v.max()*1.9;v=np.clip(v,0,1)**.95;edge=np.clip((n/2-np.hypot(*(np.mgrid[0:n,0:n]-n/2)))/(n*.18),0,1);v*=edge;o=np.ones((n,n,4),np.float32);o[...,3]=v;out=D.images.new('f',n,n,alpha=True);out.pixels.foreach_set(o.ravel());out.filepath_raw=OUT+'/flare.png';out.file_format='PNG';out.save();os.remove(OUT+'/flare_raw.exr');print('NL_UI flare')
# ---- 雨：幾百顆拉長的水滴，路燈從斜後方打光，上下左右接得起來 ----
if want('rain'):
    s=reset();camera(s,2,4,128);area(s,(2.5,3,3),1.5,240,(.86,.93,1));area(s,(-3,-1,2),2,90,(.6,.8,1));rng=np.random.default_rng(23);m=mat('water',(.72,.82,.92),.08,.15,coat=1.);bpy.ops.mesh.primitive_uv_sphere_add(segments=10,ring_count=8,radius=1);base=bpy.context.object;base.data.materials.append(m);bpy.ops.object.shade_smooth()
    for k in range(190):
        x,y=rng.uniform(-1,1),rng.uniform(-2,2);size=rng.uniform(.0032,.0078);long=rng.uniform(.07,.21)
        for dx in (-2,0,2):
            for dy in (-4,0,4):
                if abs(x+dx)>1.1 or abs(y+dy)>2.25:continue
                o=D.objects.new('d',base.data);o.location=(x+dx,y+dy,rng.uniform(-.5,.5));o.scale=(size,long,size);o.rotation_euler=(0,0,-.085);s.collection.objects.link(o)
    D.objects.remove(base);shoot(s,'rain')
# ---- 比賽畫面：搖桿、煞車、氮氣、道具、油量燈環、儀表框、燈條。都是俯視，圓的半徑當 1。 ----
AMBER=(1.,.43,.08);WHITE=(1.,1.,1.)
def disc(r,n=96):return arc(0,0,r,0,360,n)[:-1]
def led(name,color,on,off=(.020,.028,.040)):return mat(name,tuple(x*.35 for x in color),.28,emit=1.2,coat=.8,emit_color=color) if on else mat(name,off,.22,.2,coat=1.)
def sector(a,b,r0,r1,n=8):return arc(0,0,r1,a,b,n)+arc(0,0,r0,b,a,n)
def dial_stage(half,px,glow=None):
    s=reset();camera(s,half*2,half*2,px/half);sun(s,(.42,-.62,-1),1.35,(.92,.96,1.));sun(s,(-.7,.2,-1),.45,(.5,.78,1.))
    if glow: # 只照亮材質，不在亮光漆上留下燈的倒影
        o=area(s,(0,0,1.1),1.7,170,glow);o.data.shape='DISK';o.visible_glossy=False
    return s
def body(s,color,on,dish=.80):
    ring(s,disc(1.),disc(.872),.20,.045,brushed('bezel',(.42,.46,.52),.30,.5),0.);ring(s,disc(.866),disc(.812),.07,.016,led('ring',color,on),-.02)
    ring(s,disc(.806),disc(dish-.02),.06,.012,mat('lip',(.02,.024,.032),.35,.6),-.03);shape(s,[disc(dish)],.04,.004,carbon(.30),-.07)
    for a in (45,135,225,315):
        x,y=.936*math.cos(math.radians(a)),.936*math.sin(math.radians(a));shape(s,[arc(x,y,.030,0,360,20)[:-1]],.04,.010,mat('bolt',(.12,.14,.17),.4,1.),.095)
def chevron(x,y,w,h,t,turn=0):
    q=math.radians(turn);pts=[(-w,-h),(0,0),(-w,h),(-w+t,h),(t,0),(-w+t,-h)];return [(x+a*math.cos(q)-b*math.sin(q),y+a*math.sin(q)+b*math.cos(q)) for a,b in pts]
for on in (False,True):
    e='_on' if on else ''
    if want('stick'+e):
        s=dial_stage(1.15,200,AQUA if on else None);body(s,AQUA,on)
        ring(s,rounded(1.38,.26,.13),rounded(1.30,.18,.09),.06,.014,brushed('slot',(.30,.34,.40),.3),-.03);shape(s,[rounded(1.30,.18,.09)],.02,.003,mat('groove',(.004,.006,.010),.7),-.055)
        for d in (-1,1):shape(s,[chevron(d*.60,0,d*.12,.15,d*.07)],.06,.014,led('arrow',WHITE if on else AQUA,True) if on else mat('arrow',(.62,.68,.75),.3,.6,coat=.5),-.02)
        shoot(s,'stick'+e)
    if want('knob'+e):
        s=dial_stage(1.15,96,AQUA if on else None);n=44;teeth=[]
        for i in range(n*4):r=1. if i%4<2 else .945;a=2*math.pi*i/(n*4);teeth.append((r*math.cos(a),r*math.sin(a)))
        ring(s,teeth,disc(.80,n*4),.34,.018,brushed('knurl',(.50,.54,.60),.28),0.);ring(s,disc(.80),disc(.56),.30,.05,brushed('top',(.66,.70,.76),.24,.8),.04);ring(s,disc(.55),disc(.50),.24,.02,mat('gap',(.008,.01,.014),.5),.02);shape(s,[disc(.50)],.22,.05,led('core',AQUA,on,(.10,.22,.27)),.05);shoot(s,'knob'+e)
    if want('brake'+e):
        s=dial_stage(1.15,176,AMBER if on else None);body(s,AMBER,on);grip=brushed('grip',(.46,.50,.56),.28)
        for y,w in ((.56,.62),(.43,.92),(-.43,.92),(-.56,.62)):shape(s,[rounded(w,.070,.035,0,y)],.07,.018,grip,-.02)
        shoot(s,'brake'+e)
    if want('item'+e):s=dial_stage(1.15,124,LIME if on else None);body(s,LIME,on);shoot(s,'item'+e)
for name,color,on in (('nitro',AQUA,False),('nitro_on',AQUA,True),('nitro_go',LIME,True)):
    if want(name):
        s=dial_stage(1.15,152,color if on else None);body(s,color,on)
        for y in (.30,.11):shape(s,[chevron(0,y+.16,.17,.30,.12,90)],.08,.020,led('mark',color,True) if on else led('mark',tuple(x*.62 for x in color),True),-.01)
        shoot(s,name)
# 氮氣存量：外圈三十格燈。關的那張是底座，亮的那張是白色，遊戲裡再上色。
for on in (False,True):
    n='fuel'+('_on' if on else '')
    if want(n):
        s=dial_stage(1.2,186)
        if not on:ring(s,disc(1.185),disc(1.055),.05,.012,mat('base',(.018,.022,.030),.4,.5),-.03)
        for i in range(30):a=90-i*12-1.6;shape(s,[sector(a,a-8.8,1.075,1.165,4)],.05,.012,led('seg',WHITE,on,(.032,.055,.072)),.01)
        shoot(s,n)
    n='bar'+('_on' if on else '')
    if want(n):
        s=reset();camera(s,6.0,.24,100);sun(s,(.42,-.62,-1),1.35,(.92,.96,1.))
        if not on:shape(s,[rounded(6.2,.24,.02)],.04,.004,mat('base',(.012,.016,.022),.45,.5),-.05)
        for i in range(30):x=-3+.1+i*.2;shape(s,[[(x-.070,-.085),(x+.050,-.085),(x+.070,.085),(x-.050,.085)]],.05,.014,led('seg',WHITE,on,(.040,.060,.078)),0.)
        shoot(s,n)
if want('hud'):
    w,h=1.8,1.32;s=reset();camera(s,w,h,100);sun(s,(.35,-.55,-1),1.1,(.90,.95,1.));sun(s,(-.6,.3,-1),.45,(.55,.8,1.));ring(s,cut(w-.02,h-.02,.05,.16),cut(w-.10,h-.10,.038,.145),.12,.024,brushed('frame',(.36,.40,.46),.32,.5),.02);shape(s,[cut(w-.07,h-.07,.045,.155)],.04,.004,carbon(),-.05);shoot(s,'hud')
if want('tick'):
    s=dial_stage(1.,48);shape(s,[chevron(.10,0,.55,.78,.42)],.16,.05,led('t',WHITE,True),0.);shoot(s,'tick')
if want('icon_pause'):
    s=stage(False);m=brushed('body',(.80,.84,.90),.26,.4)
    for x in (-.34,.34):shape(s,[[(x-.20,-.62),(x+.12,-.62),(x+.20,.62),(x-.12,.62)]],.26,.07,m,0.)
    shoot(s,'icon_pause')
# ---- 小地圖的路、車、標記、終點，還有星星和打勾。路是直的一小段，遊戲裡沿著賽道貼。 ----
if want('road'):
    s=reset();camera(s,.96,.96,100);sun(s,(.2,-.3,-1),1.6);shape(s,[[(-.44,-3),(-.44,3),(.44,3),(.44,-3)]],.06,.02,mat('asphalt',(.075,.085,.10),.75))
    for x in (-.36,.36):shape(s,[[(x-.075,-3),(x-.075,3),(x+.075,3),(x+.075,-3)]],.06,.02,led('edge',WHITE,True),.04)
    shoot(s,'road')
if want('pin'):
    s=reset();camera(s,2,2,48);area(s,(-2,3,5),4,520);area(s,(3,-2,4),3,260);car=imported(ROOT+'/app/motors/platform/Showroom/r03.glb',1,0);repaint(car,True)
    for o in car:
        for slot in o.material_slots:
            if slot.material.name.split('.')[0]=='paint':slot.material=mat('white',(.92,.94,.96),.35,.1,coat=.6)
    fit(car,1.9);shoot(s,'pin')
if want('lamp'):
    s=dial_stage(1.1,36);ring(s,disc(1.,48),disc(.70,48),.3,.08,brushed('r',(.5,.54,.6),.3),0.);shape(s,[disc(.68,48)],.26,.10,led('c',WHITE,True),.03);shoot(s,'lamp')
if want('finish'):
    s=reset();camera(s,1.2,.8,80);sun(s,(.3,-.4,-1),2.2)
    for i in range(6):
        for j in range(4):shape(s,[rounded(.19,.19,.02,-.5+i*.2,-.3+j*.2)],.05,.012,mat('c',(.85,.88,.92) if (i+j)%2 else (.02,.024,.03),.4,coat=.5))
    shoot(s,'finish')
star=[(r*math.sin(math.radians(36*i)),r*math.cos(math.radians(36*i))) for i in range(10) for r in [(.96 if i%2==0 else .43)]]
for on in (True,False):
    if want('star' if on else 'star_off'):
        s=stage(on);shape(s,[star],.34,.11,mat('gold',(1.,.56,.08),.30,.55,coat=1.,emit=.30,emit_color=(1.,.50,.06)) if on else brushed('dull',(.13,.15,.19),.42,.4),0.);s.render.resolution_percentage=50;shoot(s,'star' if on else 'star_off')
if want('check'):
    s=stage(True);shape(s,[[(-.86,.06),(-.58,.34),(-.28,.04),(.54,.80),(.84,.50),(-.28,-.60)]],.28,.09,led('g',LIME,True),0.);s.render.resolution_percentage=50;shoot(s,'check')
