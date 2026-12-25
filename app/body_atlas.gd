# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
var game
var group=0
var index=0
var colour=0
var lights=false
var close_view=0
var view=0
var groups=[]
var last_id=""
var mode_inspect=false
var roster_state={"filter":0,"drawer":"","selected":"","scroll":0}
const CATEGORIES=[["legend"],["standard"],["rookie","story","rival","apex"],["weekly"],["season","tour","signature","black21"]]
const ANGLES=[-.88,0.,.95,PI*.5]
const NIGHT=Color("061323e9")

func t(zh,en):return game.tr2(zh,en)

func open(g,initial=""):
	game=g
	mode_inspect=false
	close_view=0
	colour=0;lights=false
	roster_state.drawer=""
	groups=[]
	for tags in CATEGORIES:
		var ids=g.C.cars.keys().filter(func(id):return g.C.cars[id].source in tags)
		groups.append(ids)
		if ids.has(initial):
			group=groups.size()-1
			index=ids.find(initial)
	if !initial.is_empty()&&g.C.cars.has(initial):
		roster_state.selected=initial
	elif str(roster_state.selected).is_empty()||!g.C.cars.has(str(roster_state.selected)):
		roster_state.selected=str(g.p.get("car","c01"))
	draw()

func select_group(i):
	group=clampi(i,0,CATEGORIES.size()-1);index=0
	if groups.size()>group&&groups[group].size()>0:
		roster_state.selected=groups[group][0]
	draw()

func cycle(step):
	var ids=game.roster.query(int(roster_state.filter))
	if ids.is_empty():ids=game.C.cars.keys()
	var pos=ids.find(str(roster_state.selected))
	if pos<0:pos=0
	roster_state.selected=ids[posmod(pos+step,ids.size())]
	draw()

func angle(i):
	close_view=0
	view=i;draw()

func magnify():
	mode_inspect=true
	close_view=(close_view+1)%4
	draw()

# 換顏色只是試看，跟外觀改裝用同一組車漆，不會存檔。
func repaint():
	mode_inspect=true
	colour=(colour+1)%game.C.league.palette.size();draw()

func switch_lights():
	mode_inspect=true
	lights=!lights;draw()

# 開燈：燈具材質調亮，再依車身模型上真正的燈位補光暈和地上的光。
func shine(hero):
	for finish in hero.get_meta("coats"):
		var glow=finish.get_shader_parameter("lamp")
		if glow!=null&&glow>0.:finish.set_shader_parameter("lamp",glow*2.4)
	var soft=preload("res://art/ui/flare.png")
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
			halo.pixel_size=(2.2 if front else 1.4)/256.
			halo.modulate=Color("e6f1ff") if front else Color("ff2a36")
			halo.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			halo.position=at*Vector3(side,1.,1.)
			hero.add_child(halo)
		var pool=Sprite3D.new()
		pool.texture=soft
		pool.axis=Vector3.AXIS_Y
		pool.pixel_size=1.6/256.
		pool.scale=Vector3(2.5,1.,3.4) if front else Vector3(2.1,1.,1.5)
		pool.modulate=Color(.9,.95,1.,.5) if front else Color(1.,.12,.16,.42)
		pool.position=Vector3(0.,.012,at.z+(-1.35 if front else .55))
		hero.add_child(pool)

func leave():
	if close_view:
		angle(view)
		return
	if mode_inspect:
		mode_inspect=false
		colour=0;lights=false
		draw()
		return
	game.garage()

func choose():
	if game.busy||!game.p.cars.has(last_id):return
	game.yard.roster_state.selected=last_id
	game.yard.car_index=game.p.cars.find(last_id)
	game.yard.last_car_index=game.yard.car_index
	if last_id!=game.p.car:
		game.sound.play("car_door")
		game.act({"op":"drive","id":last_id},game.yard.car_page)
	else:
		game.yard.car_page()

func draw():
	var g=game
	var id=str(roster_state.selected)
	if id.is_empty()||!g.C.cars.has(id):
		id=str(g.p.get("car","c01"))
		roster_state.selected=id
	last_id=id
	var car=g.C.cars[id].duplicate(true)
	var plan=car.shell
	var fit=car.get("kit",[0,0,0,0,0]).duplicate()
	if colour&&mode_inspect:fit[0]=colour
	g.clear("atlas")
	g.world.garage(car,{},!mode_inspect,fit,5 if colour&&mode_inspect else 0)
	if mode_inspect:
		draw_inspect(g,id,car,plan)
		return
	g.shade(Color("0a0e1800"),Color("090e1bd0"))
	var k=g.kit
	var owned_count=g.p.cars.size()
	k.frame(t("車身圖鑑   %d / %d","Car index   %d / %d")%[owned_count,g.C.cars.size()],leave,-1,false)
	var right_w=clampf(k.body.size.x*.50,270.,460.)
	if k.body.size.x-right_w-k.GAP<260.:right_w=k.body.size.x-260.-k.GAP
	var r=Rect2(k.body.end.x-right_w,k.body.position.y,right_w,k.body.size.y)
	var free=k.rest(r)
	k.aim(free,.31)
	var held=g.p.cars.has(id)
	var owner=g.l(g.C.npc[car.owner].name)+"  " if car.source=="legend"||car.source=="signature" else ""
	var head=k.column(Rect2(free.position.x,free.position.y,free.size.x,120.),2)
	var l1=k.say(head,g.namecar(id),18,k.WHITE)
	var l2=k.say(head,owner+g.grade(car.tier)+"  "+g.rating(g.roster.effective_pi(id))+"  "+g.roster.rank_text(id),13,k.LIME)
	var l3=k.say(head,t("已收藏在車庫","Owned in your garage") if held else g.roster.obtain_text(id),13,k.AQUA if held else k.GOLD)
	for word in [l1,l2,l3]:
		word.add_theme_color_override("font_outline_color",Color("050a16d8"))
		word.add_theme_constant_override("outline_size",4)
	var row=k.line(k.column(Rect2(free.position.x,free.end.y-50.,free.size.x,50.),0),8)
	var btn_sz=13 if free.size.x<300. else 14
	k.key(row,t("細節鑑賞","Inspect"),func():mode_inspect=true;close_view=0;draw(),"plain",btn_sz,48)
	if held:
		k.key(row,t("開這台","Drive") if id!=g.p.car else t("去車庫","In garage"),choose,"main",btn_sz,48)
	elif car.source=="legend":
		k.key(row,t("去列傳","Story"),g.book.select.bind(int(car.owner)),"gold",btn_sz,48)
	g.roster.build_panel(r,roster_state,func(card_id):
		roster_state.selected=card_id
		draw()
	,draw)

func draw_inspect(g,id,car,plan):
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
	var k=g.kit
	k.frame(t("車身鑑賞   ","Inspect   ")+g.namecar(id),leave,-1,false)
	var y=k.body.position.y
	var owner=g.l(g.C.npc[car.owner].name)+"   " if car.source=="legend"||car.source=="signature" else ""
	var words=k.column(Rect2(k.body.position.x,y,k.body.size.x*.70,76.),2)
	k.say(words,owner+g.grade(car.tier)+"  "+g.rating(g.roster.effective_pi(id))+"  "+g.roster.rank_text(id),14,k.LIME)
	k.say(words,g.l(plan.name)+"   "+(g.paint_names()[colour] if colour else g.l(car.livery.name)),13,g.AQUA)
	var held=g.p.cars.has(id)
	if !held:k.say(words,g.roster.obtain_text(id),13,k.GOLD)
	var foot=k.body.end.y-50
	var mid=(y+foot)*.5
	k.place("‹",cycle.bind(-1),Rect2(k.body.position.x,mid-10,56,56),"plain",26)
	k.place("›",cycle.bind(1),Rect2(k.body.end.x-56,mid-10,56,56),"plain",26)
	var row=k.line(k.column(Rect2(k.body.position.x,foot,k.body.size.x,50)))
	k.key(row,t("換角度","Angle"),func():angle((view+1)%ANGLES.size()),"plain",14,50)
	k.key(row,t("輪組|頭燈|尾燈|整車","Wheels|Front|Rear|Full car").split("|")[close_view],magnify,"plain",14,50)
	k.key(row,t("換顏色","Colour"),repaint,"plain",14,50)
	k.key(row,t("關燈","Lights off") if lights else t("開燈","Lights on"),switch_lights,"on" if lights else "plain",14,50)
	if held:k.key(row,t("開這台","Drive") if id!=g.p.car else t("去車庫","In garage"),choose,"main",15,50)
	elif car.source=="legend":k.key(row,t("去列傳","Story"),g.book.select.bind(int(car.owner)),"gold",15,50)
