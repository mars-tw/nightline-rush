# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
const Words=preload("res://world_locale.gd")
const SHEET=preload("res://art/items32/night_market.png")
const NAMES=[
	["道具","Item"],["珍奶","Milk tea"],["鹹酥雞","Smoke"],["拖吊車","Tow"],["違停錐","Cones"],
	["廟會鞭炮","Crackers"],["增壓渦輪","Turbo"],["青龍盾","Guard"],["救車電池","Recharge"],
	["金輪","Hot tire"],["吸箱磁鐵","Magnet"],["祈福燈","Lantern"],["雷公閃電","Bolt"]]
const ORIGIN={"drift":["甩尾獎勵","Drift"],"jump":["跳台獎勵","Jump"],"cut":["密道獎勵","Shortcut"]}
const TIPS=[
	["撞開發光箱，點圖示用道具","Hit a crate, then tap the icon"],
	["灑一地珍奶，後車會打滑","Spill tea to slow a rival"],
	["油煙擋住後車視線","Smoke out the car behind"],
	["拖慢前車，吸走氮氣","Drain nitro from the car ahead"],
	["放下兩支路錐擋車","Drop two cones behind you"],
	["轟前面兩台車","Blast the next two cars"],
	["全力衝刺","Surge ahead"],
	["擋攻擊、清油煙","Block hits and clear smoke"],
	["補滿氮氣","Refill your nitro"],
	["出彎加速，短暫防護","Shielded exit boost"],
	["隔著車道也能撿箱","Grab crates across lanes"],
	["開盾衝刺","Boost with a shield"],
	["電領先車，自己加速","Zap the leader and boost"]]
var road=preload("res://item_road32.gd").new()
var last=-1
var primary=0
var reserve=0
var gain=0
var new_spare=false
var roll_at=-99.
var source=""
var callout=""
var call_id=0
var call_at=-99.
var warning=false
var time=0.
var fog=0.
var magnet=0.
var mid=Vector2.ZERO
var prompt=""
var en=0
var roller=0
var frame=StyleBoxTexture.new()

func setup(g):
	road.setup(g.world)
	frame.texture=preload("res://art/ui/hud.png")
	frame.set_texture_margin_all(28)
	frame.axis_stretch_horizontal=StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	frame.axis_stretch_vertical=StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	en=int(g.lang==1)
	mid=Vector2(g.kit.size.x*.5,g.kit.safe.y+76.)

func who(g,i):
	if i==g.player:return Words.pair(["你","You"],en==1)
	return g.world.racer(g.packet.grid[i],i)

func event(g,pad,e):
	var actor=int(e[2])
	var target=int(e[3])
	var id=int(e[4])
	if actor!=g.player&&target!=g.player:return
	var title=Words.pair(NAMES[id],en==1)
	var from=who(g,actor)
	var to=who(g,target) if target>=0 else ""
	if e[1]=="get":
		gain=id
		new_spare=reserve==id
		roll_at=float(e[0])
		roller=0
		var crate=e[5] is Array
		source=Words.pair(["拿到","Got"],en==1) if crate else Words.pair(ORIGIN[e[5]],en==1)
		if crate&&g.world.course:road.smash(g.world.course,e[5][1],e[5][2],g.pos[g.player][0])
		pad.pulse(28)
		g.sound.item_cue("box" if crate else "special",id)
		return
	warning=target==g.player
	call_id=id
	call_at=float(e[0])
	match str(e[1]):
		"full":callout=Words.pair(["兩格都滿了，先用一個吧","Both slots full. Tap to use one."],en==1)
		"wait":callout=Words.pair(["現在用不到，先留著","No target yet. Item kept."],en==1)
		"use":callout=Words.pair(["%s用了%s","%s used %s"],en==1)%[from,title]
		"hit":
			if target==g.player:
				callout=Words.pair(["%s用%s打中你","%s hit you with %s"],en==1)%[from,title]
				pad.pulse(41)
			else:
				callout=Words.pair(["你的%s打中%s","Your %s hit %s"],en==1)%[title,to]
				pad.pulse(19)
		"guard":callout=Words.pair(["%s擋下%s的%s","%s blocked %s’s %s"],en==1)%[to,from,title]
	g.sound.item_cue(str(e[1]),id)

func tick(g,pad):
	if !g.snap.has("items32"):return
	var state=g.snap.items32
	var me=state.gear[g.player]
	var n=int(g.snap.tick)
	# 以模擬時間帶動轉盤；封包跳格只補事件一次，暫停不會自行耗完特效。
	time=n+clampf(float(g.packet_age)*20.,0.,.98)
	primary=int(g.snap.cars[g.player][6])
	reserve=int(me[0]);fog=me[1];magnet=me[3]
	if n>last:
		for e in state.log:
			if e[0]>last:event(g,pad,e)
		last=n
	var age=time-roll_at
	if age>=12.&&roller<5:
		roller=5
		g.sound.item_cue("got",gain)
		pad.pulse(12)
	elif age<12.&&age>roller*3.:
		roller+=1
		g.sound.item_cue("roll",gain)
	prompt=""
	if g.countdown< -1.4:
		var d=g.pos[g.player][0]
		if !g.packet.cfg.boxes32.is_empty():
			var left=g.packet.cfg.boxes32[0][0]-d
			if left>0.&&left<170.:prompt=Words.pair(TIPS[0],en==1)
		for row in g.packet.cfg.ramps32:
			if row[0]-d<129&&row[0]-d>7:
				prompt=Words.pair(["靠左衝跳台","Ramp on the left"],en==1) if row[1]<0 else Words.pair(["靠右衝跳台","Ramp on the right"],en==1)
	road.draw(g,state,time)

func banner():
	return time-roll_at<37.||time-call_at<32.||prompt!=""

func icon(pad,id,p,sz):
	if id<1:return
	var j=id-1
	var region=Rect2(Vector2(j%4,floori(j/4.))*.25+Vector2.ONE*.003,Vector2.ONE*.244)
	region.position*=SHEET.get_size()
	region.size*=SHEET.get_size()
	pad.draw_texture_rect_region(SHEET,Rect2(p-Vector2.ONE*sz*.5,Vector2.ONE*sz),region)

func plate(pad,w,h):
	pad.draw_set_transform(mid,0.,Vector2.ONE/3.)
	pad.draw_style_box(frame,Rect2(-1.5*w,-1.5*h,3.*w,3.*h))
	pad.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

func mist(pad):
	if fog<=0.:return
	var field=pad.field
	var t=1.-fog/25.
	var src=Rect2(SHEET.get_size()*.752,SHEET.get_size()*.244)
	for j in 3:
		var point=field*Vector2(.32+.18*j,.51+cos(t+float(j)*2.)*.07)
		var wh=Vector2(field.y*1.13,field.y*.81)
		pad.draw_texture_rect_region(SHEET,Rect2(point-wh*.5,wh),src,Color(1.,1.,1.,.65*smoothstep(0.,.22,1.-t)))

func dial(pad):
	var s=pad.button_scale
	var center=pad.item
	var side=1. if pad.mirrored else -1.
	var age=time-roll_at
	var spinning=age<12.
	var ready=primary!=0&&(!spinning||new_spare)
	var bright=.68+.21*sin(time*.45)
	if ready:
		var extent=Vector2.ONE*(86.+28.*bright)*s
		pad.draw_texture_rect(pad.pic("flare"),Rect2(center-extent,extent*2.),false,Color(.28,1.,.94,.75))
	pad.dial("item",center,68.*s,maxf(pad.lit.item,bright if ready else 0.))
	if ready:
		icon(pad,primary,center-Vector2(0,10*s),(75.-5.*pad.lit.item)*s)
		pad.caption(center+Vector2(0,42.*s),Words.pair(NAMES[primary],en==1),15,pad.WHITE)
	else:
		pad.caption(center,Words.pair(["抽取中","Rolling"],en==1) if spinning else Words.pair(NAMES[0],en==1),15,pad.LIME)
	var extra=center+Vector2(133.*side,-13.)*s
	pad.dial("item",extra,47.*s,.64 if reserve else 0.)
	if reserve&&(!spinning||!new_spare):icon(pad,reserve,extra,66.*s)
	else:pad.caption(extra,Words.pair(["備用","Spare"],en==1),14,pad.AQUA)
	if magnet>0.:pad.caption(extra+Vector2(0,68.*s),Words.pair(["吸箱 %d 秒","Magnet %ds"],en==1)%ceili(magnet*.05),14,pad.LIME)

func draw(pad):
	dial(pad)
	var age=time-roll_at
	var action=time-call_at<32.&&call_at>=roll_at
	if age<12.:
		plate(pad,172,48)
		# 捲軸按固定節奏逐格減速，停在伺服器已判定的道具。
		var stop=age*1.45-age*age*.05
		var scroll=(stop/10.2)*10.
		for j in range(-1,2):
			var i=posmod(gain-1+(floori(scroll)+j-10)*5,12)+1
			var dx=j-fposmod(scroll,1.)
			icon(pad,i,mid+Vector2(dx*36.,0.),36.-minf(15.,absf(dx)*13.))
	elif action:
		var width=minf(354.,pad.field.x*.5)
		plate(pad,width,39.)
		icon(pad,call_id,mid+Vector2(25.-width*.5,0),29.)
		var f=pad.FAST if en else pad.FONT
		var sz=clampi(floori(17.*(width-54.)/maxf(f.get_string_size(callout,0,-1,17).x,1.)),13,17)
		pad.caption(mid+Vector2(15.,0.),callout,sz,Color("ffa275") if warning else pad.LIME)
	elif age<37.:
		plate(pad,276.,52.)
		icon(pad,gain,mid-Vector2(109.,0.),43.)
		pad.caption(mid+Vector2(20.,-10.),source+"  "+Words.pair(NAMES[gain],en==1),17,pad.LIME)
		pad.caption(mid+Vector2(20.,11.),Words.pair(TIPS[gain],en==1),15,pad.WHITE)
	elif prompt!="":
		plate(pad,268.,38.)
		pad.caption(mid,prompt,16,pad.AQUA)
