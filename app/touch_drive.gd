extends Control
# Each touch owns a control until release. The steering thumb can stray beyond its ring.
const FAST=preload("res://art/Speed.ttf")
const FONT=preload("res://art/Noto.otf")
const WHITE=Color("f4f8ff")
const AQUA=Color("55eeff")
const GOLD=Color("ffb35b")
const LIME=Color("d5fa43")
const BG=Color("081223ce")
var stick=Vector2(172,627)
var brake=Vector2(1110,649)
var nitro=Vector2(1300,577)
var item=Vector2(1290,407)
var fingers={}
var deflection=Vector2.ZERO
var held=0.
var slide=false
var english=false
var pickup=false
var label=""
var mask=0
var fuel=0.
var hint=true

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(1440,810)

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

func arrange(prefs:Dictionary,margin:Vector2):
	reset()
	style=clampi(int(prefs.get("style",0)),0,2)
	response=clampi(int(prefs.get("response",1)),0,2)
	layout=clampi(int(prefs.get("layout",1)),0,2)
	haptics=prefs.get("haptics",true)
	mirrored=prefs.get("mirrored",false)
	pad_margin=margin
	var x=clampf(margin.x*.79,0.,maxf(0.,margin.x-12.))
	var y=clampf(margin.y*.74,0.,margin.y)
	var inward=(layout-1)*28.
	button_scale=[.91,1.,1.09][layout]
	stick=Vector2(174-x+inward,620+y-inward*.37)
	brake=Vector2(1110+x-inward*(1.12 if inward<0. else 1.65),635+y-inward*.38)
	nitro=Vector2(1297+x-inward*.64,553+y-inward*.34)
	item=nitro-Vector2(0,167*button_scale)
	if mirrored:
		for p in ["stick","brake","nitro","item"]:
			set(p,Vector2(1440-get(p).x,get(p).y))
		item=Vector2(brake.x+92,448+y)
	anchor=stick
	origin=stick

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
		var dx=1440-point.x if mirrored else point.x
		if dx<413&&point.y>430&&"stick" not in fingers.values():
			owner="stick"
			origin=point if style==0 else stick
			anchor=origin.clamp(stick-Vector2(32,50),stick+Vector2(32,51))
		elif point.distance_to(brake)<=108*button_scale:owner="brake"
		elif point.distance_to(nitro)<=96*button_scale:owner="nitro"
		elif pickup&&point.distance_to(item)<=70*button_scale:owner="item"
		if owner==""||owner in fingers.values():return
		fingers[index]=owner
		pressed_bits|={"stick":0,"brake":4,"nitro":16,"item":32}[owner]
	if owner=="stick":
		# Ignore vertical thumb travel. A floating stick follows the thumb beyond full lock.
		var travel=[106.,86.,65.][response]*button_scale
		var x=point.x-origin.x
		if style==0&&absf(x)>travel:
			origin.x=point.x-signf(x)*travel
			anchor.x=clampf(origin.x,stick.x-32,stick.x+32)
		if style==2:
			x=signf(x)*travel if absf(x)>10 else 0.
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
	if haptics&&OS.get_name()=="iOS":Input.vibrate_handheld(ms)

func sample(dt:float,speed:float,gas:float,gear_item:int,timer:float,exit_ticks:float=0.):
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
	label=("Item|Dash|Shield|Slow|Refill|Grip" if english else "道具|衝刺|護盾|干擾|充能|抓地").split("|")[clampi(gear_item,0,5)]
	queue_redraw()
	return mask

func caption(p:Vector2,text:String,sz:int,tint:Color,latin=false):
	var f=FAST if english||latin else FONT
	var offset=Vector2(-f.get_string_size(text,0,-1,sz).x*.5,sz*.33)
	draw_string(f,p+offset+Vector2(1,2),text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,Color("040714"))
	draw_string(f,p+offset,text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,tint)

func ring(p:Vector2,r:float,tint:Color,pressed:bool):
	draw_circle(p,r+5.,Color("03081770"),true,-1.,true)
	draw_circle(p,r,BG.lerp(Color(tint,.82),.33 if pressed else .04),true,-1.,true)
	draw_arc(p,r,0,TAU,80,Color(tint,1. if pressed else .67),5. if pressed else 3.,true)
	draw_arc(p,r-8.,PI*1.13,PI*1.88,48,Color(WHITE,.32),1.8,true)

func _draw():
	if style!=2:
		ring(anchor,106.*button_scale,AQUA,mask&3!=0)
		draw_line(anchor-Vector2(80,0),anchor+Vector2(80,0),Color("829bb174"),4.,true)
		var ball=anchor+deflection*66.*button_scale
		draw_circle(ball,44.,Color("0a1625db"),true,-1.,true)
		draw_circle(ball,39.,Color("29768b") if mask&3 else Color("42637b"),true,-1.,true)
		draw_arc(ball,39.,0,TAU,56,WHITE,3.,true)
		draw_circle(ball,22.,AQUA if mask&3 else Color("c0d8e6"),true,-1.,true)
		for i in 4:
			draw_arc(anchor,112*button_scale,PI*1.28+i*.36,PI*1.28+i*.36+.31,12,AQUA if i<band else Color("8bafcc68"),5.,true)
	for sx in [-1,1]:
		var p=anchor+Vector2(sx*78*button_scale,0)
		if style==2:ring(p,66*button_scale,AQUA,sx*lock_direction>0)
		if sx*deflection.x<.45||style==2:
			draw_polyline(PackedVector2Array([p+Vector2(-12*sx,-18),p,p+Vector2(-12*sx,18)]),WHITE,4.,true)
	ring(brake,91.*button_scale,GOLD,bool(mask&12))
	if exit_ready:
		var axis=(nitro-brake).normalized()
		for j in 3:
			var tip=brake+axis*(91.+j*11.)*button_scale
			draw_polyline(PackedVector2Array([tip-axis.rotated(-.73)*9.,tip,tip-axis.rotated(.73)*9.]),Color(LIME,.53+j*.16),3.,true)
	if held>0.&&!slide:draw_arc(brake,97*button_scale,-PI*.5,-PI*.5+TAU*minf(1.,held/.10),50,GOLD,6.,true)
	if slide&&!exit_ready:
		var path=(nitro-brake).normalized()
		var pos=brake+path*106*button_scale
		draw_polyline(PackedVector2Array([pos-path.rotated(-.85)*15,pos,pos-path.rotated(.85)*15]),AQUA,5.,true)
	var txt=("Drift" if slide else "Brake") if english else ("甩尾" if slide else "煞車")
	caption(brake+Vector2(0,-14),txt,32,GOLD if mask&12 else WHITE)
	caption(brake+Vector2(0,28),("then nitro" if slide else "turn + hold") if english else ("滑向氮氣" if slide else "轉向甩尾"),19,GOLD)
	ring(nitro,78.*button_scale,LIME if exit_ready else AQUA,bool(mask&16))
	if exit_ready:draw_arc(nitro,91.*button_scale,0.,TAU,48,Color(LIME,.64),3.,true)
	if exit_flash>0.:draw_arc(nitro,89.*button_scale+(.44-exit_flash)*25.,0.,TAU,72,Color(LIME,exit_flash*2.),6.,true)
	if fuel>.2:draw_arc(nitro,84.*button_scale,-PI*.5,TAU*fuel/100.-PI*.5,80,AQUA,6.,true)
	for j in 2:
		var p=nitro+Vector2(0,j*14.-12)
		draw_polyline(PackedVector2Array([p+Vector2(-22,0),p-Vector2(0,16),p+Vector2(22,0)]),AQUA,7.,true)
	caption(nitro+Vector2(0,32),("Now" if english else "出彎") if exit_ready else ("Nitro" if english else "氮氣"),24,WHITE)
	if pickup:
		ring(item,58.*button_scale,LIME,bool(mask&32))
		caption(item,label,21,LIME)
	if hint:
		caption(stick-Vector2(0,148),"Steer" if english else ("輕點左右轉向" if style==2 else "左右滑動轉向"),23,WHITE)
		caption(Vector2(720,656),"Throttle is automatic. Hold the brake while turning to drift." if english else "自動加速，轉向時按住煞車甩尾",23,WHITE)

