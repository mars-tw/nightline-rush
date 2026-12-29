extends Control
const Words=preload("res://world_locale.gd")
const FAST=preload("res://art/Speed.ttf")
const UI=preload("res://art/Noto.otf")
const LIME=Color("d5fa43")
const ICE=Color("68edff")
const AMBER=Color("ffca50")
const BOX_ART=preload("res://art/ui/hud.png")
const BAR=preload("res://art/ui/bar.png")
const BAR_ON=preload("res://art/ui/bar_on.png")
const DROPS=preload("res://art/ui/rain.png")
const TICK=preload("res://art/ui/tick.png")
var box:StyleBoxTexture
const WHITE=Color("f6faff")
var car=[]
var bits=0
var boost=0.
var turn=0.
var clock=0.
var drift_start=0.
var was_sliding=false
var english=false
var countdown=0.
var rain=0.
var sweep=0.
var circuit=-1
var cockpit=false
const REDLINE_RPM=8000

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	box=StyleBoxTexture.new()
	box.texture=BOX_ART
	box.set_texture_margin_all(30)
	box.axis_stretch_horizontal=StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	box.axis_stretch_vertical=StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
var k
func fit(kit):
	k=kit;size=kit.size

func display(k,input,dt,ride,eta):
	car=k;bits=input;boost=ride.dash;clock+=dt;countdown=eta
	cockpit=ride.cockpit
	rain=ride.route.rainfall
	circuit=int(ride.route.cfg.track)
	sweep=ride.drift_pull
	var slide=absf(car[4])>.18
	if slide&&!was_sliding:drift_start=car[10]
	was_sliding=slide
	var a=ride.route.route_heading(k[0]+16.)
	var b=ride.route.route_heading(k[0]+50.+k[2]*.5)
	turn=lerpf(turn,wrapf(b-a,-PI,PI),1.-exp(-dt*12.))
	queue_redraw()

# 儀表框。圖是三倍大，畫的時候縮回來。
func panel(x,y,w,h):
	draw_set_transform(Vector2(x,y),0.,Vector2.ONE/3.)
	draw_style_box(box,Rect2(0.,0.,w*3.,h*3.))
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
# 燈條：一格一格亮。cells 是整條幾格（圖裡有三十格），from 到 to 亮。
func strip(x,y,w,h,cells):draw_texture_rect_region(BAR,Rect2(x,y,w,h),Rect2(0.,0.,cells*20.,24.))
func shine(x,y,w,h,cells,from,to,tint):
	if to<=from:return
	draw_texture_rect_region(BAR_ON,Rect2(x+w*from/cells,y,w*(to-from)/cells,h),Rect2(from*20.,0.,(to-from)*20.,24.),tint)

func say(zh,en):return Words.text(zh,en,english)

func word(x,y,t,s,c,font=FAST):
	draw_string(font,Vector2(x+1,y+2),t,HORIZONTAL_ALIGNMENT_LEFT,-1,s,Color("040817dd"))
	draw_string(font,Vector2(x,y),t,HORIZONTAL_ALIGNMENT_LEFT,-1,s,c)

func tachometer(x,y,width):
	var rev=clampi(ceili(car[18]*20.),0,20)
	strip(x,y,width,7,20)
	shine(x,y,width,7,20,0,mini(rev,12),ICE)
	shine(x,y,width,7,20,12,mini(rev,16),LIME)
	shine(x,y,width,7,20,16,rev,Color("ff5b48"))

func binnacle():
	# The steering wheel's lower spoke has room for an instrument strip.
	# On narrow phones shift away from the brake thumb (also left-handed).
	var pad=k.g.pad
	var side=pad.button_scale
	var left=k.safe.x+8.+(347. if pad.mirrored else 245.)*side
	var right=size.x-k.safe.z-8.-(245. if pad.mirrored else 347.)*side
	var width=clampf(right-left,214.,324.)
	var x=roundf(clampf((size.x-width)*.5,left,maxf(left,right-width)))
	var y=size.y-maxf(k.safe.w,6.)-43.
	return Rect2(x,y,width,42.)

func drive_cluster(caption,tint):
	var rect=binnacle()
	var x=rect.position.x
	var y=rect.position.y
	var width=rect.size.x
	panel(x,y,width,rect.size.y)
	var speed=str(int(car[2]*3.6))
	# Arcade publishes normalized crank speed, including the shift drop
	# and wheel slip. The redline on this motorsport display is 8000 RPM.
	var rpm=str(roundi(clampf(car[18],0.,1.)*REDLINE_RPM))
	word(x+8,y+27,str(int(car[19])),22,LIME)
	word(x+73.-FAST.get_string_size(speed,0,-1,26).x,y+27,speed,26,WHITE)
	word(x+77,y+25,"km/h",12,ICE)
	word(x+153.-FAST.get_string_size(rpm,0,-1,17).x,y+26,rpm,17,AMBER if car[18]<.91 else Color("ff6552"))
	word(x+157,y+25,"RPM",12,ICE)
	tachometer(x+9,y+30,170)
	var fuel=str(roundi(car[5]))
	var fx=x+width-9.-FAST.get_string_size(fuel,0,-1,14).x
	var gx=x+190.
	var gw=width-199.
	var f=FAST if english else UI
	if f.get_string_size(caption,0,-1,13).x>fx-gx-3.:caption=say("氮氣","Nitro")
	if f.get_string_size(caption,0,-1,13).x<=fx-gx-3.:word(gx,y+22,caption,13,tint,f)
	word(fx,y+22,fuel,14,WHITE)
	strip(gx,y+26,gw,7,30)
	shine(gx,y+26,gw,7,30,0,clampi(roundi(car[5]*.3),0,30),LIME if car[21]>0 else ICE)
	if car[24]>0.:shine(gx,y+33,gw,5,30,0,clampi(ceili(30.*minf(1.,car[24])),0,30),AMBER)

func _draw():
	if car.is_empty()||!k:return
	var velocity=clampf((car[2]-32.)/43.,0.,1.)
	var w=size.x
	var h=size.y
	# 雨：算好的水滴圖往下捲，兩層速度不同。畫面中間留空，不擋視線。
	if rain>.12&&!cockpit:
		for layer in 2:
			var cell=Vector2(128.,256.)*(1.+.45*layer)
			var fall=fposmod(clock*(620.+260.*layer+380.*velocity),cell.y)
			for column in ceili(w/cell.x)+1:
				var at=column*cell.x
				if absf(at+cell.x*.5-w*.5)<w*.17:continue
				for row in ceili(h/cell.y)+1:draw_texture_rect(DROPS,Rect2(Vector2(at,row*cell.y+fall-cell.y),cell),false,Color(1.,1.,1.,(.34-.10*layer)*rain))
	# 右上：檔位、時速、轉速
	var x=k.right()-50.-8.-124.
	var y=k.safe.y+8.
	if !cockpit:
		panel(x-2,y,124,48)
		word(x+8,y+32,str(int(car[19])),26,LIME)
		var speed=str(int(car[2]*3.6))
		word(x+80-FAST.get_string_size(speed,0,-1,32).x,y+33,speed,32,WHITE)
		word(x+85,y+32,"km/h",13,ICE)
		tachometer(x+6,y+37,108)
	if circuit>=15&&countdown<=0.:
		var sky=["下雨","Rain"] if rain>.51 else (["路面微濕","Damp road"] if rain>.10 else ["路面乾","Dry road"])
		word(x+8,y+66,say(sky[0],sky[1]),13,ICE,FAST if english else UI)
	if absf(turn)>.174&&countdown<0.:
		var way=signf(turn)
		var tint=Color("ff9d50") if absf(turn)>.68 else AMBER
		# 優先佔用提示列；有避障或碰撞訊息時才退到下一列。
		var labels=k.g.meta
		var busy=labels.get("hit_left",0.)>0.||(labels.has("radio")&&labels.radio.visible&&labels.radio.text!="")
		var arrow_y=k.safe.y+(151. if busy else 121.)
		for j in range(-1,2):
			draw_set_transform(Vector2(w*.5+j*19,arrow_y),0. if way>0. else PI,Vector2.ONE)
			draw_texture_rect(TICK,Rect2(-12.,-12.,24.,24.),false,tint)
		draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
	# 下面中間：氮氣和甩尾
	var gw=minf(210.,w*.26)
	var gx=w*.5-gw*.5
	var gy=h-maxf(k.safe.w,6.)-38.
	var caption=say("氮氣","Nitro")
	var tint=ICE
	if car[21]>0:caption=say("出彎加速","Exit boost");tint=LIME
	elif was_sliding&&car[24]>0.:caption=say("甩尾 %d 公尺","Drift %d m")%maxf(0,car[10]-drift_start);tint=AMBER
	elif car[16]>.78:caption=say("氮氣噴射中","Nitro on")
	elif car[22]>.26:caption=say("跟車省力中","Slipstream");tint=LIME
	elif bits&4:caption=say("煞車","Brake");tint=AMBER
	if cockpit:
		drive_cluster(caption,tint)
		return
	panel(gx-10,gy,gw+20,36)
	word(gx+2,gy+17,caption,14,tint)
	word(gx+gw-26,gy+17,str(roundi(car[5])),14,WHITE)
	strip(gx,gy+20,gw,8,30)
	shine(gx,gy+20,gw,8,30,0,clampi(roundi(car[5]*.3),0,30),LIME if car[21]>0 else ICE)
	if car[24]>0.:shine(gx,gy+27,gw,6,30,0,clampi(ceili(30.*minf(1.,car[24])),0,30),AMBER)
