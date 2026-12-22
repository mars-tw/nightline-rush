# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
var game
var group=0
var index=0
var primer=false
var showing_print=false
var close_view=0
var view=0
var temporary=false
var groups=[]
var last_id=""
const CATEGORIES=[["legend"],["standard"],["rookie","story","rival","apex"],["weekly"],["season","tour","signature","black21"]]
const ANGLES=[-.88,0.,.95,PI*.5]
const NIGHT=Color("061323e9")

func t(zh,en):return game.tr2(zh,en)

func open(g,initial="",demo=false):
	game=g
	temporary=demo
	close_view=0
	showing_print=false
	g.in_sprint=false
	groups=[]
	for tags in CATEGORIES:
		var ids=g.C.cars.keys().filter(func(id):return g.C.cars[id].source in tags)
		groups.append(ids)
		if ids.has(initial):
			group=groups.size()-1
			index=ids.find(initial)
	if initial.is_empty():group=0;index=0
	draw()

func select_group(i):
	group=i;index=0;draw()

func cycle(step):
	index=posmod(index+step,groups[group].size());draw()

func angle(i):
	close_view=0
	showing_print=false
	view=i;draw()

func magnify():
	showing_print=false
	close_view=(close_view+1)%4
	draw()

func show_print():
	close_view=0
	showing_print=!showing_print
	draw()

func neutral():
	showing_print=false
	primer=!primer;draw()

func leave():
	if showing_print:
		show_print()
		return
	if close_view:
		angle(view)
		return
	if temporary:game.arcade_menu()
	else:game.garage()

func choose():
	if game.busy||!game.p.cars.has(last_id):return
	var save_id=last_id
	if temporary:game.act({"op":"drive","id":save_id},game.arcade_menu)
	else:
		game.current_car=game.p.cars.find(save_id)
		game.car_page()

func key(code):
	match code:
		KEY_LEFT,KEY_A:cycle(-1)
		KEY_RIGHT,KEY_D:cycle(1)
		KEY_TAB:select_group((group+1)%groups.size())
		KEY_SPACE:neutral()
		KEY_P:show_print()
		KEY_F:magnify()
		KEY_V:angle((view+1)%ANGLES.size())
		KEY_ENTER:choose()

func draw():
	var g=game
	var ids=groups[group]
	var id=ids[index]
	last_id=id
	var car=g.C.cars[id].duplicate(true)
	var plan=car.shell
	car.primer=primer&&!showing_print
	g.clear("atlas")
	g.world.garage(car)
	var cam=g.world.camera
	cam.position=Vector3(9.86,.83 if view==1 else 2.12,0.)
	cam.fov=25.
	cam.look_at(Vector3(0.,.652,0.))
	g.world.garage_angle=ANGLES[view]
	g.world.hero.rotation.y=ANGLES[view]
	if close_view:
		# Anchor to the actual axle / front overhang / tail socket for each individual model.
		var target:Vector3=g.world.tires[1].position+Vector3(.118,.033,.04)
		var offset=Vector3(3.78,.47,-1.37)
		if close_view==2:
			target=Vector3(plan.width*.00287,.53,-plan.base*.005-plan.fore*.01+.155)
			offset=Vector3(1.62,1.27,-3.64)
		elif close_view==3:
			target=g.world.hero.get_meta("mounts").LampR+Vector3(-.202,-.039,-.18)
			offset=Vector3(1.69,.55,3.91)
		g.world.garage_angle=0.
		g.world.hero.rotation.y=0.
		cam.position=target+offset
		cam.look_at(target,Vector3.UP)
	g.block(-1200,-420,3880,522,NIGHT)
	g.btn(42,18,140,67,t("返回","Back"),leave,g.PANEL,23)
	var tabs=t("車手限定|街道跑車|特別車款|週限定|賽季與巡迴","Drivers|Street|Special|Weekly|Season").split("|")
	for i in tabs.size():
		var selected=i==group
		g.btn(208+i*239,18,226,67,tabs[i]+"   "+str(groups[i].size()),select_group.bind(i),g.LIME if selected else g.PANEL,22)
	if close_view:g.block(-1200,99,3900,131,Color("050c17be"))
	g.block(52,129,5,94,g.AQUA)
	g.txt(75,117,720,66,car.name,46,g.WHITE,true)
	var owner=""
	if car.source=="legend"||car.source=="signature":owner=g.l(g.C.npc[car.owner].name)+"   /   "
	var label=owner+g.l(plan.name)
	if !car.primer:label+="    ·    "+g.l(car.livery.name)
	g.txt(76,180,564,45,label,21,g.AQUA)
	var labels=t("輪組特寫|頭燈特寫|尾燈特寫|返回整車","Wheel detail|Headlights|Tail lights|Full car").split("|")
	if !showing_print:g.btn(643,133,196,79,labels[close_view],magnify,g.PANEL,22,g.AQUA)
	g.txt(848,123,527,50,"%02d     /     %02d"%[index+1,ids.size()],36,g.LIME,true,2)
	g.txt(839,179,536,43,t("軸距 %d mm    ·    車長 %d mm","Wheelbase %d mm    /    Length %d mm")%[int(plan.base)*10,int(plan.length)*10],22,g.WHITE,false,2)
	if showing_print:
		# Display just this car's print, using the same texture as the body.
		var art=car.livery
		var image=load("res://art/lacquer/panel%d.png"%int(art.panel))
		var strip=AtlasTexture.new()
		strip.atlas=image
		var height=image.get_height()*.25
		strip.region=Rect2(0.,int(art.row)*height+1.5,image.get_width(),height-3.)
		strip.filter_clip=true
		var card=TextureRect.new()
		card.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		card.texture=strip
		card.position=Vector2(164,284)
		card.size=Vector2(1112,278)
		card.mouse_filter=Control.MOUSE_FILTER_IGNORE
		g.block(-1200,229,3900,406,Color("050c17fa"))
		g.block(162,282,1116,282,Color("7193ad"))
		g.ui.add_child(card)
		g.txt(174,575,1092,40,g.l(art.name)+"    /    "+str(car.name),24,g.WHITE,false,1)
	g.btn(49,345,104,115,"‹",cycle.bind(-1),NIGHT,52,g.AQUA)
	g.btn(1287,345,104,115,"›",cycle.bind(1),NIGHT,52,g.AQUA)
	g.block(-1200,634,3900,580,NIGHT)
	var actions=t("前側|正側|後側|車尾","Front ¾|Side|Rear ¾|Rear").split("|")
	for i in 4:
		var here=view==i&&!showing_print&&!close_view
		g.btn(52+121*i,651,112,77,actions[i],angle.bind(i),g.AQUA if here else g.PANEL,22,g.INK if here else g.WHITE)
	g.btn(543,651,162,77,t("回到車身","Back to car") if showing_print else t("彩繪原圖","Artwork"),show_print,g.AQUA if showing_print else g.PANEL,22,g.INK if showing_print else g.AQUA)
	g.btn(719,651,223,77,t("恢復原廠外觀","Restore finish") if primer else t("素色看車身","Body only"),neutral,g.GOLD if primer else g.PANEL,24)
	var held=g.p.cars.has(id)
	var call=t("選車試駕","Select to drive") if temporary else (t("查看這台車","View in garage") if held else t("尚未收藏","Not owned"))
	if !held&&car.source=="legend":call=t("前往車手列傳","Driver story")
	g.btn(960,651,425,77,call,choose if held else (g.book.select.bind(int(car.owner)) if car.source=="legend"&&g.ctx.has("chronicle") else null),g.LIME if held else g.PANEL,23)
	var msg=t("拖曳旋轉車身。素色模式統一車漆與輪圈，隱藏尾翼、拉線及車號。","Drag to rotate. Body only uses a common finish and wheels, without wings, stripes or numbers.")
	if temporary:msg=t("試駕車庫不存檔。方向鍵換車，Tab 換組，V 換視角，空白鍵切換素色。","Demo garage. Arrows change car, Tab selects group, V changes view, Space toggles primer.")
	if close_view:msg=t("左右切換車款，保留相同特寫角度。選下方任一視角返回整車。","Switch cars to compare details. Select any camera below to see the whole car.")
	if showing_print:msg=t("左右切換車款，點選任一視角回到車身。","Browse with the arrows. Choose a camera to see the design on the car.")
	g.txt(58,735,1312,46,msg,20,g.HINT,false,1)
