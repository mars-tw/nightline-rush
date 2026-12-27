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
var mode_story=true
const Stories=preload("res://car_stories.gd")
var roster_state={"filter":0,"drawer":"","selected":"","scroll":0}
const CATEGORIES=[["legend"],["standard"],["rookie","story","rival","apex"],["weekly"],["season","tour","signature","black21"]]
const ANGLES=[-.88,0.,.95,PI*.5]
const NIGHT=Color("061323e9")

func t(zh,en):return game.tr2(zh,en)

func open(g,initial=""):
	game=g
	mode_inspect=false
	mode_story=true
	last_id=""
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
		if !g.roster.query(int(roster_state.filter)).has(initial):
			roster_state.filter=0
			roster_state.scroll=0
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
	close_view=1 if close_view==4 else (close_view+1)%4
	draw()

func cabin_view():
	close_view=0 if close_view==4 else 4
	draw()

# The assembler tags the real kit meshes. Bind each tween to that part so
# leaving the garage or trying another setup mid-animation cannot move a new car.
func fit_preview(world,slot):
	var hero=world.hero
	if !is_instance_valid(hero)||!world.is_garage:return
	if slot in [0,7]:
		var paint=hero.get_meta("moving_paint")
		if !paint:return
		if slot==7:
			var ink=paint.get_shader_parameter("ink_settings")
			if ink!=null&&ink.x>0.:
				var clear=ink
				clear.x=0.
				paint.set_shader_parameter("ink_settings",clear)
				hero.create_tween().tween_property(paint,"shader_parameter/ink_settings",ink,.36)
		else:
			var coat=paint.get_shader_parameter("pigment")
			if coat is Color:
				paint.set_shader_parameter("pigment",coat.lerp(Color("acb3bd"),.6))
				hero.create_tween().tween_property(paint,"shader_parameter/pigment",coat,.32)
		return
	for part in hero.find_children("*","MeshInstance3D",true,false):
		if part.get_meta("mount_slot",-1)!=slot:continue
		var mount=part.position
		var travel=Vector3.ZERO
		var hold=0.
		match slot:
			1:
				var hub=part.get_parent()
				travel.x=signf(hub.position.x)*.44
				hold=.095 if hub.position.z>0. else 0.
			2:travel=Vector3(0.,.55,.12)
			3:travel=Vector3(0.,-.23,.12)
			4:travel=Vector3.UP*.095
			5:travel=Vector3.BACK*.52
			6:travel=Vector3(0.,.49,-.15)
		part.position=mount+travel
		var fitting=part.create_tween().set_parallel()
		fitting.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		fitting.tween_property(part,"position",mount,.46).set_delay(hold)
		if slot==1:
			var seat=part.quaternion
			part.quaternion=Quaternion(Vector3.RIGHT,.62)*seat
			fitting.tween_property(part,"quaternion",seat,.46).set_delay(hold)
		elif slot==2||slot==6:
			var seat=part.quaternion
			part.quaternion=Quaternion(Vector3.RIGHT,.105 if slot==2 else -.105)*seat
			fitting.tween_property(part,"quaternion",seat,.46)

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

func draw(restart=false):
	var g=game
	var id=str(roster_state.selected)
	if id.is_empty()||!g.C.cars.has(id):
		id=str(g.p.get("car","c01"))
		roster_state.selected=id
	var changed=last_id!=id||restart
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
	if changed:g.roster.arrive(id)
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
	k.key(row,t("車款清單","Cars") if mode_story else t("故事與特性","Profile"),toggle_story,"on",btn_sz,48)
	k.key(row,t("細節鑑賞","Inspect"),func():mode_inspect=true;close_view=0;draw(),"plain",btn_sz,48)
	if held:
		k.key(row,t("開這台","Drive") if id!=g.p.car else t("去車庫","Garage"),choose,"main",btn_sz,48)
	elif car.source=="legend":
		k.key(row,t("去列傳","Drivers"),g.book.select.bind(int(car.owner)),"gold",btn_sz,48)
	if mode_story:
		draw_story(r,car)
		return
	g.roster.build_panel(r,roster_state,func(card_id):
		roster_state.selected=card_id
		mode_story=true
		draw(true)
	,draw)

func toggle_story():
	mode_story=!mode_story
	roster_state.drawer=""
	draw()

func draw_story(rect,car):
	var g=game
	var k=g.kit
	var legend=car.source=="legend"
	var accent=k.GOLD if legend else k.AQUA
	var box=k.panel(rect,6,k.DEEP,Color(accent,.45),10)
	var v=k.scroll(box,5)
	var number=g.C.cars.keys().find(car.id)+1
	var header=k.line(v,6)
	k.tag(header,"#%03d"%number,17,accent,0,true)
	k.say(header,(t("傳說   ","Legend   ") if legend else "")+g.l(car.livery.name),16,accent)
	k.say(v,g.l(Stories.TALES[car.id]),15,k.WHITE)
	k.say(v,g.l(car.shell.name)+t("   軸距 %d 公分","   Wheelbase %d cm")%int(car.shell.base),13,k.HINT)
	# 同級名次與改裝後分數在左側。這裡依原廠六項數值算強項，尚未取得的車也能比較。
	var best=car.stats.max()
	var strongest=[]
	var labels=[]
	for i in car.stats.size():
		if car.stats[i]!=best:continue
		strongest.append(i)
		labels.append(g.yard.stat_name(i))
	var tips=[
		t("早點把車身擺正，留足直線拉到極速。","Straighten up early and leave room to reach top speed."),
		t("進彎前先減速，把加速留給出口。","Brake before the turn. Use that acceleration on exit."),
		t("連續彎用小幅度轉向，提早瞄準下一個彎心。","Use small steering inputs and pick out the next apex early."),
		t("濕地先收油，等輪胎抓穩再加速。","Ease off in the wet and let the tyres bite before accelerating."),
		t("長彎用甩尾蓄力，出彎前記得回正。","Charge with a drift on a long bend. Straighten up before the exit."),
		t("留一格氮氣，等車頭對正出口再噴。","Save a nitro charge until the nose points down the exit."),
	]
	var traits=t("原廠強項   ","Stock strengths   ")+t("、",", ").join(labels)
	var tip=tips[strongest[0]]
	if strongest.size()==6:
		traits=t("原廠特性   六項均衡","Stock profile   Balanced")
		tip=t("試著先煞車再入彎，比比看哪條線出彎最快。","Brake before turn-in and compare your exit speeds on different lines.")
	k.say(v,traits,14,k.LIME)
	k.say(v,tip,14,k.WHITE)
	var grid=k.grid(v,3,4)
	for i in car.stats.size():
		k.say(grid,g.yard.stat_name(i)+" %d"%int(car.stats[i]),13,k.LIME if i in strongest else k.HINT)
	var row=k.line(box,6)
	k.key(row,t("上一台","Prev"),cycle.bind(-1),"plain",14)
	if legend:k.key(row,t("重播登場","Replay"),draw.bind(true),"gold",14)
	k.key(row,t("下一台","Next"),cycle.bind(1),"plain",14)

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
		elif close_view==4:
			target=g.world.hero.get_meta("cabin_center",g.world.hero.get_meta("mounts").Canopy-Vector3.UP*.21)
			offset=Vector3(-.78,.52,-2.76)
			if plan.shape in ["barchetta","targa"]:offset=Vector3(-.92,1.24,-2.47)
			var cabin=g.world.hero.get_node_or_null("Cabin35")
			if cabin:cam.fov=clampf(18.+6.5*(cabin.get_aabb().size.x-1.),14.,21.)
			var window=g.world.hero.get_meta("windshield",null)
			if window:window.set_shader_parameter("show_cabin",1.)
		g.world.garage_angle=0.
		g.world.hero.rotation.y=0.
		cam.position=target+offset
		cam.look_at(target,Vector3.UP)
	var k=g.kit
	var detail=t("車身鑑賞|輪組|車頭|車尾|座艙","Inspect|Wheels|Front|Rear|Cabin").split("|")[close_view]
	k.frame(detail+"   "+g.namecar(id),leave,-1,false)
	var y=k.body.position.y
	var owner=g.l(g.C.npc[car.owner].name)+"   " if car.source=="legend"||car.source=="signature" else ""
	var words=k.column(Rect2(k.body.position.x,y,k.body.size.x*.70,76.),2)
	k.say(words,owner+g.grade(car.tier)+"  "+g.rating(g.roster.effective_pi(id))+"  "+g.roster.rank_text(id),14,k.LIME)
	k.say(words,g.l(plan.name)+"   "+(g.paint_names()[colour] if colour else g.l(car.livery.name)),13,g.AQUA)
	var held=g.p.cars.has(id)
	if !held:k.say(words,g.roster.obtain_text(id),13,k.GOLD)
	var foot=k.body.end.y-50
	var mid=(y+foot)*.5
	k.place(t("上一台","Prev"),cycle.bind(-1),Rect2(k.body.position.x,mid-10,64,52),"plain",14)
	k.place(t("下一台","Next"),cycle.bind(1),Rect2(k.body.end.x-64,mid-10,64,52),"plain",14)
	var row=k.line(k.column(Rect2(k.body.position.x,foot,k.body.size.x,50)))
	k.key(row,t("換角度","Angle"),func():angle((view+1)%ANGLES.size()),"plain",14,50)
	k.key(row,t("輪組|車頭|車尾|整車|輪組","Wheels|Front|Rear|Full car|Wheels").split("|")[close_view],magnify,"plain",14,50)
	k.key(row,t("整車","Full car") if close_view==4 else t("座艙","Cabin"),cabin_view,"on" if close_view==4 else "plain",14,50)
	k.key(row,t("換顏色","Colour"),repaint,"plain",14,50)
	k.key(row,t("關燈","Lights off") if lights else t("開燈","Lights on"),switch_lights,"on" if lights else "plain",14,50)
	if held:k.key(row,t("開這台","Drive") if id!=g.p.car else t("去車庫","In garage"),choose,"main",15,50)
	elif car.source=="legend":k.key(row,t("去列傳","Story"),g.book.select.bind(int(car.owner)),"gold",15,50)
