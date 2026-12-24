# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
var game
var group=0
var index=0
var colour=0
var lights=false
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
	colour=0;lights=false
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
	view=i;draw()

func magnify():
	close_view=(close_view+1)%4
	draw()

# 換顏色只是試看，跟外觀改裝用同一組車漆，不會存檔。
func repaint():
	colour=(colour+1)%game.C.league.palette.size();draw()

func switch_lights():
	lights=!lights;draw()

# 開燈：燈具材質調亮，再依車身模型上真正的燈位補光暈和地上的光。
func shine(hero):
	for finish in hero.get_meta("coats"):
		var glow=finish.get_shader_parameter("lamp")
		if glow!=null&&glow>0.:finish.set_shader_parameter("lamp",glow*2.4)
	var fade=Gradient.new()
	fade.offsets=PackedFloat32Array([0.,.12,.38,1.])
	fade.colors=PackedColorArray([Color(1.,1.,1.,.96),Color(1.,1.,1.,.62),Color(1.,1.,1.,.17),Color(1.,1.,1.,0.)])
	var soft=GradientTexture2D.new()
	soft.gradient=fade;soft.fill=GradientTexture2D.FILL_RADIAL
	soft.fill_from=Vector2(.5,.5);soft.fill_to=Vector2(1.,.5)
	var mesh=hero.get_node("Coachwork").mesh
	for i in mesh.get_surface_count():
		var front=mesh.surface_get_material(i).resource_name=="day"
		if !front&&mesh.surface_get_material(i).resource_name!="led":continue
		var at=Vector3.ZERO
		var n=0
		for p in mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			if p.x>0.:at+=p;n+=1
		if !n:continue
		at=at/n+Vector3(0.,0.,-.24 if front else .16)
		for side in [-1.,1.]:
			var halo=Sprite3D.new()
			halo.texture=soft
			halo.pixel_size=(1.25 if front else .82)/64.
			halo.modulate=Color("e6f1ff") if front else Color("ff2a36")
			halo.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			halo.position=at*Vector3(side,1.,1.)
			hero.add_child(halo)
		var pool=Sprite3D.new()
		pool.texture=soft
		pool.axis=Vector3.AXIS_Y
		pool.pixel_size=1./64.
		pool.scale=Vector3(2.5,1.,3.4) if front else Vector3(2.1,1.,1.5)
		pool.modulate=Color(.9,.95,1.,.5) if front else Color(1.,.12,.16,.42)
		pool.position=Vector3(0.,.012,at.z+(-1.35 if front else .55))
		hero.add_child(pool)

func leave():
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
		KEY_SPACE:repaint()
		KEY_P:switch_lights()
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
	var fit=car.get("kit",[0,0,0,0,0]).duplicate()
	if colour:fit[0]=colour
	g.clear("atlas")
	g.world.garage(car,{},false,fit,5 if colour else 0)
	if lights:
		shine(g.world.hero)
		g.backdrop.modulate=Color(.60,.63,.72)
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
	g.txt(75,117,720,66,g.namecar(id),46,g.WHITE,true)
	var owner=""
	if car.source=="legend"||car.source=="signature":owner=g.l(g.C.npc[car.owner].name)+"     "
	var label=owner+g.l(plan.name)
	label+="    ·    "+(g.paint_names()[colour] if colour else g.l(car.livery.name))
	g.txt(76,180,564,45,label,21,g.AQUA)
	var labels=t("輪組特寫|頭燈特寫|尾燈特寫|返回整車","Wheel detail|Headlights|Tail lights|Full car").split("|")
	g.btn(643,133,196,79,labels[close_view],magnify,g.PANEL,22,g.AQUA)
	g.txt(848,123,527,50,"%d / %d"%[index+1,ids.size()],36,g.LIME,true,2)
	g.txt(839,179,536,43,t("軸距 %d 公分    ·    車長 %d 公分"%[int(plan.base),int(plan.length)],"Wheelbase %d mm    ·    Length %d mm"%[int(plan.base)*10,int(plan.length)*10]),22,g.WHITE,false,2)
	g.btn(49,345,104,115,"‹",cycle.bind(-1),NIGHT,52,g.AQUA)
	g.btn(1287,345,104,115,"›",cycle.bind(1),NIGHT,52,g.AQUA)
	g.block(-1200,634,3900,580,NIGHT)
	var actions=t("前側|正側|後側|車尾","Front ¾|Side|Rear ¾|Rear").split("|")
	for i in 4:
		var here=view==i&&!close_view
		g.btn(52+121*i,651,112,77,actions[i],angle.bind(i),g.AQUA if here else g.PANEL,22,g.INK if here else g.WHITE)
	g.btn(543,651,240,77,t("換個顏色看看","Try a colour")+("   %d / %d"%[colour,g.C.league.palette.size()-1] if colour else ""),repaint,g.PANEL,22,g.AQUA)
	g.btn(797,651,145,77,t("關燈","Lights off") if lights else t("開燈","Lights on"),switch_lights,g.GOLD if lights else g.PANEL,23)
	var held=g.p.cars.has(id)
	var call=t("選車試駕","Select to drive") if temporary else (t("查看這台車","View in garage") if held else t("尚未收藏","Not owned"))
	if !held&&car.source=="legend":call=t("前往車手列傳","Driver story")
	g.btn(960,651,425,77,call,choose if held else (g.book.select.bind(int(car.owner)) if car.source=="legend"&&g.ctx.has("chronicle") else null),g.LIME if held else g.PANEL,23)
	var msg=t("拖著車身就能轉。看到喜歡的顏色，到車庫的外觀改裝就能換上。","Drag the car to turn it. If you like a colour, fit it in the Body workshop from your garage.")
	if temporary:msg=t("試駕車庫不存檔。方向鍵換車，Tab 換組，V 換視角，空白鍵換顏色，P 開燈。","Demo garage. Arrows change car, Tab selects group, V changes view, Space changes colour, P switches the lights.")
	if close_view:msg=t("左右切換車款，保留相同特寫角度。選下方任一視角返回整車。","Switch cars to compare details. Select any camera below to see the whole car.")
	g.txt(58,735,1312,46,msg,20,g.HINT,false,1)
