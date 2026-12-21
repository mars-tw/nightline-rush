"""Nightline Rush original closed-course models. Run in Blender background mode, CPU mesh export only.
Design frame: X across car, +Y up, -Z driving direction. Dimensions in metres."""
import bpy, math, os, json, sys
from math import sin,cos,pi,sqrt,exp
from mathutils import Vector
from pathlib import Path
OUT=Path(__file__).resolve().parent.parent/'app'/'motors'
OUT.mkdir(exist_ok=True)
palette={'paint':'c83e20','trim':'0a1017','carbon':'202329','glass':'142030','mirror':'aaaeb4',
 'brushed':'7b8290','accent':'e5ae4a','tire':'0a0c11','rim':'9a8062','disc':'444951',
 'brake':'e33a1a','led':'f62423','day':'bde8ff','signal':'ff7614','line':'eeeeee','black':'030509','tow':'e61c26',
 'optic':'213551','reflector':'a6b4cc','lens':'0c1a2c','drl':'acdeff','cherry':'72101c','caliper':'db2914','milled':'b8c1ca','barrel':'2c303a','bead':'1c2025','groove':'040507','emboss':'68696a'}
def smooth(v):return max(0,min(1,v))
def interp(p,t):
 if t<=p[0][0]:return p[0][1]
 if t>=p[-1][0]:return p[-1][1]
 for j in range(len(p)-1):
  x,y=p[j];X,Y=p[j+1]
  if t<=X:
   a,b=p[max(j-1,0)];c,d=p[min(j+2,len(p)-1)]
   s=(t-x)/(X-x)
   m=(Y-b)/(X-a)*(X-x)
   n=(d-y)/(c-x)*(X-x)
   return (1-s)**2*(y*(1+2*s)+m*s)+s*s*(Y*(3-2*s)-n*(1-s))
def addmesh(name,origin=(0,0,0)):
 global V,F,M,center,group
 V=[]; F=[]; M=[]; center=Vector(origin);group=name
def pt(p):
 x,y,z=Vector(p)-center
 V.append((x,-z,y))
 return len(V)-1
def face(ids,mat):
 F.append(ids);M.append(mat)
def done():
 mesh=bpy.data.meshes.new(group)
 mesh.from_pydata(V,[],F)
 obj=bpy.data.objects.new(group,mesh)
 bpy.context.collection.objects.link(obj)
 obj.location=(center.x,-center.z,center.y)
 ids=sorted(set(M))
 for mid in ids:mesh.materials.append(mats[mid])
 for poly,k in zip(mesh.polygons,M):
  poly.material_index=ids.index(k);poly.use_smooth=True
 mesh.validate(verbose=False);mesh.update()
 return obj
def surface(rows,mat,wrap=False,seal=False):
 grid=[[pt(v)for v in row] for row in rows]
 for i,(a,b)in enumerate(zip(grid,grid[1:])):
  for j in range(len(a)-(0 if wrap else 1)):
   l=(j+1)%len(a)
   face((a[j],b[j],b[l],a[l]),mat if isinstance(mat,str) else mat(i,j))
 if seal:
  face(tuple(grid[0][::-1]),mat);face(tuple(grid[-1]),mat)
def patch(fn,mat,steps=12,width=2):
 surface([[fn(i/steps,j/width)for j in range(width+1)]for i in range(steps+1)],mat)
def strip(points,r,mat,steps=6):
 points=list(map(Vector,points));U=None;rows=[]
 for j,x in enumerate(points):
  t=(points[min(len(points)-1,j+1)]-points[max(j-1,0)]).normalized()
  if U is None:U=t.orthogonal().normalized()
  v=t.cross(U).normalized();U=v.cross(t).normalized()
  rows.append([x+r*(U*cos(i*2*pi/steps)+v*sin(i*2*pi/steps))for i in range(steps)])
 surface(rows,mat,True,True)
def block(c,d,mat,rad=.006,rot=0):
 x,y,z=c; a,b,h=[s*.5 for s in d];r=min(rad,a*.89,b*.89,h*.89)
 rows=[]
 for yy,m in [(-b,.88),(-b+.25*r,.32),(-b+r,0),(b-r,0),(b-.25*r,.32),(b,.88)]:
  row=[]
  for k in range(4):
   for j in range(3):
    t=pi*.5*(k+j/2)
    xx=(a-r)*(1 if k in (0,3) else -1)+r*(1-m)*cos(t)
    zz=(h-r)*(1 if k in (0,1) else -1)+r*(1-m)*sin(t)
    row.append((x+xx,y+yy*cos(rot)-zz*sin(rot),z+zz*cos(rot)+yy*sin(rot)))
  rows.append(row)
 surface(rows,mat,True,True)
def ell(c,d,mat,n=12):
 x,y,z=c;dx,dy,dz=d
 surface([[(x+dx*cos(t)*cos(u),y+dy*sin(t),z+dz*cos(t)*sin(u))for u in (k*2*pi/n for k in range(n))]for t in ((i/8-.5)*3.12 for i in range(9))],mat,True)
def lathe(c,profile,mat,axis='z',n=36):
 x,y,z=c
 def one(w,r,i):
  a=i*2*pi/n; b=r*cos(a);h=r*sin(a)
  return ((x+w,y+b,z+h) if axis=='x' else (x+b,y+h,z+w))
 surface([[one(w,r,i) for i in range(n)] for w,r in profile],mat,True)
def arc(c,r,wire,mat,axis='z',start=0,end=2*pi,n=36):
 x,y,z=c
 ts=[start+(end-start)*i/n for i in range(n+1)]
 strip([(x,y+r*cos(t),z+r*sin(t)) if axis=='x' else (x+r*cos(t),y+r*sin(t),z)for t in ts],wire,mat,6)
def meshgrill(x,y,z,w,h,orient,cols=13,rows=3):
 block((x,y,z),(w,h,.032),'black',.016)
 for i in range(cols):
  xc=x+(i-(cols-1)*.5)*w/(cols+1)
  strip([(xc-.009,y-h*.39,z+orient*.019),(xc+.009,y+h*.39,z+orient*.019)],.0025,'brushed',4)
 for i in range(rows):
  yy=y+(i-(rows-1)*.5)*h/(rows+1)
  strip([(x-w*.48,yy,z+orient*.021),(x+w*.48,yy,z+orient*.021)],.0024,'carbon',4)
def init():
 global mats
 bpy.ops.object.select_all(action="SELECT")
 bpy.ops.object.delete(use_global=False)
 for groupdata in (bpy.data.meshes,bpy.data.materials):
  for datum in list(groupdata):
   if not datum.users:groupdata.remove(datum)
 mats={}
 for name,col in palette.items():
  m=bpy.data.materials.new(name)
  m.diffuse_color=[(int(col[i:i+2],16)/255)**2.2 for i in (0,2,4)]+[1.]
  mats[name]=m

# Authored in real dimensions. Both body LODs are generated from the same spline sections.
DESIGNS=json.loads((OUT.parents[1]/'skins/source/coachwork.json').read_text('utf8'))['cars']
def save(path):
 bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_yup=True,export_animations=False,export_cameras=False,export_lights=False,export_materials='EXPORT',export_texcoords=False,export_normals=True,export_tangents=False,export_extras=False)
def marker(name,p):
 o=bpy.data.objects.new(name,None)
 o.location=(p[0],-p[2],p[1])
 bpy.context.collection.objects.link(o)
def reduce(obj,ratio):
 bpy.context.view_layer.objects.active=obj
 mod=obj.modifiers.new("Race density",'DECIMATE')
 mod.ratio=ratio
 bpy.ops.object.modifier_apply(modifier=mod.name)
def rolling():
 # Keep axle positions, overall diameter and tread contact independent of the rim choice.
 # Rim 0 through 3 correspond to the existing kit. 4 through 7 are factory castings.
 center0=(0,0,0)
 designs=[(6,0,.085,.023),(5,0,-.092,.031),(8,1,.038,.011),(15,0,.34,.014),
          (5,1,.12,.016),(9,0,-.15,.016),(7,1,-.065,.012),(12,0,.036,.012)]
 for compact in [False,True]:
  init()
  n=32 if compact else 72
  for k,(count,fork,sweep,thick) in enumerate(designs):
   addmesh('Rim'+str(k))
   for i in range(count):
    for branch in ([-1,1] if fork else [0]):
     rows=[]
     profile=[(.047,.93,.115),(.077,.89,.117),(.102,.62,.127),(.171,.49,.139),(.208,.53,.144),(.225,.77,.144),(.235,.85,.131)]
     if compact:profile=profile[::2]
     for r,width,out in profile:
      t=(r-.047)/.188
      a=(i+.5)*2*pi/count+sweep*t**1.4+branch*(.112 if k==2 else .154)*smooth((t-.11)*1.2)
      w=width*thick*(1.32 if k in (0,1,3,4,5) else 1.53)
      if k==3:w*=.53+t*1.32
      cv=[(-1,-.015),(-1,.003),(-.8,.008),(-.3,.009),(.68,.008),(1,.004),(1,-.017)]
      if compact:cv=[(-1,-.014),(-.98,.008),(.92,.008),(1,-.014)]
      rows.append([(out+dx,r*cos(a)-u*w*sin(a),r*sin(a)+u*w*cos(a)) for u,dx in cv])
     surface(rows,'rim',True,True)
     if not compact and k in (0,1,4,5):
      # A narrow cut face inset into each forged spoke.
      edge=[]
      for row in rows[1:-1]:
       edge.append([(row[j][0]+.0007,*row[j][1:])for j in (2,3)])
      surface(edge,'milled')
   if k==3:
    lathe(center0,[(.138,.196),(.148,.203),(.153,.224),(.148,.232)],'rim','x',n)
   done()
  # Caliper remains fixed relative to the steering knuckle while disc and spokes turn.
  addmesh('Caliper')
  rows=[]
  for i in range(11):
   a=(i/10-.5)*1.08
   taper=smooth((abs(a)-.325)/.215)
   section=[(.009,.165),(.045,.153),(.083,.142),(.095,.151),(.097,.185),(.093,.205),(.078,.211),(.015,.211)]
   rows.append([(x-.006*taper,(r+(.178-r)*.31*taper)*sin(a),(r+(.178-r)*.31*taper)*cos(a)) for x,r in section])
  surface(rows,'caliper',True,True)
  if not compact:
   for j in [-1,1]:
    for k in range(2):
     block((.095,j*(.048+.015*k),.170),(.009,.007,.039),'caliper',.002)
    lathe((.099,j*.065,.166),[(-.004,.006),(.003,.005),(.004,.0002)],'milled','x',8)
   for i in range(3):
    block((.099,.014*(i-1),.173),(.003,.007,.021),'milled',.001,.32)
  done()
  for s in [-1,1]:
   for j,z in enumerate([-1.35,1.35]):
    pos=(s*(.855+.024*j),.355,z)
    addmesh(('Front' if not j else 'Rear')+('R' if s==1 else 'L'),pos)
    def ring(profile,mat,count=n):lathe(pos,[(s*ax,r)for ax,r in profile],mat,'x',count)
    # Two shoulders, a continuous bulging sidewall and sunk longitudinal tread channels.
    width=.133+.011*j
    profile=[(-width,.245),(-width,.304),(-width+.008,.329),(-width+.018,.344),(-width+.038,.354)]
    if not compact:
     for x in [-.073,-.025,.025,.073]:
      profile.extend([(x-.007,.355),(x-.005,.354),(x-.004,.348),(x+.004,.348),(x+.005,.354),(x+.007,.355)])
    else:profile.extend([(-.055,.355),(.055,.355)])
    profile.extend([(width-.038,.354),(width-.021,.349),(width-.011,.338),(width-.004,.323),(width,.302),(width+.0007,.278),(width-.002,.263),(width-.007,.25),(width-.017,.239)])
    ring(profile,'tire')
    if not compact:
     # Directional cuts on the shoulder, raised bead and small moulded sidewall ribs.
     for edge in [-1,1]:
      for q in range(42):
       angle=(q+.37*j)*2*pi/42
       pts=[]
       for t in [0,.36,.73,1.]:
        a=angle+.056*t
        r=interp([(u,v)for u,v in profile if u>.078],.081+t*(width-.095))+.00025
        pts.append((pos[0]+edge*(.081+t*(width-.095)),.355+r*cos(a),z+r*sin(a)))
       strip(pts,.00175,'groove',4)
     for rad,dx in [(.318,-.002),(.309,-.0005),(.273,.0005),(.269,.0002)]:
      ring([(width+dx,rad-.002),(width+dx+.0014,rad),(width+dx,rad+.002)],'bead')
     # Original recessed-look lettering curved around the sidewall, cast in the tyre compound.
     letters={'N':['02002220'],'I':['1012'],'G':['201000010212222111'],'H':['0002','2022','0121'],
              'T':['0020','1012'],'L':['000222'],'E':['20000222','0111'],'R':['020020211122','0111'],
              '1':['011012'],'9':['0121200001','202212'],'S':['200001212202']}
     for word,center_angle in [('NIGHTLINE',0.),('RS19',pi)]:
      for idx,letter in enumerate(word):
       for segment in letters[letter]:
        route=[]
        for off in range(0,len(segment),2):
         xx,yy=map(int,segment[off:off+2])
         a=center_angle-s*((idx-(len(word)-1)/2)*.084+(xx-1)*.027+(1-yy)*.006)
         r=.292+(1-yy)*.010
         route.append((pos[0]+s*(width+.0011),.355+r*cos(a),z+r*sin(a)))
        strip(route,.00195,'emboss',4)
     for a in [1.12,1.73,4.26,4.87]:
      for line in range(4):
       t=a+.019*line
       strip([(pos[0]+s*(width+.001),.355+r*cos(t+.018*k),z+r*sin(t+.018*k))for k,r in enumerate([.285,.30])],.0013,'emboss',4)
    # 19-inch outer barrel, double polished lip and recessed gunmetal bell.
    ring([(-.121,.249),(.12,.249),(.143,.25),(.145,.233),(.13,.226),(-.104,.226)],'barrel')
    ring([(.124,.25),(.139,.256),(.148,.254),(.151,.249),(.149,.244),(.14,.242),(.131,.229)],'rim')
    if not compact:ring([(.147,.254),(.152,.251),(.152,.248),(.15,.246)],'milled')
    # Front 390 mm rotor, rear 362 mm. Vented ring, cut braking track, two piece hat.
    rd=.181 if j else .195
    ring([(.018,.069),(.018,rd-.003),(.024,rd),(.043,rd),(.047,rd-.002),(.047,.097),(.047,.096),(.034,.087)],'disc')
    ring([(.05,.1),(.058,.089),(.061,.063),(.103,.055)],'barrel')
    if not compact:
     for step in range(24):
      for lane in range(3):
       t=step*pi/12+lane*.047
       r=rd-.015-lane*.024
       lathe((s*(abs(pos[0])+.0476),.355+r*cos(t),z+r*sin(t)),[(0,.0049),(.0008*s,.0037),(.0008*s,0)],'groove','x',6)
     for r in [rd-.007,rd-.025,.112]:
      ring([(.0476,r-.0006),(.0476,r+.0006)],'milled')
    ring([(.092,.02),(.1,.067),(.114,.068),(.124,.062),(.126,.036),(.135,.031),(.136,.001)],'rim',n//2)
    ring([(.133,.035),(.138,.03),(.14,.001)],'barrel',n//2)
    if not compact:
     for i in range(5):
      a=i*2*pi/5
      lathe((pos[0]+s*.126,.355+.048*cos(a),z+.048*sin(a)),[(0,.0105),(.007*s,.0094),(.009*s,.007),(.009*s,.004),(.005*s,.003)],'milled','x',6)
     ring([(.139,.028),(.141,.027),(.141,.024)],'milled',36)
    done()
  save(OUT/('running_gear_run.glb' if compact else 'running_gear.glb'))

def shell(key,d):
 init()
 addmesh('Coachwork')
 def nums(*keys):return [d[k]/100 for k in keys]
 hw,base,fore,aft,roof,zf,crest,back,zr,h0,h1,h2,bottom,upper,waist=nums('width','base','fore','aft','height','windshield','header','roofEnd','rearGlass','bonnet','belt','tail','baseWidth','roofWidth','waist')
 hw*=.5
 front=-base/2;rear=base/2;nose=front-fore;tail=rear+aft
 axles=[front,rear]
 kind=d['shape'];head=d['head'];lamp=d['lamps'];feat=d['feature'];grill=d['grille']
 proto=kind in ('prototype','crown')
 high=kind in ('brake','estate','hatch','kamm')
 slab=kind in ('box','saloon','muscle')
 closed=kind not in ('targa','barchetta')
 classic=head in ('oval','round','quad','pop')
 race=kind in ('mid','bridge','longnose','wedge','prototype','crown')
 square=kind in ('box','muscle','estate','hatch')
 # Curves for the sill, waist and rolled shoulder are independent of the canopy.
 nw={'nose':.54,'claw':.704,'oval':.646,'tooth':.818,'gap':.805,'rib':.836,'honey':.786,'blank':.72,'delta':.666,'split':.811}[grill]
 tw=.891 if square else (.785 if proto else .846 if race else .824)
 if kind=='barchetta':tw=.655
 if kind=='fast':tw=.762
 wid=[(nose,nw),(nose+.122,nw+.54*(.99-nw)),(front-.42,.971 if not proto else .91),(front,1.009),
      (front+.44,.977),(-.4,waist+.024),(.06,waist),(.61,waist+.058),(rear-.45,.984),(rear,1.036),
      (rear+.415,1.011),(tail-.115,tw+.56*(1-tw)),(tail,tw)]
 def W(z):return hw*interp(wid,z)
 mid=h1
 harch={'box':.084,'longnose':.142,'mid':.176,'bridge':.19,'wedge':.122,'barchetta':.154,'prototype':.28,'crown':.31,'arc':.102}.get(kind,.086)
 haunch=.126 if race else .086
 drop=.07 if slab else .095
 deck=[(nose,h0),(nose+.135,h0+(.045 if square else .069)),(front-.15,h1-(.052 if slab else .116)),(front+.52,h1-.012),(-.22,h1),(.72,h1*.52+h2*.48),(rear+.03,h2+(.038 if race else .009)),(tail-.18,h2+.014),(tail,h2-.022)]
 def H(z):return interp(deck,z)
 def flare(z):
  front_peak=max(harch,.897-H(front))
  rear_peak=max(haunch,.897-H(rear))
  return front_peak*exp(-((z-front)/(.52 if not proto else .69))**2)+rear_peak*exp(-((z-rear)/(.58 if not proto else .68))**2)
 def top(z,u):
  a=abs(u)
  shoulder=smooth((a-.43)/.38)
  bump=(shoulder**2*(3-2*shoulder))*flare(z)
  curvature=(.024 if square else .051)*a*a
  valley=(.088 if proto else (.04 if race else .015))*exp(-((a-.526)/.134)**2)*exp(-((z-front)/.85)**2)
  return H(z)+bump-curvature-valley-(.053 if not proto else .074)*smooth((a-.87)/.13)**2.7
 def cap(z,u,lift=0):return u*W(z),top(z,u)+lift,z
 def curve_face(t,y,sign):
  rounded=.043 if square else (.116 if sign<0 and nw<.73 else .079)
  return rounded*(1-t*t)+.034*exp(-((y-.349)/.083)**2)-.057*(1-smooth((y-.12)/.17))
 def face(z,u,y,lift=0):
  s=1 if z>0 else -1
  return (u*W(z),y,z+s*(curve_face(u,y,s)+lift))
 def arc_base(z):
  a=min(abs(z-w) for w in axles)
  rad=.398 if not high else .407
  return max(.115,.355+sqrt(max(0,rad*rad-a*a))) if a<=rad else .115
 def sidepoint(s,z,t,depth=0):
  floor=arc_base(z)
  rise=top(z,1)
  y=floor+(rise-floor)*t
  sculpt=interp([(0,-.06 if not proto else -.118),(.067,-.019),(.26,-.043),(.56,-.015),(.692,.003),(.76,-.004),(.926,.008),(1,0)],t)
  valley=.049*sin(t*pi)**2 if proto else .025*exp(-((t-.39)/.25)**2)
  out=W(z)+(sculpt-valley)*smooth((.71-floor)/.35)
  return s*(out+depth),y,z
 zs=[nose+i*(tail-nose)/88 for i in range(89)]
 for w in axles:
  rad=.398 if not high else .407
  for k in (-1,1):
   zs.extend(w+k*(rad+v)for v in (-.006,-.001,0,.001))
 zs=sorted(set(zs))
 for s in [-1,1]:
  surface([[cap(z,s*u) for u in [0,.18,.35,.44,.512,.564,.63,.71,.76,.808,.862,.91,.95,.979,1]]for z in zs],'paint')
  surface([[sidepoint(s,z,v)for v in [0,.07,.21,.38,.54,.67,.693,.766,.925,1]]for z in zs],'paint')
  for w in axles:
   rad=.398 if not high else .407
   line=[(-rad,.11),(-rad,.355)]
   line.extend((rad*sin(a),.355+rad*cos(a))for a in [(k/40-.5)*pi for k in range(1,40)])
   line.extend([(rad,.355),(rad,.11)])
   rows=[]
   for dz,y in line:
    z=w+dz
    fl=1.024 if w>0 else 1.
    # Blend the flare into the lower sill and rear quarter. The old constant width left an exposed fin.
    x=W(z)-.017-.038*(1.-smooth((y-.11)/.23))
    extra=(.043 if square or feat=='boxpod' else .018)*(.36+.64*smooth((y-.13)/.21))
    rows.append([(s*(x+xx),y+yy,z)for xx,yy in [(-.196,.0),(.0,.0),(extra,.004),(extra+.006,.012),(extra+.005,.028),(-.029,.051)]])
   surface(rows,lambda i,j:'black' if j==0 else ('carbon' if (j==1 and (race or high)) or feat=='rack' and j<4 else 'paint'))
   if high or feat=='box':
    for j in range(4,41,6):ell(rows[j][3],(.004,.009,.009),'brushed',6)
   # Close the upper tub behind the tire, with a flat lower edge above the sill.
   patch(lambda a,b:(s*(hw-.18),.355+b*max(-.281,.393*cos(a*2*pi)),w+b*.393*sin(a*2*pi)),'black',32,1)
   x=hw*(1.014 if w>0 else .991)-.155
   marker(('Front' if w<0 else 'Rear')+('L' if s<0 else 'R'),(s*x,.355,w))
   # The brake caliper is mounted on the steering carrier in the wheel assembly.
  # A tangent crease is rolled into the door rather than drawn across a flat panel.
  door_a=front+.484;door_b=rear-.5
  strip([sidepoint(s,door_a+(door_b-door_a)*i/26,.702+.12*(i/26)**2,.004)for i in range(27)],.005,'paint')
  patch(lambda a,b:sidepoint(s,door_a+(door_b-door_a)*a,.026+.077*b+.131*a**3,.011),'carbon',24,2)
  strip([sidepoint(s,door_a+(door_b-door_a)*i/26,.108+.13*(i/26)**3,.018) for i in range(27)],.008,'accent')
  for z in [door_a+.082,door_b-.093]+([.02] if kind in ('saloon','hatch','estate') else []):
   strip([sidepoint(s,z+.052*cos(pi*u),u,.004)for u in [k/18 for k in range(1,19)]],.0038,'trim')
  for z in [door_b-.23]+([-.153] if kind in ('saloon','hatch','estate') else []):
   strip([sidepoint(s,z+k*.022,.831,.013)for k in range(6)],.012,'trim')
  if feat in ('gills','ducts','slots','box','slit'):
   for i in range(5 if feat=='gills' else 3):
    z=door_a+.04+i*.055
    patch(lambda a,b:sidepoint(s,z+a*.087+b*.031,.676-a*(.37 if feat=='gills' else .204),.012),'trim',5,2)
  if race or feat in ('scoops','boxpod','hoop'):
   inlet=door_b+.006
   flow=.68 if proto or feat=='boxpod' else .46
   def scoop(u,v):
    return sidepoint(s,inlet-flow+u*flow,.155+.147*u+v*(.07+.43*u),.017+.045*u*u*(1.-v))
   patch(scoop,'black',16,5)
   strip([scoop(i/17,1)for i in range(18)],.016,'paint')
   strip([scoop(i/17,0)for i in range(18)],.015,'carbon')
   if feat=='boxpod':
    for j in range(4):strip([scoop(.36+k/16,.17+j*.18)for k in range(11)],.01,'brushed')
  # Curved bonnet swage lines and recessed extraction slots.
  for q in [.3 if proto else .54]:
   strip([cap(nose+.15+(zf-nose-.128)*i/30,s*(q+.105*i/30),.006)for i in range(31)],.0035,'trim')
  if race or feat=='slots':
   for j in range(4 if proto else 3):
    z=front-.128+j*.069
    patch(lambda a,b:cap(z+b*.04+a*.065,s*(.66+.18*a),.008+.012*(1.-b)),'carbon',10,2)
  if feat in ('box','boxpod','rack'):
   for w in axles:
    for j in (-1,1):
     strip([(s*(hw+.034),.135,w+j*.458),(s*(hw+.038),.3,w+j*.411),(s*(hw+.025),.52,w+j*.386)],.024,'carbon')
  strip([sidepoint(s,rear+.436+.14*i/9,.35,.015)for i in range(10)],.009,'signal')
  strip([sidepoint(s,front-.44-.09*i/8,.42,.018)for i in range(9)],.008,'day')
 block((0,.112,.0),(hw*1.6,.081,tail-nose-.28),'black',.02)

 # Canopy stations and sections are measured from the axle midpoint, not from a universal roof.
 def cabin(z):
  if z<crest:
   u=smooth((z-zf)/(crest-zf))
   v=interp([(0,0),(.16,.23),(.74,.88),(1,1)],u) if not slab else interp([(0,0),(.8,.89),(1,1)],u)
  elif z>back:
   u=smooth((z-back)/(zr-back))
   v=interp([(0,1),(.28,.905),(.83,.173),(1,0)],u)
   if high:v=interp([(0,1),(.21,.945),(.77,.383),(1,0)],u)
   if kind in ('wedge','fast','longnose'):v=interp([(0,1),(.16,.925),(.81,.161),(1,0)],u)
   if slab:v=interp([(0,1),(.15,.944),(.9,.066),(1,0)],u)
  else:v=1.+(.035 if kind in ('arc','prototype','crown') else .016)*sin(pi*(z-crest)/(back-crest))
  low=W(z)*bottom
  bottom_y=top(z,bottom)-.006
  brim=(upper*hw-low)*v+low
  if kind in ('estate','hatch','box','saloon','brake'):brim+=.013*sin(pi*v)
  h=bottom_y+v*(roof-.046-bottom_y)
  return low,bottom_y,brim,h,v
 def glass(z,s,t,off=0):
  x,y,u,v,h=cabin(z)
  return (s*(x+(u-x)*t+.025*sin(t*pi)*h+off),y+(v-y)*t,z)
 def roofpt(z,s,t,lift=0):
  x,y,u,v,h=cabin(z)
  return (s*u*t,v+.046*(1-t*t)*h+.008*sin(t*pi)*h+lift,z)
 for s in [-1,1]:
  a=crest+.35*(back-crest)
  for start,end,ma in [(zf,crest,'glass'),(crest,back,'glass' if kind=='arc' else 'paint'),(back,zr,'glass')]:
   if not closed and start>=crest:continue
   patch(lambda t,u:roofpt(start+t*(end-start),s,u),ma,24,8)
   patch(lambda t,u:glass(start+t*(end-start),s,u),'glass',24,5)
   strip([roofpt(start+(end-start)*j/20,s,1,.005)for j in range(21)],.019,'paint' if not proto else 'carbon')
   strip([glass(start+(end-start)*j/20,s,.0,.004)for j in range(21)],.012,'trim')
  for z in ([crest,back] if closed else [crest]):
   strip([glass(z,s,u,.004) for u in [0,.25,.5,.75,1]],.026 if square else .018,'trim')
   strip([roofpt(z,s,i/14,.005) for i in range(15)],.018 if closed else .028,'trim')
  if closed:
   # Body-colour C-pillar, separate border and rear quarter pane.
   start=back-(back-crest)*(.23 if kind in ('fast','longnose','wedge') else .105)
   patch(lambda u,v:glass(start+(zr-start)*u-.05*v,s,v,.009),'paint',28,6)
   if not proto:
    posts=[a] if kind not in ('estate','saloon','hatch','brake') else [(crest+back)*.5-.13,back-.19]
    for post in posts:
     strip([glass(post-.045*t,s,t,.014)for t in [0,.2,.42,.6,.81,1.]],.021,'trim')
   if race and not proto:
    strip([roofpt(back+(zr-back)*j/24,s,1,.013)for j in range(25)],.032,'paint')
   if kind in ('fast','wedge','hatch','brake','kamm','muscle','coupe','box','saloon','longnose'):
    for j in range(1,9):
     z=back+(zr-back)*(j+.28)/10
     strip([roofpt(z,s,t/10,.007)for t in range(11)],.0015,'trim')
   if feat=='blind':
    for j in range(7):
     z=back+.07+(zr-back)*j/8
     patch(lambda u,v:roofpt(z+v*.104,s,u*.98,.028+.037*v),'carbon',12,2)
   if kind=='arc':
    strip([roofpt(zf+(zr-zf)*j/54,s,.97,.018)for j in range(55)],.026,'trim')
    strip([roofpt(zf+(zr-zf)*j/54,s,.93,.019)for j in range(55)],.006,'brushed')
   if feat in ('rail','rack'):
    strip([roofpt(crest+(back-crest)*j/18,s,.83,.063)for j in range(19)],.026,'brushed')
    for j in [.09,.88]:
     x,y,z=roofpt(crest+(back-crest)*j,s,.83,.0)
     block((x,y+.025,z),(.056,.065,.166),'trim')
  else:
   # True open cockpit with twin leather buckets, headrests and instrument cowl.
   patch(lambda u,v:(s*u*.618,h1+.065,crest+.85*v),'black',8,4)
   ell((s*.32,h1+.08,.105),(.245,.161,.287),'trim',16)
   block((s*.316,h1+.18,.258),(.384,.385,.126),'trim',.05,-.19)
   block((s*.316,h1+.36,.302),(.21,.16,.123),'carbon',.05)
   for t in [-1,1]:strip([(s*.316+t*.153,h1+.06,.18),(s*.316+t*.13,h1+.255,.178)],.011,'accent')
   strip([glass(crest,s,1,.0),glass(crest,s,0,.0),cap(.56,s*.75,.02)],.028,'paint')
   if kind=='barchetta':
    # Double fairings taper behind the headrests.
    def hump(u,v):
     z=.31+u*(tail-.45)
     x=.32+.244*cos(v*pi)*(1.-.74*u)
     h=.368*(1.-u)**1.37*sin(v*pi)
     return s*x,top(z,x/W(z))+h+.008,z
    patch(hump,'paint',34,14)
    patch(lambda u,v:(s*(.32+.244*cos(v*pi)),h1+sin(pi*v)*.369*u,.311),'trim',7,11)
    arc((s*.32,h1+.19,.33),.213,.023,'brushed','z',0,pi)
   if kind=='targa':
    for z,w in [(back,.101),(back+.158,.054)]:
     strip([glass(z,s,t,.009)for t in [0,.3,.5,.8,1]]+[roofpt(z,s,j/10,.003)for j in range(9,-1,-1)],w*.6,'carbon' if z>back else 'brushed')
    patch(lambda u,v:roofpt(back+u*(zr-back),s,v),'glass',22,7)
    patch(lambda u,v:glass(back+u*(zr-back),s,v,.006),'paint',18,5)
  # Sculpted mirror nacelle on a swept mount.
  z=zf+(crest-zf)*.49
  x,y,z=glass(z,s,.22)
  strip([(x,y,z),(s*hw*.92,y+.059,z-.05),(s*hw*1.035,y+.09,z-.046)],.024,'trim')
  ell((s*hw*1.037,y+.098,z-.06),(.136,.06,.086),'carbon' if race else 'paint',14)
  ell((s*hw*1.037,y+.101,z-.006),(.11,.044,.024),'mirror',12)
  strip([(s*hw*.98,y+.092,z-.138),(s*hw*1.136,y+.089,z-.108)],.006,'day')
 if not closed:
  arc((-.325,h1+.166,crest+.11),.136,.019,'carbon','z')
  block((-.32,h1+.161,crest+.11),(.23,.041,.039),'trim')
 # The engine and structural channels remain on the car with all optional aero removed.
 if feat in ('arch','spine','sail','fins'):
  for s in [-1,1]:
   def rail(u,t):
    z=back+.03+(tail-back-.18)*u
    ix=upper*hw*.97+(.78*hw-upper*hw)*u
    y=top(z,ix/W(z))
    rise=roof*.95*(1-u)+(.18+h2)*u+.067*sin(pi*u)
    h=max(y+.052,rise)
    w=(.067+.045*sin(pi*u))*(1. if feat=='arch' else .68)
    return s*(ix+w*cos(t)),h-.053+.052*sin(t),z
   surface([[rail(k/32,t*2*pi/12) for t in range(12)] for k in range(33)],'paint' if feat!='sail' else 'carbon',True,True)
   strip([rail(k/32,.86)for k in range(33)],.009,'accent')
   for f in [.1,.89]:
    x,y,z=rail(f,pi)
    strip([(x,y,z),(x,top(z,x/W(z)),z+.027)],.046,'carbon')
   if feat in ('sail','spine','fins'):
    def blade(u,v):
     z=front-.47+u*1.04
     return cap(z,s*(.767+.116*v),.011+.064*sin(pi*u)*sin(pi*v))
    patch(blade,'carbon',18,5)
  if feat in ('spine','sail'):
   fin=[(back-.155,roof-.057),(back+.043,roof+.034),(tail-.33,h2+.535 if feat=='spine' else h2+.383),(tail-.229,h2+.094),(rear,h2-.036),(back+.34,h1-.025)]
   surface([[(x,y,z) for z,y in fin]for x in [-.032,.032]],'carbon',True,True)
   strip([(0,y,z)for z,y in fin[:4]],.014,'accent')
 if feat in ('engine','spine','fins','sail','arch'):
  z0=zr+.042
  for s in (-1,1):
   patch(lambda u,v:cap(z0+(tail-z0-.153)*u,s*(.059+v*.405),.013),'trim',22,7)
   for j in range(6):
    z=z0+(tail-z0-.23)*(j+.15)/6
    if feat=='engine':
     x=s*(.242+.026*cos(j))
     y=top(z,x/W(z))
     lathe((x,y+.022,z),[(0,.042),(.034,.062),(.09,.062)],'brushed','x',20)
    patch(lambda u,v:cap(z+v*.078+.055*u,s*(.064+u*.395),.07+.034*v),'glass' if feat=='engine' else 'carbon',12,3)
    strip([cap(z+.078+.055*j/8,s*(.064+.395*j/8),.106)for j in range(9)],.007,'brushed')
 if kind=='longnose':
  # Twin shoulders and a deep central channel running up a long bonnet.
  for s in (-1,1):
   for j in range(4):
    z=front-.08+j*.089
    patch(lambda a,b:cap(z+b*.056+.093*a,s*(.18+.27*a),.009+.012*(1-b)),'trim',12,2)
   patch(lambda a,b:cap(nose+.16+a*(zf-nose-.2),s*b*.206,.005+.098*(sin(pi*a)**.6)*(1.-b*b)),'paint',24,8)
 if feat=='boxpod':
  for s in [-1,1]:
   # Convex air scoop ahead of rear axle on the turbo hatch.
   def duct(a,b):
    z=rear-.85+a*.45
    x=W(z)+.022+.159*a*(1.-b*b)
    y=.21+.14*a+b*(.23+.22*a)
    return (s*x,y,z)
   patch(duct,'paint',14,7)
   patch(lambda a,b:(s*(W(rear-.396)+.019+.139*a*(1.-b*b)),.358+.42*b,rear-.397),'trim',10,7)
   for j in range(4):strip([duct(1.,.13+j*.18),duct(.23,.13+j*.18)],.012,'carbon')
 if feat=='blower':
  x=front+.265;y=H(x)
  block((0,y+.078,x),(.484,.197,.519),'brushed',.035)
  block((0,y+.158,x-.051),(.526,.139,.496),'paint',.043)
  for j in range(-1,2):
   lathe((j*.149,y+.154,x-.302),[(-.015,.065),(.01,.072),(.044,.071)],'brushed','z',20)
   lathe((j*.149,y+.154,x-.322),[(.0,.065),(.003,.002)],'black','z',20)
 if feat in ('snorkel','roof','boxpod','sail','spine'):
  z=crest+(back-crest)*.44
  ell((0,roof-.026,z),(.241,.109,.289),'paint',24)
  block((0,roof+.026,z-.185),(.376,.076,.049),'trim',.02)
 if feat=='snorkel':
  for s in [-1,1]:
   for x in [front,rear]:
    z=x+.423
    block((s*(hw-.112),.173,z),(.25,.287,.034),'accent',.008)
 if feat=='rack':
  for j in range(6):
   z=crest+.26+j*.257
   block((0,roof+.104,z),(1.26,.04,.066),'carbon')
  for s in [-1,1]:block((s*.612,roof+.156,.481),(.049,.133,1.496),'carbon')
  block((0,roof+.194,-.264),(1.28,.15,.093),'trim')
  for j in range(17):block((.068*(j-8),roof+.19,-.321),(.053,.063,.024),'day')

 # Coaxial projector. Recessed heat sink, satin bezel, condenser glass and a narrow hot spot.
 def projector(p,r):
  x,y,z=p
  def lens(profile,material):
   lathe(p,[(r*dist,r*radius) for dist,radius in profile],material,'z',20)
  lens([(.51,1.10),(.03,1.09),(-.09,.98),(-.08,.02)],'black')
  lens([(.06,1.02),(-.135,1.),(-.165,.92),(-.135,.79),(.02,.73)],'reflector')
  lens([(-.035,.8),(-.154,.71),(-.242,.54),(-.307,.32),(-.325,.03)],'optic')
  lens([(-.225,.43),(-.316,.315),(-.34,.085),(-.341,.002)],'day')
  arc((x,y,z-r*.275),r*.57,r*.042,'drl',start=.13,end=2.72,n=10)

 # Bumper returns, recesses and splitters lie on the same bowed end sections.
 for z,sgn in [(nose,-1),(tail,1)]:
  patch(lambda u,v:face(z,u*2-1,.099+(top(z,u*2-1)-.099)*v),'paint',44,15)
  def returnlip(u,v):
   t=u*2-1
   x,y,frontmost=face(z,t,top(z,t))
   return (x,y+.005*sin(pi*v),z+(frontmost-z)*v)
  patch(returnlip,'paint',44,3)
  for s in [-1,1]:
   patch(lambda u,v:(s*W(z-sgn*.162*u),.099+(top(z-sgn*.162*u,1)-.099)*v,z-sgn*u*.162+sgn*curve_face(1,.099+(top(z-sgn*.162*u,1)-.099)*v,sgn)*(1-u)),'paint',10,8)
   def chin(u,v):
    # The splitter returns into the wheel well, with an actual curved outer corner.
    end=hw*(.934+.047*v)
    x=sin(u*pi/2)*end
    xx=x/end
    zz=z+sgn*(.089+v*.094-.096*xx*xx-(.25 if sgn<0 else .145)*xx**8)
    return (s*x,.082+.025*xx**5+.012*v,zz)
   patch(chin,'carbon',30,3)
   patch(lambda u,v:tuple((1.-v)*a+v*b for a,b in zip(chin(u,0),face(z,s*sin(u*pi*.5)*.959,.132,.004))),'trim',30,2)
   strip([chin(i/24,1)for i in range(25)],.014,'carbon')
   strip([chin(i/24,.87)for i in range(25)],.004,'accent')
 def intake(z,us,vs,upper,lower,lo,hi,cols,ma='trim'):
  def vent(t,v,eps=0):
   u=us+t*(vs-us)
   x=(u-.5*(us+vs))*(lower+(upper-lower)*v)+.5*(us+vs)
   return face(z,x,lo+(hi-lo)*v,.012+eps)
  patch(vent,'black',22,5)
  for v in [0.,1.]:strip([vent(i/19,v,.011) for i in range(20)],.01,ma)
  for u in [0.,1.]:strip([vent(u,i/6,.007) for i in range(7)],.008,ma)
  for j in range(cols):
   a=(j+1)/(cols+1)
   strip([vent(a,k/4,.012) for k in range(5)],.006 if ma=='brushed' else .0045,ma,4)
  for i in range(1,4):
   strip([vent(k/13,i/4,.013) for k in range(14)],.0038,'trim' if ma=='brushed' else 'carbon',4)
 if grill in ('tooth','gap','honey','oval','blank'):
  h=min(h0-.113,.405)
  if grill=='oval':
   for j in [0,1]:
    def oval(a,r):
     return face(nose,r*.659*cos(a),.255+min(.113,h*.31)*r*sin(a),.023+j*.012)
    if not j:patch(lambda u,v:oval(u*2*pi,v),'black',42,5)
    strip([oval(k*2*pi/44,1-j*.072)for k in range(45)],.009,'brushed' if not j else 'trim')
   for i in [-1,0,1]:strip([face(nose,k*.05,.254+i*.031,.044)for k in range(-11,12)],.0038,'brushed')
  elif grill=='blank':intake(nose,-.72,.72,.82,1.,.13,.238,17)
  else:intake(nose,-.6,.6,1. if grill=='tooth' else .76,.88 if grill=='tooth' else 1.,.136,h,18,'brushed' if grill=='tooth' else 'carbon')
 if grill=='rib':intake(nose,-.89,.89,.92,1.,.156,min(h0-.182,.35),22)
 for s in [-1,1]:
  if grill in ('split','nose','claw','delta'):
   intake(nose,s*.068,s*.75,1. if grill=='split' else .71,1.,.123,min(h0-.055,.338),10)
   if grill=='nose':
    z0=nose-.191
    patch(lambda u,v:(s*(.089+.09*v)*u,.107+(h0-.107)*v,z0-.039*(1-v)+.206*v+.122*u*u),'paint',10,6)
    strip([(s*.089,.114,z0-.013),(s*.29,.14,nose-.102),(s*.73,.206,nose-.061)],.014,'accent')
  if head in ('oval','split','sabre','stack','slash','crown','rhomb','needle','bar'):
   # Forward facing lens strip complements the curved lamps above the return.
   def socket(u,v,lift=.025):
    return face(nose,s*(.357+u*.586),h0-.137+u*.032+(.098-.021*u)*v,lift)
   patch(socket,'lens',20,5)
   strip([socket(.03+.94*k/16,.91,.037) for k in range(17)],.005,'drl')
   strip([socket(.06+.84*k/16,.08,.032) for k in range(17)],.0036,'reflector')
   for j in ([.28,.54,.75] if head in ('crown','stack','sabre') else [.33,.612]):
    projector(socket(j,.46,.049),.032 if head!='crown' else .026)
   for j in range(3):
    u=.813+.044*j
    strip([socket(u,.25,.039),socket(u+.012,.69,.039)],.005,'signal')
  if grill not in ('rib','nose'):
   intake(nose,s*.693,s*.949,.94,.8,.165,min(.382,h0-.023),4)
  if race:
   for j in range(2):
    strip([(s*hw*.74,.137+j*.065,nose-.085),(s*hw*.958,.196+j*.069,nose+.164),(s*hw*.989,.219+j*.087,nose+.316)],.016,'carbon')
  # Each DRL is inset into its own lens. Vary the headlamp geometry, not just emission.
  if head in ('quad','round','square','rect','pods'):
   if head in ('quad','round'):
    yb=h0-.144
    def bezel(u,v):return face(nose,s*(.021+.94*u),yb+(v-.5)*.237-.01*u,.014)
    patch(bezel,'trim',24,5)
    for v in [.0,1.]:strip([bezel(k/20,v)for k in range(21)],.009,'brushed')
    for j in [-1,0,1]:strip([bezel(k/40,.51+.219*j)for k in range(18)],.006,'carbon')
   y0=h0-.144
   if head in ('quad','round','pods'):
    for u in ([.52,.813] if head=='quad' else [.677]):
     x,y,z=face(nose,s*u,y0,.023)
     r=.078 if head=='quad' else .098
     lathe((x,y,z),[(.067,r+.018),(.0,r+.018),(-.011,r),(-.013,.01)],'black',n=28)
     arc((x,y,z-.022),r*.86,.0065,'day',n=27)
     arc((x,y,z-.018),r*.977,.004,'brushed',n=27)
     arc((x,y,z-.031),r*.69,.004,'mirror',n=27)
     projector((x,y,z-.025),r*.61)
   else:
    intake(nose,.37*s,.946*s,1.,.98,y0-.071,y0+.071,0)
    for j in [-1,1]:
     strip([face(nose,s*(.4+.51*a/10),y0+.052*j,.056)for a in range(11)],.011,'day')
    for u in [.491,.716]:projector(face(nose,s*u,y0,.067),.043)
    if head=='square':
     for u in [.42,.67,.9]:strip([face(nose,s*u,y0-.043,.057),face(nose,s*u,y0+.044,.057)],.009,'day')
   if head=='pods':
    for j in [0,1]:
     x=s*(.112+j*.228)
     lathe((x,.391,nose-.132),[(.099,.112),(0,.113),(-.052,.099),(-.054,.01)],'trim',n=30)
     arc((x,.391,nose-.188),.086,.009,'day',n=28)
     lathe((x,.391,nose-.185),[(0,.074),(-.003,.004)],'day',n=23)
  elif head in ('pop','oval'):
   if head=='pop':
    x,y,z=cap(nose+.309,s*.638)
    block((x,y+.045,z),(.335,.162,.332),'paint',.039,.29)
    block((x,y+.07,z-.177),(.308,.126,.054),'black',.022)
    for j in [-1,1]:projector((x+j*.068,y+.07,z-.209),.048)
    strip([(x-.135,y+.017,z-.214),(x+.135,y+.017,z-.214)],.004,'drl')
    strip([face(nose,s*(.476+.411*u/12),.369,.032) for u in range(13)],.011,'signal')
   else:
    def lens(a,r):
     z=nose+.197+.147*cos(a)*r
     u=s*(.663+(.128*sin(a)+.025*cos(a))*r)
     return cap(z,u,.022)
    patch(lambda u,v:lens(u*2*pi,v),'optic',34,5)
    for q in [.77,.94]:strip([lens(k*pi/18,q)for k in range(37)],.008 if q<.9 else .011,'day' if q<.9 else 'brushed')
    strip([face(nose,s*(.39+.49*u/10),h0-.092,.022)for u in range(11)],.011,'day')
  else:
   specs={'stack':(.609,.273,.441,.21),'fang':(.337,.554,.391,.169),'bar':(.02,.875,.211,.104),'slash':(.396,.497,.28,.143),'needle':(.31,.575,.431,.089),'rhomb':(.481,.434,.294,.252),'sabre':(.559,.317,.55,.174),'crown':(.6,.314,.679,.161),'split':(.419,.466,.204,.224)}
   left,span,sweep,depth=specs[head]
   def lamppt(u,v,eps=.012):
    x=s*(left+span*u-.043*v)
    z=nose+.033+sweep*(u if head in ('bar','stack','crown')else u**1.6)*.87+v*depth*(.35+.65*sin(pi*u)**.68)
    return cap(z,x,eps)
   patch(lamppt,'lens',24,7)
   for v in [.05,.95]:
    strip([lamppt(k/24,v,.017) for k in range(25)],.004,'reflector')
   # Separate faceted reflectors with a turned rim, just under the eyebrow.
   modules=3 if head in ('crown','stack','split') else 2
   for j in range(modules):
    u=.31+.42*j/(modules-1)
    def cell(a,b):
     theta=2*pi*a
     return lamppt(u+.071*cos(theta)*b,.49+.229*sin(theta)*b,.024+.011*(1.-b*b))
    patch(cell,'optic',16,3)
    strip([cell(k/16,.99)for k in range(17)],.0037,'reflector',5)
    strip([cell(k/14,.52)for k in range(15)],.0039,'day',5)
    patch(lambda a,b:cell(a,b*.33),'day',14,2)
   rails={'stack':[.15,.44,.77],'bar':[.38],'split':[.19,.77],'needle':[.21],'crown':[.14,.53,.87]}.get(head,[.18,.7])
   for j in rails:
    strip([lamppt(.046+.911*k/23,j,.024)for k in range(24)],.009,'optic')
    strip([lamppt(.05+.901*k/23,j,.032)for k in range(24)],.0068,'drl')
   if head in ('fang','crown','rhomb','sabre'):
    strip([lamppt(.85,v/10,.028)for v in range(10)],.012,'day')
    strip([face(nose,s*.87,h0-.05,.028),face(nose,s*.782,.211,.039)],.013,'day')
   if head in ('sabre','crown','needle','stack','rhomb'):
    strip([face(nose,s*(.45+.437*k/16),h0-.031-.041*sin(pi*k/16),.027)for k in range(17)],.013,'day')
   if head in ('split','bar','slash'):
    strip([face(nose,s*(.072+.757*k/19),h0-.047,.032)for k in range(20)],.015,'lens')
    strip([face(nose,s*(.086+.735*k/19),h0-.046,.047)for k in range(20)],.0063,'drl')
 # Mask, tail lenses and recessed plate.
 light_y=max(.47,min(.758,h2-.185))
 height=.095 if h2<.76 else .114
 patch(lambda a,b:face(tail,2*a-1,light_y+(2*b-1)*height-.021*(2*a-1)**2,.016),'trim',41,8)
 plate_y=light_y-.193
 plate_z=face(tail,0,plate_y,.036)[2]
 block((0,plate_y,plate_z),(.452,.135,.058),'black',.017)
 block((0,plate_y,plate_z+.027),(.412,.121,.021),'carbon',.009)
 marker('Plate',(0,plate_y,plate_z+.044))
 marker('Script',(0,light_y+.008,face(tail,0,light_y,.059)[2]))
 marker('Bonnet',(0,H(front)+.017,front))
 marker('Canopy',(0,roof+.023,(crest+back)*.5) if closed else (0,H(front+.34)+.02,front+.34))
 marker('Trunk',(0,H(tail-.142)+.023,tail-.142))
 marker('Door',(W(.0)+.007,h1*.602,0))
 # Put the number beside the leading wheel, clear of both the door graphic and the crease.
 at=front+.608
 area=[sidepoint(1,at+u,t) for u in [-.111,-.055,0,.055,.111] for t in [.45,.56,.66,.77,.88]]
 marker('Number',(max(x for x,y,z in area)+.014,sidepoint(1,at,.634)[1],at))
 for s in [-1,1]:
  def lightpt(x,v,dist=.052):
   return face(tail,s*x,light_y+v*height,dist)
  def diode(path,r=.013):
   data=[]
   for (x,y),(xx,yy) in zip(path,path[1:]):
    for j in range(6):
     t=j/6
     data.append((x+t*(xx-x),y+t*(yy-y)))
   data.append(path[-1])
   strip([lightpt(x,y,.036) for x,y in data],r*1.94,'black')
   strip([lightpt(x,y,.054) for x,y in data],r*1.48,'cherry')
   strip([lightpt(x,y,.067) for x,y in data],r*.72,'led',8)
  if lamp in ('twin','ring','halo','loop'):
   for u in ([.466,.806] if lamp=='twin' else [.698]):
    r=(.088 if lamp=='twin' else .107) if lamp!='halo' else .135
    x,y,z=lightpt(u,0,.046)
    lathe((x,y,z),[(-.043,r+.015),(.006,r+.013),(.014,r+.007),(.013,r),(.008,.002)],'lens',n=38)
    lathe((x,y,z),[(.012,r*.99),(.021,r*.93),(.022,r*.78),(.017,r*.51),(.026,.002)],'cherry',n=40)
    arc((x,y,z+.026),r*.83,.0085,'led',n=42)
    arc((x,y,z+.028),r*.59,.0038,'reflector',n=32)
    for q in range(9):
     t=q*2*pi/9
     arc((x,y,z+.03),r*.42,.005,'led',start=t,end=t+.514,n=3)
    lathe((x,y,z),[(.025,r*.302),(.033,r*.285),(.034,.002)],'lens',n=22)
    if lamp in ('ring','twin'):arc((x,y,z+.035),r*.178,.0026,'reflector',n=20)
   if lamp=='loop':diode([(.05,.47),(.49,.47),(.534,.16)])
   if lamp=='halo':diode([(.044,.63),(.401,-.35)])
  elif lamp in ('triple','claw','grid'):
   for j in range(3):
    x=.446+.181*j
    if lamp=='grid':
     diode([(x-.067,-.65),(x+.064,-.65),(x+.064,.56),(x-.067,.56),(x-.067,-.65)],.009)
    elif lamp=='claw':diode([(x+.103,.87),(x,.27),(x-.073,-.79)],.019)
    else:diode([(x-.036,-.85),(x,.76)],.024)
  elif lamp in ('pillar','tower'):
   diode([(.34,.39),(.88,.36),(.927,-1.71),(.805,-1.51)],.018)
   if high:
    for off in [.025,.068]:
     strip([glass(back+(zr-back)*(.13+.85*j/20),s,1.-j/21,off)for j in range(21)],.014,'led')
   else:diode([(.8,.84),(.82,-1.44)],.012)
  elif lamp=='cross':
   diode([(.38,.64),(.9,-.81)],.018);diode([(.38,-.81),(.9,.64)],.018)
  elif lamp=='crown':
   diode([(.046,-.89),(.34,.48),(.64,.09),(.957,.94)],.017)
   diode([(.29,-.76),(.65,-.42),(.93,-.93)],.012)
   diode([(.042,-.89),(.042,.83)],.012)
  elif lamp=='arrow':
   for u in [.422,.626,.83]:diode([(u-.079,.691),(u+.031,0),(u-.079,-.693)],.019)
  elif lamp=='boomerang':diode([(.277,.62),(.982,.7),(.639,-.84),(.506,-.84)],.017)
  elif lamp=='fang':
   diode([(.09,.59),(.84,.37),(.938,.6)],.017)
   diode([(.821,.373),(.744,-1.74)],.018)
  elif lamp=='orbit':
   diode([(.0,.63),(.834,.66),(.973,.05),(.861,-.59),(.0,-.55)],.012)
  else:
   diode([(.025 if lamp=='bar' else .37,.34),(.813,.3),(.998,.72)],.014)
   diode([(.254,-.18),(.895,-.29)],.012)
  if lamp not in ('ring','twin','halo','triple','cross','claw','grid'):
   strip([(s*W(tail-u)*1.003,light_y+.041+.061*u,tail-u) for u in [0,.047,.126,.229]],.012,'led')
  if h2>.67:intake(tail,s*.383,s*.886,.994,.814,light_y-.244,light_y-.135,11)
  marker('Lamp'+('R' if s>0 else 'L'),lightpt(.68,.12,.121))
  ex=.39 if proto else (.615 if high else .526)
  pipes=2 if kind in ('muscle','bridge','box','longnose') or feat=='engine' else 1
  ex_y=.201 if not proto else .258
  ex_z=tail+.137
  for k in range(pipes):
   x=s*(ex+(k-(pipes-1)/2)*.139)
   r=.096 if proto else (.061 if pipes==2 else .075)
   lathe((x,ex_y,ex_z),[(-.19,r),(-.018,r+.005),(.002,r),(.021,r*.9),(.022,r*.82)],'brushed',n=29)
   lathe((x,ex_y,ex_z),[(.023,r*.82),(-.019,r*.753),(-.046,.001)],'black',n=28)
   arc((x,ex_y,ex_z+.022),r*.91,.004,'mirror',n=28)
   if proto:arc((x,ex_y,ex_z+.027),r*.68,.006,'brake')
  marker('Jet'+('R' if s>0 else 'L'),(s*ex,ex_y,ex_z+.052))
  # Flared exit and carbon tunnel, sweeping into the quarter panels.
  patch(lambda a,b:(s*a*hw*.94,.076+b*(.152+.177*a*a),tail+.119-.127*a**4-.03*b+.023*sin(pi*b)),'carbon',28,6)
  for j in range(4 if race else 3):
   x=hw*(.08+j*(.2 if race else .296))
   patch(lambda t,v:(s*x*(1.+t*.054),.048+.036*t+(.064+.084*t)*v,tail-.294+.457*t),'trim',6,1)
  strip([(s*hw*x,.099+.044*x*x,tail+.132-.146*x**4)for x in [k/20 for k in range(20)]],.01,'accent')
  if kind in ('mid','bridge','crown','prototype','kamm'):
   for j in range(4):
    z=rear+.435+j*.056
    strip([sidepoint(s,z,.22,.015),sidepoint(s,z+.047,.61,.014)],.012,'trim')
 if feat=='rack':
  lathe((0,light_y+.236,tail+.063),[(0,.116),(.01,.29),(.194,.321),(.238,.291),(.24,.092)],'tire',n=42)
  lathe((0,light_y+.236,tail+.289),[(0,.211),(.02,.211),(.023,.001)],'carbon')
  arc((0,light_y+.236,tail+.317),.179,.013,'brushed')
  for j in range(6):
   a=pi*j/3
   strip([(0,light_y+.236,tail+.324),(.168*cos(a),light_y+.236+.168*sin(a),tail+.324)],.019,'brushed')
 arc((-.746*hw,.204,tail+.099),.041,.01,'tow','z',n=16)
 body=done()
 if not closed:
  # Driver appears only in races. A visor, shell, race suit and belts are separate from the body.
  addmesh('Driver')
  seat_y=h1+.275
  ell((-.32,h1+.092,.119),(.19,.22,.104),'trim',18)
  for s in [-1,1]:
   strip([(-.32+s*.14,h1+.19,.084),(-.32+s*.202,h1+.109,.006),(-.32+s*.109,h1+.143,crest+.116)],.048,'carbon',10)
   strip([(-.32+s*.089,h1+.227,.06),(-.32+s*.065,h1+.093,.013)],.026,'tow',8)
  ell((-.32,seat_y,.087),(.127,.152,.149),'paint',24)
  ell((-.32,seat_y+.003,.001),(.127,.075,.084),'glass',20)
  strip([(-.32+.123*sin(j*pi/24),seat_y+.071,.076-.144*cos(j*pi/24))for j in range(-11,12)],.008,'accent')
  done()

 # Each GT wing is fitted to the local deck at the bracket feet.
 for v in range(4):
  addmesh('Wing'+str(v))
  wide=hw*[.81,.93,1.0,1.043][v]
  h=(h2+[.018,.11,.32,.475][v])
  if high and v>0:h=max(h,roof+[.014,.064,.15,.246][v])
  if not v:
   for s in [-1,1]:
    patch(lambda a,b:cap(tail-.104+b*.099,s*a*.92,.012+b*.024),'paint',20,2)
    strip([cap(tail-.007,s*.92*i/16,.036) for i in range(17)],.006,'carbon')
  else:
   for s in [-1,1]:
    x=hw*(.593 if not proto else .675)
    h0g=top(tail-.165,x/W(tail-.165))-.052
    profile=[(tail-.249,h0g),(tail-.089,h0g),(tail-.005,h-.024),(tail-.053,h+.007),(tail-.146,h-.018)]
    surface([[(s*(x+u),y,z)for z,y in profile]for u in [-.02,.02]],'carbon',True,True)
    if v>=2:
     side=[(tail-.204,h-.051),(tail-.094,h+.047),(tail+.139,h+.118),(tail+.137,h-.104),(tail+.048,h-.147)]
     surface([[(s*(wide+u),y,z) for z,y in side]for u in [-.01,.01]],'carbon',True,True)
     strip([(s*(wide+.012),y,z) for z,y in side[:3]],.008,'accent')
   for tier in range(2 if v==3 else 1):
    rows=[]
    for j in range(31):
     t=j/15.-1.
     rows.append([(t*wide,h+dy+.026*t*t+.068*tier,tail+dz-.044*t*t+.052*tier) for dz,dy in [(-.197,0),(-.16,.014),(-.043,.025),(.071,.058),(.085,.04),(-.021,-.009),(-.121,-.021)]])
    surface(rows,'paint' if v==1 else 'carbon',True,True)
    strip([row[3]for row in rows],.011,'accent')
  done()
 for level in [1,2]:
  addmesh('Aero'+str(level))
  for s in [-1,1]:
   rows=[]
   for z,h in [(front+.42,.013),(front+.56,.086),(rear-.71,.052),(rear-.47,.094),(rear-.412,.032)]:
    rows.append([(s*(W(z)+x),y,z) for x,y in [(-.087,.112),(h,.106),(h+.003,.072),(-.067,.058)]])
   surface(rows,'carbon',True,True)
   strip([r[1]for r in rows],.012,'accent')
   for z,side in [(nose,-1),(tail,1)]:
    rows=[]
    for x,zp in [(.02,.19),(.47,.18),(.79,.119),(.95,-.081),(.97,-.238)]:
     rows.append([(s*x*(hw+.04),.072+dy+.024*x*x,z+(zp+dz)*side)for dy,dz in [(0,-.21),(.007,.0),(-.021,.0),(-.034,-.18)]])
    surface(rows,'carbon',True,True)
    strip([row[1]for row in rows],.008,'accent')
    if level==2:
     for j in range(2):
      patch(lambda u,v:(s*(W(z-side*.28*u)+.01+.075*v),.159+.083*j+.12*u*u-.023*v,z-side*.28*u),'carbon',12,2)
   if level==2:
    for j in range(4):
     x=.106+j*.156
     surface([[(s*(x+dx),y,tail+z)for y,z in [(.065,-.269),(.047,.19),(.159,.154),(.13,-.033)]]for dx in [-.009,.009]],'carbon',True,True)
     strip([(s*x,.053,tail+.19),(s*x,.152,tail+.154)],.006,'accent')
  done()
 for k in range(1,4):
  addmesh('Stripe'+str(k))
  segments=[[],[(-.144,.144),(.163,.184)],[(.028,.152),(-.152,-.028)],[(-.43,-.321),(-.302,-.274),(.274,.302),(.321,.43)]][k]
  for lo,hi in segments:
   for p,q in [(nose+.067,zf-.014),(zr+.031,tail-.036)]:
    if key.startswith('legend') and p<0 and k!=3:continue
    if p>q or p>0 and (proto or not closed or feat=='engine'):continue
    patch(lambda a,b:cap(p+(q-p)*a,lo+(hi-lo)*b,.009),'accent',32,4)
   if closed and not proto and kind!='arc':
    patch(lambda a,b:roofpt(crest+.015+(back-crest-.03)*a,1,(lo+(hi-lo)*b)/upper,.008),'accent',22,4)
  for s in [-1,1]:
   for rise,span in [(.198,.076),(.309,.021)]:
    patch(lambda a,b:sidepoint(s,door_a+(door_b-door_a)*a,rise+b*span+.082*a*a,.016),'accent',18,3)
  done()
 # Both resolutions live in one asset. The low shell retains every lamp and mounting point.
 lod=body.copy();lod.data=body.data.copy()
 lod.name='RoadBody';bpy.context.collection.objects.link(lod)
 reduce(lod,.32)
 for j,m in enumerate(list(lod.data.materials)):
  lod.data.materials[j]=mats[{'paint':'paint','glass':'glass','accent':'accent','brushed':'brushed','led':'led','day':'day','brake':'brake','signal':'signal','mirror':'brushed','trim':'trim','lens':'glass','optic':'glass','drl':'day','cherry':'brake','reflector':'brushed'}.get(m.name,'carbon')]
 save(OUT/'cars'/(key+'.glb'))
 print('BUILT',key,len(body.data.vertices),len(lod.data.vertices),flush=True)

if __name__=='__main__':
 (OUT/'cars').mkdir(exist_ok=True)
 only=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
 if not only or 'running_gear' in only:rolling()
 for code,profile in DESIGNS.items():
  if not only or code in only:shell(code,profile)
