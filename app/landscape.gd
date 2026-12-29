extends RefCounted
# One mesh per visible scenery type per streamed section. All geometry is in track metres.
const TERRAIN=preload("res://verge.gdshader")
const CANOPY=preload("res://canopy.gdshader")
const HORIZON=preload("res://horizon.gdshader")
var surface:SurfaceTool
var forest:SurfaceTool
var panels=0
var branches=0
var kind=0
var ground_mat=ShaderMaterial.new()
var leaf_mat=ShaderMaterial.new()
var panorama:Texture2D
var materials:Texture2D
var params:Vector3
var mist:Color
var forested=false
var quality=true
var uv=[]
var sky:MeshInstance3D
var street
var local_sights=preload("res://landmarks35.gd").new()
const Y=Vector3.UP
const STEEL=Color("5e7085")
const WHITE=Color.WHITE

# 同一套圖集，前排、後排分開安排。南港只在岸側設貨棧，大阪的外梯店面朝向港池。
const BLOCKS={
	3:{"left":[0,1,0,2,1,2,0],"right":[2,1,1,0,2,0],"rear":[1,0,2],"haze":"846576","setback":12.6,"edge":18.2},
	6:{"left":[4,3,3,5,4,5],"right":[5,4,3,5],"rear":[5,3,5,4],"haze":"465e75","setback":14.2,"edge":21.4,"viaduct":true,"harbour":true},
	11:{"left":[4,4,3,5,4],"right":[5,4,4,3],"rear":[4,5],"haze":"694d60","setback":14.8,"edge":20.5,"harbour":true},
	17:{"left":[6,7,8],"right":[7,6,6,8,7,8,6],"rear":[8,7,7,8],"haze":"492952","setback":12.9,"edge":17.8}
}
func district():
	var town=JSON.parse_string(FileAccess.get_file_as_string("res://data/quarters29.json"))
	town.merge(BLOCKS[kind])
	town.near=town.setback-.3
	town.low=["q4"]
	town.signs=[]
	town.pave=[2800.,2530.,80.,100.]
	for key in ["left","right","rear"]:
		town[key]=town[key].map(func(n):return "q"+str(n))
	return town

func setup(root,track,settings,compact):
	kind=int(track)
	quality=!compact
	forested=kind in [1,4,7,8,10,13,16]
	var land="ridge" if forested||kind==3 else ("coast" if kind in [2,5,9,12,15] else "dock")
	var plan=settings[land]
	params=Vector3(plan.horizon,plan.yaw,plan.azimuthSpan)
	mist=Color("8095b1") if forested else (Color("8a7384") if land=="coast" else Color("66556a"))
	if kind in [12,13,14]:
		mist=[Color("e7a489"),Color("80a8a5"),Color("60437e")][kind-12]
	if kind>=15:mist=[Color("214268"),Color("526681"),Color("462949")][kind-15]
	if kind in [7,10]:mist=Color("7492ae")
	if kind==4:mist=Color("537777")
	if kind==9:mist=Color("99657a")
	panorama=load("res://art/terrain/"+land+".png")
	var towns=JSON.parse_string(FileAccess.get_file_as_string("res://data/street24.json"))
	if towns.has(str(kind)):
		var town=towns[str(kind)]
		street=load("res://street24/street24.gd").new().setup(town.city,town)
		panorama=load("res://street24/"+town.city+"_sky.png")
		params=Vector3(town.sky[0],town.sky[1],town.sky[2]);mist=Color(town.haze)
	elif BLOCKS.has(kind):
		var town=district()
		street=load("res://street24/street24.gd").new().setup("quarters29",town)
		mist=Color(town.haze)
	local_sights.setup(kind,mist)
	materials=load("res://art/terrain/surfaces.png")
	ground_mat.shader=TERRAIN
	ground_mat.set_shader_parameter("atlas",materials)
	ground_mat.set_shader_parameter("skyline",panorama)
	ground_mat.set_shader_parameter("sky_params",params)
	ground_mat.set_shader_parameter("haze",mist)
	ground_mat.set_shader_parameter("snow_level",1. if kind in [7,10] else 0.)
	ground_mat.set_shader_parameter("salt",1. if kind in [2,5,9,16] else 0.)
	if forested||land=="coast":
		uv=settings.fir.uv
		leaf_mat.shader=CANOPY
		leaf_mat.set_shader_parameter("trees",load("res://art/terrain/fir.png"))
		if forested||kind in [2,5,9]:
			leaf_mat.set_shader_parameter("detail",load("res://art/terrain/undergrowth29.png"))
		leaf_mat.set_shader_parameter("tundra",1. if kind in [7,10] else 0.)
		leaf_mat.set_shader_parameter("haze",mist)
	sky=MeshInstance3D.new()
	var cylinder=CylinderMesh.new()
	cylinder.height=1260.
	cylinder.top_radius=490.
	cylinder.bottom_radius=490.
	cylinder.cap_top=false
	cylinder.cap_bottom=false
	cylinder.radial_segments=80
	var layer=ShaderMaterial.new()
	layer.shader=HORIZON
	layer.set_shader_parameter("skyline",panorama)
	layer.set_shader_parameter("district",float(kind))
	if forested||kind in [2,3,5,9]:
		layer.set_shader_parameter("clouds",load("res://art/terrain/skies29.png"))
		layer.set_shader_parameter("band29",0. if kind==3 else (1. if kind in [7,10] else (3. if kind in [2,5,9] else 2.)))
	layer.set_shader_parameter("projection",params)
	layer.set_shader_parameter("haze",mist)
	sky.mesh=cylinder;sky.material_override=layer
	sky.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sky)

func begin():
	panels=0;branches=0
	local_sights.begin()
	surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	forest=SurfaceTool.new()
	forest.begin(Mesh.PRIMITIVE_TRIANGLES)

func quad(builder,a,b,c,d,t,t2,tag,tint=WHITE):
	builder.set_uv2(tag)
	builder.set_color(tint)
	builder.set_uv(t);builder.add_vertex(a)
	builder.set_uv(Vector2(t2.x,t.y));builder.add_vertex(b)
	builder.set_uv(t2);builder.add_vertex(c)
	builder.add_vertex(c)
	builder.set_uv(Vector2(t.x,t2.y));builder.add_vertex(d)
	builder.set_uv(t);builder.add_vertex(a)

func slab(a,b,c,d,x,y,w,h,material,paint=WHITE,span=0.):
	quad(surface,a,b,c,d,Vector2(x,y),Vector2(x+w,y+h),Vector2(material,span),paint)
	panels+=1

func branch_node(mesh,mat,parent):
	var item=MeshInstance3D.new()
	item.mesh=mesh.commit()
	item.material_override=mat
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.visibility_range_end=258. if quality else 166.
	item.visibility_range_end_margin=14.
	parent.add_child(item)

func finish(parent):
	local_sights.finish(parent)
	if panels:branch_node(surface,ground_mat,parent)
	if branches:branch_node(forest,leaf_mat,parent)

func tree(base,across,along,height,slot,brightness=1.,far_layer=false):
	var region=uv[slot]
	var w=height*(region[1]-region[0])
	var top=base+Y*height
	var tint=Color(.80,.92,1.)*brightness
	# Two planes cross in 3D, rooted at the same trunk, so side views retain depth.
	for x in ([across] if far_layer else [across,along]):
		var extent=x*w
		quad(forest,base-extent,base+extent,top+extent,top-extent,Vector2(region[0],.997),Vector2(region[1],.001),Vector2(0.,1. if far_layer else 0.),tint)
		branches+=1

# 近景岩叢和林蔭同批送出，UV2 區分圖集。兩片繞同一株根部交叉，山坡上不會露出底邊。
const CLUSTERS=[
	Vector4(.006,.004,.488,.481),Vector4(.508,.012,.994,.492),
	Vector4(.004,.512,.453,.98),Vector4(.49,.515,.995,.976)
]
func outcrop(p,r,f,s,h,index,phase):
	var u=CLUSTERS[index]
	var left=u.x if phase%2==0 else u.z
	var right=u.z if phase%2==0 else u.x
	for edge in [r+s*f*.39,f-s*r*.39]:
		var w=edge*h*.49
		var top=p+Y*h
		quad(forest,p-w,p+w,top+w,top-w,Vector2(left,u.w),Vector2(right,u.y),Vector2(1.,0.),Color(.88,.96,1.))
		branches+=1
		if !quality:break

func rockpoint(base,r,d,s,j):
	var h=j*.17
	var dz=cos(d*.076+sin(j*.8))*.9+.76*sin(d*.18+j*.43)+.32*cos(1.4*j+d*.44)
	var width=maxf(8.46,9.8+5.2*h+dz*(.91+.41*h)+sin(d*.17+j*.7)*.43)
	var top=9.5+4.6*sin(d*.038)+3.3*cos(d*.077)
	return base+r*s*width+Y*(h*top-.5+sin(j*1.88+d*.11)*.42)

func cliff(d,s,a,b,r,t,forward,random):
	for j in 6:
		slab(rockpoint(a,r,d,s,j),rockpoint(b,t,d+4,s,j),rockpoint(b,t,d+4,s,j+1),rockpoint(a,r,d,s,j+1),d,j*2,4,2,0)
	if d%8==0:tree(rockpoint(a,r,d,s,6)-Y*1.7,r,forward,random.randf_range(4.,8.),2,.6)
	if d%12==0:tree(a+r*s*9.6-Y*.68,r,forward,random.randf_range(2.,5.),2,.58)
	if posmod(d,16)==4:
		var h=3.35+.68*sin(d*.38)
		outcrop(a+r*s*10.35-Y*.62,r,forward,s,h,3 if kind==13 else 1,floori(d/16.))
	if quality&&posmod(d,24)==12:
		outcrop(rockpoint(a,r,d,s,6)-Y*1.42,r,forward,s,5.6,0,floori(d/24.))

func mountain(d,s,a,b,r,t,forward,random):
	var snow=kind in [7,10]
	var h=1.+sin(d*.07)*.45
	var hn=1.+sin((d+4)*.07)*.45
	var start=a+s*r*7.47
	var end=b+s*t*7.47
	var foot=a+s*r*10.+Y*h
	var tip=b+s*t*10.+Y*hn
	var top=a+s*r*17.+Y*(h*2.+.6)
	var far=b+s*t*17.+Y*(hn*2.+.6)
	slab(start-Y*.22,end-Y*.22,tip,foot,d,0,4,1.1,1 if snow else 0)
	slab(foot,tip,far,top,d,1.1,4,5,1 if snow else 0)
	slab(top,far,far+s*t*17.-Y*12.,top+s*r*17.-Y*12.,d,6.,4,12.,1 if snow else 0)
	# 地面連續，水車、觀測站和冰川前方不可再長滿杉樹。
	if local_sights.opening(d,s):return
	# 先放低矮的坡面植物，留出遠山缺口。使用固定里程，避免改變原有樹列的亂數順序。
	if posmod(d+4*s,12)==0:
		var cluster=2 if snow else (3 if kind in [4,13,16] else 0)
		var height=(4.3 if snow else 3.72)+.74*sin(d*.19+s)
		outcrop(a+s*r*10.75+Y*(h-.63),r,forward,s,height,cluster,floori(d/12.))
	if quality&&d%8==0&&cos(d*.029+s)>.04:
		var rise=3.6*sin(d*.044+s*1.7)
		tree(a+s*r*(33.+3.*sin(d*.11))-Y*(7.-rise),r,forward,22.+4.4*cos(d*.14+s),0 if snow else 2,.75,true)
	if sin(d*.026+s*1.58)>.67:return
	for j in (2 if quality else 1):
		var ext=random.randf_range(10.7,16.3) if !j else random.randf_range(17.6,24.)
		var p=a+forward*random.randf_range(-1.,2.9)+r*s*ext
		p+=Y*(h*.55 if !j else -1.2)
		var height=random.randf_range(5.7,12.) if !j else random.randf_range(9.,16.)
		var idx=random.randi_range(0,1) if snow else 2
		tree(p,r,forward,height,idx,random.randf_range(.65,1.35))
	if d%12==0:tree(a+s*r*9.35,r,forward,2.4,1 if snow else 2)

func ocean(s,a,b,r,t):
	var p=Vector3(a.x,-9.,a.z)
	var q=Vector3(b.x,-9.,b.z)
	var x=Vector3(r.x,0.,r.z)*s
	var z=Vector3(t.x,0.,t.z)*s
	slab(p+x*6.,q+z*6.,q+z*140.,p+x*140.,0.,0.,1.,1.,4)

func beam(a,b,w,c):
	var dir=(b-a).normalized()
	var side=dir.cross(Y)
	if side.length_squared()<.01:side=Vector3.RIGHT
	side=side.normalized()*w
	var other=dir.cross(side)
	slab(a-side,b-side,b+side,a+side,0,0,1,1,6,c)
	slab(a-other,b-other,b+other,a+other,0,0,1,1,6,c.lightened(.09))

func port(hwy,d,s,a,b,r,t,f,random):
	var lot=floori(d/12.)
	var stack=posmod(lot+int(s)*3,11)
	if stack<6:
		var level=1+posmod(lot*3+s,3)
		if stack==1||stack==4:level=2
		for j in level:
			var base=j*2.62-.46
			var x=s*(13.3+.3*posmod(lot,4))
			var p=a+r*x+Y*base
			var q=b+t*x+Y*base
			var col=[Color("9f4937"),Color("496486"),Color("aa794d"),Color("4a757d"),Color("6f737b")][posmod(lot+j*s,5)]
			slab(p,q,q+Y*2.58,p+Y*2.58,posmod(d,12),0.,4.,2.58,3,col,12.)
			if d%12==0:
				var end=p+r*s*2.52
				slab(p,end,end+Y*2.58,p+Y*2.58,0.,0.,2.52,2.58,3,col.darkened(.23),2.52)
				for n in [0.18,.97,1.5,2.31]:
					var pipe=p+r*s*n-f*.043
					beam(pipe+Y*.1,pipe+Y*2.48,.031,STEEL)
	else:ocean(s,a,b,r,t)
	if d%120!=0:return
	var foot=a+r*s*22.-Y*2.
	var high=foot+Y*21.
	var metal=Color("993d2d")
	for offset in [-1.,1.]:
		var leg=foot+f*offset*4.
		beam(leg,high+f*offset,.54,metal)
		beam(leg+Y*12,high-f*offset,.16,metal)
	var left=high-r*s*11.
	var right=high+r*s*27.
	beam(left,right,.32,metal)
	beam(left+Y*1.95,right+Y*1.95,.19,metal)
	for j in 19:
		var x=left+r*s*j*2.
		beam(x+Y*(1.95 if j%2 else 0.),x+r*s*2.+Y*(0. if j%2 else 1.95),.095,metal)
	beam(high,high+Y*12.,.22,metal)
	for off in [-10,14,26]:
		beam(high+Y*12.,high+r*s*off+Y*2.,.055,STEEL)
		beam(high+r*s*off,high+r*s*off-Y*8.,.045,STEEL)
		var lamp=high+r*s*off-Y*.5
		hwy.plane(lamp-r*.29,lamp+r*.29,lamp+r*.29+Y*.3,lamp-r*.29+Y*.3,Color("ffdb9a"))

func stretch(hwy,d,s,a,b,r,t,f,tunnel,random):
	# Concrete K-rail, a folded steel W-beam, posts and retroreflective studs.
	var p=a+s*r*7.43
	var q=b+s*t*7.43
	slab(p-Y*.5,q-Y*.5,q+Y*.14,p+Y*.14,d,-.5,4.,.64,2)
	slab(p+Y*.14,q+Y*.14,q+t*s*.14+Y*.6,p+r*s*.14+Y*.6,d,.14,4.,.46,2)
	slab(p+r*s*.14+Y*.6,q+t*s*.14+Y*.6,q+t*s*.44+Y*.63,p+r*s*.44+Y*.63,d,.6,4.,.03,2)
	for j in 4:
		var x=.83+.076*j
		var lip=0.052 if j%2 else -.036
		var base=p+Y*x+r*s*lip
		var last=q+Y*x+t*s*lip
		slab(base,last,last+Y*.076-t*s*lip*2.,base+Y*.076-r*s*lip*2.,d,x,4.,.076,6,Color("90a3b2") if j%2 else STEEL)
	beam(p+Y*.53+r*s*.16,p+Y*1.13+r*s*.16,.075,STEEL)
	var tab=p+Y*1.015-r*s*.076
	hwy.plane(tab-f*.15,tab+f*.15,tab+f*.15+Y*.094,tab-f*.15+Y*.094,Color("ffe5b7") if s>0 else Color("ff7042"))
	if tunnel:return
	local_sights.stretch(hwy,d,s,a,r)
	var clear=local_sights.opening(d,s)
	if clear&&street:
		street.upto[s]=maxf(street.upto[s],d+6.)
		if local_sights.midway.opening(d,s):
			street.back[s]=maxf(street.back[s],d+6.)
			street.crane_at[s]=maxf(street.crane_at[s],d+6.)
		if street.info.get("viaduct",false):
			street.v_at=maxf(street.v_at,d+6.)
			street.cross_at=maxf(street.cross_at,d+42.)
	if kind==15:
		starport(hwy,d,s,a,b,r,t,f)
	elif kind==16:
		if s>0:
			mountain(d,s,a,b,r,t,f,random)
			if !clear:cedars(hwy,d,s,a,r,f)
		elif !clear:cliff(d,s,a,b,r,t,f,random)
		else:mountain(d,s,a,b,r,t,f,random)
		if d%16==0:
			var tip=a+r*s*7.94
			beam(tip,tip+Y*1.49,.072,STEEL)
			beam(tip+Y*1.14,tip+Y*1.50,.089,Color("ffbf48"))
	elif kind in [11,17]:
		if (s>0)==(kind==17):
			street.stretch(self,hwy,d,s,a,b,r,t)
			if kind==17&&!clear:midnight(hwy,d,s,a,b,r,t,f)
		elif clear:ocean(s,a,b,r,t)
		else:port(hwy,d,s,a,b,r,t,f,random)
	elif kind==12:viaduct(hwy,d,s,a,b,r,t,f)
	elif kind==13:
		mountain(d,s,a,b,r,t,f,random)
		if clear:return
		if posmod(d,300)<100:cliff(d,s,a,b,r,t,f,random)
		else:cedars(hwy,d,s,a,r,f)
	elif street:street.stretch(self,hwy,d,s,a,b,r,t)
	elif forested:mountain(d,s,a,b,r,t,f,random)
	elif kind in [2,5,9,12,15]:
		if s<0&&!clear:cliff(d,s,a,b,r,t,f,random)
		elif s<0:mountain(d,s,a,b,r,t,f,random)
		else:ocean(s,a,b,r,t)

# Cable-stayed bridge. Use the actual road anchors so the cables end at the parapet.
func viaduct(hwy,d,s,a,b,r,t,f):
	ocean(s,a,b,r,t)
	var x=a+r*s*8.48
	var v=b+t*s*8.48
	var white=Color("d3dae4")
	var lamp=Color("4deafa")
	beam(x+Y*1.42,v+Y*1.42,.064,white)
	beam(x,x+Y*1.48,.075,STEEL)
	hwy.plane(x+Y*1.35,v+Y*1.35,v+Y*1.43,x+Y*1.43,lamp)
	if posmod(d,144)!=24:return
	var head=a+r*s*8.99+Y*29.
	var crown=a+r*s*7.0+Y*31.
	var base=a+r*s*10.4-Y*11.
	for z in [-1.,1.]:
		beam(base+f*.83*z,head+f*.54*z,.58,white)
		beam(head+f*.54*z,crown+f*.54*z,.57,white)
		beam(x+f*z*.46+Y*2.2,head+f*z*.48,.08,lamp)
		for n in range(1,9):
			var run=d+z*n*8
			var anchor=hwy.loc(run,s*8.72,1.27)
			# Stay outside the driveable ribbon on tighter curvature.
			if absf(hwy.heading(run)-hwy.heading(d))>.32:break
			beam(head+Y*(n-8)*1.52+f*z*.7,anchor,.052,white)
			beam(anchor,anchor+Y*1.26,.117,STEEL)
	beam(head,crown,.66,white)
	if s>0:
		var far=crown-14.*r
		beam(crown,far,.66,white)
		beam(crown-Y*1.21,far-Y*1.21,.091,lamp)
		for j in 7:
			var p=crown-r*2.*j
			beam(p,p-r*2.-Y*1.18,.096,white)

func cedars(hwy,d,s,a,r,f):
	if d%8==0:
		var trunk=a+r*s*(10.82+sin(d*.048))-.7*Y
		var h=13.+4.*sin(d*.18+s)
		beam(trunk,trunk+Y*h,.28,Color("664334"))
		tree(trunk+Y*(h*.51),r,f,h*.88,2,.83)
		for k in 3:
			beam(trunk+Y*(h*.52+k),trunk-s*r*(1.+k*.4)+Y*(h*.65+k)+f*(k-1),.067,Color("725647"))
	if d%16==0:
		var p=a+r*s*8.31
		beam(p,p+Y*2.07,.06,Color("665440"))
		hwy.plane(p-r*.19+Y*1.46,p+r*.19+Y*1.46,p+r*.19+Y*2.01,p-r*.19+Y*2.01,Color("ffc253"))
		beam(p+Y*2.02-r*.28,p+Y*2.02+r*.28,.069,STEEL)

func midnight(hwy,d,s,a,b,r,t,f):
	var tint=Color("f44394") if s>0 else Color("35e0f2")
	var foot=a+s*r*9.64
	var last=b+s*t*9.64
	var ht=4.33+sin(d*.04)
	hwy.plane(foot+Y*.64,last+Y*.64,last+Y*.80,foot+Y*.80,tint)
	beam(foot,last,.19,STEEL)
	if d%24==0:
		var p=foot+Y*ht
		beam(foot,p+Y*4.5,.19,STEEL)
		beam(p,p+Y*3.75,.087,tint)
	if d%96==0:
		var tilt=foot+Y*8.74-r*s*3.2
		beam(foot,tilt,.32,Color("324265"))
		beam(tilt,tilt-s*r*6.45,.32,Color("404262"))
		var inner=tilt-Y*.39-r*s*.15
		beam(inner,inner-s*r*6.35,.102,tint)
		beam(foot-s*r*.6,inner,.10,tint)

# Stay cables converge at each pylon. Sample the curved deck at the actual cable foot.
func starport(hwy,d,s,a,b,r,t,f):
	ocean(s,a,b,r,t)
	var foot=a+r*s*8.62
	var tip=b+t*s*8.62
	var cyan=Color("39dcec") if s<0 else Color("ffa45f")
	var phase=posmod(d,144)
	beam(foot+Y*.77,tip+Y*.77,.063,cyan)
	if phase==0:
		var top=foot+Y*26.-s*r*4.7
		beam(foot-Y*3.2,top,.51,Color("687b8b"))
		beam(top,top+Y*1.76,.15,cyan)
		beam(foot+Y*9.,top,.16,cyan)
		if s==1:beam(top,hwy.loc(d,-3.92,26.),.35,STEEL)
	elif phase%12==0:
		var post=d-phase+(144 if phase>72 else 0)
		var high=hwy.loc(post,s*3.92,25.-.067*absf(post-d))
		beam(foot+Y*.46,high,.046,Color("a5bdd1"))
		beam(foot+Y*.58,foot+Y*1.46,.071,cyan)
