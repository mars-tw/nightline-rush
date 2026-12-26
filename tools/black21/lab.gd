extends Node
# 只放進實機驗收包：遊戲原封不動，由這支程式像玩家一樣點按鈕、用觸控區開車。
# 完整賽事各超過兩分鐘。實機額度的一個 Game Loop 只量同一場的開場，不加速、不改物理。
# 第一輪首關六車，預熱兩秒、量十六秒，不錄影。暫停離開後量首頁十秒。
# 第二輪首頁開始錄影，點「繼續」重跑首關，量完同一段後暫停、繼續、離開回首頁。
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
# 兩輪都必須重新啟動量測，不能沿用上輪已完成的報表。
func sample_grid():
	if not (await until(func():return g.current=="race"&&!g.first_race_frame&&!g.busy,50.)):return false
	if !g.meter.armed||g.m.id!="m01":
		notes.append("unexpected race "+str(g.m.id))
		return false
	if not (await until(func():return g.current!="race"||!g.meter.armed,40.)):return false
	if g.current!="race"||g.meter.intervals.is_empty()||g.meter.last_report.is_empty():return false
	var report=g.meter.last_report
	notes.append("pass %d  %d visible  %.2fs"%[lap,report.peak_visible,report.seconds])
	return report.cars==6&&report.peak_visible==6&&report.seconds>=16.
func exit_to_home():
	if not (await tap(g.tr2("暫停","Pause"))):return false
	await rest(.85)
	if !g.paused||not (await tap(g.tr2("離開","Leave"))):return false
	await rest(.85)
	if not (await tap(g.tr2("離開這場","Leave race"))):return false
	return await until(func():return g.current=="home",10.)
func sample_both():
	if not (await sample_grid()):return false
	measured=summary(false)
	put("intervals.json",{"microseconds":Array(g.meter.intervals)})
	if not (await exit_to_home()):return false
	measured.home=await measure_home()
	put("unrecorded.json",measured)
	clip=FileAccess.open("user://six-car.mjpg",FileAccess.WRITE)
	if !clip:return false
	lap=2
	began=Time.get_ticks_usec();due=began
	await rest(10.)
	if not (await tap(g.tr2("繼續","Continue"))):return false
	if not (await sample_grid()):return false
	recorded=summary(true)
	if not (await tap(g.tr2("暫停","Pause"))):return false
	await rest(.4)
	if !g.paused:return false
	var tick=int(g.snap.tick)
	await rest(1.2)
	var moved=int(g.snap.tick)-tick
	notes.append("paused %s, moved %d ticks"%[g.paused,moved])
	if moved!=0||not (await tap(g.tr2("繼續","Resume"))):return false
	if not (await until(func():return !g.paused&&int(g.snap.tick)>tick+40,12.)):return false
	if not (await exit_to_home()):return false
	await rest(2.)
	return true
var recorded={}
func run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(RESULTS))
	var ok=await sample_both()
	lap=3
	if not (await until(func():return !writing,5.)):ok=false
	if clip:clip.close()
	if !ok:
		notes.append("incomplete sample on "+g.current)
		recorded={} # 未完成時明確拒收，不把第一次的報表當成錄影輪。
	put("capture-index.json",{"complete":ok,"frames":frames,"columns":["relative_us","jpeg_bytes","tick","mask"],"recorded_pass":recorded,"measured_pass":measured,"steps":notes,"stalls":stalls,"stall_columns":["ms_since_open","gap_ms","lap","page","loading","saving"]})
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
	# 起步先輕踩煞車半秒，讓前排離開盲區，量測時能看見五名對手。
	var sweep=int(g.snap.tick)<10||(absf(curve)>.004&&v>25.&&absf(x)<4.7)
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
