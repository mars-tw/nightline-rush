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
const Y=Vector3.UP
const STEEL=Color("5e7085")
const WHITE=Color.WHITE

func setup(root,track,settings,compact):
	kind=int(track)
	quality=!compact
	forested=kind in [1,4,7,8,10]
	var land="ridge" if forested else ("coast" if kind in [2,5,9] else "dock")
	var plan=settings[land]
	params=Vector3(plan.horizon,plan.yaw,plan.azimuthSpan)
	mist=Color("8095b1") if forested else (Color("8a7384") if land=="coast" else Color("66556a"))
	panorama=load("res://art/terrain/"+land+".png")
	materials=load("res://art/terrain/surfaces.png")
	ground_mat.shader=TERRAIN
	ground_mat.set_shader_parameter("atlas",materials)
	ground_mat.set_shader_parameter("skyline",panorama)
	ground_mat.set_shader_parameter("sky_params",params)
	ground_mat.set_shader_parameter("haze",mist)
	if forested||land=="coast":
		uv=settings.fir.uv
		leaf_mat.shader=CANOPY
		leaf_mat.set_shader_parameter("trees",load("res://art/terrain/fir.png"))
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
	layer.set_shader_parameter("projection",params)
	layer.set_shader_parameter("haze",mist)
	sky.mesh=cylinder;sky.material_override=layer
	sky.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sky)

func begin():
	panels=0;branches=0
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
	if panels:branch_node(surface,ground_mat,parent)
	if branches:branch_node(forest,leaf_mat,parent)

func tree(base,across,along,height,slot,brightness=1.):
	var region=uv[slot]
	var w=height*(region[1]-region[0])
	var top=base+Y*height
	var tint=Color(.80,.92,1.)*brightness
	# Two planes cross in 3D, rooted at the same trunk, so side views retain depth.
	for x in [across,along]:
		var extent=x*w
		quad(forest,base-extent,base+extent,top+extent,top-extent,Vector2(region[0],.997),Vector2(region[1],.001),Vector2.ZERO,tint)
		branches+=1

func rockpoint(base,r,d,s,j):
	var h=j*.17
	var dz=cos(d*.076+sin(j*.8))*.9+.76*sin(d*.18+j*.43)+.32*cos(1.4*j+d*.44)
	var width=9.7+5.2*h+dz*(.82+.35*h)
	var top=9.5+4.6*sin(d*.038)+3.3*cos(d*.077)
	return base+r*s*width+Y*(h*top-.5+sin(j*1.88+d*.11)*.42)

func cliff(d,s,a,b,r,t,forward,random):
	for j in 6:
		slab(rockpoint(a,r,d,s,j),rockpoint(b,t,d+4,s,j),rockpoint(b,t,d+4,s,j+1),rockpoint(a,r,d,s,j+1),d,j*2,4,2,0)
	if d%8==0:tree(rockpoint(a,r,d,s,6)-Y*1.7,r,forward,random.randf_range(4.,8.),2,.6)
	if d%12==0:tree(a+r*s*9.6-Y*.68,r,forward,random.randf_range(2.,5.),2,.58)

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

func city(d,s,a,r,f,random):
	if d%24!=0:return
	var w=random.randf_range(12.5,21.)
	var h=random.randf_range(14.,52.)
	var p=a+r*s*random.randf_range(26.,42.)-Y*9.-f*9.
	var x=r*s*w
	var z=f*19.
	var id=random.randf()*100
	for seg in [[p,p+x],[p,p+z],[p+z,p+x+z],[p+x,p+x+z]]:
		slab(seg[0],seg[1],seg[1]+Y*h,seg[0]+Y*h,0,0,w,h,5,WHITE,id)
		beam(seg[0]+Y*h,seg[1]+Y*h,.15,STEEL)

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
	if forested:mountain(d,s,a,b,r,t,f,random)
	elif kind in [2,5,9]:
		if s<0:cliff(d,s,a,b,r,t,f,random)
		else:ocean(s,a,b,r,t)
	elif kind==11:port(hwy,d,s,a,b,r,t,f,random)
	else:city(d,s,a,r,f,random)
