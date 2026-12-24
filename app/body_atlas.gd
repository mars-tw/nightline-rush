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
const CATEGORIES=[["legend"],["standard"],["rookie","story","rival","apex"],["weekly"],["season","tour","signature","black21"]]
const ANGLES=[-.88,0.,.95,PI*.5]
const NIGHT=Color("061323e9")

func t(zh,en):return game.tr2(zh,en)

func open(g,initial=""):
	game=g
	close_view=0
	colour=0;lights=false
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
	game.garage()

func choose():
	if game.busy||!game.p.cars.has(last_id):return
	game.yard.car_index=game.p.cars.find(last_id)
	game.yard.car_page()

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
	var k=g.kit
	k.frame(t("車身圖鑑   %d / %d","Car index   %d / %d")%[index+1,ids.size()],leave,-1,false)
	var names=t("車手限定|街道跑車|特別車款|每週限定|賽季巡迴","Drivers|Street|Special|Weekly|Season").split("|")
	var top=k.column(Rect2(k.body.position,Vector2(k.body.size.x,k.HIT)))
	k.tabs(top,names,group,select_group,14)
	var y=k.body.position.y+k.HIT+6
	var owner=g.l(g.C.npc[car.owner].name)+"   " if car.source=="legend"||car.source=="signature" else ""
	var words=k.column(Rect2(k.body.position.x,y,k.body.size.x*.62,60),0)
	k.say(words,g.namecar(id),20)
	k.say(words,owner+g.l(plan.name)+"   "+(g.paint_names()[colour] if colour else g.l(car.livery.name)),13,g.AQUA)
	var foot=k.body.end.y-50
	var mid=(y+foot)*.5
	k.place("‹",cycle.bind(-1),Rect2(k.body.position.x,mid-10,56,56),"plain",26)
	k.place("›",cycle.bind(1),Rect2(k.body.end.x-56,mid-10,56,56),"plain",26)
	var row=k.line(k.column(Rect2(k.body.position.x,foot,k.body.size.x,50)))
	k.key(row,t("換角度","Angle"),func():angle((view+1)%ANGLES.size()),"plain",15,50)
	k.key(row,t("輪組|頭燈|尾燈|整車","Wheels|Front|Rear|Full car").split("|")[close_view],magnify,"plain",15,50)
	k.key(row,t("換顏色","Colour"),repaint,"plain",15,50)
	k.key(row,t("關燈","Lights off") if lights else t("開燈","Lights on"),switch_lights,"on" if lights else "plain",15,50)
	var held=g.p.cars.has(id)
	if held:k.key(row,t("看這台","In garage"),choose,"main",16,50)
	elif car.source=="legend":k.key(row,t("去列傳","Story"),g.book.select.bind(int(car.owner)),"gold",16,50)
	else:k.key(row,t("還沒有","Not owned"),null,"plain",15,50)
