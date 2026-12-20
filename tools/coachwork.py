"""Nightline Rush original closed-course models. Run in Blender background mode, CPU mesh export only.
Design frame: X across car, +Y up, -Z driving direction. Dimensions in metres."""
import bpy, math, os
from math import sin,cos,pi,sqrt,exp
from mathutils import Vector
from pathlib import Path
OUT=Path(__file__).resolve().parent.parent/'app'/'motors'
OUT.mkdir(exist_ok=True)
palette={'paint':'c83e20','trim':'0a1017','carbon':'202329','glass':'142030','mirror':'aaaeb4',
 'brushed':'7b8290','accent':'e5ae4a','tire':'0a0c11','rim':'9a8062','disc':'444951',
 'brake':'e33a1a','led':'f62423','day':'bde8ff','signal':'ff7614','line':'eeeeee','black':'030509','tow':'e61c26'}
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
 print('GEOMETRY',group,len(mesh.vertices),len(mesh.polygons))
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
 bpy.ops.wm.read_factory_settings(use_empty=True)
 mats={}
 for name,col in palette.items():
  m=bpy.data.materials.new(name)
  m.diffuse_color=[(int(col[i:i+2],16)/255)**2.2 for i in (0,2,4)]+[1.]
  mats[name]=m
def body(gt,boss,edition=""):
 global wheelbase,tireR,hw
 init();addmesh('Coachwork')
 tireR=.375 if gt else .356
 hw={"r01":1.015,"r02":1.01,"r03":1.072}.get(edition,1.054 if gt else .993)
 wheelbase=[-1.427 if gt else -1.395,1.417 if gt else 1.346]
 nose=-2.36 if gt else -2.29
 tail=2.30 if gt else 2.25
 length=tail-nose
 roof={"r01":1.188,"r02":1.263,"r03":1.122}.get(edition,1.135 if boss else 1.165 if gt else 1.204)
 wid=[(nose,.792),(nose+.16,.922),(nose+.41,.982),(-1.42,1.008),(-.78,.939),(-.18,.896 if gt else .951),(.47,.926 if gt else .948),(.91,.975),(1.4,1.04),(1.78,1.008),(tail-.19,.965),(tail-.091,.932),(tail-.032,.885),(tail,.817)]
 deck=[(nose,.45 if gt else .52),(nose+.14,.531 if gt else .605),(-1.62,.602 if gt else .697),(-1.0,.67 if gt else .772),(-.3,.75 if gt else .795),(.4,.768 if gt else .82),(1.22,.798 if gt else .878),(1.85,.765 if gt else .872),(tail-.10,.749 if gt else .861),(tail,.664 if gt else .799)]
 def W(z):return hw*interp(wid,z)
 def H(z):return interp(deck,z)
 def well(z):return min(abs(z-w)for w in wheelbase)
 def arch(z):return (.249 if z<0 else .136)*exp(-(well(z)/.51)**2) if gt else (.133 if z<0 else .065)*exp(-(well(z)/.5)**2)
 def shoulder(z):return H(z)+arch(z)-.098
 def top(z,u):
  return H(z)-.035*u*u+arch(z)*smooth((u-.4)*2.12)**1.65-.063*smooth((u-.823)/.177)**2.7
 def cap(z,u,lift=0):return u*W(z),top(z,abs(u))+lift,z
 def cut(z):
  r=tireR+.038
  a=well(z)
  return max(.123,tireR+sqrt(max(0,r*r-a*a))) if a<=r else .123
 def sidepoint(s,z,t,depth=.0):
  roll=shoulder(z);floor=cut(z)
  # Offset flared side skins, starting at fender lip up to belt line.
  y=floor+(roll-floor)*t
  width=W(z)+interp([(0,-.065),(.11,-.039),(.34,-.056),(.68,-.004),(.86,.013),(.96,.007),(1,0)],t)*smooth((.65-floor)/.4)
  return (s*(width+depth),y,z)
 zs=[nose+i*length/104 for i in range(105)]
 for z0 in wheelbase:
  r=tireR+.038
  for sign in [-1,1]:zs+=[z0+sign*(r+.002),z0+sign*r,z0+sign*(r-.006)]
 zs=sorted(set(zs))
 for s in [1,-1]:
  uv=[0,.24,.42,.53,.595,.625,.64,.665,.715,.77,.826,.867,.915,.945,.978,1]
  surface([[cap(z,s*u)for u in uv]for z in zs],'paint')
  surface([[sidepoint(s,z,u)for u in [0,.07,.16,.31,.56,.71,.79,.84,.94,1]]for z in zs],'paint')
  # A rolling shoulder, fading crease and a rocker blade running into the rear wheel arch.
  strip([sidepoint(s,-.87+1.67*j/36,.87-.035*sin(j/36*pi),.003) for j in range(37)],.0037,'paint')
  patch(lambda u,v:sidepoint(s,-.83+u*1.67,.098+.093*u+.085*v+.11*u**5,.012),'carbon',38,4)
  strip([sidepoint(s,-.84+j*1.69/30,.20+.094*j/30+.104*(j/30)**5,.014)for j in range(31)],.007,'accent')
  patch(lambda u,v:cap(1.5+u*.60,s*(.706+.115*v+.055*u),.004),'paint',18,6)
  for k in range(3):
   patch(lambda u,v:cap(1.7+k*.073+v*.028+.038*u,s*(.812+.112*u),.006),'trim',9,2)
  # Projector recess, bonnet seams and side sills.
  for u in [.56,.59]:
   strip([cap(-2.153+1.23*i/32,s*(u+.08*i/32),.003)for i in range(33)],.0028,'trim' if u==.56 else 'paint',5)
  for j in range(3 if gt else 2):
   basez=-1.3-j*.097
   patch(lambda a,b:cap(basez+.056*b-.07*a,s*(.18+.285*a),.005+.009*(1-b)),'carbon',7,2)
   strip([cap(basez-.07*k/8,s*(.18+.285*k/8),.016) for k in range(9)],.003,'brushed')
  for j in range(3 if gt else 1):
   basez=wheelbase[0]+.01+j*.063
   patch(lambda u,v:cap(basez+v*.032-u*.051,s*(.74+.19*u),.009),'trim',8,1)
  for ax in wheelbase:
   r=tireR+.039
   seg=[(-r,.116),(-r,tireR)]
   seg += [(r*sin(t),tireR+r*cos(t))for t in ((i/40-.5)*pi for i in range(1,40))]
   seg+=[(r,tireR),(r,.116)]
   rows=[]
   for dz,y in seg:
    z=ax+dz
    dx=max(.0,abs(dz)-.24)
    x=max(hw-.006,W(z)-.008)
    rows.append([(s*(x-.21),y,z),(s*x,y,z),(s*(x+.021),y+.006,z),(s*(x+.023),y+.018,z),(s*(x+.018),y+.031,z),(s*(x-.032),y+.047,z)])
   surface(rows,lambda i,j:'black' if j<1 else 'carbon' if gt and j==1 else 'paint')
   for k in range(4,40,6):
    dz,y=seg[k];z=ax+dz
    ell((s*(max(hw-.006,W(z)-.008)+.023),y+.023,z),(.005,.008,.008),'brushed',6)
   # Caliper fixed to the upright, independent of the spinning disc.
   xo=hw-.145+(.024 if ax>0 else 0)
   block((s*(xo+.077),tireR,ax+.188),(.048,.166,.067),'brake',.021)
   block((s*(xo+.102),tireR,ax+.188),(.005,.083,.012),'line',.004)
   # Inner wheelhouse
   lathe((s*(hw-.205),tireR,ax),[(0,.002),(0,tireR+.029)],'black','x')
  strip([sidepoint(s,z,.735,.005)for z in [(-.89+i*1.78/42)for i in range(43)]],.004,'trim')
  block((s*(hw-.035),.108,.01),(.16,.084,1.77),'carbon',.017)
  block((s*(hw+.041),.098,.02),(.022,.017,1.81),'accent' if gt else 'paint',.006)
  for z in [-.74,.55]:
   strip([sidepoint(s,z+.045*cos(t*pi),t,.001)for t in [i/17 for i in range(2,18)]],.0037,'black')
  block((s*(W(.407)+.003),.697,.416),(.014,.028,.144),'trim',.006)
  if gt:
   patch(lambda u,v:(s*(W(.38+u*.5)+.005),.284+.245*u+.244*u*v,.38+u*.5),'black',14,2)
   strip([(s*(W(.38+u*.5)+.018),.272+.246*u,.38+.5*u)for u in [i/15 for i in range(16)]],.016,'carbon')
   for u in [.73,.82,.91]:
    strip([(s*(W(u)+.018),.24,u),(s*(W(u)+.011),.5,u+.024)],.008,'carbon')
  for j in range(2 if gt else 1):
   patch(lambda u,v:(s*(W(-.857+u*1.28)+.007),.215+.083*j+v*.052+.046*u,-.857+u*1.28),'accent' if j==0 else 'line',32,1)
 # Roof, A pillars, quarter glass and B pillars. The front screen and backlight are compound-curved.
 zf=-1.08 if gt else -.876
 zr=1.43 if gt else 1.57
 crest=-.395 if gt else -.19
 back=.242 if gt else .645
 if edition=="r01":zf,crest,back,zr=-1.03,-.295,.445,1.695
 if edition=="r02":zf,crest,back,zr=-.85,-.245,1.022,1.751
 if edition=="r03":zf,crest,back,zr=-1.214,-.468,.28,1.50
 sidebase=.76 if gt else .795
 def cabin(z,s):
  v=interp([(zf,0),(zf+.11,.16),(crest-.09,.95),(crest+.07,1),((crest+back)*.5,1.017),(back,1),(back+.18,.91),(zr-.18,.17),(zr,0)],z)
  v=max(0,v)
  base=H(z)-.008
  yy=base+(roof-base)*v
  highx=(sidebase-.185*v if gt else sidebase-.165*v)
  return (s*W(z)*sidebase,base,s*W(z)*highx,yy)
 for s in [-1,1]:
  def gl(z,t,eps=0):
   x,y,u,v=cabin(z,s)
   return (x*(1-t)+u*t+s*eps,y*(1-t)+v*t,z)
  def roofpt(z,t,eps=0):
   x,y,u,v=cabin(z,s)
   return (u*t,v+.047*(1-t*t)-.017*t**5+eps,z)
  for start,end,ma in [(zf,crest,'glass'),(crest,back,'paint' if not boss else 'carbon'),(back,zr,'glass')]:
   patch(lambda t,u:roofpt(start+t*(end-start),u),ma,24,9)
  patch(lambda t,u:gl(zf+t*(zr-zf),u),'glass',72,6)
  strip([gl(zf+i*(zr-zf)/62,.0,.006)for i in range(63)],.018,'trim')
  strip([gl(zf+i*(zr-zf)/62,1,.002)for i in range(63)],.028,'paint')
  for z,wid2 in [(crest+.34,.023),(back+.019,.036)]:
   strip([gl(z-.083*t,t,.007)for t in [0,.3,.7,1]],wid2,'carbon')
  patch(lambda t,u:gl((back-.05+.10*u)+(zr-back+.05-.10*u)*t,.02+u*.95,.012),'paint',24,5)
  for z in [zf+.074,crest+.006,back-.006,zr-.05]:
   strip([roofpt(z,i/16,.003) for i in range(17)],.011,'trim')
  # Mirrors, mount, carbon casing and glass.
  strip([(s*.724,.838,-.583),(s*.933,.937,-.59),(s*1.01,.943,-.59)],.026,'trim')
  ell((s*1.02,.964,-.558),(.136,.067,.092),'carbon' if gt else 'paint')
  ell((s*1.023,.969,-.497),(.107,.045,.036),'mirror')
  if gt:
   for start,end in [(nose+.045,zf+.016),(crest+.02,back-.02),(zr-.02,tail-.025)]:
    def bands(t,b):
     z=start+(end-start)*t
     u=s*(.095+.078*b)
     return roofpt(z,u/.59,.007) if start>=crest and end<=back else cap(z,u,.007)
    patch(bands,'accent',30,2)
   # engine cooling stacks on rear deck
   for j in range(6):
    z=1.53+j*.089
    patch(lambda t,b:cap(z+.054*b,s*(.248+.384*t),.014+.018*b),'carbon',10,2)
 if gt:ell((0,roof+.03,-.031),(.2,.079,.29),'carbon',18)
 # Floor and inner wheel backs
 block((0,.115,0),(1.50,.083,4.20),'black',.02)
 # Front and rear fascia bow across the width. These are skinned surfaces with inset lamp beds.
 for side,z in [(-1,nose),(1,tail)]:
  def facept(t,y,th=0):
   curve=.042*(1-t*t)+.021*exp(-((y-.379)/.073)**2)-.031*exp(-((y-.145)/.087)**2)
   return (t*W(z),y,z+side*(curve+th-.046*(1-smooth((y-.1)/.28))))
  patch(lambda a,b:facept(a*2-1,.101+(top(z,abs(a*2-1))-.101)*b),'paint',54,19)
  # Close the rolled deck and bonnet lips against the bowed fascia.
  patch(lambda u,v:(W(z)*(u*2-1),top(z,abs(u*2-1))+.009*sin(v*pi),z+side*(.044*(1-(u*2-1)**2))*v),'paint',48,5)
  for direction in [-1,1]:
   def bumper(u,v):
    zz=z-side*u*.224
    x=direction*(W(zz)-.006+.022*sin(v*pi))
    return (x,.115+(shoulder(zz)-.11)*v,zz)
   patch(bumper,'paint',15,6)
 # Front lights, intake, splitter and canards
 meshgrill(0,.262,nose-.076,.99,.221,-1,27,4)
 block((0,.093,nose-.065),(1.86,.055,.203),'carbon',.02)
 for s in [-1,1]:
  meshgrill(s*.685,.247,nose-.044,.292,.165,-1,9)
  if gt:
   for j in range(2):
    strip([(s*.878,.166+j*.114,nose+.30),(s*1.08,.193+j*.114,nose+.28),(s*.861,.238+j*.114,nose-.085)],.013,'carbon')
  def head(t,b):
   z=nose+.046+t*(.41 if gt else .234)+b*(.24 if gt else .07)
   u=.52+t*.355+b*(.052 if gt else .108)
   return cap(z,s*u,.014)
  if gt:
   patch(head,'black',12,4)
   for j in range(2):
    strip([(x,y+.009,z) for x,y,z in [head(i/20,.17+j*.34)for i in range(21)]],.011,'day',6)
   strip([(s*.545,.365,nose-.051),(s*.73,.369,nose-.037),(s*.784,.403,nose-.028)],.014,'day')
  else:
   def lamp(u,v):
    return s*(.349+.498*u),.406+.012*u+.126*u**6+v*(.091+.028*u),nose-.079+.061*u**1.6+.17*u**7+.039*v
   patch(lamp,'black',22,4)
   strip([lamp(i/22,0) for i in range(23)],.009,'day',8)
   strip([lamp(i/22,.94) for i in range(23)],.009,'carbon',6)
   for a in [.18,.45,.69]:
    x,y,z=lamp(a,.47)
    lathe((x,y,z-.006),[(0,.038),(-.016,.035),(-.019,.003)],'glass',n=18)
    arc((x,y,z-.027),.028,.004,'mirror',n=18)
    block((x,y+.004,z-.032),(.039,.009,.009),'day',.003)
   strip([lamp(i/22,.46) for i in range(18,23)],.012,'signal')
  strip([(s*.69,.095,nose-.169),(s*.946,.096,nose-.153),(s*1.012,.11,nose+.33)],.011,'accent' if gt else 'paint')
 # Tail panel, lamps, tag and racing diffuser
 y=.59 if gt else .61
 patch(lambda t,b:((2*t-1)*W(tail)*.99,y-.136+b*.286-.025*(2*t-1)**2,tail+.055-.041*(2*t-1)**2),'black',48,6)
 block((0,.423,tail+.051),(.485,.185,.047),'trim',.018)
 block((0,.425,tail+.078),(.44,.147,.018),'carbon',.008)
 for s in [-1,1]:
  if edition=="r01":
   for j in range(2):
    strip([(s*.036,.608+j*.043,tail+.073),(s*.633,.61+j*.043,tail+.075),(s*.836,.66+j*.045,tail+.044)],.014,'led',8)
   for j in range(5):
    block((s*(.38+j*.081),.535,tail+.066),(.047,.024,.018),'signal',.004)
  elif edition=="r02":
   for j in range(3):
    x=s*(.496+j*.132)
    block((x,.620,tail+.078),(.117,.207,.041),'brake',.017)
    strip([(x,.518,tail+.105),(x,.69,tail+.105),(x+s*.046,.711,tail+.098)],.016,'led',8)
  elif not gt:
   # A pair of recessed circular tail lamps per side.
   for j in range(2):
    r=.082 if not j else .097
    x=s*(.432+j*.265)
    pos=(x,.613,tail+.082-.01*j)
    lathe(pos,[(-.034,r+.018),(-.004,r+.015),(.004,r),(.006,.002)],'trim')
    lathe(pos,[(.007,r*.92),(.012,.002)],'brake')
    for scale in [.71,.87]:
     arc((x,.613,pos[2]+.022),r*scale,.007,'led',n=40)
    lathe(pos,[(.014,r*.41),(.016,.002)],'black')
    arc((x,.613,pos[2]+.017),r*.27,.0038,'signal',n=20)
  else:
   def light(t,b):
    return (s*(.072+t*.85),.568+.042*t+.075*t**5+b,tail+.074-.09*t**5)
   for j in range(2):strip([light(i/25,.041*j) for i in range(26)],.013,'led',8)
   for j in range(6):
    strip([light(.54+j*.073,-.03),light(.495+j*.073,-.092)],.011,'led')
   meshgrill(s*.597,.361,tail+.045,.597,.106,1,18,2)
  if not gt:
   meshgrill(s*.418,.34,tail+.059,.268,.065,1,12,1)
  # Side reflectors and rear wheel extraction vents.
  block((s*.727,.291,tail+.037),(.215,.022,.02),'led')
  if gt:
   for j in range(4):
    strip([(s*W(1.93+j*.06),.224,1.93+j*.06),(s*(W(1.99+j*.06)+.008),.394,1.99+j*.06)],.014,'trim')
  # Rolled tips and burnt inner metal.
  for j in range(2 if gt else 1):
   x=s*((.366 if gt else .608)+.122*j)
   pipe=(x,.229,tail+.086)
   r=.054 if gt else .078
   lathe(pipe,[(-.153,r),(.01,r),(.03,r*.986),(.045,r*.92),(.045,r*.79)],'brushed',n=28)
   lathe(pipe,[(.045,r*.8),(.023,r*.77),(-.08,r*.75),(-.08,.002)],'black',n=28)
   arc((x,.229,pipe[2]+.045),r*.862,.005,'mirror',n=30)
  # sculpted diffuser vanes
  for j in range(5 if gt else 3):
   x=s*(.104+j*(.192 if gt else .321))
   patch(lambda u,b:(x*(1+.064*u),.055+.06*u+b*(.105+.04*u),tail-.353+u*.447),'carbon',5,2)
   strip([(x,.108,tail-.24),(x*1.06,.094,tail+.106),(x*1.06,.205,tail+.101)],.009,'carbon')
 # Concave diffuser apron. Its upper edge dips in the middle for the tag.
 def apron(t,v):
  x=(2*t-1)*.847
  high=.304+.128*(abs(x)/.847)**1.7
  return (x,.105+(high-.105)*v,tail+.096-.096*abs(x)**5-.022*v+.012*sin(v*pi))
 patch(apron,'carbon',55,7)
 strip([apron(j/54,.99) for j in range(55)],.012,'trim')
 strip([apron(j/54,.18) for j in range(55)],.009,'accent')
 for s in [-1,1]:
  for j in range(3):
   x=.696+.044*j
   strip([(s*x,.229,tail+.075),(s*(x+.04),.34,tail+.054)],.009,'brushed')
  strip([(s*.05,.751,tail+.048),(s*.57,.746,tail+.044),(s*.835,.701,tail+.008),(s*.919,.67,tail-.081)],.007,'carbon')
  patch(lambda t,v:sidepoint(s,1.908+.282*t,.28+v*.28+.08*t,.007),'carbon',10,6)
 block((0,.124,tail-.082),(1.787,.082,.32),'carbon',.026)
 block((0,.164,tail+.061),(.235,.057,.036),'led' if gt else 'trim')
 arc((-.77,.234,tail+.109),.044,.012,'tow','z',n=18)
 for s in [-1,1]:
  # Wrapped end cap for the brake lighting.
  strip([(s*.84,.619,tail+.012),(s*(W(tail-.11)+.002),.63,tail-.11),(s*W(tail-.33),.676,tail-.33)],.016 if gt else .012,'led')
 if edition=="r03":
  # Twin vertical aero fences and paired exhaust surrounds.
  for s in [-1,1]:
   fin=[(.54,1.13),(1.42,1.01),(1.85,1.21),(1.94,1.22),(1.85,.789),(.72,.791)]
   surface([[(s*x,y,z) for z,y in fin]for x in [.332,.352]],'carbon',True,True)
   strip([(s*.347,1.138,.542),(s*.347,1.022,1.425),(s*.347,1.22,1.85)],.012,'accent')
   for k in range(3):
    block((s*.82,.181+.05*k,2.16),(.294,.027,.38),'carbon',.007,-.15)
 if gt:
  if boss:
   # Dorsal stabiliser and roof inlet only on the X-00.
   profile=[(.19,1.184),(.49,1.174),(1.72,1.079),(1.82,.804),(.38,1.058)]
   surface([[(x,y,z) for z,y in profile]for x in [-.017,.017]],'carbon',True,True)
   strip([(0,1.194,.19),(0,1.187,.49),(0,1.09,1.70)],.009,'accent')
   for s in [-1,1]:
    strip([(s*.66,.82,1.55),(s*.684,.834,1.84),(s*.761,.80,2.11)],.017,'accent')
    for t in range(4):
     z=1.9+t*.067
     strip([(s*W(z),.47,z-.035),(s*(W(z)+.025),.563,z)],.014,'carbon')
  for s in [-1,1]:
   # curved swan neck brackets
   pts=[(s*.524,.808,1.84),(s*.527,.979,1.699),(s*.492,1.222,1.677),(s*.462,1.285,1.745),(s*.462,1.273,1.962),(s*.462,1.202,1.996)]
   surface([[(x-.018,y,z-.033),(x+.018,y,z-.033),(x+.018,y,z+.046),(x-.018,y,z+.046)]for x,y,z in pts],'carbon',True,True)
   plate=[(1.767,1.18),(1.878,1.282),(2.273,1.329),(2.241,1.084),(1.834,1.034)]
   surface([[(s*x,y,z)for z,y in plate]for x in [1.054,1.073]],'carbon',True,True)
   strip([(s*1.077,1.276,1.88),(s*1.077,1.312,2.227),(s*1.077,1.119,2.22)],.009,'accent')
   for k in range(3):
    strip([(s*1.078,1.117,1.911+k*.059),(s*1.078,1.225,2.002+k*.059)],.014,'accent')
  for z,h,l in [(1.84,1.175,.32),(2.145,1.216,.104)]:
   surface([[(u,h+.039*abs(u)**3+v+.069*t*t,z+t*l) for t,v in [(0,0),(.05,.015),(.43,.026),(1,.012),(1,-.009),(.41,-.022),(.07,-.011)]]for u in [-1.059+i*2.118/30 for i in range(31)]],'carbon',True,True)
  strip([(u,1.295+.039*abs(u)**3,2.248)for u in [-1.06+i*.106 for i in range(21)]],.008,'accent')
 elif edition=="r01":
  surface([[(u,.86+.042*u*u+dy,z) for z,dy in [(1.885,.001),(2.12,.031),(2.247,.095),(2.264,.114),(2.307,.095),(2.24,-.018),(2.015,-.027)]] for u in [-.886+j*.0443 for j in range(41)]],'paint',True,True)
  strip([(u,.977+.042*u*u,2.28) for u in [-.88+j*.088 for j in range(21)]],.012,'carbon')
  for side in [-1,1]:
   for j in range(5):
    z=.64+j*.175
    strip([(side*.61,roofpt(z,.7)[1]+.012,z),(side*.043,roofpt(z,0)[1]+.009,z)],.016,'trim')
 elif edition=="r02":
  # Raised all-weather hatch with roof scoop, bridge spoiler and auxiliary lamps.
  ell((0,roof+.043,.31),(.251,.08,.285),'accent',24)
  block((0,roof+.051,.07),(.361,.051,.065),'black')
  for s in [-1,1]:
   profile=[(1.746,.843),(1.823,.884),(1.939,1.167),(2.06,1.262),(1.896,1.277),(1.834,1.231)]
   surface([[(s*x,y,z)for z,y in profile]for x in [.685,.718]],'carbon',True,True)
   strip([(s*.722,.9,1.818),(s*.722,1.165,1.935),(s*.722,1.26,2.06)],.012,'accent')
   for j in range(2):
    x=s*(.158+.235*j)
    lathe((x,.52,nose-.08),[(-.06,.109),(.06,.112),(.08,.092)],'trim',n=26)
    lathe((x,.52,nose-.08),[(-.065,.089),(-.07,.005)],'day',n=22)
   for z in [-.884,1.79]:
    block((s*.89,.204,z),(.238,.288,.032),'accent',.005)
  surface([[(x,1.248+.075*x*x+h,1.92+z-.076*x*x)for z,h in [(-.144,.0),(-.082,.042),(.004,.055),(.21,.079),(.21,.061),(.12,.012),(-.09,-.016)]] for x in [-.863+j*1.726/32 for j in range(33)]],'carbon',True,True)
  strip([(x,1.327+.075*x*x,2.13-.076*x*x)for x in [-.863+j*1.726/32 for j in range(33)]],.011,'accent')
  block((0,1.26,2.099),(.45,.025,.029),'led')
 else:
  # Low-profile curved deck spoiler with integral feet.
  for x in [-.809,.809]:
   block((x,.907,2.051),(.067,.18,.173),'paint',.031,-.2)
  surface([[(x,.949+.033*x*x+dy,2.026+z-.109*x*x)for z,dy in [(-.102,0),(-.08,.026),(.013,.044),(.11,.07),(.12,.026),(.01,.009),(-.071,-.008)]]for x in [-.925+i*1.85/28 for i in range(29)]],'paint',True,True)
  strip([(x,1.009+.033*x*x,2.146-.109*x*x)for x in [-.9+i*.09 for i in range(21)]],.008,'carbon')
  block((0,.956,2.117),(.37,.017,.02),'led')
 done()
 for s in [-1,1]:
  for j,ax in enumerate(wheelbase):
   radius=tireR
   offset=hw-.145+(.024 if j else 0)
   pos=(s*offset,tireR,ax)
   addmesh(('Front' if not j else 'Rear')+('R' if s==1 else 'L'),pos)
   def ring(prof,ma,n=40):lathe(pos,[(s*w,r)for w,r in prof],ma,'x',n)
   ring([(-.14,.199),(-.14,radius-.042),(-.123,radius-.009),(-.10,radius),(.101,radius),(.123,radius-.009),(.142,radius-.036),(.145,radius-.072),(.139,.266),(.111,.265)],'tire',48)
   for groove in [-.07,-.024,.024,.07]:
    ring([(groove-.007,radius+.0005),(groove+.007,radius+.0005)],'black',48)
   for r in [radius-.018,radius-.056]:
    arc((s*(offset+.139),tireR,ax),r,.0026,'carbon','x',n=44)
   ring([(.041,.239),(.12,.252),(.145,.267),(.145,.278),(.131,.28),(.116,.271)],'mirror')
   ring([(.02,.007),(.021,.242),(.044,.245),(.063,.234),(.063,.01)],'disc')
   ring([(.069,.191),(.069,.206)],'brushed')
   if gt:
    for j2 in range(4):
     arc((s*(offset+.144),tireR,ax),radius-.049,.007,'accent','x',j2*pi/2,j2*pi/2+.54,10)
   for k in range(24):
    t=k*pi/12
    for r in [.183,.214]:
     lathe((s*(offset+.065),tireR+r*cos(t),ax+r*sin(t)),[(0,.0053),(s*.002,.001)],'black','x',6)
   ring([(.09,.018),(.126,.088),(.146,.078),(.154,.049),(.157,.002)],'rim')
   ring([(.151,.047),(.166,.044),(.17,.011)],'carbon')
   for i in range(10 if gt else 6):
    a=i*2*pi/(10 if gt else 6)
    for branch in ([-1,1] if gt else [0]):
     rows=[]
     for r,w,lean,dx in [(.067,.024,0,.131),(.129,.019,.028,.125),(.221,.015,.062,.112),(.266,.023,.078,.131)]:
      t=a+lean+branch*.134*(r-.069)*5
      if gt:w*=.53
      rows.append([(s*(offset+dx+o),tireR+r*cos(t)-v*sin(t),ax+r*sin(t)+v*cos(t)) for v,o in [(-w,-.013),(-w,.006),(-w*.70,.014),(w*.73,.014),(w,.007),(w,-.013)]])
     surface(rows,'rim',True,True)
   for i in range(5):
    a=i*2*pi/5
    lathe((s*(offset+.151),tireR+.059*cos(a),ax+.059*sin(a)),[(0,.011),(.008*s,.011),(.012*s,.003)],'mirror','x',6)
   done()
 bpy.ops.export_scene.gltf(filepath=str(OUT/(edition+'.glb' if edition else 'apex.glb' if boss else 'gt.glb' if gt else 'street.glb')),export_format='GLB',export_yup=True,export_animations=False,export_cameras=False,export_lights=False,export_materials='EXPORT',export_texcoords=False,export_normals=True,export_tangents=False)
 # Reduced track models use the same wheel pivots and silhouettes.
 if not boss:
  for ob in [n for n in bpy.context.scene.objects if n.type=='MESH']:
   bpy.context.view_layer.objects.active=ob
   ob.select_set(True)
   mod=ob.modifiers.new("Race density",'DECIMATE')
   mod.ratio=.38 if ob.name=='Coachwork' else .195
   bpy.ops.object.modifier_apply(modifier=mod.name)
   groups=({'accent':'accent','line':'accent','led':'led','day':'day','glass':'glass','paint':'paint','mirror':'brushed','signal':'led','brake':'led','brushed':'brushed'} if ob.name=='Coachwork' else {'rim':'rim','mirror':'rim','brake':'brake','tire':'tire'})
   for j,ma in enumerate(list(ob.data.materials)):
    ob.data.materials[j]=mats[groups.get(ma.name,'carbon')]
  bpy.ops.export_scene.gltf(filepath=str(OUT/(edition+'_run.glb' if edition else 'gt_run.glb' if gt else 'street_run.glb')),export_format='GLB',export_yup=True,export_animations=False,export_cameras=False,export_lights=False,export_materials='EXPORT',export_texcoords=False,export_normals=True,export_tangents=False)
if os.environ.get("NIGHTLINE_TOUR_ONLY")!="1":
 for gt,boss in [(False,False),(True,False),(True,True)]:body(gt,boss)
for edition in ["r01","r02","r03"]:body(edition=="r03",False,edition)

