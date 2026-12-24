# SPDX-License-Identifier: AGPL-3.0-only
# 由 tests/words.mjs 啟動。無頭模式，不開視窗，不評分畫面。
extends SceneTree
var g
var dir
var rows=[]
var pages=0
func _initialize():call_deferred("run")
func note(page,node,parent_box=Vector2.ZERO):
	for n in node.get_children():
		if n is Control&&!n.visible:continue
		if (n is Label||n is Button)&&!str(n.text).strip_edges().is_empty():
			var font=n.get_theme_font("font")
			var sz=n.get_theme_font_size("font_size")
			var fill=0.
			if n is Label&&n.autowrap_mode!=TextServer.AUTOWRAP_OFF:
				fill=n.get_line_count()*(font.get_height(sz)+n.get_theme_constant("line_spacing"))/(n.size.y+n.get_theme_constant("line_spacing"))
			else:
				for line in str(n.text).split("\n"):fill=maxf(fill,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x/(n.size.x-(10. if n is Button else 0.)))
			rows.append({"lang":g.lang,"page":page,"text":str(n.text),"fill":fill})
		note(page,n)
func look(page):
	pages+=1
	note(page,g.ui)
func state(data):
	g.busy=false
	g.ctx=data.duplicate(true);g.p=g.ctx.p
	if g.world:g.world.finishes21=g.p.get("campaign21",{}).get("finishes",{})
func result(more={}):
	var z={"time":78.123,"place":2,"hits":13,"drift":1240,"boost":2,"gold":12345,"ok":true,"first":true,"score":4,"unlock":"","earned":2,"starGain":2,"record":true,"fastest":77.123,"bonus":3600}
	z.merge(more,true)
	g.ctx.out=z
func run():
	dir=OS.get_cmdline_user_args()[-1]
	var d=JSON.parse_string(FileAccess.get_file_as_string(dir+"/fixture.json"))
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 400:
		await process_frame
		if g.current=="welcome"&&!g.busy:break
	g.replaying=true;g.qa_mode="tour";g.device_save=true;g.device_ads=true
	for lang in 2:
		g.lang=lang
		g.native_enabled=true;g.welcome();look("welcome");g.native_enabled=false
		g.device_save=true
		for set_name in ["fresh","rich"]:
			state(d[set_name])
			g.home();look("home "+set_name)
			g.settings();look("settings");g.about();look("about") if g.has_method("about") else null
			g.privacy();look("privacy");g.journal();look("journal");g.drive_settings();look("drive")
			g.garage();look("garage "+set_name)
			g.tasks();look("tasks "+set_name);g.races();look("races "+set_name);g.tour_map();look("tour")
			for i in 3:g.region_tab(i);look("tour%d"%i);g.tour_car();look("tour_car%d"%i);g.transcript();look("tape%d"%i)
			for i in 6:g.pool=i;g.show_pool();look("pool%d %s"%[i,set_name])
			g.rookie();look("rookie");g.apex();look("apex")
			g.music_room();look("music");g.school();look("school")
			for k in ["side","tech","event","car","special"]:
				for page in range(0,120,6):
					if page>0&&page>=g.C.missions.filter(func(v):return v.kind==k&&g.ctx.allowed.has(v.id)).size():break
					g.listing(k,page);look("list "+k)
			g.book.board();look("book")
			for i in 16:
				g.book.select(i)
				for j in 4:g.book.open_stage(j);look("chapter %d-%d"%[i,j])
			for i in 3:g.select_contract(i);look("contract%d"%i)
			g.black.enter();look("bp_enter")
			if g.black.speaking:g.black.skip()
			g.black.hub();look("bp_hub");g.black.daily();look("bp_daily");g.black.collection();look("bp_collection");g.black.endings();look("bp_ending")
			for c in 8:g.black.chapter(c);look("bp_chapter%d"%c);g.black.choose();look("bp_choice%d"%c);g.black.gallery();look("bp_gallery");g.black.workshop(c);look("bp_studio%d"%c)
			await process_frame
		state(d.drawn);g.drawn();look("drawn")
		state(d.rich)
		for i in 9:
			g.selected_slot=i;g.part_index=0;g.tuning();look("tuning%d"%i)
			g.part_index=99;g.tuning();look("tuning%d-end"%i)
		g.paint_editor()
		for i in 4:g.editing.position=i;g.paint_page();look("paint")
		g.begin_kit("c01")
		for i in 6:
			for j in 10:g.edit_slot(i,1);look("kit")
		for id in g.p.cars:
			g.current_car=g.p.cars.find(id);g.car_page();look("car "+id)
		g.atlas.open(g,"c01")
		for i in 5:
			g.atlas.select_group(i);look("atlas%d"%i)
			for id in g.atlas.groups[i].size():g.atlas.cycle(1);look("atlas%d"%i)
		if g.atlas.has_method("repaint"):
			for i in 10:g.atlas.repaint();look("atlas-colour")
			g.atlas.switch_lights();look("atlas-lights")
		for i in 3:g.atlas.magnify();look("atlas-close")
		await process_frame
		for v in g.C.missions:
			if v.kind in ["chronicle","contract"]:continue
			g.details(v);look("details "+v.id)
		for i in 80:
			g.black.select(i,false,-1);look("bp_brief%d"%i)
			if i%10 in [3,7,9]:g.black.select(i,true,-1);look("bp_elite%d"%i)
		for i in 3:g.black.select(int(g.p.campaign21.daily.jobs[i].level),false,i);look("bp_job")
		for i in 80:
			g.black.select(i,false,-1)
			g.black.talk(g.C.black21.stages[i].lines.map(func(s):return [0,g.l(s),0]),g.black.hub)
			while g.black.speaking:look("bp_dialog%d"%i);g.black.forward()
		for c in 8:
			g.black.ch=c
			for s in (7 if c==7 else 4):g.black.show_film(s,g.black.hub);look("bp_film");g.black.film.tick(4.);look("bp_film");g.black.film.finish()
		for k in ["team","end","decision","legacy"]:g.choice(k);look("choice "+k)
		g.board=[{"id":"10452033","time":88.123},{"id":"77120981","time":91.5}];g.cup_board();look("board")
		await process_frame
		# 成績頁
		for id in ["m01","play5","ex01","t00"]:
			for ok in [true,false]:
				state(d.rich);g.m=g.missions[id];result({"ok":ok,"place":1 if ok else 6});g.results();look("results "+id)
		for id in ["tour11","tour14","tour22","tour33"]:
			for ok in [true,false]:
				state(d.rich);g.m=g.missions[id];g.region=int(g.m.district);result({"ok":ok,"unlock":g.m.prize if ok else ""});g.results();look("results "+id)
		for id in ["heat0","crown1"]:
			for ok in [true,false]:
				state(d.rich);g.m=g.missions[id];result({"ok":ok,"unlock":g.m.prize if ok&&g.m.prize else ""});g.results();look("results "+id)
		for r in g.C.stories.roster:
			for id in r.ids:
				for ok in [true,false]:
					state(d.rich);g.m=g.missions[id];result({"ok":ok,"unlock":""});g.results();look("results "+id)
		state(d.rich)
		for i in [0,4,9,19,79]:
			for reason in ["","boxed","escape","crew","cargo","time","knockout","barrier","relay","speed","brake","drift","grip","place"]:
				g.black.index=i;g.black.ch=int(i/10.);g.black.elite=false;g.black.job=-1
				g.ctx.out={"bp":{"distance":1234,"reason":reason},"time":123.4,"place":2,"gold":2345,"metal":12,"stars":3,"ok":reason=="","first":true,"evidence":1,"cosmetic":1}
				g.black.last_reply=g.ctx.out;g.black.summary();look("bp_result")
		# 比賽畫面
		for r in d.packs:
			state(d.rich);g.m=g.missions[r.id];g.track=int(r.track);g.training=int(r.training)
			g.handle_packet(r.start.duplicate(true))
			look("race "+r.label);note("tag "+r.label,Control.new())
			for v in g.world.vehicles:
				var tag=v.get_node_or_null("RacerTag")
				if tag:rows.append({"lang":lang,"page":"tag "+r.label,"text":tag.text,"fill":0.})
			for sign3d in g.world.car_root.find_children("*","Label3D",true,false):
				if sign3d.name!="RacerTag"&&!sign3d.get_parent().has_meta("mounts")&&!sign3d.get_parent().name.begins_with("Suspension"):rows.append({"lang":lang,"page":"sign "+r.label,"text":sign3d.text,"fill":0.})
			for f in r.frames:
				g.snap=f;g.pos=f.cars.duplicate(true);g.countdown=-1.
				g.render_race(.05);look("race "+r.label)
			await process_frame
		g.clear("wait")
		# 錯誤訊息：每一種原因都跳一次
		state(d.rich);g.home()
		for reason in ["save","online","ads_unavailable","pending","funds","tickets","rotation","locked","cooldown","car","invalid","expired","identity","conflict","configuration","quota"]:
			g.received(0,400,[],JSON.stringify({"error":reason}).to_utf8_buffer());look("error "+reason)
		g.received(0,0,[],PackedByteArray());look("error offline")
	var f=FileAccess.open(dir+"/words.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(rows));f.close()
	print("WORDS pages=",pages," rows=",rows.size())
	g.loop.stop()
	for sound in [g.engine,g.tires_audio,g.road_noise,g.contact_audio]:sound.stop();sound.stream=null
	g.queue_free()
	await create_timer(.3).timeout
	quit()
