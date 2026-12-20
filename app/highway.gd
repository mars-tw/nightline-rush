extends RefCounted
const ROAD=preload("res://asphalt.gdshader")
var cfg:Dictionary
var positions=PackedVector3Array()
var rights=PackedVector3Array()
var lanes=PackedFloat32Array()
var headings=PackedFloat32Array()
var mat:ShaderMaterial
var sky:MeshInstance3D
var color:Color
var led:Color
var metro:float
var rng=RandomNumberGenerator.new()
var step=2.0
var offset=120.0
var root:Node3D
var section= -48
var stream_nodes=[]
var current_section:Node3D
var compact=false
var surface=SurfaceTool.new()
var signmat:StandardMaterial3D
const LIGHT=Color("fff1cf")
const WHITE=Color("d7efff")
const INK=Color("101524")
const FONT=preload("res://art/Speed.ttf")
const SKY=preload("res://art/harbor.png")

func init(data):
	cfg=data
	rng.seed=int(cfg.seed)
	color=[Color("38edee"),Color("ff537c"),Color("ffc244"),Color("fb7945"),Color("a9f451"),Color("86d9ff"),Color("bfa5ff"),Color("51ffd0"),Color("ffb936"),Color("35edd8"),Color("a5bcff"),Color("ff9258")][int(cfg.track)]
	led=Color("ff5337") if int(cfg.track)%3!=1 else Color("44edfd")
	metro=555.0 if int(cfg.track) in [0,2,3,6] else 180.0
	var p=Vector3(0,0,offset)
	for k in range(0,int(ceil((cfg.length+offset+530)/step))+1):
		var d=k*step-offset
		var yaw=0.0
		var curvature=0.0
		for seg in cfg.bends:
			if d<seg[0]:break
			var t=clampf((d-seg[0])/seg[1],0,1)
			yaw=seg[2]+seg[3]*(.5-.5*cos(t*PI))
			curvature=seg[3]*PI*.5/seg[1]*sin(t*PI)
		var bank=clampf(curvature*6.8,-.107,.107)
		var y=2.85*sin(d/85.0+cfg.phase)+1.64*sin(d/49.0)-.78*cos(d/25.0)
		if int(cfg.track) in [1,4,7,8,10]:y*=1.69
		if int(cfg.track)==9:y+=4.8*sin(d/148.)
		if int(cfg.track)==11:y*=.45
		p.y=y
		positions.append(p)
		rights.append(Vector3(cos(yaw),-bank,sin(yaw)).normalized())
		headings.append(yaw)
		lanes.append(curvature)
		p+=Vector3(sin(yaw),0,-cos(yaw))*step
	return self

func at(d:float)->int:
	return clampi(floori((d+offset)*.5),0,positions.size()-2)
func center(d:float):
	var t=(d+offset)*.5
	var i=at(d)
	return positions[i].lerp(positions[i+1],t-i)
func right(d:float):
	var i=at(d)
	return rights[i].lerp(rights[i+1],(d+offset)*.5-i).normalized()
func heading(d:float):
	var i=at(d)
	return lerpf(headings[i],headings[i+1],(d+offset)*.5-i)
func curve(d:float):
	return lanes[at(d)]
func loc(d:float,x:float,h:float=0.0):
	return center(d)+right(d)*x+Vector3.UP*h
func underground(d:float):
	if int(cfg.track)>=9:return false
	var v=fposmod(d+metro,820.0)
	return v>=56&&v<232

func begin():
	surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
func plane(a,b,c,e,tone:Color,far_color=null):
	var endcol:Color=tone if far_color==null else far_color
	surface.set_color(tone);surface.add_vertex(a);surface.add_vertex(b)
	surface.set_color(endcol);surface.add_vertex(c);surface.add_vertex(c);surface.add_vertex(e)
	surface.set_color(tone);surface.add_vertex(a)
func long_panel(a,b,r,u,x,y,x2,y2,col,farcolor=null):
	plane(a+r*x+Vector3.UP*y,a+r*x2+Vector3.UP*y2,b+u*x2+Vector3.UP*y2,b+u*x+Vector3.UP*y,col,farcolor)
func commit(limit=350):
	var body=MeshInstance3D.new()
	body.mesh=surface.commit()
	body.material_override=signmat
	body.visibility_range_end=limit
	body.visibility_range_end_margin=22.0
	current_section.add_child(body)
func text_sign(d,x,y,caption,scale_factor,tint):
	var n=Label3D.new()
	n.text=caption
	n.font=FONT
	n.font_size=84
	n.outline_size=0
	n.modulate=tint
	n.pixel_size=scale_factor
	n.position=loc(d,x,y)
	n.rotation.y=-heading(d)
	n.visibility_range_end=150
	current_section.add_child(n)

func background():
	sky=MeshInstance3D.new()
	var cylinder=CylinderMesh.new()
	cylinder.height=1300
	cylinder.top_radius=675
	cylinder.bottom_radius=675
	cylinder.cap_top=false
	cylinder.cap_bottom=false
	cylinder.radial_segments=88
	var skycoat=ShaderMaterial.new()
	var dome=Shader.new()
	dome.code="""shader_type spatial;
	render_mode unshaded, cull_disabled;
	uniform sampler2D skyline:source_color,repeat_disable,filter_linear_mipmap;
	void fragment(){
		vec2 st=vec2(abs(mod(UV.x*4.+.378,2.)-1.),UV.y*1.79-.17);
		ALBEDO=texture(skyline,st).rgb*vec3(.21,.31,.62);
	}"""
	skycoat.shader=dome
	skycoat.set_shader_parameter("skyline",SKY)
	sky.mesh=cylinder
	sky.material_override=skycoat
	root.add_child(sky)

func tarmac():
	var n=FastNoiseLite.new()
	n.seed=7312;n.frequency=.34
	n.noise_type=FastNoiseLite.TYPE_SIMPLEX
	n.fractal_octaves=4
	var tex=ImageTexture.create_from_image(n.get_seamless_image(256,256))
	mat=ShaderMaterial.new()
	if compact:
		var simple=Shader.new()
		simple.code="""shader_type spatial;
		render_mode unshaded,cull_disabled;
		uniform vec3 accent : source_color;
		uniform vec2 driver;
		void fragment(){
			float w=abs(UV.x);
			float d=UV.y;
			vec3 base=vec3(.038,.052,.08)+.018*vec3(sin(d*.34));
			float stripe=max(1.-smoothstep(.055,.1,abs(w-6.4)),(1.-smoothstep(.055,.1,abs(w-2.26)))*step(mod(d,10.),4.));
			base=mix(base,vec3(.67,.77,.83),stripe);
			base=mix(base,mix(vec3(.86,.09,.02),accent,step(2.,mod(d,4.))),step(6.8,w));
			vec2 local=UV-driver;
			float spot=1.-smoothstep(1.,10.,length(local-vec2(0.,6.)));
			ALBEDO=base+vec3(.09,.13,.17)*spot;
		}"""
		mat.shader=simple
	else:mat.shader=ROAD
	mat.set_shader_parameter("grit",tex)
	mat.set_shader_parameter("accent",color)
	mat.set_shader_parameter("wet",1.0 if cfg.wet else .23)
	mat.set_shader_parameter("subway",metro)
	for batch in range(0,positions.size()-1,96):
		var builder=SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in range(batch,mini(batch+96,positions.size()-1)):
			for k in [0,1,2,2,3,0]:
				var i=j+int(k==1||k==2)
				var x=7.48 if k>=2 else -7.48
				builder.set_uv(Vector2(x,i*step-offset))
				builder.add_vertex(positions[i]+rights[i]*x)
		var part=MeshInstance3D.new()
		part.mesh=builder.commit()
		part.material_override=mat
		part.visibility_range_end=350
		root.add_child(part)

func arrow(d,s,at_x,top):
	var x=right(d)*-s
	var a=loc(d,s*at_x,top)
	var y=Vector3.UP
	plane(a-x*1.32-y*.96,a+x*1.32-y*.96,a+x*1.32+y*.96,a-x*1.32+y*.96,INK)
	var v=Vector3(sin(heading(d)),0,-cos(heading(d)))
	for j in [-1,0,1]:
		var p=a+x*(j*.73)-v*.025
		for h in [-1,1]:
			plane(p-x*.32+y*h*.7,p+x*.02+y*h*.7,p+x*.44,p+x*.09,Color("ffdb67") if j==1 else color)

func girder(d,mode):
	var centerline=loc(d,0,0)
	var x=right(d)
	var y=Vector3.UP
	var z=Vector3(sin(heading(d)),0,-cos(heading(d)))
	var top=6.5 if mode==0 else 7.2
	for side in [-1,1]:
		var v=centerline+x*side*7.9
		plane(v-side*x*.34,v+side*x*.34,v+x*side*.34+y*top,v-side*x*.34+y*top,Color("27354d"))
		plane(v-x*side*.35,v-x*side*.35+z*.7,v-x*side*.35+z*.7+y*top,v-x*side*.35+y*top,Color("52667c"))
		plane(v+side*x*.06+y*.8-z*.03,v+side*x*.18+y*.8-z*.03,v+side*x*.18+y*top-z*.03,v+side*x*.06+y*top-z*.03,color)
	var r=centerline+top*y
	plane(r-x*8.6,r+x*8.6,r+x*8.6+y*1.38,r-x*8.6+y*1.38,Color("0f1625"))
	plane(r-x*8.6-y*.05,r+x*8.6-y*.05,r+x*8.6+z*1.25-y*.05,r-x*8.6+z*1.25-y*.05,Color("24324a"))
	plane(r-x*8.6-z*.055,r+x*8.6-z*.055,r+x*8.6+y*.089-z*.055,r-x*8.6+y*.089-z*.055,color)
	for j in [-1,1]:
		for v in range(6):
			var b=r+x*j*(5.03+.48*v)-z*.1
			plane(b+y*.25,b+y*.25+x*.20,b+y*1.19+x*.61,b+y*1.19+x*.41,color if v<4 else led)
		var p=r+x*j*3.9-z*.2
		plane(p-x*1.32-y*.03,p+x*1.32-y*.03,p+x*1.32+y*.05,p-x*1.32+y*.05,WHITE)
	var names=["N I G H T L I N E    /    S T A R T","N I G H T L I N E    /    F I N I S H","APEX     /     SECTOR     %02d"%(1+int(d/416)), "NIGHTLINE      ///      RUSH"]
	text_sign(d-.19,0,top+.72,names[mode],.0093,WHITE)
	if mode<=1:
		for j in 28:
			var b=centerline+x*(-7+j*.5)+z*(j%2)*.48+y*.043
			plane(b,b+x*.5,b+x*.5+z*.48,b+z*.48,WHITE)

func buildings(d,s):
	var h=rng.randf_range(9,39)
	var r=right(d)
	var tangent=Vector3(sin(heading(d)),0,-cos(heading(d)))
	var foot=loc(d,s*rng.randf_range(28,53),-20)
	var ax=r*(s*rng.randf_range(5.6,8.6))
	var bz=tangent*9.2
	var y=Vector3.UP
	var front=foot-ax-bz
	var dim=Color("0d1326").lerp(Color("213453"),rng.randf()*.6)
	var sign_color=[Color("ffe0a1"),Color("a7dbff"),Color("59f1fc"),Color("a69aff")][rng.randi()%4]
	for edge in [ax*2,bz*2]:
		plane(front,front+edge,front+y*(h+20)+edge,front+y*(h+20),dim,dim.lightened(.035))
		var org=front-(ax+bz)*.005
		for row in range(-4,int(h/3)):
			var col=sign_color.darkened(rng.randf_range(.36,.86))
			var p=org+y*(20+row*3.0)
			for section in range(3):
				if rng.randf()<.26:continue
				var u=p+edge*(.025+section*.329)
				var v=u+.278*edge
				plane(u,v,v+y*.52,u+y*.52,col)
		plane(org+y*(h+19.3),org+edge+y*(h+19.3),org+edge+y*(h+19.57),org+y*(h+19.57),sign_color.darkened(.33))
	if int(d)%60==0:
		var base=front-(ax+bz)*.024+y*20
		plane(base,base+ax*.17,base+ax*.17+y*9,base+y*9,led)

func build(parent):
	root=parent
	compact=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	signmat=StandardMaterial3D.new()
	signmat.vertex_color_use_as_albedo=true
	signmat.vertex_color_is_srgb=true
	signmat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	signmat.cull_mode=BaseMaterial3D.CULL_DISABLED
	background()
	tarmac()
	current_section=root
	begin()
	girder(0,0)
	girder(cfg.length,1)
	commit(0)
	extend(192)

func extend(ahead:float):
	var stride=96
	while section<ahead&&section<cfg.length+216:
		var batch=section
		section+=stride
		current_section=Node3D.new()
		root.add_child(current_section)
		stream_nodes.append([section,current_section])
		begin()
		for d in range(batch,section,4):
			var a=center(d)
			var b=center(d+4)
			var r=right(d)
			var t=right(d+4)
			var y=Vector3.UP
			var f=(b-a).normalized()
			var tunnel=underground(d)
			var curve_here=curve(d)
			var forest=int(cfg.track) in [1,4,7,8,10]
			if cfg.has("challenge"):challenge_marks(d,cfg.challenge)
			for s in [-1,1]:
				var A=a+r*7.43*s
				var B=b+t*7.43*s
				# Near-field stationary reference marks make the actual wheel speed readable.
				plane(A-y*.68,B-y*.68,B+y*.71,A+y*.71,Color("070c16"),Color("3b4a61"))
				long_panel(a,b,r,t,7.39*s,.15,7.39*s,.28,led if d%12==0 else Color("a9b4cb"))
				long_panel(a,b,r,t,7.41*s,.70,7.6*s,.8,Color("69758c"))
				long_panel(a,b,r,t,7.45*s,.85,7.45*s,1.17,Color("25314a"))
				long_panel(a,b,r,t,7.44*s,.89,7.44*s,.94,color if d%16!=0 else WHITE)
				long_panel(a,b,r,t,7.44*s,1.16,7.51*s,1.23,Color("879aaa"))
				plane(A+y*.2,A+f*.28+y*.2,A+f*.28+y*1.26,A+y*1.26,INK)
				if d%8==0:
					var refl=A+y*.48
					plane(refl-f*.12,refl+f*.12,refl+f*.12+y*.18,refl-f*.12+y*.18,LIGHT)
				if tunnel:
					long_panel(a,b,r,t,8.34*s,-.8,8.34*s,4.7,Color("182137") if d%8 else Color("22314b"))
					long_panel(a,b,r,t,8.34*s,4.7,6.43*s,6.84,Color("29384b"))
					long_panel(a,b,r,t,8.26*s,1.65,8.26*s,2.10,led)
					long_panel(a,b,r,t,8.26*s,2.16,8.26*s,2.24,Color("ccd5ed"))
					long_panel(a,b,r,t,7.99*s,4.67,7.83*s,4.86,color)
					if d%8==0:
						var start=a+r*(s*8.24)
						plane(start,start+f*.42,start+f*.42+y*4.8,start+y*4.8,Color("091227"))
						plane(start+y*4.8,start+f*.42+y*4.8,a+s*6.29*r+y*6.8+f*.42,a+s*6.29*r+y*6.8,Color("121521"))
				else:
					long_panel(a,b,r,t,7.46*s,-.31,11.8*s,-.31,Color("091122"))
					long_panel(a,b,r,t,7.48*s,-.33,7.48*s,-3.4,Color("080e20"))
					if int(cfg.track)!=9:long_panel(a,b,r,t,7.55*s,-8.4,118*s,-8.4,Color("0d172b"))
					if d%20==0:
						var base=a+s*8.94*r
						var high=base+y*8.0
						var lamp=high-r*s*4.68
						plane(base-r*.12,base+r*.12,high+r*.11,high-r*.11,Color("414b61"))
						plane(high,high+y*.21,lamp+y*.21,lamp,Color("617288"))
						plane(high-y*2,high-2.0*s*r,high-1.81*s*r,high-y*1.67,Color("243040"))
						plane(lamp,lamp+r*s*2.62,lamp+r*s*2.62-y*.18,lamp-y*.18,LIGHT if d%60 else WHITE)
						plane(lamp-y*.18,lamp+r*s*2.62-y*.18,lamp+r*s*2.62-y*.18+f*.55,lamp-y*.18+f*.55,LIGHT)
						if d%60==0:
							var post=base+s*.15*r+y*2.2
							plane(post,post+r*s*.67,post+r*s*.67+y*3.8,post+y*3.8,color)
							for j in 4:
								var start=post+y*(.47*j+.27)-f*.03
								plane(start,start+s*r*.67+y*.21,start+s*r*.67+y*.44,start+y*.23,INK)
					if int(cfg.track)==9:
						coast(d,s,a,b,r,t)
					elif int(cfg.track)==11:
						docks(d,s,a,b,r,t)
					elif forest:
						var high=4.1+sin(d/19.)*1.43
						var high_end=4.1+sin((d+4.)/19.)*1.43
						var face=(Color("829ab6") if int(cfg.track)==10 else Color("1d2637")).lightened(rng.randf()*.038)
						var edge_a=a+r*16*s+y*high
						var edge_b=b+t*16*s+y*high_end
						plane(a+r*10*s-y*.65,b+t*10*s-y*.65,edge_b,edge_a,face.darkened(.4),face)
						plane(edge_a,edge_b,edge_b+t*s*16+y*8,edge_a+r*s*16+y*8,Color("91aed4") if int(cfg.track)==10 else Color("131d2f"))
						if int(cfg.track)==10:
							long_panel(a,b,r,t,7.58*s,.15,10*s,.35,WHITE)
							if d%80==0:summit(d,s)
						for j in 2:
							var base=loc(d+j*2,s*rng.randf_range(11.2,18.),1)
							var h=rng.randf_range(6.0,15.0)
							var arm=(r+f*.35)*h*.19
							for layer in range(3):
								var bottom=base+y*(layer*.185*h)
								var peak=bottom+y*h*.68
								plane(bottom-arm,bottom+f,peak,peak,Color("0e1827"),Color("1b3644"))
								plane(bottom+f,bottom+arm,peak,peak,Color("0b1120"),Color("183040"))
								if int(cfg.track)==10:plane((bottom-arm).lerp(peak,.45)+f*.1,(bottom+arm).lerp(peak,.53)+f*.1,peak,peak,Color("adc9ed"),WHITE)
								arm*=.75
					elif d%(40 if compact else 20)==0:buildings(d,s)
				if s*curve_here<-.0034&&d%12==0:arrow(d,s,7.12,2.22)
			if tunnel:
				long_panel(a,b,r,t,-6.6,6.83,6.6,6.83,Color("0c1628"))
				long_panel(a,b,r,t,-.17,6.68,.17,6.68,Color("32445c"))
				if d%8==0:
					for side in [-1,1]:
						var cross=a+y*6.47+side*r*1.45
						plane(cross,cross+side*r*4.5,cross+side*r*4.5+f*.47,cross+f*.47,WHITE if (d%24)>0 else color)
					var near=a+y*6.75
					plane(near-r*6.56,near+r*6.56,near+r*6.56-y*.25,near-r*6.56-y*.25,Color("1b2b48"))
			elif d>42&&d<cfg.length-35:
				if d%156==0:girder(d,2 if d%312==0 else 3)
				elif d%68==0:
					var side=1 if d%136==0 else -1
					var left=a+side*8.4*r
					var h=5.2
					plane(left,left+side*4*r,left+side*4*r+y*h,left+y*h,INK)
					plane(left+y*h,left+side*4*r+y*h,left+side*4*r+y*(h+.12),left+y*(h+.12),led)
					text_sign(d-.19,side*10.48,3.68,"RUSH" if side==1 else "N R   / / /",.014,color if side>0 else led)
			if cfg.items&&d%320==288:
				for lane in [-4,0,4]:
					var pad=a+r*lane+y*.06
					for j in 3:
						var st=pad+f*j*.79
						for sign2 in [-1,1]:
							plane(st+r*1.22*sign2,st+f*.62,st+f*.88,st+r*1.22*sign2+f*.26,color)
		commit(225 if compact else 350)

func summit(d,s):
	var p=loc(d,52*s,-6)
	var high=Vector3.UP*(44.+13.*sin(d/35.))
	var f=Vector3(sin(heading(d)),0,-cos(heading(d)))
	var peak=p+high
	for sign_z in [-1,1]:
		var side=p+f*sign_z*52.
		var ridge=p-right(d)*s*24.
		plane(side,ridge,peak,peak,Color("284569"),Color("85a2cc"))
		plane(side.lerp(peak,.57),ridge.lerp(peak,.67),peak,peak,Color("c0d6fc"),WHITE)

func coast(d,s,a,b,r,t):
	var y=Vector3.UP
	if s<0:
		var ea=a-r*18+y*(11.+sin(d/27.)*2.)
		var eb=b-t*18+y*(11.+sin((d+4.)/27.)*2.)
		plane(a-r*9-y,b-t*9-y,eb,ea,Color("0a2334"),Color("205068"))
		plane(ea,eb,b-t*28+y*(28.+sin((d+4.)/19.)*7.),a-r*28+y*(28.+sin(d/19.)*7.),Color("173e55"),Color("0e1d32"))
		return
	var sea_a=Vector3(a.x,-9.,a.z)
	var sea_b=Vector3(b.x,-9.,b.z)
	var ra=Vector3(r.x,0,r.z)
	var rb=Vector3(t.x,0,t.z)
	long_panel(sea_a,sea_b,ra,rb,8.5,0.,125,0.,Color("083c56"),Color("115976"))
	if d%12==0:
		for i in 4:
			var x=13.+i*12+6*sin(d*.12+i)
			long_panel(sea_a,sea_b,ra,rb,x,.04,x+1.8,.04,Color("378f9c"))
	if d%176==0:
		var foot=loc(d,25,-8)
		for j in 6:
			var p=foot+y*j*4
			var w=r*(2.55-j*.29)
			plane(p-w,p+w,p+w+4*y,p-w+4*y,WHITE if j%2==0 else Color("cc5152"))
		var lamp=foot+y*24
		plane(lamp-r*2,lamp+r*2,lamp+r*2+y*2,lamp-r*2+y*2,Color("fff18b"))

func docks(d,s,a,b,r,t):
	var y=Vector3.UP
	var lot=floori(d/12.)
	var paint=[Color("bf4430"),Color("1b5b7b"),Color("e88f37"),Color("366587")]
	if posmod(lot,5)!=0:
		for n in range(1+posmod(lot*s,3)):
			var tint=paint[posmod(lot+n*s,4)]
			var h=n*2.62-.25
			long_panel(a,b,r,t,12.4*s,h,12.4*s,h+2.55,tint.darkened(.32))
			long_panel(a,b,r,t,12.4*s,h+2.55,17.8*s,h+2.55,tint)
			for j in 6:
				var base=a.lerp(b,j/6.)+r.lerp(t,j/6.)*12.35*s+h*y
				plane(base,base+y*2.47,base+y*2.47+(b-a)*.036,base+(b-a)*.036,tint.darkened(.53))
			if d%12==0:
				var c=a+r*12.39*s+h*y
				plane(c,c+r*s*5.4,c+r*s*5.4+y*2.55,c+y*2.55,tint)
	if d%92==0:
		var col=Color("fe833e")
		var base=a+r*s*21-y
		var high=base+y*25
		plane(base-r,base+r,high+r*.55,high-r*.55,col.darkened(.53),col)
		plane(high-r*22,high+r*22,high+r*22+y*1.25,high-r*22+y*1.25,col)
		for k in [-1,1]:
			var p=high+k*18*r
			plane(p,p+r*.19,high+r*.18+y*7,high-r*.1+y*7,LIGHT)
			plane(p,p+r*.07,p+r*.07-y*10,p-y*10,Color("8593a4"))
		plane(high-r*.22,high+r*.22,high+r*.22+y*7,high-r*.22+y*7,col)

func challenge_marks(d,test):
	for gate in test.marks:
		if test.goal=="zone"&&d>=gate[0]&&d<gate[1]:
			for side in [-1,1]:
				long_panel(center(d),center(d+4),right(d),right(d+4),side*5.74,.059,side*6.07,.06,Color("d082ff"))
				long_panel(center(d),center(d+4),right(d),right(d+4),side*7.31,.41,side*7.31,.68,Color("9440ff"))
		if gate[0]<d||gate[0]>=d+4:continue
		var at_d=gate[0]
		var across=right(at_d)
		var y=Vector3.UP
		var width=test.radius if test.goal=="gate" else 6.93
		var middle=gate[1] if test.goal=="gate" else 0.
		var base=loc(at_d,middle,.068)
		var tint=Color("53ffe0") if test.goal=="gate" else (Color("ff9e47") if test.goal=="speed" else Color("dd87ff"))
		for side in [-1,1]:
			var post=base+across*side*width
			plane(post,post+across*side*.21,post+across*side*.21+y*4.2,post+y*4.2,tint)
			var ptr=post+y*2.62
			plane(ptr+y*.52,ptr-y*.52,ptr-across*side*.62,ptr-across*side*.62,tint)
		plane(base-across*width+4.02*y,base+across*width+4.02*y,base+across*width+4.24*y,base-across*width+4.24*y,tint)
		long_panel(center(at_d),center(at_d+.53),across,right(at_d+.53),middle-width,.065,middle+width,.065,tint)
		var name="GATE" if test.goal=="gate" else ("DRIFT" if test.goal=="zone" else "%d KM/H"%int(test.speed))
		text_sign(at_d-.25,middle,4.76,name,.011,tint)

func update(car: Array,inputs:int):
	extend(car[0]+(214 if compact else 350))
	while stream_nodes.size()&&stream_nodes[0][0]<car[0]-90:
		var old=stream_nodes.pop_front()
		old[1].queue_free()
	sky.global_position=Vector3(center(car[0]).x,0,center(car[0]).z)
	mat.set_shader_parameter("driver",Vector2(car[1],car[0]))
	mat.set_shader_parameter("gas",car[16])
	mat.set_shader_parameter("brake",1. if inputs&4 else 0.)

