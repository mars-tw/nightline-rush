extends Control
const FAST=preload("res://art/Speed.ttf")
const UI=preload("res://art/Noto.otf")
const LIME=Color("d5fa43")
const ICE=Color("68edff")
const AMBER=Color("ffca50")
const INK=Color("071125d7")
const WHITE=Color("f6faff")
var car=[]
var bits=0
var boost=0.
var turn=0.
var clock=0.
var drift_start=0.
var was_sliding=false
var mobile=false
var english=false
var countdown=0.
var rain=0.
var sweep=0.
var circuit=-1

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(1440,810)

func display(k,input,dt,ride,eta):
	car=k;bits=input;boost=ride.dash;clock+=dt;countdown=eta
	rain=ride.route.rainfall
	circuit=int(ride.route.cfg.track)
	sweep=ride.drift_pull
	var slide=absf(car[4])>.18
	if slide&&!was_sliding:drift_start=car[10]
	was_sliding=slide
	var a=ride.route.heading(k[0]+16.)
	var b=ride.route.heading(k[0]+50.+k[2]*.5)
	turn=lerpf(turn,b-a,1.-exp(-dt*12.))
	queue_redraw()

func plate(x,y,w,h,c,lean=9):
	draw_colored_polygon(PackedVector2Array([Vector2(x+lean,y),Vector2(x+w+lean,y),Vector2(x+w,y+h),Vector2(x,y+h)]),c)

func say(zh,en):return en if english else zh

func word(x,y,t,s,c,font=FAST):
	draw_string(font,Vector2(x+1,y+2),t,HORIZONTAL_ALIGNMENT_LEFT,-1,s,Color("040817dd"))
	draw_string(font,Vector2(x,y),t,HORIZONTAL_ALIGNMENT_LEFT,-1,s,c)

func _draw():
	if car.is_empty():return
	var velocity=clampf((car[2]-32.)/43.,0.,1.)
	var power=minf(1.,velocity*.41+boost*.61+.31*sweep)
	if rain>.12:
		# Thin rain stays outside the central sight line. No particle scene or extra render pass.
		for i in int(78*rain):
			var seed_x=fposmod(float(i)*.618034,1.)
			var phase=fposmod(i*.31416+clock*(1.41+seed_x*.9+velocity*.83),1.)
			var dx=(seed_x-.5)*1750.
			var h=phase*880.-40.
			if absf(dx)<260.&&h>243.&&h<687.:continue
			var drop=Vector2(720.+dx+turn*68.,h)
			draw_line(drop,drop+Vector2(dx*.027*velocity-turn*9.,10.+14.*velocity),Color(.73,.86,1.,.14*rain),1.45)
	if circuit>=15&&countdown<=0.:
		plate(974,156,284,35,INK,7)
		var road=[["星港","Starport"],["霧線","Mistline"],["環灣","Bayside"]][circuit-15]
		var sky=["下雨","rain"] if rain>.51 else (["路面微濕","damp road"] if rain>.10 else ["路面乾","dry road"])
		word(993,181,say(road[0],road[1])+"   "+say(sky[0],sky[1]),18,ICE)
	if power>.03:
		for i in range(42):
			var q=fposmod(i*.618033,1.)
			var ray=Vector2(774. if i%2 else -774.,q*1030.-486.)
			var t=fposmod(i*.437+clock*(1.74+q*1.12),1.)
			var tip=Vector2(720+turn*90,347)+ray*(.71+.41*t)
			draw_line(tip-ray*(.047+power*.187),tip,Color(.65,.9,1.,power*.29*sin(PI*t)),1.+2.*q,true)
	plate(1050,33,254,113,INK,22)
	plate(1050,129,248,12,Color("263244"),2)
	for i in 24:
		if i<car[18]*24:
			var c=ICE if i<15 else (LIME if i<20 else Color("ff5b48"))
			plate(1051+i*10.3,129,8,12,c,2)
	plate(1072,52,45,53,LIME,9)
	draw_string(FAST,Vector2(1086,92),str(int(car[19])),HORIZONTAL_ALIGNMENT_LEFT,-1,38,Color("081026"))
	word(1077,123,"km/h",17,ICE)
	if absf(turn)>.174&&countdown<0.:
		var sign_turn=signf(turn)
		var tint=Color("ff9d50") if absf(turn)>.68 else AMBER
		plate(656,125,123,42,INK)
		for j in range(-1,2):
			var v=Vector2(720+j*29,146)
			draw_polyline(PackedVector2Array([v+Vector2(-sign_turn*7,-13),v+Vector2(sign_turn*7,0),v+Vector2(-sign_turn*7,13)]),tint,6.,true)
	plate(516,698,400,65,INK,12)
	var caption=say("氮氣","Nitro")
	var tint=ICE
	if car[21]>0:caption=say("出彎加速","Exit boost");tint=LIME
	elif was_sliding&&car[24]>0.:
		caption=say("甩尾   %d 公尺","Drift   %d m")%maxf(0,car[10]-drift_start);tint=AMBER
	elif car[16]>.78:caption=say("氮氣噴射中","Nitro on")
	elif car[22]>.26:caption=say("跟車省力中","Slipstream");tint=LIME
	elif bits&4:caption=say("煞車","Brake");tint=AMBER
	word(544,730,caption,26,tint)
	word(842,730,"%03d"%roundi(car[5]),25,WHITE)
	plate(541,741,354,9,Color("394663"),3)
	if car[5]>.4:plate(541,741,3.54*car[5],9,ICE,3)
	if car[24]>0.:
		for i in 10:plate(708+i*10,716,7,13,AMBER if car[24]*10>i else Color("404450"),3)
	if !mobile:
		for pair in [[1,50,60,"A"],[2,118,60,"D"],[4,981,83,"S"],[8,1072,152,say("空白鍵","Space")],[16,1232,142,"Shift"]]:
			var active=bits&pair[0]
			var x=pair[1]
			plate(x,712,pair[2],43,Color("182b38f1") if active else INK,8)
			if active:plate(x,752,pair[2],4,LIME,1)
			var w=FAST.get_string_size(pair[3],0,-1,22).x
			word(x+(pair[2]-w)*.5+4,741,pair[3],22,LIME if active else WHITE)
		for a in [[78,"轉向","Steer"],[1005,"煞車","Brake"],[1130,"甩尾","Drift"],[1285,"氮氣","Nitro"]]:
			word(a[0],700,a[2] if english else a[1],18,WHITE,FAST if english else UI)

