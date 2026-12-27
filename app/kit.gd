# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
# 版面工具。所有頁面用「點」排，每一台手機上的字和按鈕都是同樣大小，不把整張畫面等比縮小。
# 字最小 12，內文 15。按鈕高 48 以上，彼此隔 8 以上。放不下就捲動，不縮字。
const WHITE=Color("f6f8ff")
const HINT=Color("b7c5df")
const INK=Color("080d19")
const PANEL=Color("1a2740f8")
const DEEP=Color("0b1424f2")
const LIME=Color("d5fa43")
const CORAL=Color("ff8a70")
const GOLD=Color("ffcd6b")
const AQUA=Color("75ecfa")
const GAP=8
const HIT=48
const BAR=52
const RAIL=80
const NOTE=13
const BODY=15
const HEAD=20
var g
var size=Vector2(844,390)
var safe=Vector4()
var unit=1.
var roomy=false
var body=Rect2()
# 測試可以指定一台手機的點數和安全範圍。
var force=Vector2.ZERO
var force_safe=Vector4()

func init(game):
	g=game
	return self

func measure():
	var seen:Vector2=g.get_viewport().get_visible_rect().size
	var px=Vector2(DisplayServer.window_get_size())
	if px.x<=0.||px.y<=0.:px=seen
	var dense=1.
	match OS.get_name():
		"Android":dense=maxf(1.,DisplayServer.screen_get_dpi()/160.)
		"iOS","Web":dense=maxf(1.,DisplayServer.screen_get_scale())
		_:dense=maxf(.5,px.y/414.)
	var pt=px/dense
	var inset=Vector4()
	if force!=Vector2.ZERO:
		pt=force;inset=force_safe
	elif OS.get_name() in ["iOS","Android"]:
		var r=DisplayServer.get_display_safe_area()
		inset=Vector4(r.position.x,r.position.y,px.x-r.end.x,px.y-r.end.y)/dense
	elif force_safe!=Vector4():inset=force_safe
	for i in 4:inset[i]=clampf(inset[i],0.,80.)
	# 平板拿得比較遠，整體放大四分之一。
	roomy=minf(pt.x,pt.y)>=600.
	var zoom=1.25 if roomy else 1.
	size=pt/zoom
	safe=inset/zoom
	unit=seen.y/size.y
	return size

func left():return safe.x+10.
func right():return size.x-maxf(safe.z,2.)-10.
func bottom():return size.y-maxf(safe.w,4.)-4.

# ---- 頁框 ----
# 上面一條：左邊返回，中間標題，右邊金幣材料。tab 是左側主選單的第幾格，-1 代表子頁面。
func frame(title,back=null,tab=-1,money=true,bar_color=Color("080e1bf2")):
	var x=left()
	if tab>=0:
		rail(tab)
		x+=RAIL
	if bar_color.a>0.:g.block(0 if tab<0 else safe.x+10+RAIL-6,0,size.x,safe.y+BAR,bar_color)
	if tab<0:g.block(-200,0,200,safe.y+BAR,bar_color)
	if back is Callable:
		var b=place(g.tr2("‹ 返回","‹ Back"),back,Rect2(x,safe.y+2,84,HIT),"quiet",15)
		b.set_meta("say",g.tr2("返回","Back"))
		x+=92
	var limit=right()
	if tab>=0:
		var gear=Rect2(limit-(84 if g.lang else 64),safe.y+2,84 if g.lang else 64,HIT)
		g.txt(0,0,gear.size.x,HIT-1,g.tr2("設定","Settings"),15,WHITE,false,1,metal(gear,g.settings,"tab","key",g.tr2("設定","Settings"))).clip_text=false
		limit-=98 if g.lang else 76
	if money&&!g.p.is_empty():
		# 標題比較重要，放不下時先收掉金幣和材料。
		var purse=g.tr2("金幣 ","Credits ")+short(g.p.gold)+"    "+g.tr2("材料 ","Materials ")+short(g.p.metal)
		var w=g.UI.get_string_size(purse,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+4.
		if g.UI.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+w+12.<=limit-x:
			g.txt(limit-w,safe.y+4,w,HIT-4,purse,14,GOLD,false,2)
			limit-=w+10.
	var head=g.txt(x,safe.y+4,maxf(60.,limit-x),HIT-4,title,18,WHITE)
	head.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	body=Rect2(left()+(RAIL if tab>=0 else 0),safe.y+BAR+6,0,0)
	body.end=Vector2(right(),bottom())
	return body
# 展示車的文字只放在上面的儀表列。車名、級距和說明各自在自己的那一行量字寬。
# 遇到特別長的英文就多留一行底板，不把字擠到車身上。
func spec_row(frame_box:Rect2,first,second,sz,small,ink,accent):
	var main_w=g.UI.get_string_size(g.latin(first),0,-1,sz).x+2.
	var detail_w=g.UI.get_string_size(g.latin(second),0,-1,small).x+2.
	while main_w+detail_w+12.>frame_box.size.x&&sz>13:
		sz-=1
		main_w=g.UI.get_string_size(g.latin(first),0,-1,sz).x+2.
	var wrap=main_w+detail_w+12.>frame_box.size.x
	var after=frame_box.size.y if wrap else 0.
	if wrap:
		g.block(body.position.x-6,body.position.y-6,body.size.x+14,after,INK)
		body.position.y+=after
		body.size.y-=after
	var a=g.txt(frame_box.position.x,frame_box.position.y,main_w,frame_box.size.y,first,sz,ink)
	var b=g.txt(frame_box.end.x-detail_w,frame_box.position.y+after,detail_w,frame_box.size.y,second,small,accent,false,2)
	a.set_meta("spec",true);b.set_meta("spec",true)
	return [a,b,after]

func showroom(title,finish,score,note,back,accent=GOLD,tab=-1):
	frame("",back,tab,false,INK)
	var x=body.position.x+(92. if back is Callable else 0.)
	var tail=(98. if g.lang else 76.) if tab>=0 else 0.
	var top=Rect2(x,safe.y+2.,right()-x-tail,25.)
	var first=spec_row(top,title,score,18,14,WHITE,LIME)
	top.position.y+=25.+first[2]
	top.size.y=23.
	var second=spec_row(top,finish,note,14,13,AQUA,accent)
	return [first[0],first[1],second[0],second[1]]

# 用輪距與車長決定取景，攝影機對準操作列和說明板之間的空位。
func park(zone,plan):
	aim(zone,.5)
	var eye=g.world.camera
	var height=minf(size.y,size.x*9./16.)
	var across=Vector2(plan.width,plan.length).length()*.01+.42
	var span=maxf(across*height/zone.size.x,(plan.height*.01+.96)*height/maxf(90.,zone.size.y))
	var center=Vector3(0.,plan.height*.005+(zone.get_center().y-size.y*.5)*span/height,0.)
	eye.fov=28.
	eye.position=center+Vector3(.92,.20,1.).normalized()*span/(2.*tan(deg_to_rad(14.)))
	eye.look_at(center)

# 左邊的導覽是一塊碳纖儀表板，五顆按鍵各有自己的圖示，選中的那顆會亮燈。
# 圖都是 Blender 算的（tools/ui/render.py），做成三倍大，畫的時候縮三分之一。
const ART="res://art/ui/"
const FINE=1./3.
# 介面圖讀過就留著。每次換頁重讀，光導覽那排就要三十毫秒。
var shelf={}
func art(name):
	if !shelf.has(name):shelf[name]=load(ART+name+".png")
	return shelf[name]
func tile(name,rect,parent=null):
	var v=TextureRect.new()
	v.texture=art(name)
	v.stretch_mode=TextureRect.STRETCH_TILE
	v.mouse_filter=Control.MOUSE_FILTER_IGNORE
	(parent if parent else g.ui).add_child(v)
	v.scale=Vector2.ONE*FINE
	v.position=rect.position;v.size=rect.size/FINE
	return v
# 比賽畫面的資訊框，和首頁同一套碳纖加金屬。
func glass(rect):
	var v=plate(g.ui,"hud",rect.size,30)
	v.position=rect.position
	return v
func plate(parent,name,size_pt,edge=48):
	var v=NinePatchRect.new()
	v.texture=art(name)
	for side_name in ["left","right","top","bottom"]:v.set("patch_margin_"+side_name,edge)
	v.axis_stretch_horizontal=NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	v.axis_stretch_vertical=NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	v.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(v)
	v.scale=Vector2.ONE*FINE
	v.size=size_pt/FINE
	return v
# 一條燈：底下是沒亮的，上面亮的部分用外框寬度裁。回傳那個外框。
func led_bar(rect,tint):
	var parts=[]
	for name in ["bar","bar_on"]:
		var v=TextureRect.new()
		v.texture=art(name)
		v.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		v.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		v.mouse_filter=Control.MOUSE_FILTER_IGNORE
		v.size=rect.size
		parts.append(v)
	parts[0].position=rect.position
	g.ui.add_child(parts[0])
	var frame_box=Control.new()
	frame_box.clip_contents=true
	frame_box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	g.ui.add_child(frame_box)
	frame_box.position=rect.position;frame_box.size=rect.size
	parts[1].modulate=tint
	frame_box.add_child(parts[1])
	return frame_box
# 金屬框按鍵。按下去整顆變暗。
func metal(rect,cb,look,name,says):
	var b=place("",cb,rect,look)
	for state in ["normal","pressed","hover","disabled","hover_pressed"]:b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.set_meta("say",says)
	plate(b,name,rect.size)
	b.button_down.connect(func():b.modulate=Color(.66,.7,.78))
	b.button_up.connect(func():b.modulate=Color.WHITE)
	return b
func rail(tab):
	var edge=safe.x+10+RAIL-9
	tile("weave",Rect2(-200,0,200+edge,size.y))
	tile("trim",Rect2(edge-5,0,8,size.y))
	var names=[g.tr2("首頁","Home"),g.tr2("賽事","Races"),g.tr2("車庫","Garage"),g.tr2("收藏","Draws"),g.tr2("任務","Tasks")]
	var icons=["home","races","garage","draws","tasks"]
	var to=[g.home,g.races,g.garage,g.collection,g.tasks]
	# 第一顆的上緣對齊標題列，最後一顆的下緣對齊頁面底部。
	var top=safe.y+2.
	var room=bottom()-top
	var h=minf(92. if roomy else 72.,(room-4*GAP)/5.)
	var step=(room-h)/4.
	for i in 5:
		var on=i==tab
		var w=RAIL-15.
		var b=metal(Rect2(left()-4,top+i*step,w,h),to[i],"tab_on" if on else "tab","plate_on" if on else "plate",names[i])
		if on&&tab==0:b.disabled=true
		var pic=minf(w-14.,h-23.)
		var v=picture(b,art("icon_"+icons[i]+("_on" if on else "")),pic)
		v.position=Vector2((w-pic)*.5,(h-23.-pic)*.5+2.);v.size=Vector2(pic,pic)
		if !on:v.modulate=Color(1.28,1.28,1.32)
		var word=g.txt(0,h-23.5,w,17,names[i],13,WHITE if on else HINT,false,1,b)
		word.clip_text=false
		if i==4&&g.claimable():
			var lamp=picture(b,art("flare"),40)
			lamp.position=Vector2(w-31.,-11.);lamp.size=Vector2(40,40)
			lamp.modulate=Color("ff5a3c")
			b.set_meta("dot",true)

func short(n):
	n=int(n)
	if n<1000000:return g.comma(n)
	return "%s 萬"%g.comma(n/10000) if !g.lang else "%.1fM"%(n/1000000.)

# ---- 容器 ----
func column(rect,gap=GAP):
	var v=VBoxContainer.new()
	return seat(v,rect,gap)
func line(parent,gap=GAP):
	var h=HBoxContainer.new()
	return nest(parent,h,gap)
func stack(parent,gap=GAP):
	var v=VBoxContainer.new()
	return nest(parent,v,gap)
func grid(parent,columns,gap=GAP):
	var t=GridContainer.new()
	t.columns=columns
	t.add_theme_constant_override("h_separation",gap)
	t.add_theme_constant_override("v_separation",gap)
	t.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	t.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t
func seat(box,rect,gap):
	box.add_theme_constant_override("separation",gap)
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	g.ui.add_child(box)
	box.position=rect.position
	box.size=rect.size
	box.set_meta("seat",rect)
	return box
func nest(parent,box,gap):
	box.add_theme_constant_override("separation",gap)
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	return box
# 內容比框高就能上下滑。回傳裡面那一直排。
func scroll(parent,gap=GAP,rect=null):
	var s=ScrollContainer.new()
	s.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	s.scroll_deadzone=8
	s.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	s.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var thumb=s.get_v_scroll_bar()
	thumb.custom_minimum_size.x=4
	for part in ["scroll","scroll_focus","grabber","grabber_highlight","grabber_pressed"]:
		var skin=g.style(Color("1a2a4070") if part.begins_with("scroll") else Color("6d8199b0"))
		skin.set_corner_radius_all(2);skin.content_margin_left=2;skin.content_margin_right=2
		thumb.add_theme_stylebox_override(part,skin)
	if rect is Rect2:
		g.ui.add_child(s)
		s.position=rect.position;s.size=rect.size
	else:parent.add_child(s)
	var v=VBoxContainer.new()
	v.add_theme_constant_override("separation",gap)
	v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	v.mouse_filter=Control.MOUSE_FILTER_PASS
	s.add_child(v)
	return v
# 一塊有底色的面板，回傳裡面那一直排。
func panel(rect_or_parent,gap=GAP,color=DEEP,edge=Color.TRANSPARENT,pad=12):
	var b=PanelContainer.new()
	var skin=g.style(color,edge)
	for side in ["left","right"]:skin.set("content_margin_"+side,pad)
	for side in ["top","bottom"]:skin.set("content_margin_"+side,pad-2)
	b.add_theme_stylebox_override("panel",skin)
	b.mouse_filter=Control.MOUSE_FILTER_PASS
	if rect_or_parent is Rect2:
		g.ui.add_child(b)
		b.position=rect_or_parent.position;b.size=rect_or_parent.size
		b.set_meta("seat",rect_or_parent)
	else:
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		rect_or_parent.add_child(b)
	var v=VBoxContainer.new()
	v.add_theme_constant_override("separation",gap)
	v.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	return v
# 右邊放說明、左邊留給車子的頁面。share 是右半邊的比例。
func side(share=.46,least=300.):
	var w=clampf(body.size.x*share,least,460.)
	return Rect2(body.end.x-w,body.position.y,w,body.size.y)
func rest(panel_rect):
	return Rect2(body.position,Vector2(panel_rect.position.x-body.position.x-GAP,body.size.y))

# 把 3D 車子移到空出來的地方正中間。fx 是車子在畫面裡原本的左右位置（0 到 1）。
func aim(zone,fx):
	var wide=minf(size.x,size.y*16./9.)
	var dx=(zone.get_center().x-(size.x*.5+(fx-.5)*wide))*unit
	g.scene_view.offset_left=dx;g.scene_view.offset_right=dx

# ---- 字 ----
func say(parent,text,sz=BODY,c=WHITE,align=0,bold=false):
	var a=Label.new()
	a.add_theme_font_override("font",g.FAST if bold else g.UI)
	a.add_theme_font_size_override("font_size",sz)
	a.add_theme_color_override("font_color",c)
	a.add_theme_constant_override("line_spacing",3)
	a.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	a.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	a.horizontal_alignment=align
	a.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	a.mouse_filter=Control.MOUSE_FILTER_IGNORE
	a.text=g.latin(text)
	parent.add_child(a)
	return a
# 不換行的短字，例如數字和標籤。
func tag(parent,text,sz=NOTE,c=HINT,align=0,bold=false):
	var a=say(parent,text,sz,c,align,bold)
	a.autowrap_mode=TextServer.AUTOWRAP_OFF
	a.size_flags_horizontal=Control.SIZE_FILL
	return a
func space(parent):
	var s=Control.new()
	s.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	s.size_flags_vertical=Control.SIZE_EXPAND_FILL
	s.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(s)
	return s

# ---- 按鈕 ----
# 樣子只有這幾種：main 一頁最多一顆，plain 一般，gold 次要重點，on 已選取，danger 會丟東西，quiet 返回。
# 沿用首頁的碳纖維、金屬斜角、面板螺絲和導光條。共用同一套九宮格材質，
# 選車清單的 95 個按鍵不各自複製貼圖，也不新增會攔截觸控的節點。
const LOOKS={
	"main":["plate_on",LIME,Color(1.18,1.18,1.10)],"gold":["key",GOLD,Color(1.44,1.13,.85)],
	"plain":["key",WHITE,Color.WHITE],"on":["plate_on",AQUA,Color(.70,1.24,1.52)],
	"danger":["key",CORAL,Color(1.70,.76,.80)],"quiet":["key",WHITE,Color(.88,.96,1.08)],
	"tab":["plate",HINT,Color.WHITE],"tab_on":["plate_on",LIME,Color.WHITE]}
var key_skins={}
func key_skin(look,state):
	var token=look+"/"+state
	if key_skins.has(token):return key_skins[token]
	var skin=StyleBoxTexture.new()
	var face=LOOKS[look]
	skin.texture=art("key" if state=="disabled" else face[0])
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		skin.set_texture_margin(side,20.)
		skin.set_content_margin(side,8. if side in [SIDE_LEFT,SIDE_RIGHT] else 0.)
	skin.axis_stretch_horizontal=StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	skin.axis_stretch_vertical=StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	var tint=face[2]
	if state=="pressed":tint=tint.darkened(.46)
	elif state=="hover":tint=tint*Color(1.17,1.17,1.17)
	elif state=="disabled":tint=Color(.66,.73,.80,.88)
	skin.modulate_color=tint
	key_skins[token]=skin
	return skin

func dress(b,look,sz):
	var fg=LOOKS[look][1]
	b.add_theme_font_override("font",g.UI)
	b.add_theme_font_size_override("font_size",sz)
	for state in ["normal","pressed","hover","disabled","hover_pressed"]:
		b.add_theme_stylebox_override(state,key_skin(look,"pressed" if state=="hover_pressed" else state))
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	for state in ["font_color","font_pressed_color","font_hover_color","font_focus_color","font_hover_pressed_color"]:b.add_theme_color_override(state,fg)
	b.add_theme_color_override("font_disabled_color",Color("93a2b9"))
	b.add_theme_color_override("font_outline_color",Color("030613"))
	b.add_theme_constant_override("outline_size",3)
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_filter=Control.MOUSE_FILTER_PASS
	b.set_meta("look",look)
func wire(b,cb):
	if cb is Callable:b.pressed.connect(g.press.bind(cb,b))
	else:b.disabled=true
func key(parent,text,cb,look="plain",sz=16,h=HIT):
	var b=Button.new()
	dress(b,look,sz)
	b.text=g.latin(text)
	b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size=Vector2(HIT,maxf(HIT,h))
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	wire(b,cb)
	parent.add_child(b)
	return b
func place(text,cb,rect,look="plain",sz=16):
	var b=Button.new()
	dress(b,look,sz)
	b.text=g.latin(text)
	wire(b,cb)
	g.ui.add_child(b)
	b.position=rect.position;b.size=rect.size
	return b
# 一張卡：標題、說明、右邊一小段字，整張都能按。
func card(parent,title,sub,cb,mark=AQUA,note="",look="plain",sz=16,h=60):
	var b=Button.new()
	dress(b,look,sz)
	b.custom_minimum_size=Vector2(HIT,maxf(HIT,h))
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	wire(b,cb)
	parent.add_child(b)
	var accent=look in ["main","gold"]
	var m=MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side_name in ["left","right"]:m.add_theme_constant_override("margin_"+side_name,25 if look in ["main","on"] else 12)
	for side_name in ["top","bottom"]:m.add_theme_constant_override("margin_"+side_name,7)
	m.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_child(m)
	var h1=HBoxContainer.new()
	h1.add_theme_constant_override("separation",10)
	h1.mouse_filter=Control.MOUSE_FILTER_IGNORE
	m.add_child(h1)
	if mark is Color&&!accent:
		var strip=ColorRect.new()
		strip.color=mark
		strip.custom_minimum_size=Vector2(4,0)
		strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
		h1.add_child(strip)
	var v=VBoxContainer.new()
	v.alignment=BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation",2)
	v.mouse_filter=Control.MOUSE_FILTER_IGNORE
	h1.add_child(v)
	var off=!(cb is Callable)
	say(v,title,sz,Color("93a2b9") if off else LOOKS[look][1])
	if str(sub)!="":say(v,sub,NOTE,HINT)
	if str(note)!="":tag(h1,note,NOTE,mark if mark is Color&&mark.get_luminance()>.35 else (HINT if mark is Color else AQUA),2)
	b.set_meta("say",str(title)+" "+str(sub))
	# 說明換行之後整張卡跟著長高，字不會被切掉。
	var grow=func():
		if is_instance_valid(b)&&is_instance_valid(m):b.custom_minimum_size.y=maxf(maxf(HIT,h),m.get_combined_minimum_size().y)
	m.minimum_size_changed.connect(grow)
	grow.call_deferred()
	return b
# 斜體字：標題和出發鍵用，跟 NIGHTLINE RUSH 的標誌同一個斜度。
var lean_font
func lean():
	if !lean_font:
		lean_font=FontVariation.new()
		lean_font.base_font=g.UI
		lean_font.variation_transform=Transform2D(Vector2(1.,0.),Vector2(.20,1.),Vector2.ZERO)
		lean_font.variation_embolden=.5
	return lean_font
# 上半張是實景的卡，賽事頁的三個入口用。
func scene_card(parent,photo,title,sub,cb,mark,h):
	var b=card(parent,title,sub,cb,mark,"","plain",22,h)
	var band=minf(h*(.46 if roomy else .40),230.)
	var holder=b.get_child(0)
	holder.add_theme_constant_override("margin_top",roundi(band)+4)
	var v=TextureRect.new()
	v.texture=photo
	v.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	v.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	v.clip_contents=true
	v.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_child(v);b.move_child(v,0)
	v.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	v.offset_left=1;v.offset_right=-1;v.offset_top=1;v.offset_bottom=band
	var fade=Gradient.new()
	fade.colors=PackedColorArray([Color(PANEL,0.),Color(PANEL,1.)])
	var veil=TextureRect.new()
	var ramp=GradientTexture2D.new()
	ramp.gradient=fade;ramp.fill_to=Vector2(0.,1.);ramp.height=64;ramp.width=4
	veil.texture=ramp
	veil.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	veil.offset_top=-band*.5
	return b
# 標誌
func logo(at,sz):
	var a=g.txt(at.x,at.y,10,sz*1.2,"NIGHTLINE",sz,WHITE,true)
	var w=g.FAST.get_string_size("NIGHTLINE",HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	a.size.x=w+4
	var c=g.txt(at.x+w+sz*.24,at.y,10,sz*1.2,"RUSH",sz,LIME,true)
	c.size.x=g.FAST.get_string_size("RUSH",HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x+4
	for word in [a,c]:
		word.clip_text=false
		word.add_theme_color_override("font_shadow_color",Color("03060ecc"))
		word.add_theme_constant_override("shadow_offset_x",1);word.add_theme_constant_override("shadow_offset_y",2)
# 出發卡：整張是一顆按鈕。底圖是那條賽道的實景，右邊是出發鍵。
func poster(rect,photo,lines,go,cb,says,rain=false):
	var b=place("",cb,rect,"main")
	for state in ["normal","pressed","hover","disabled","hover_pressed"]:b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.set_meta("say",says)
	var slant=rect.size.y*.197
	var v=TextureRect.new()
	v.texture=photo
	v.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	v.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var skin=ShaderMaterial.new()
	skin.shader=preload("res://art/ui/card.gdshader")
	skin.set_shader_parameter("area",rect.size)
	skin.set_shader_parameter("slant",slant)
	skin.set_shader_parameter("rain",1. if rain else 0.)
	skin.set_shader_parameter("drops",art("rain"))
	skin.set_shader_parameter("photo",photo.get_width()/float(photo.get_height()))
	v.material=skin
	b.add_child(v)
	v.size=rect.size
	b.button_down.connect(func():skin.set_shader_parameter("push",1.))
	b.button_up.connect(func():skin.set_shader_parameter("push",0.))
	var tall=rect.size.y-8.
	var wide=tall*480./264.
	var plate_go=picture(b,art("go"),10)
	plate_go.position=Vector2(rect.size.x-wide-3.,4.);plate_go.size=Vector2(wide,tall)
	b.button_down.connect(func():plate_go.modulate=Color(.72,.76,.72))
	b.button_up.connect(func():plate_go.modulate=Color.WHITE)
	var word=g.txt(wide*.10,0,wide*.52,tall,go,roundi(tall*.27),INK,false,1,plate_go)
	word.add_theme_font_override("font",lean());word.clip_text=false
	var x=slant+14.
	var room=rect.size.x-wide-x-14.
	var sizes=[13,24 if rect.size.y>104. else 21,14,13]
	var tints=[HINT,WHITE,WHITE,GOLD]
	while sizes[1]>16&&lean().get_string_size(str(lines[1]),HORIZONTAL_ALIGNMENT_LEFT,-1,sizes[1]).x>room-6.:sizes[1]-=1
	var heights=[]
	var total=0.
	for i in 4:
		heights.append(g.UI.get_height(sizes[i])+1.);total+=heights[i]
	var y=(rect.size.y-total)*.5
	for i in 4:
		# 底邊往左斜，越下面的字越靠左，和斜邊平行。
		var row=g.txt(x-(y+heights[i]*.5)/rect.size.y*slant+4.,y,room,heights[i],lines[i],sizes[i],tints[i],false,0,b)
		row.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if i==1:row.add_theme_font_override("font",lean())
		y+=heights[i]
	return b
# ‹ 值 ›
func picker(parent,name,value,step,sz=16):
	var h=line(parent)
	var a=key(h,"‹",step.bind(-1),"plain",24);a.size_flags_horizontal=Control.SIZE_FILL;a.custom_minimum_size.x=52
	var v=stack(h,0)
	v.alignment=BoxContainer.ALIGNMENT_CENTER
	if str(name)!="":say(v,name,NOTE,HINT,1)
	say(v,value,sz,WHITE,1)
	var c=key(h,"›",step.bind(1),"plain",24);c.size_flags_horizontal=Control.SIZE_FILL;c.custom_minimum_size.x=52
	return h
func tabs(parent,names,on,cb,sz=15):
	var h=line(parent)
	for i in names.size():key(h,names[i],cb.bind(i),"on" if i==on else "plain",sz)
	return h
func meter(parent,name,value,most,shown):
	var h=line(parent,8)
	var a=tag(h,name,NOTE,HINT)
	a.custom_minimum_size.x=66 if g.lang else 34
	var b=Gauge.new()
	b.fill=clampf(value/most,0.,1.)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.custom_minimum_size=Vector2(40,18)
	b.mouse_filter=Control.MOUSE_FILTER_IGNORE
	h.add_child(b)
	var c=tag(h,shown,NOTE,WHITE,2)
	c.custom_minimum_size.x=40
class Gauge extends Control:
	const BAR=preload("res://art/ui/bar.png")
	const BAR_ON=preload("res://art/ui/bar_on.png")
	func _ready():texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var fill=0.
	var tint=Color("75ecfa")
	func _draw():
		# 一格一格的燈條，和比賽畫面同一張圖。
		var cells=clampi(roundi(size.x/7.),6,30)
		var on=clampi(roundi(fill*cells),1 if fill>0. else 0,cells)
		draw_texture_rect_region(BAR,Rect2(0,size.y*.5-4,size.x,8),Rect2(0,0,cells*20.,24))
		if on:draw_texture_rect_region(BAR_ON,Rect2(0,size.y*.5-4,size.x*on/cells,8),Rect2(0,0,on*20.,24),tint)
func progress(parent,part,color=LIME):
	var b=Gauge.new()
	b.fill=clampf(part,0.,1.);b.tint=color
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.custom_minimum_size=Vector2(40,8)
	b.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(b)
	return b
class VolumeSlider extends Control:
	const BAR=preload("res://art/ui/bar.png")
	const BAR_ON=preload("res://art/ui/bar_on.png")
	const KNOB=preload("res://art/ui/knob.png")
	const KNOB_ON=preload("res://art/ui/knob_on.png")
	const PAD=18.
	var value=0.75
	var accent=Color("d5fa43")
	var dragging=false
	var finger=-1
	var on_change:Callable
	func _ready():
		texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mouse_filter=MOUSE_FILTER_STOP
		custom_minimum_size=Vector2(120,48)
		size_flags_horizontal=SIZE_EXPAND_FILL
	func _draw():
		var w=maxf(1.,size.x-PAD*2.)
		var cy=size.y*.5
		var cells=clampi(roundi(w/7.),8,32)
		var lit=clampf(value,0.,1.)
		draw_texture_rect_region(BAR,Rect2(PAD,cy-5.,w,10.),Rect2(0,0,cells*20.,24))
		if lit>0.005:
			var fw=w*lit
			draw_texture_rect_region(BAR_ON,Rect2(PAD,cy-5.,fw,10.),Rect2(0,0,maxf(6.,cells*lit*20.),24),accent)
		var kx=PAD+w*lit
		var ks=30. if dragging else 26.
		draw_texture_rect(KNOB_ON if dragging else KNOB,Rect2(kx-ks*.5,cy-ks*.5,ks,ks),false,accent if dragging else Color.WHITE)
	func _apply(local_x:float,final:bool):
		var w=maxf(1.,size.x-PAD*2.)
		var next=clampf((local_x-PAD)/w,0.,1.)
		if next<0.02:next=0.
		elif next>0.98:next=1.
		value=next
		set_meta("value",value)
		queue_redraw()
		if on_change.is_valid():on_change.call(value,final)
	func _gui_input(e):
		if e is InputEventScreenTouch:
			if e.pressed&&finger<0:
				finger=e.index;dragging=true;_apply(e.position.x,false);accept_event()
			elif !e.pressed&&e.index==finger:
				finger=-1;dragging=false;_apply(e.position.x,true);accept_event()
		elif e is InputEventScreenDrag&&e.index==finger:
			_apply(e.position.x,false);accept_event()
		elif e is InputEventMouseButton&&e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:
				dragging=true;_apply(e.position.x,false);accept_event()
			elif dragging:
				dragging=false;_apply(e.position.x,true);accept_event()
		elif e is InputEventMouseMotion&&dragging&&(e.button_mask&MOUSE_BUTTON_MASK_LEFT)!=0:
			_apply(e.position.x,false);accept_event()
func volume_slider(parent,title,key,val,accent,cb):
	var h=line(parent,8)
	h.alignment=BoxContainer.ALIGNMENT_CENTER
	var name_lbl=tag(h,title,15,WHITE)
	name_lbl.custom_minimum_size=Vector2(62 if g.lang else 44,48)
	var s=VolumeSlider.new()
	s.value=clampf(val,0.,1.)
	s.accent=accent
	s.set_meta("slider",key)
	s.set_meta("say",title)
	s.set_meta("value",s.value)
	h.add_child(s)
	var pct=tag(h,g.tr2("關","Off") if val<=0.005 else "%d%%"%roundi(val*100.),14,HINT if val<=0.005 else accent,2)
	pct.custom_minimum_size=Vector2(48,48)
	s.on_change=func(v,final):
		pct.text=g.latin(g.tr2("關","Off") if v<=0.005 else "%d%%"%roundi(v*100.))
		pct.add_theme_color_override("font_color",HINT if v<=0.005 else accent)
		cb.call(v,final)
	return s
func volume_panel(parent,title=""):
	var box=panel(parent,4,DEEP,Color("677c9850"),12)
	if title!="":say(box,title,15,HINT)
	volume_slider(box,g.tr2("音樂","Music"),"music",g.music_vol,LIME,g.set_music_vol)
	volume_slider(box,g.tr2("音效","SFX"),"sfx",g.sfx_vol,AQUA,g.set_sfx_vol)
	volume_slider(box,g.tr2("引擎","Engine"),"engine",g.engine_vol,GOLD,g.set_engine_vol)
	return box
# 賽道圖。彎道照 server/arcade.mjs 的 design() 算，和真正開的那一場一樣。
const NIGHT_SEEDS=[3702,7408,9690,12402,13807,14422,15043,16024,17093]
func bends(track,_seed_value,length):
	var seq=g.C.roads.layouts[int(g.C.roads.pick[track])]
	var out=[]
	var d=0.
	var before=0.
	var i=0
	while i<seq.size()&&d<length+220:
		var row=seq[i]
		i+=1
		d+=row[0]
		var span=row[1]
		var turn=deg_to_rad(row[2])
		out.append([d,span,before,turn-before])
		d+=span;before=turn
	return out
func road(parent,v,track,h=110.):
	var d=load("res://navigator.gd").new()
	d.english=g.lang==1
	d.custom_minimum_size=Vector2(120,h)
	d.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	d.size=Vector2(260,h)
	parent.add_child(d)
	var seed_value=int(v.seed) if track<9||v.has("challenge") else NIGHT_SEEDS[track-9]
	var length_m=g.C.roads.lengths[track] if v.get("kind","")=="open"&&v.id!="play6" else v.length
	var cfg={"track":track,"seed":seed_value,"phase":seed_value%12,"length":length_m,"bends":bends(track,seed_value,length_m)}
	cfg.grade=g.C.roads.routes[track].grade
	if v.has("challenge"):cfg.challenge=v.challenge
	d.bind(load("res://highway.gd").new().init(cfg),cfg,true)
	return d
func picture(parent,texture,side_length):
	var v=TextureRect.new()
	v.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	v.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	v.texture=texture
	v.custom_minimum_size=Vector2(side_length,side_length)
	v.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(v)
	return v
# 結算旗、車鑰匙與獎品共用原有的背光貼圖。只改亮度，不會攔截觸控或影響排版。
func lit_icon(parent,texture,side,tint,beat,at=0.):
	var pic=picture(parent,texture,side)
	var halo=picture(pic,art("flare"),0)
	halo.show_behind_parent=true
	halo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	halo.offset_left=-side*.45;halo.offset_right=side*.45
	halo.offset_top=-side*.45;halo.offset_bottom=side*.45
	halo.modulate=Color(tint,.12)
	beat.tween_property(halo,"modulate:a",.94,.14).set_delay(at)
	beat.tween_property(halo,"modulate:a",.24,.38).from(.94).set_delay(at+.14)
	return pic

# 每頁共用一條綁在頁面節點的時間軸。離開時跟著節點釋放，延後的音效也會取消。
func illuminate(beat,node,at,duration=.18):
	node.modulate.a=.32
	beat.tween_property(node,"modulate:a",1.,duration).set_delay(at).set_trans(Tween.TRANS_SINE)

func stars(n):return g.tr2("%d 顆星","%d of 3 stars")%int(n)
# 三顆金屬星，拿到幾顆亮幾顆。
func star_row(parent,n,sz=26):
	var h=line(parent,4)
	for i in 3:picture(h,art("star" if i<int(n) else "star_off"),sz)
	return h
# 過了的按鍵，右上角貼一個亮的勾。
func done(b):
	var v=picture(b,art("check"),18)
	v.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	v.offset_left=-21;v.offset_right=-3;v.offset_top=3;v.offset_bottom=21
	return b
