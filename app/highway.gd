extends RefCounted
const Words=preload("res://world_locale.gd")
const ROAD=preload("res://asphalt.gdshader")
const Lamps36=preload("res://lamps36.gd")
var cfg:Dictionary
var forks=preload("res://forks32.gd").new()

func route_loc(d,x,h=0.,id=-1):
	if id<0:id=forks.current
	return forks.point(id,d,x,h) if id else loc(d,x,h)
func route_heading(d,id=-1):
	if id<0:id=forks.current
	return forks.angle(id,d) if id else heading(d)
func route_right(d,id=-1):
	if id<0:id=forks.current
	return forks.across(id,d) if id else right(d)
func route_curve(d,id=-1):
	if id<0:id=forks.current
	return forks.bend(id,d) if id else curve(d)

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
var pavement=[]
var keep_finish=false
var current_section:Node3D
var compact=false
var rainfall=0.
var moisture=0.
var forecast=0
var front_strength=0.
var storm_profile=[]
var night=false
var surface=SurfaceTool.new()
var signmat:ShaderMaterial
var vista
var scene_settings={}
const LIGHT=Color("fff1cf")
const WHITE=Color("d7efff")
const INK=Color("101524")
const FONT=preload("res://art/Speed.ttf")
const SKY=preload("res://art/harbor.png")

func init(data):
	cfg=data
	storm_profile=cfg.get("storm",[])
	night=!storm_profile.is_empty()
	forecast=int(cfg.get("forecast",0))
	rng.seed=int(cfg.seed)
	color=[Color("38edee"),Color("ff537c"),Color("ffc244"),Color("fb7945"),Color("a9f451"),Color("86d9ff"),Color("bfa5ff"),Color("51ffd0"),Color("ffb936"),Color("35edd8"),Color("a5bcff"),Color("ff9258"),Color("41dfff"),Color("fdab59"),Color("ff4699"),Color("25e1e9"),Color("ff983b"),Color("fa467d")][int(cfg.track)]
	led=Color("ff5337") if int(cfg.track)%3!=1 else Color("44edfd")
	metro=555.0 if int(cfg.track) in [0,2,3,6] else 180.0
	if int(cfg.track)==17:metro=730.
	var p=Vector3(0,0,offset)
	var grade=cfg.get("grade",[])
	var grade_index=0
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
		if int(cfg.track)==12:y=3.1*sin(d/130.)+.63*sin(d/46.)
		if int(cfg.track)==13:y=1.44*y+6.*sin(d/137.)
		if int(cfg.track)==14:y=y*.68+2.42*sin(d/104.)
		if int(cfg.track)==15:y=6.8*sin((d-64.)/144.)+.72*sin(d/42.)
		if int(cfg.track)==16:y=7.3*sin(d/138.)+2.9*sin(d/48.)+.91*sin(d/19.)
		if int(cfg.track)==17:y=2.8*cos((d+17.)/87.)+1.1*sin(d/35.)
		if grade.size()>=2:
			while grade_index+2<grade.size()&&d>grade[grade_index+1][0]:grade_index+=1
			var g0=grade[grade_index]
			var g1=grade[grade_index+1]
			y=y*.27+lerpf(g0[1],g1[1],smoothstep(g0[0],g1[0],d))
		elif cfg.has("sectors"):
			# One crest and two different grades across the entire course.
			var progress=clampf(d/cfg.length,0.,1.)
			y+=(4.+int(cfg.track)%5)*sin(PI*progress)*sin(progress*PI*3.5+int(cfg.track)*.6)
		p.y=y
		positions.append(p)
		rights.append(Vector3(cos(yaw),-bank,sin(yaw)).normalized())
		headings.append(yaw)
		lanes.append(curvature)
		p+=Vector3(sin(yaw),0,-cos(yaw))*step
	forks.setup(self)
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
	if int(cfg.track)>=9&&int(cfg.track) not in [13,17]:return false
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
var english=false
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
		uniform sampler2D atlas:source_color,filter_linear_mipmap;
		uniform vec2 driver;
		uniform float wet;
		uniform float brake;
		uniform float subway;
		uniform float open_air;
		uniform float powder;
		#include "res://wear36.gdshaderinc"
		#include "res://brake36.gdshaderinc"
		void fragment(){
			float w=abs(UV.x);
			float d=UV.y;
			vec3 base=vec3(.038,.052,.08)+.018*vec3(sin(d*.34));
			base+=wet*accent*exp(-abs(w-5.4)*1.5)*(.13+.1*cos(d*.3));
			float stripe=max(1.-smoothstep(.055,.1,abs(w-6.4)),(1.-smoothstep(.055,.1,abs(w-2.26)))*step(mod(d,10.),4.));
			base=mix(base,vec3(.67,.77,.83),stripe);
			base=mix(base,mix(vec3(.86,.09,.02),accent,step(2.,mod(d,4.))),step(6.8,w));
			vec2 local=UV-driver;
			float spot=1.-smoothstep(1.,10.,length(local-vec2(0.,6.)));
			vec2 coord=UV*vec2(.36,.29);
			vec3 tex=texture(atlas,(1.-abs(mod(coord,2.)-1.))*.485+.008).rgb;
			vec3 road=base*(.64+tex*4.)+vec3(.09,.13,.17)*spot;
			float loop_m=mod(d+subway,820.);
			float inside=(1.-open_air)*smoothstep(56.,92.,loop_m)*(1.-smoothstep(196.,235.,loop_m));
			float damp=wet*(1.-.80*inside);
			vec4 aged=wear36(road,UV,damp,inside);
			road=mix(aged.rgb,road,max(stripe,step(6.5,w)));
			if(powder>0.){
				vec3 drift=texture(atlas,(1.-abs(mod(UV*vec2(.26,.146),2.)-1.))*.48+vec2(.01,.51)).rgb;
				float crust=smoothstep(2.85,6.62,w+drift.g*2.1);
				road=mix(road,drift*vec3(.43,.56,.66),powder*crust*(1.-stripe)*.9);
			}
			ALBEDO=road+brake_spill36(local,brake,damp,tex.r,tex.g,stripe);
		}"""
		mat.shader=simple
	else:mat.shader=ROAD
	mat.set_shader_parameter("grit",tex)
	mat.set_shader_parameter("atlas",vista.materials)
	mat.set_shader_parameter("road_age",load("res://art/terrain/road36.png"))
	mat.set_shader_parameter("fixture",Lamps36.glow(int(cfg.track)))
	mat.set_shader_parameter("district36",float(cfg.track))
	if !compact:mat.set_shader_parameter("puddles",load("res://art/terrain/puddles.png"))
	mat.set_shader_parameter("haze",vista.mist)
	mat.set_shader_parameter("open_air",float(cfg.track>=9&&int(cfg.track) not in [13,17]))
	mat.set_shader_parameter("accent",color)
	mat.set_shader_parameter("wet",damp())
	mat.set_shader_parameter("subway",metro)

# Keep only the paved segments near the player. Share a 192 m surface
# between two scenery chunks, as in the original road draw budget.
func pave(from_m,to_m):
	var builder=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(at(from_m),at(to_m)):
		for k in [0,1,2,2,3,0]:
			var i=j+int(k==1||k==2)
			var x=7.48 if k>=2 else -7.48
			builder.set_uv(Vector2(x,i*step-offset))
			builder.add_vertex(positions[i]+rights[i]*x)
	var part=MeshInstance3D.new()
	part.mesh=builder.commit()
	part.material_override=mat
	part.layers=4
	part.visibility_range_end=350
	root.add_child(part)
	pavement.append([to_m,part])

func arrow(d,s,at_x,top):
	var x=right(d)*-s
	var a=loc(d,s*at_x,top)
	var y=Vector3.UP
	plane(a-x*.94-y*.73,a+x*.94-y*.73,a+x*.94+y*.73,a-x*.94+y*.73,INK)
	var v=Vector3(sin(heading(d)),0,-cos(heading(d)))
	for j in [-.5,.5]:
		var p=a+x*(j*.78)-v*.025
		for h in [-1,1]:
			plane(p-x*.32+y*h*.57,p+x*.02+y*h*.57,p+x*.44,p+x*.09,Color("ffc14c"))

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
	var names=["NIGHTLINE     "+(Words.text("起點","Start",english)),"NIGHTLINE     "+(Words.text("終點","Finish",english)),(Words.text("第 %d 路段","Sector %d",english))%(1+int(d/416)),"NIGHTLINE   RUSH"]
	if mode>=2&&cfg.has("sectors"):
		var which=clampi(floori(d*5./cfg.length),0,4)
		names[mode]=cfg.sectors[which].name[int(english)]
	text_sign(d-.19,0,top+.72,names[mode],.0093,WHITE)
	if mode<=1:
		for j in 28:
			var b=centerline+x*(-7+j*.5)+z*(j%2)*.48+y*.043
			plane(b,b+x*.5,b+x*.5+z*.48,b+z*.48,WHITE)

func build(parent):
	root=parent
	compact=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	vista=preload("res://landscape.gd").new()
	if scene_settings.is_empty():scene_settings=JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json")).scenery
	vista.setup(root,cfg.track,scene_settings,compact)
	vista.local_sights.midway.plan(self)
	if forecast==3:
		vista.ground_mat.set_shader_parameter("snow_level",1.)
		if vista.leaf_mat.shader:vista.leaf_mat.set_shader_parameter("tundra",1.)
	sky=vista.sky
	signmat=ShaderMaterial.new()
	signmat.shader=preload("res://track_trim.gdshader")
	signmat.set_shader_parameter("haze",vista.mist)
	tarmac()
	current_section=root
	begin()
	girder(0,0)
	girder(cfg.length,1)
	commit(0)
	extend(192)

# 一段 96 公尺。一口氣蓋完要好幾十毫秒，會卡一格，所以平常每格只蓋一點點（grow），
# 看得到的地方還沒蓋好才一次補完（extend）。順序不變，蓋出來的東西每次都一樣。
const STRIDE=96
var job={}
func extend(ahead:float):
	while !job.is_empty()||section<ahead&&section<cfg.length+216:
		if job.is_empty():open_job()
		while !work_job():pass
func grow(ahead:float,budget=1200):
	if job.is_empty():
		if section>=ahead||section>=cfg.length+216:return
		open_job();return
	var t=Time.get_ticks_usec()
	while !job.is_empty()&&Time.get_ticks_usec()-t<budget:if work_job():return
func open_job():
	job={"from":section,"d":section,"to":section+STRIDE,"step":0}
	vista.begin()
	current_section=Node3D.new()
	root.add_child(current_section)
	if section==-48:pave(-120,48)
	elif posmod(section-48,192)==0:pave(section,section+192)
	begin()
# 做一小步，整段完成回傳 true
func work_job():
	if job.d<job.to:
		build_at(job.d);job.d+=4
		return false
	if job.step==0:
		job.step=1;commit(225 if compact else 350)
		return false
	if vista.street&&!vista.street.step(current_section):return false
	vista.finish(current_section)
	section=job.to;stream_nodes.append([section,current_section]);job={}
	return true
func build_at(d):
	var a=center(d)
	var b=center(d+4)
	var r=right(d)
	var t=right(d+4)
	var y=Vector3.UP
	var f=(b-a).normalized()
	var tunnel=underground(d)
	var curve_here=curve(d)
	if cfg.has("challenge"):challenge_marks(d,cfg.challenge)
	if cfg.has("black21"):campaign_gates(d,cfg.black21)
	for s in [-1,1]:
		var fork=forks.visible_fork(d,s)
		if fork:
			forks.bake(self,d,fork)
			if forks.open_edge(fork,d):continue
			# Keep the main guardrail, leaving the chord free of buildings.
			vista.stretch(self,d,s,a,b,r,t,f,true,rng)
			if !tunnel:continue
		else:vista.stretch(self,d,s,a,b,r,t,f,tunnel,rng)
		if tunnel:
			var low=a+r*8.34*s;var low2=b+t*8.34*s;var bend=a+r*6.43*s+y*6.84;var bend2=b+t*6.43*s+y*6.84
			vista.slab(low-y*.8,low2-y*.8,low2+y*4.7,low+y*4.7,d,-.8,4.,5.5,7)
			vista.slab(low+y*4.7,low2+y*4.7,bend2,bend,d,4.7,4.,2.7,7)
			long_panel(a,b,r,t,8.26*s,2.84,8.26*s,2.98,led)
			long_panel(a,b,r,t,7.99*s,4.67,7.83*s,4.86,color)
			if d%8==0:
				var start=a+r*(s*8.24)
				plane(start,start+f*.42,start+f*.42+y*4.8,start+y*4.8,Color("091227"))
				plane(start+y*4.8,start+f*.42+y*4.8,a+s*6.29*r+y*6.8+f*.42,a+s*6.29*r+y*6.8,Color("121521"))
		else:
			long_panel(a,b,r,t,7.56*s,-.31,10.1*s,-.31,Color("131f2e"))
			long_panel(a,b,r,t,7.64*s,-.33,7.64*s,-3.4,Color("080e20"))
			if s*curve_here<.018&&absf(d-cfg.length)>6.:
				Lamps36.place(vista.local_sights,d,s,a,r)
		if s*curve_here<-.0034&&d%16==0:arrow(d,s,7.25,2.11)
	if tunnel:
		vista.slab(a-r*6.6+y*6.83,b-t*6.6+y*6.83,b+t*6.6+y*6.83,a+r*6.6+y*6.83,d,8.,4.,13.2,7)
		long_panel(a,b,r,t,-.17,6.68,.17,6.68,Color("32445c"))
		if d%8==0:
			for side in [-1,1]:
				var cross=a+y*6.47+side*r*1.45
				plane(cross,cross+side*r*4.5,cross+side*r*4.5+f*.47,cross+f*.47,WHITE if (d%24)>0 else color)
			var near=a+y*6.75
			plane(near-r*6.56,near+r*6.56,near+r*6.56-y*.25,near-r*6.56-y*.25,Color("1b2b48"))
	elif d>42&&d<cfg.length-35:
		if d%356==0:girder(d,2 if d%712==0 else 3)

func challenge_marks(d,test):
	for gate in test.marks:
		if test.goal=="zone"&&d>=gate[0]&&d<gate[1]:
			for side in [-1,1]:
				long_panel(center(d),center(d+4),right(d),right(d+4),side*6.03,.059,side*6.17,.06,Color("d082ff"))
				long_panel(center(d),center(d+4),right(d),right(d+4),side*7.31,.43,side*7.31,.51,Color("9440ff"))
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
		var name=(Words.text("通過","Gate",english)) if test.goal=="gate" else ((Words.text("甩尾區","Drift",english)) if test.goal=="zone" else "%d km/h"%int(test.speed))
		text_sign(at_d-.25,middle,4.76,name,.011,tint)

# 只有基隆、台北的乾地原本帶潮氣。其餘新街區維持原天候，避免乾地額外繪製整個倒影視窗。
func damp():return 1. if cfg.wet else (.62 if int(cfg.track) in [0,14] else .23)
# 夠濕才值得多拍一次倒影
func shiny():
	# 改天氣不為原本的乾地多開倒影視窗。
	if forecast:return cfg.reflectWet||int(cfg.track) in [0,14]
	return night||damp()>.4
# 雨帶強度和 server/arcade.mjs 的 exposure 同步。各車到同一里程，路況就相同。
func front_at(d:float):
	var phase=float(cfg.front.phase)
	return .79+.14*sin(d/111.+phase)+.07*sin(d/53.+phase*.5)
func wetness(d:float):
	if forecast:
		var moisture_at=front_at(d)*cfg.front.water
		if cfg.front.tunnel:
			var u=fposmod(d+cfg.front.tunnel,820.)
			moisture_at*=1.-.8*smoothstep(0.,1.,minf((u-56.)/36.,(235.-u)/39.))
		return moisture_at
	if !night:return 1. if cfg.wet else 0.
	var a=storm_profile
	var t=clampf(minf((d-a[0])/a[1],(a[0]+a[1]+a[2]+a[3]-d)/a[3]),0.,1.)
	return .09+.91*t*t*(3.-2.*t)

func update(car: Array,inputs:int,clock:float=0.):
	vista.local_sights.midway.update(car[0],clock)
	moisture=wetness(car[0])
	rainfall=moisture if night&&!underground(car[0]) else 0.
	if forecast:
		var front=front_at(car[0])
		front_strength=0. if underground(car[0]) else front
		rainfall=front_strength if forecast==1 else 0.
		mat.set_shader_parameter("wet",front*cfg.front.water if !compact else moisture)
		mat.set_shader_parameter("powder",front if forecast==3&&(!compact||front_strength>0.) else 0.)
		sky.material_override.set_shader_parameter("shower",front)
	elif night:
		mat.set_shader_parameter("wet",moisture)
		sky.material_override.set_shader_parameter("shower",rainfall)
	if cfg.has("sectors"):
		var leg=clampf(car[0]*5./cfg.length,0.,4.)
		var j=floori(leg)
		var palette=[Color.WHITE,Color("d2d8ff"),Color("ffedca"),Color("c4eaff"),Color("ffdfef")]
		var tone=palette[j].lerp(palette[mini(4,j+1)],smoothstep(.84,1.,leg-j))
		sky.material_override.set_shader_parameter("leg_tone",tone)
	var need=car[0]+(214 if compact else 350)
	if section<need-40.:extend(need)
	else:grow(need+STRIDE)
	# 只在衝線前暫留最後數段。已駛離的區段先隱藏，重播才回到鏡頭內。
	var retain=keep_finish&&car[0]>=cfg.length-420.
	while pavement.size()&&pavement[0][0]<car[0]-(420. if retain else 90.):
		pavement.pop_front()[1].queue_free()
	while stream_nodes.size()&&stream_nodes[0][0]<car[0]-(420. if retain else 90.):
		var old=stream_nodes.pop_front()
		old[1].queue_free()
	if retain:
		for chunk in stream_nodes:chunk[1].visible=chunk[0]>=car[0]-90.&&chunk[0]-STRIDE<=need+STRIDE
	sky.global_position=Vector3(center(car[0]).x,0,center(car[0]).z)
	mat.set_shader_parameter("driver",Vector2(car[1],car[0]))
	mat.set_shader_parameter("gas",car[16])
	mat.set_shader_parameter("brake",1. if inputs&12 else 0.)


# Sample the same diagonal as the indexed road ribbon, including changing camber.
func asphalt_y(point:Vector3,d:float)->float:
	var i=at(d)
	var f=Vector2(point.x,point.z)
	for delta in [0,-1,1,-2,2]:
		var j=i+delta
		if j<0||j+1>=positions.size():continue
		var a=positions[j]-rights[j]*7.48
		var c=positions[j+1]+rights[j+1]*7.48
		var u=f-Vector2(a.x,a.z)
		var v=Vector2(c.x-a.x,c.z-a.z)
		var b=positions[j+1]-rights[j+1]*7.48 if v.cross(u)<0. else positions[j]+rights[j]*7.48
		var w=Vector2(b.x-a.x,b.z-a.z)
		var det=v.cross(w)
		var along=u.cross(w)/det
		var side=v.cross(u)/det
		if minf(along,minf(side,1.-along-side))>=-.0001:
			return a.y+(c.y-a.y)*along+(b.y-a.y)*side
	# Beyond the painted shoulder, extend the verge plane.
	var lateral=right(d)
	var up=lateral.cross(center(d+1.)-center(d-1.)).normalized()
	return point.y-(point-center(d)).dot(up)/up.y


func campaign_gates(d,m):
	for pair in m.barriers:
		if pair[0]<d||pair[0]>=d+4:continue
		var z=float(pair[0])
		var axis=right(z)
		for side in [-1,1]:
			var x=pair[1]+pair[2]*side
			var p=loc(z,x,.045)
			var count=ceili((7.7-absf(x))/.54)
			for part in count:
				var start=p+axis*(.54*part*side)
				var end=start+axis*(.54*side)
				var height=Vector3.UP*.85
				plane(start,end,end+height,start+height,Color("ee5033") if part%2 else WHITE)
				plane(start+height,end+height,end+height+Vector3.FORWARD*.4,start+height+Vector3.FORWARD*.4,INK)
			var rim=p+Vector3.UP
			plane(rim,rim+axis*.16,rim+axis*.16+Vector3.UP*1.77,rim+Vector3.UP*1.77,Color("34e3ff"))
	var markers=[]
	if m.proof>0:markers.append([m.proof,2.3 if m.story==2 else -2.3,3.3,Color("ffc443"),Words.text("掃描","Scan",english)])
	if m.mode=="relay":markers.append([m.length*.5,0.,6.55,Color("bcfa52"),Words.text("換車","Swap",english)])
	for z in m.zones:markers.append([z,0.,6.55,Color("68e8ff"),Words.text("衝過去","Break through",english)])
	for gate in markers:
		if gate[0]<d||gate[0]>=d+4:continue
		var z=gate[0]
		var p=loc(z,gate[1],.05)
		var ax=right(z)
		for side in [-1,1]:
			var post=p+ax*side*gate[2]
			var top=post+Vector3.UP*4.45
			plane(post,post+ax*.14,top+ax*.14,top,gate[3])
		var high=p+Vector3.UP*4.45
		plane(high-ax*gate[2],high+ax*gate[2],high+ax*gate[2]+Vector3.UP*.23,high-ax*gate[2]+Vector3.UP*.23,gate[3])
		text_sign(z,gate[1],5.2,gate[4],.009,gate[3])
