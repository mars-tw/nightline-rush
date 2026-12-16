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

func reset():
	fingers.clear();deflection=Vector2.ZERO;slide=false;held=0.;mask=0
	queue_redraw()

func contact(index:int,point:Vector2,pressed:bool,drag:bool=false):
	if !pressed:
		if fingers.get(index)=="stick":deflection=Vector2.ZERO
		fingers.erase(index)
		return
	if !drag:
		if point.x<413&&point.y>419&&!fingers.values().has("stick"):
			fingers[index]="stick"
		elif point.distance_to(brake)<=111:fingers[index]="brake"
		elif point.distance_to(nitro)<=99:fingers[index]="nitro"
		elif pickup&&point.distance_to(item)<=64:fingers[index]="item"
	if fingers.get(index)=="stick":deflection=((point-stick)/86.).limit_length(1.)
	# Sliding the right thumb from the brake to the boost pad is a valid release.
	if fingers.get(index)=="brake"&&point.distance_to(nitro)<=80:fingers[index]="nitro"
	elif fingers.get(index)=="nitro"&&point.distance_to(brake)<=87:fingers[index]="brake"

func sample(dt:float,speed:float,gas:float,gear_item:int,timer:float):
	var v=fingers.values()
	var amount=absf(deflection.x)
	var turn=0
	if amount>.145:
		var band=clampi(ceili((amount-.145)*4.67),1,4)
		turn=(1 if deflection.x<0 else 2)|((4-band)<<6)
	if v.has("brake"):
		held+=dt
		if speed<14:slide=false
		elif held>=.09&&amount>=.32&&speed>=16:slide=true
	else:
		held=0.;slide=false
	mask=turn
	if v.has("brake"):mask|=8 if slide else 4
	elif v.has("nitro")&&gas>=1.45:mask|=16
	if pickup&&v.has("item"):mask|=32
	fuel=gas
	hint=timer>0.
	label=("ITEM|DASH|GUARD|SLOW|FILL|GRIP" if english else "道具|衝刺|護盾|干擾|充能|抓地").split("|")[clampi(gear_item,0,5)]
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
	ring(stick,112.,AQUA,mask&3!=0)
	draw_line(stick-Vector2(81,0),stick+Vector2(81,0),Color("829bb174"),4.,true)
	for sign_x in [-1,1]:
		var p=stick+Vector2(sign_x*83,0)
		draw_polyline(PackedVector2Array([p+Vector2(-12*sign_x,-18),p,p+Vector2(-12*sign_x,18)]),WHITE,4.,true)
	var ball=stick+deflection*72.
	draw_circle(ball,45.,Color("051226b0"),true,-1.,true)
	draw_circle(ball,40.,Color("367591") if mask&3 else Color("42637b"),true,-1.,true)
	draw_arc(ball,39.,0,TAU,60,WHITE,3.,true)
	draw_circle(ball,24.,AQUA if mask&3 else Color("c0d8e6"),true,-1.,true)
	ring(brake,93.,GOLD,bool(mask&12))
	var txt=("DRIFT" if slide else "BRAKE") if english else ("甩尾" if slide else "煞車")
	caption(brake+Vector2(0,-14),txt,32,GOLD if mask&12 else WHITE)
	caption(brake+Vector2(0,28),("RELEASE" if slide else "TURN + HOLD") if english else ("鬆開出彎" if slide else "轉向甩尾"),19,GOLD)
	ring(nitro,80.,AQUA,bool(mask&16))
	if fuel>.2:draw_arc(nitro,86.,-PI*.5,TAU*fuel/100.-PI*.5,80,AQUA,6.,true)
	for j in 2:
		var p=nitro+Vector2(0,j*14.-12)
		draw_polyline(PackedVector2Array([p+Vector2(-22,0),p-Vector2(0,16),p+Vector2(22,0)]),AQUA,7.,true)
	caption(nitro+Vector2(0,32),"NITRO" if english else "氮氣",24,WHITE)
	if pickup:
		ring(item,58.,LIME,bool(mask&32))
		caption(item,label,21,LIME)
	if hint:
		caption(stick-Vector2(0,148),"STEER" if english else "左右滑動轉向",23,WHITE)
		caption(Vector2(720,656),"AUTO THROTTLE    /    TURN + BRAKE TO DRIFT" if english else "自動加速，轉向時按住煞車甩尾",23,WHITE)

