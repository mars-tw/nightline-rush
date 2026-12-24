extends Node
# 只放進實機驗收包：遊戲原封不動，由這支程式像玩家一樣點按鈕、用觸控區開車。
# 第一輪不錄影：第一次打開直接進第一場，跑完看成績，回首頁停十秒量倒影的幀率，
# 再進第二關（六車同場）量十六秒，量完就離開。新手第一場只看得到三台，另外記在 first_race。
# 第二輪全程錄影：首頁停十秒 → 按「出發」 → 完整一場比賽，中途暫停再繼續 → 結算 → 回首頁。
const RESULTS="user://GameLoopResults"
const STEP_US=92000
var g
var lap=1
var clip:FileAccess
var frames=[]
var began=0
var due=0
var writing=false
var measured={}
var notes=[]
# 每一格超過 30 毫秒都記：開跑後幾毫秒、這格多久、停在哪一頁、還有幾樣東西在背景載、是不是在等存檔
var stalls=[]
var opened=0
var before=0
func _ready():
	g=load("res://main.tscn").instantiate()
	add_child(g)
	run()
func until(cond,limit=40.):
	var t=Time.get_ticks_msec()
	while !cond.call():
		if Time.get_ticks_msec()-t>limit*1000:notes.append("timeout "+g.current);return false
		await get_tree().process_frame
	return true
func rest(sec):await get_tree().create_timer(sec).timeout
func tap(look_or_text):
	for b in g.ui.find_children("*","Button",true,false):
		if !b.is_visible_in_tree()||b.disabled:continue
		var name=b.text if b.text else str(b.get_meta("say",""))
		if b.get_meta("look","")!=look_or_text&&!name.begins_with(look_or_text):continue
		var at=b.get_global_transform_with_canvas()*(b.size*.5)
		for down in [true,false]:
			var e=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.position=at;e.global_position=at
			get_viewport().push_input(e,true)
			await get_tree().process_frame
		notes.append("tap "+name.left(20));return true
	notes.append("missing "+look_or_text);return false
func run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(RESULTS))
	await until(func():return g.current=="race"&&!g.first_race_frame,60.)
	notes.append("first launch: "+g.current)
	await until(func():return g.current=="results"&&!g.busy,90.)
	var first=summary(false)
	await rest(1.);await tap(g.tr2("回首頁","Home"));await until(func():return g.current=="home")
	var idle=await measure_home()
	await tap(g.tr2("繼續","Continue"))
	await until(func():return g.current=="race"&&!g.first_race_frame,60.)
	await until(func():return g.current!="race"||!g.meter.armed&&!g.meter.last_report.is_empty()&&int(g.snap.tick)>40,60.)
	measured=summary(false)
	measured.home=idle;measured.first_race=first
	put("intervals.json",{"microseconds":Array(g.meter.intervals)})
	if g.current=="race":
		await tap(g.tr2("暫停","Pause"));await rest(.7)
		await tap(g.tr2("離開","Leave"));await rest(.7)
		await tap(g.tr2("離開這場","Leave race"))
	else:await tap(g.tr2("回首頁","Home"))
	await until(func():return g.current!="race",10.)
	if g.current!="home":g.home()
	put("unrecorded.json",measured)
	lap=2;clip=FileAccess.open("user://six-car.mjpg",FileAccess.WRITE)
	began=Time.get_ticks_usec();due=began
	await rest(10.);await tap(g.tr2("繼續","Continue"))
	await until(func():return g.current=="race"&&!g.first_race_frame,60.)
	# 量完十八秒才暫停，暫停的時間不算進幀率
	await until(func():return g.current!="race"||!g.meter.armed&&!g.meter.last_report.is_empty()&&int(g.snap.tick)>40,60.)
	if g.current=="race"&&!g.busy:
		var tick=int(g.snap.tick)
		await tap(g.tr2("暫停","Pause"));await rest(1.6)
		notes.append("paused %s, moved %d ticks"%[g.paused,int(g.snap.tick)-tick])
		await tap("main")
	await until(func():return g.current in ["results","choice"]&&!g.busy,90.)
	var recorded=summary(true)
	await rest(3.);await tap(g.tr2("回首頁","Home"));await until(func():return g.current=="home");await rest(2.)
	lap=3;await until(func():return !writing,5.)
	clip.close()
	put("capture-index.json",{"frames":frames,"columns":["relative_us","jpeg_bytes","tick","mask"],"recorded_pass":recorded,"measured_pass":measured,"steps":notes,"stalls":stalls,"stall_columns":["ms_since_open","gap_ms","lap","page","loading","saving"]})
	print("NL_LAB ",JSON.stringify(notes)," frames ",frames.size()," stalls ",JSON.stringify(stalls.slice(0,40)))
	g.native({"op":"stop"})
# 首頁停十秒，一格一格記時間。reflection 是停完時倒影還在不在，不在就是自動降級了。
func measure_home():
	var gaps=[]
	var last=Time.get_ticks_usec()
	var end=last+10000000
	while last<end:
		await get_tree().process_frame
		var now=Time.get_ticks_usec()
		gaps.append(now-last);last=now
	gaps.sort()
	var total=0
	for x in gaps:total+=x
	return {"seconds":total*.000001,"frames":gaps.size(),"fps":1000000.*gaps.size()/total,"p95_ms":.001*gaps[ceili(gaps.size()*.95)-1],"worst_ms":.001*gaps[-1],"over_33ms":gaps.filter(func(x):return x*30>1000000).size(),"reflection":g.mirror_view.visible,"lite":g.home_lite}
func summary(filming):
	var r=g.meter.last_report.duplicate(true)
	r.capture=filming
	r.device=OS.get_model_name()
	r.renderer=RenderingServer.get_video_adapter_name()
	r.viewport=str(g.vp.size)
	r.points=str(g.kit.size)
	r.safe=str(g.kit.safe)
	r.route=int(g.track if g.mode=="open" else g.m.ch)
	r.mission=g.m.id
	return r
func put(name,data):
	var f=FileAccess.open(RESULTS+"/"+name,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify(data));f.close()
func _process(_dt):
	var now=Time.get_ticks_usec()
	if !opened:opened=now
	elif now-before>30000&&stalls.size()<400:stalls.append([(now-opened)/1000,(now-before)/1000,lap,g.current,g.fetching.size(),g.busy])
	before=now
	if g.current=="race"&&is_instance_valid(g.pad)&&!g.paused&&!g.busy&&g.pos.size():drive()
	if lap==2&&began:film(Time.get_ticks_usec())
# 只操作觸控區，不碰物理。
func drive():
	var row=g.snap.cars[g.player]
	var pad=g.pad
	var v=float(row[2])
	var x=float(row[1])
	var curve=g.world.ride.route.curve(float(row[0])+v*.16)
	var steer=clampf(clampf(curve*v*v*.021,-.79,.79)+(clampf(curve*104.,-1.4,1.4)-x)*.23-float(row[3])*.066,-1.,1.)
	var sweep=absf(curve)>.004&&v>25.&&absf(x)<4.7
	if sweep&&steer*curve>0.:steer=signf(curve)*maxf(.45,absf(steer))
	if !pad.fingers.has(41):pad.contact(41,pad.stick,true)
	pad.contact(41,pad.stick+Vector2(steer*86.*pad.button_scale,0.),true,true)
	var boost=!sweep&&v>1.&&absf(curve)<.0039&&row[5]>5.
	if sweep||boost:pad.contact(42,pad.brake if sweep else pad.nitro,true,pad.fingers.has(42))
	elif pad.fingers.has(42):pad.contact(42,pad.nitro,false)
func film(now):
	if writing||now<due||frames.size()>=950:return
	writing=true
	due=now+STEP_US
	await RenderingServer.frame_post_draw
	var image=get_viewport().get_texture().get_image()
	if image&&!image.is_empty():
		image.convert(Image.FORMAT_RGB8)
		if image.get_width()>1280:image.resize(1280,2*roundi(640.*image.get_height()/image.get_width()),Image.INTERPOLATE_BILINEAR)
		var raw=image.save_jpg_to_buffer(.86)
		if raw.size()>0:
			clip.store_buffer(raw)
			frames.append([now-began,raw.size(),(lap*1000+int(g.snap.get("tick",0))) if g.current=="race" else (lap*1000+(9000 if frames.size()>60 else 0)),g.mask])
	writing=false
