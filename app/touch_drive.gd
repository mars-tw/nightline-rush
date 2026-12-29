extends Control
const Words=preload("res://world_locale.gd")
# Each touch owns a control until release. The steering thumb can stray beyond its ring.
const FAST=preload("res://art/Speed.ttf")
const FONT=preload("res://art/Noto.otf")
const WHITE=Color("f4f8ff")
const AQUA=Color("55eeff")
const GOLD=Color("ffb35b")
const LIME=Color("d5fa43")
const BG=Color("081223ce")
# 位置和大小都是點。下面畫圖用的數字是半徑 100 為準的比例，乘上 button_scale 才是實際大小。
var stick=Vector2(100,290)
var brake=Vector2(690,310)
var nitro=Vector2(780,260)
var item=Vector2(780,170)
var field=Vector2(844,390)
var zone=Rect2()
var fingers={}
var deflection=Vector2.ZERO
var held=0.
var slide=false
var english=false
var pickup=false
var market
var mask=0
var fuel=0.
var lesson:=""
var hint=true

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

# 0 floating, 1 fixed, 2 tap. The four protocol strengths stay identical online.
var style=0
var response=1
var mirrored=false
var haptics=true
var layout=1
var anchor=stick
var origin=stick
var arrow_pulse=0.
var arrow_sign=0
var band=0
var early_nitro=0.
var exit_ready=false
var pressed_bits=0
var brake_pulse=0.
var nitro_pulse=0.
var item_pulse=0.
var last_exit=false
var exit_flash=0.
var lock_direction=0
var button_scale=1.
var pad_margin=Vector2.ZERO
var cockpit=false
var chase_points=[]
var safe=Vector4.ZERO

func arrange(prefs:Dictionary,k):
	reset()
	style=clampi(int(prefs.get("style",0)),0,2)
	response=clampi(int(prefs.get("response",1)),0,2)
	layout=clampi(int(prefs.get("layout",1)),0,2)
	haptics=prefs.get("haptics",true)
	mirrored=prefs.get("mirrored",false)
	field=k.size
	size=k.size
	safe=k.safe
	button_scale=.5*[.92,1.,1.1][layout]
	var s=button_scale
	var low=k.size.y-maxf(k.safe.w,8.)
	# 留出儀表列和兩個完整的觸控圓，矮螢幕才縮小。
	if pickup:
		s=minf(s,maxf(.39,(low-k.safe.y-146.)/382.))
		button_scale=s
	# 離邊緣 60 點以上，不會碰到系統手勢。
	stick=Vector2(k.safe.x+maxf(66.,118.*s)+18.,low-maxf(66.,118.*s)-6.)
	var edge=k.size.x-k.safe.z
	nitro=Vector2(edge-maxf(62.,92.*s)-4.,low-maxf(62.,92.*s)-62.*s*2.-2.)
	brake=Vector2(nitro.x-190.*s,low-maxf(62.,104.*s)-2.)
	if pickup:
		nitro.y=maxf(nitro.y,k.safe.y+82.+258.*s)
		brake.x=nitro.x-216.*s
	item=nitro-Vector2(0,186.*s)
	if mirrored:
		for p in ["stick","brake","nitro","item"]:set(p,Vector2(field.x-get(p).x,get(p).y))
	# 轉向：左半邊下方，手指落在哪，控制球就出現在哪。
	zone=Rect2(0,field.y*.42,field.x*.47,field.y)
	chase_points=[stick,brake,nitro,item]
	set_cockpit(cockpit)
	anchor=stick
	origin=stick

# Keep the steering response, hit radii and live finger ownership when the
# player switches cameras. Only the centres and their painted rims move.
func set_cockpit(inside):
	cockpit=inside
	if chase_points.is_empty():return
	var s=button_scale
	if inside:
		var floor_y=field.y-maxf(8.,safe.w)
		var left=safe.z if mirrored else safe.x
		var right=field.x-(safe.x if mirrored else safe.z)
		var turn_radius=(127. if style==2 else 112.)*s
		stick=Vector2(left+turn_radius+3.,floor_y-112.*s-3.)
		# A diagonal pair conserves space in front of the centre console.
		# At the minimum scale the hit areas still have an 8 point gutter.
		brake=Vector2(right-239.*s-3.,floor_y-108.*s-3.)
		nitro=brake+Vector2(143.,-174.)*s
		item=nitro-Vector2(0,189.*s)
		if mirrored:
			for p in ["stick","brake","nitro","item"]:set(p,Vector2(field.x-get(p).x,get(p).y))
	else:
		stick=chase_points[0]
		brake=chase_points[1]
		nitro=chase_points[2]
		item=chase_points[3]
	if "stick" not in fingers.values():
		anchor=stick
		origin=stick
	queue_redraw()

func reset():
	fingers.clear();deflection=Vector2.ZERO;slide=false;held=0.;mask=0
	band=0;pressed_bits=0;anchor=stick;origin=stick;arrow_pulse=0.;arrow_sign=0
	brake_pulse=0.;nitro_pulse=0.;item_pulse=0.
	last_exit=false;exit_flash=0.;lock_direction=0
	early_nitro=0.;exit_ready=false
	queue_redraw()

func contact(index:int,point:Vector2,pressed:bool,drag:bool=false,cancelled:bool=false):
	var owner=fingers.get(index,"")
	if !pressed:
		if owner=="stick":
			deflection=Vector2.ZERO;anchor=stick;band=0;lock_direction=0
			if cancelled:arrow_pulse=0.
		if cancelled:
			if owner=="brake":brake_pulse=0.;pressed_bits&=~4;held=0.;slide=false
			if owner=="nitro":nitro_pulse=0.;pressed_bits&=~16;early_nitro=0.
			if owner=="item":item_pulse=0.;pressed_bits&=~32
		fingers.erase(index)
		return
	if !drag&&owner=="":
		var near=Vector2(field.x-point.x if mirrored else point.x,point.y)
		if zone.has_point(near)&&"stick" not in fingers.values():
			owner="stick"
			origin=point if style==0 else stick
			var margin=112.*button_scale
			anchor=origin.clamp(Vector2(margin,field.y*.4),Vector2(field.x-margin,field.y-margin)) if style==0 else stick
		elif point.distance_to(brake)<=108*button_scale:owner="brake"
		elif point.distance_to(nitro)<=96*button_scale:owner="nitro"
		elif pickup&&point.distance_to(item)<=72*button_scale:owner="item"
		if owner==""||owner in fingers.values():return
		fingers[index]=owner
		pressed_bits|={"stick":0,"brake":4,"nitro":16,"item":32}[owner]
	if owner=="stick":
		# Ignore vertical thumb travel. A floating stick follows the thumb beyond full lock.
		var travel=[106.,86.,65.][response]*button_scale
		var x=point.x-origin.x
		if style==0&&absf(x)>travel:
			origin.x=point.x-signf(x)*travel
			anchor.x=clampf(origin.x,112.*button_scale,field.x-112.*button_scale)
		if style==2:
			x=signf(x)*travel if absf(x)>5 else 0.
			if signf(x)!=signf(deflection.x):
				arrow_pulse=.056 if x else 0.
				arrow_sign=int(signf(x))
		deflection=Vector2(clampf(x/travel,-1.,1.),0)
	if owner=="brake"&&"nitro" not in fingers.values()&&point.distance_to(nitro)<=88*button_scale:
		fingers[index]="nitro";brake_pulse=0.;pressed_bits=(pressed_bits&~4)|16
	elif owner=="nitro"&&"brake" not in fingers.values()&&point.distance_to(brake)<=94*button_scale:
		early_nitro=0.
		fingers[index]="brake";nitro_pulse=0.;pressed_bits=(pressed_bits&~16)|4

func pulse(ms:int):
	if haptics&&OS.get_name() in ["iOS","Android"]:Input.vibrate_handheld(ms)

func sample(dt:float,speed:float,gas:float,_gear_item:int,timer:float,exit_ticks:float=0.):
	var v=fingers.values()
	var steer=deflection.x if arrow_pulse<=0. else float(arrow_sign)
	arrow_pulse=maxf(0.,arrow_pulse-dt)
	var amount=absf(steer)
	var turn=0
	var direction=int(signf(steer))
	if direction!=lock_direction:band=0
	lock_direction=direction
	# Preserve precision in fast sweepers. Opposite lock stays available without filtering latency.
	var neutral=lerpf(.128,.155,smoothstep(32.,65.,speed))
	var edges=[neutral,.337,.562,.806]
	while band<4&&amount>=edges[band]:band+=1
	while band>0&&amount<edges[band-1]-.046:band-=1
	if band:turn=(1 if direction<0 else 2)|((4-band)<<6)
	# Catch a short tap entirely between samples, then hold through one 20 Hz input tick.
	brake_pulse=.055 if pressed_bits&4 else maxf(0.,brake_pulse-dt)
	nitro_pulse=.055 if pressed_bits&16 else maxf(0.,nitro_pulse-dt)
	item_pulse=.055 if pressed_bits&32 else maxf(0.,item_pulse-dt)
	pressed_bits=0
	var braking=v.has("brake")||brake_pulse>0.
	var was=slide
	if v.has("brake"):
		held+=dt
		if speed<14:slide=false
		elif held>=.099&&band>=2&&speed>=16:slide=true
	else:
		held=0.;slide=false
	if slide&&!was:pulse(15)
	# Carry a second thumb's early tap across brake release for up to 140 ms.
	early_nitro=maxf(0.,early_nitro-dt)
	if slide&&nitro_pulse>0.&&gas>=1.45:early_nitro=.14
	if !braking&&early_nitro>0.:
		nitro_pulse=maxf(.055,nitro_pulse)
		early_nitro=0.
	exit_ready=slide&&gas>=1.45&&held>=.4
	if !last_exit&&exit_ticks>0:
		pulse(23);exit_flash=.44
	last_exit=exit_ticks>0
	exit_flash=maxf(0.,exit_flash-dt)
	mask=turn
	if braking:mask|=8 if slide else 4
	elif (v.has("nitro")||nitro_pulse>0.)&&gas>=1.45:mask|=16
	if pickup&&(v.has("item")||item_pulse>0.):mask|=32
	fuel=gas
	hint=timer>0.
	shine(dt)
	queue_redraw()
	return mask

func caption(p:Vector2,text:String,sz:int,tint:Color,latin=false):
	var f=FAST if english||latin else FONT
	var at=p+Vector2(-f.get_string_size(text,0,-1,sz).x*.5,sz*.33)
	draw_string(f,at+Vector2(.6,1),text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,Color("040714"))
	draw_string(f,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,tint)

# ---- 按鍵都是算好的圖（tools/ui/render.py）：平常一張，亮燈一張，按下去亮燈那張疊上來、整顆縮一點。 ----
const ART="res://art/ui/"
const FLAT=Color(1.,1.,1.,1.)
var pics={}
var lit={"stick":0.,"brake":0.,"nitro":0.,"item":0.,"go":0.,"slide":0.}
func pic(name):
	if !pics.has(name):pics[name]=load(ART+name+".png")
	return pics[name]
func shine(dt):
	var want={"stick":mask&3!=0,"brake":mask&12!=0,"nitro":mask&16!=0,"item":mask&32!=0,"go":exit_ready,"slide":slide}
	for key in want:lit[key]=move_toward(lit[key],1. if want[key] else 0.,dt*(16. if want[key] else 7.))
# half 是整張圖的一半相當於幾倍半徑。
func dial(name,p,r,amount,on="",half=1.15,steering_key=false):
	# 用原按鍵的發光圖引導，不加遮罩或第二組操作區。
	if lesson==name||(lesson=="stick"&&steering_key):
		amount=maxf(amount,.49+.25*sin(Time.get_ticks_msec()*.006))
	var e=Vector2.ONE*r*half*(1.-.045*amount)
	var alpha=lerpf(.38,.67,amount) if cockpit&&(name!="item"||steering_key) else 1.
	draw_texture_rect(pic(name),Rect2(p-e,e*2.),false,Color(1.,1.,1.,alpha))
	if amount>.01:draw_texture_rect(pic(on if on else name+"_on"),Rect2(p-e,e*2.),false,Color(1.,1.,1.,amount*alpha))
# 燈環只亮其中一段。角度從正上方順時針算，一圈三十格。
func leds(name,p,r,from,count,tint):
	var a=-PI*.5+from*TAU/30.
	var left=float(count)
	while left>.01:
		var step=minf(left,5.)
		var points=PackedVector2Array([p])
		var spots=PackedVector2Array([Vector2(.5,.5)])
		for i in 7:
			var d=Vector2.from_angle(a+step*TAU/30.*i/6.)
			points.append(p+d*r*1.2);spots.append(Vector2(.5,.5)+d*.5)
		draw_polygon(points,PackedColorArray([tint]),spots,pic(name))
		a+=step*TAU/30.;left-=step
func tick(p,direction,sz,tint):
	draw_set_transform(p,direction,Vector2.ONE)
	draw_texture_rect(pic("tick"),Rect2(-sz*.5,-sz*.5,sz,sz),false,tint)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

func items_tick(game,_dt):
	if !market:
		market=load("res://item_hud32.gd").new()
		market.setup(game)
	market.tick(game,self)
	queue_redraw()

func items_banner():
	return market!=null&&market.banner()

func nitro_label():
	# 第一次教出彎，讓按鍵和提示說的是同一個名字。
	if exit_ready&&lesson!="nitro":return Words.text("出彎","Now",english)
	return Words.text("氮氣","Nitro",english)

func _draw():
	if market:market.mist(self)
	# The floating stick can start anywhere in the left input zone. In the
	# cabin keep its visual at the door so it never floats over the gauges.
	var hub=stick if cockpit else anchor
	var s=button_scale*(.73 if cockpit else 1.)
	var ring=Color(1.,1.,1.,.46) if cockpit else FLAT
	if style!=2:
		# 上緣八格燈：方向打得越多亮越多。
		leds("fuel",hub,106.*s,26,8,ring)
		if band:leds("fuel_on",hub,106.*s,26,band*2,AQUA)
		dial("stick",hub,106.*s,lit.stick)
		dial("knob",hub+deflection*66.*s,44.*s,lit.stick)
	else:
		for sx in [-1,1]:
			var p=hub+Vector2(sx*78.*s,0)
			var down=lit.stick if sx*lock_direction>0 else 0.
			dial("item",p,70.*s,down,"",1.15,true)
			tick(p,0. if sx>0 else PI,54.*s,AQUA.lerp(WHITE,down))
	if exit_ready:
		var axis=(nitro-brake).normalized()
		for j in 3:tick(brake+axis*(104.+j*13.)*s,axis.angle(),17.,Color(LIME,.55+j*.2))
	elif slide:
		var axis=(nitro-brake).normalized()
		tick(brake+axis*112.*s,axis.angle(),18.,AQUA)
	# 甩尾：外圈燈先跑滿，跑滿就是甩起來了。
	if held>0.:leds("fuel_on",brake,91.*s,0,30 if slide else ceili(30.*minf(1.,held/.10)),GOLD)
	dial("brake",brake,91.*s,lit.brake)
	caption(brake,Words.text("甩尾","Drift",english) if slide else Words.text("煞車","Brake",english),14 if cockpit else 19,GOLD.lerp(WHITE,.35) if mask&12 else WHITE)
	# 氮氣：外圈三十格燈就是存量。
	leds("fuel",nitro,78.*s,0,30,ring)
	leds("fuel_on",nitro,78.*s,0,roundi(clampf(fuel,0.,100.)*.3),LIME if exit_ready else AQUA)
	dial("nitro",nitro,78.*s,lit.nitro)
	if lit.go>.01:
		var e=Vector2.ONE*78.*s*1.15
		draw_texture_rect(pic("nitro_go"),Rect2(nitro-e,e*2.),false,Color(1.,1.,1.,lit.go))
	if exit_flash>0.:
		var e=Vector2.ONE*(190.+(.44-exit_flash)*190.)*s
		draw_texture_rect(pic("flare"),Rect2(nitro-e,e*2.),false,Color(LIME,exit_flash*1.8))
	caption(nitro+Vector2(0,11 if cockpit else 15),nitro_label(),14 if cockpit else 16,WHITE)
	if pickup&&market:market.draw(self)
	if hint&&!cockpit&&lesson=="":caption(stick-Vector2(0,148.*s),Words.text("按左右轉向" if style==2 else "左右滑動轉向","Steer",english),14,WHITE)
