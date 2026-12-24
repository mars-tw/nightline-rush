extends Node
var UI:Font
var vp:SubViewport
var scene_ready=false
var beta_draw_busy=false
var first_race_frame=false
var is_compatibility=false
var audio_ready=false
var beta_test=false
var beta_targets=[]
var beta_target=0
var beta_return_pool=false
var beta_cars=["c01"]
var beta_tickets=0
var beta_pity=0
var beta_car="c01"
var beta_message=""
var beta_active=false
var load_cycle=0
var sim_log=false
func trace_stage(stage):
	if !native_enabled:return
	print("NL_STAGE ",Time.get_ticks_msec()," ",stage)
	if sim_log:
		var f=FileAccess.open("user://stage.txt",FileAccess.WRITE)
		if f:
			f.store_string(str(Time.get_ticks_msec())+" "+stage)
			f.close()
const FAST=preload("res://art/Speed.ttf")
var PORT:Texture2D
var SKY:Texture2D
var ZERO:Texture2D
const WHITE=Color("f6f8ff")
const HINT=Color("b7c5df")
const INK=Color("080d19")
const PANEL=Color("141e32f5")
const LIME=Color("d5fa43")
const CORAL=Color("ff6846")
const GOLD=Color("ffcd6b")
const AQUA=Color("75ecfa")
const RANKS=[Color("c3d3e4"),Color("7aceff"),Color("b69aff"),GOLD,CORAL,LIME]
var C:Dictionary
var p={}
var ctx={}
var missions={}
var url=""
var token=""
var world
var ui=Control.new()
var backdrop=TextureRect.new()
var lang=0
var current="home"
var req:HTTPRequest
var busy=false
var next_call:Callable
var audio_on=true
var mode="main"
var m={}
var pool=0
var target_index=0
var selected_slot=0
var current_car=0
var part_index=0
var editing={}
var lock=-1
var track=0
var qa=false
var exhibition=false
var showroom=false
var qa_dir=""
var qa_mode=""
var local=false
var use_loan=false
var msg_serial=0
var socket:WebSocketPeer
var waiting:Label
var packet={}
var snap={}
var pos=[]
var player=0
var buttons={}
var active_touches={}
var preferences={"style":0,"response":1,"mirrored":false,"layout":1,"haptics":true}
var drive_config=ConfigFile.new()
var training=0
var drill
const DRIVE_PREFS="user://drive.cfg"
const REQUEST="user://nightline_req.json"
var outbox=[]
var unsaved={}
var ad_attempt=0
var hold_until=0
var tap_guard=250
var tap_from=0
var mask=0
var pad
var sim_shots=false
var meter=preload("res://frame_probe.gd").new()
var shot_index=0
var capture_pending=false
var elapsed=0.0
var last_mask=-1
var packet_age=0.0
var replaying=false
var screen_fx
var studio_finish:ShaderMaterial
var road_noise=AudioStreamPlayer.new()
var tires_audio=AudioStreamPlayer.new()
var scene_view:TextureRect
var arcade_preview=false
var in_sprint=false
var countdown=0.0
var seq=0
var reconnect=0
var meta={}
var loop=preload("res://soundtrack.gd").new()
var black=preload("res://black21.gd").new()
var book=preload("res://driver_book.gd").new()
var atlas=preload("res://body_atlas.gd").new()
var design_demo=false
var engine=AudioStreamPlayer.new()
var contact_audio=AudioStreamPlayer.new()
var room_code=""
var board=[]
var native_enabled=false
var device_lab=false
var prior_tickets=0
var ad_poll=0
var ad_loading=false
var ad_playing=false
var device_ads=false
const POLICY="https://example.invalid/privacy"
var device_save=false
var inbox_elapsed=0.
var region=0
var tour_preview=false
var grid_preview=false
var focus_stage=""
var guest=false

func tr2(zh,en):
	return zh if lang==0 else en
func l(arr):return str(arr[lang])
func num(x):return str(int(x)).pad_zeros(2)
# 給人看的說法都集中在這裡。存檔、規則和素材用的代號照舊，但是不直接印到畫面上。
const ORIGIN={
	"standard":["街道跑車","Street car"],"rookie":["新手限定車","Rookie exclusive"],"story":["生涯獎勵車","Career reward"],
	"rival":["黑峰車手的車","Black Apex car"],"apex":["軒割的座車","Xuan’s car"],"weekly":["每週限定車","Weekly special"],
	"season":["賽季獎勵車","Season reward"],"tour":["巡迴獎勵車","Tour prize"],"signature":["挑戰賽獎勵車","Rival prize"],
	"legend":["車手列傳獎勵車","Driver story prize"],"black21":["黑峰密令限定車","Black Apex build"]}
func grade(tier):return tr2("%s 級","Class %s")%C.tiers[int(tier)]
func rating(pi):return tr2("性能 %d","Rating %d")%int(pi)
func credits(n):return tr2("金幣 %d","Credits %d")%int(n)
func placing(n):return tr2("第 %d 名"%int(n),["1st","2nd","3rd","4th","5th","6th"][clampi(int(n)-1,0,5)])
func paint_names():return tr2("原廠色|熔岩橘|海水綠|鈷藍|珍珠白|琥珀金|極光紫|曜石黑|櫻桃紅|螢光綠","Factory|Ember|Lagoon|Cobalt|Pearl|Amber|Ultraviolet|Obsidian|Cherry|Lime").split("|")
func enter_key():return "     ENTER" if OS.get_name()=="Windows" else ""
func namecar(id):
	var s=C.cars[id].name
	return s if !lang else s.replace("赤焰 ","Blaze ").replace("夜鷹 ","Night ").replace("雪狼 ","Wolf ")
func _notification(what):
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_RESUMED]&&is_instance_valid(loop):
		loop.app_pause(what==NOTIFICATION_APPLICATION_PAUSED)
	# 切回來時手還沒就位。單人賽重新倒數三秒，原生端收到 hold 會停住同樣的時間。
	if what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN]&&native_enabled&&current=="race"&&snap.has("tick")&&!first_race_frame&&!busy&&countdown<=0.&&solo_race():
		countdown=3.
		hold_until=Time.get_ticks_msec()+2500
		native({"op":"hold"})
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		active_touches.clear()
		if is_instance_valid(pad):pad.reset()
		if current=="race"&&!first_race_frame&&mask!=0&&!replaying:
			if native_enabled:native({"op":"input","mask":0,"ready":true})
			elif socket&&socket.get_ready_state()==WebSocketPeer.STATE_OPEN:
				seq+=1
				socket.send_text(JSON.stringify({"type":"key","seq":seq,"mask":0}))
		mask=0;last_mask=-1
	if what==NOTIFICATION_WM_CLOSE_REQUEST&&OS.get_name()=="Windows":
		loop.stop();engine.stop();road_noise.stop();tires_audio.stop();contact_audio.stop()
		if socket:socket.close()
		await get_tree().create_timer(.10).timeout
		get_tree().quit()
func solo_race():
	return guest||ctx.get("out") is Dictionary&&ctx.out.get("transport","")=="solo"
func _ready():
	book.init(self)
	if OS.get_name()=="Windows":get_tree().auto_accept_quit=false
	native_enabled=OS.get_name()=="iOS"
	is_compatibility=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	if native_enabled:
		sim_log=OS.get_cmdline_user_args().has("--capture-sprint")
		trace_stage("root_ready")
		# The UI and 3D buffers are independent of the Retina framebuffer.
		get_window().content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
		if is_compatibility:get_window().content_scale_size=Vector2i(800,450)
		get_window().msaa_3d=Viewport.MSAA_DISABLED
	var cl=CanvasLayer.new()
	cl.layer=-15
	add_child(cl)
	cl.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scene_view=TextureRect.new()
	scene_view.visible=false
	scene_view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	scene_view.stretch_mode=TextureRect.STRETCH_SCALE
	cl.add_child(scene_view)
	scene_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl=CanvasLayer.new()
	add_child(cl)
	cl.add_child(ui)
	ui.size=Vector2(1440,810)
	ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(reflow)
	reflow()
	req=HTTPRequest.new()
	req.timeout=15
	add_child(req)
	req.request_completed.connect(received)
	add_child(loop)
	add_child(engine)
	add_child(contact_audio)
	add_child(road_noise)
	add_child(tires_audio)
	for x in OS.get_cmdline_user_args():
		if x.begins_with("url="):url=x.trim_prefix("url=")
		if x.begins_with("token="):token=x.trim_prefix("token=")
		if x.begins_with("--shots="):qa_dir=x.trim_prefix("--shots=")
		if x.begins_with("--view="):qa_mode=x.trim_prefix("--view=")
		if x=="--qa":qa=true
		if x=="--arcade":arcade_preview=true
		if x=="--atlas"&&OS.get_name()=="Windows":design_demo=true
		if x=="--tour":tour_preview=true
		if x=="--spec":grid_preview=true
		if x=="--exhibition"&&OS.get_name()!="iOS":exhibition=true
		if x=="--showroom"&&OS.get_name()!="iOS":showroom=true
		if x=="--en":lang=1
	if OS.get_name()=="Windows"&&OS.get_executable_path().get_file().to_lower()=="nightlinerush-arcade.exe":arcade_preview=true
	if OS.get_name()=="Windows"&&OS.get_executable_path().get_file().to_lower() in ["nightlinerush-tour.exe","nightlinerush-night.exe","nightlinerush-pro.exe","nightlinerush-sound.exe","nightlinerush-rivals.exe","nightlinerush-chronicles.exe","nightlinerush-studio.exe","nightlinerush-paint.exe","nightlinerush-detail.exe","nightlinerush-modular.exe","nightlinerush-black21.exe"]:tour_preview=true
	lang=int(ProjectSettings.get_setting("nightline/language",lang))
	if OS.get_name()=="iOS":lang=0 if OS.get_locale_language().begins_with("zh") else 1
	if drive_config.load(DRIVE_PREFS)==OK:
		for option in preferences:
			var saved=drive_config.get_value("touch",option,preferences[option])
			if typeof(saved)==typeof(preferences[option]):
				preferences[option]=saved if saved is bool else clampi(saved,0,2)
	var music_level=drive_config.get_value("audio","music",3)
	loop.set_level(music_level if music_level is int else 3)
	audio_on=drive_config.get_value("audio","on",true)!=false
	AudioServer.set_bus_mute(0,!audio_on)
	if FileAccess.file_exists("user://lang.txt"):lang=int(FileAccess.get_file_as_string("user://lang.txt"))%2
	local=url.begins_with("http://127.0.0.1:")
	if native_enabled:
		# Give UIKit a cheap first frame before starting the game, audio or any SDK.
		txt(80,265,1210,141,"NIGHTLINE   /   RUSH",107,LIME,true)
		block(84,445,316,6,AQUA)
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
		trace_stage("title_drawn")
	UI=load("res://art/Noto.otf")
	# 斜體數字字型沒有中文字，缺的字用內文字型補，數字和中文才能寫在同一行。
	var speed:Font=FAST
	speed.fallbacks=[UI]
	C=JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
	black.g=self
	for item in C.missions:missions[item.id]=item
	if native_enabled:
		welcome()
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
		trace_stage("menu_drawn")
		scene_ready=true
		native({"op":"config"})
		return
	PORT=load("res://art/garage.png")
	SKY=load("res://art/harbor.png")
	ensure_world()
	setup_audio()
	if local:send({"op":"profile"},boot)
	elif OS.get_name()=="Windows":launch_preview()
	else:welcome()

func ensure_world():
	if world!=null:return
	if !PORT:PORT=load("res://art/garage.png")
	if !SKY:SKY=load("res://art/harbor.png")
	world=load("res://world.gd").new()
	world.library=C
	vp=SubViewport.new()
	vp.transparent_bg=true
	studio_finish=ShaderMaterial.new()
	studio_finish.shader=preload("res://motors/showroom.gdshader")
	fit_camera()
	vp.own_world_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(vp)
	vp.add_child(world)
	scene_view.texture=vp.get_texture()
	screen_fx=ShaderMaterial.new()
	screen_fx.shader=load("res://velocity.gdshader")
	trace_stage("world_loaded")

func show_world(enabled):
	scene_view.visible=enabled
	if enabled:
		ensure_world()
		fit_camera()
	if world:
		world.visible=enabled
		vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
		if !enabled:world.clear()

func launch_preview():
	var base=OS.get_executable_path().get_base_dir().get_base_dir()
	if OS.has_feature("editor"):base=ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	var script=base.path_join("server/preview.mjs")
	if !FileAccess.file_exists(script):welcome();return
	var pid=str(OS.get_process_id())
	var path=OS.get_environment("LOCALAPPDATA").path_join("NightlineRush").path_join(pid+".port")
	if FileAccess.file_exists(path):DirAccess.remove_absolute(path)
	token=Crypto.new().generate_random_bytes(32).hex_encode()
	var args=[script,"--owner="+pid,"--secret="+token]
	if qa:args.append("--qa")
	if exhibition:args.append("--exhibition")
	if showroom:args.append("--showroom")
	if arcade_preview:args.append("--arcade")
	if design_demo:args.append("--atlas")
	if tour_preview:args.append("--tour")
	var handle=OS.create_process("node.exe",args,false)
	if handle<0:welcome();return
	for i in 50:
		await get_tree().create_timer(.1).timeout
		if FileAccess.file_exists(path):
			url=FileAccess.get_file_as_string(path).strip_edges()
			if !url.begins_with("http://127.0.0.1:")||!url.get_slice(":",2).is_valid_int():continue
			DirAccess.remove_absolute(path)
			local=true
			send({"op":"profile"},boot)
			return
	welcome()

func fit_camera():
	if !vp:return
	var area=get_viewport().get_visible_rect().size
	var ratio=clampf(area.x/maxf(area.y,1.),1.20,2.55)
	var height=288. if is_compatibility else (720. if native_enabled else 900.)
	if current!="race":ratio=16./9.
	# Preserve subpixel garage shadows across the transparent composite.
	# Leave the racing resolution and device antialiasing budget unchanged.
	var inspect_car=current!="race"&&!is_compatibility
	vp.use_hdr_2d=inspect_car
	vp.msaa_3d=Viewport.MSAA_DISABLED if is_compatibility||native_enabled else (Viewport.MSAA_4X if inspect_car else Viewport.MSAA_2X)
	if inspect_car:scene_view.material=studio_finish
	elif scene_view.material==studio_finish:scene_view.material=null
	var budget=height*height*16./9.
	var actual=minf(height,sqrt(budget/ratio))
	vp.size=Vector2i(roundi(ratio*actual),roundi(actual))
	scene_view.stretch_mode=TextureRect.STRETCH_SCALE if current=="race" else TextureRect.STRETCH_KEEP_ASPECT_CENTERED

func reflow():
	var size=get_viewport().get_visible_rect().size
	ui.scale=Vector2.ONE*minf(size.x/1440,size.y/810)
	ui.position=(size-ui.size*ui.scale)*.5
	if is_instance_valid(pad):pad.arrange(preferences,ui.position/ui.scale)
	fit_camera()

func setup_audio():
	if audio_ready:return
	audio_ready=true
	var sample=AudioStreamWAV.new()
	sample.mix_rate=22050
	sample.format=AudioStreamWAV.FORMAT_16_BITS
	sample.loop_mode=AudioStreamWAV.LOOP_FORWARD
	sample.loop_end=22050
	var bytes=PackedByteArray()
	bytes.resize(44100)
	var wind=PackedByteArray()
	var rubber=PackedByteArray()
	wind.resize(44100);rubber.resize(44100)
	var noise=RandomNumberGenerator.new()
	noise.seed=771
	var band=0.
	for i in 22050:
		var t=TAU*i/22050.0
		var r=noise.randf_range(-1.,1.)
		band+=.18*(r-band)
		var pulse=t*53+.037*sin(7*t)+.022*band
		var v=.68*sin(pulse)+.56*sin(pulse*2)+.49*sin(pulse*3+.4)+.26*sin(pulse*5)+.19*sin(pulse*7)+.08*sin(pulse*11)+.12*sin(t*317)+band*.26
		bytes.encode_s16(i*2,int(13000*tanh(v*1.41)))
		wind.encode_s16(i*2,int(21600*band+2900*r+1450*sin(363*t)*sin(19*t)))
		rubber.encode_s16(i*2,int((.38*sin(749*t+6*sin(t*13))+.22*sin(1041*t+14*sin(t*4))+.17*r+.55*band)*14100))
	for x in [road_noise,tires_audio]:
		var layer=sample.duplicate()
		layer.data=wind if x==road_noise else rubber
		x.stream=layer
		x.volume_db=-60
	# A single short body impact, separate from the engine, tire and music buses.
	var thud=sample.duplicate()
	var hit_bytes=PackedByteArray()
	hit_bytes.resize(9260)
	var rumble=0.
	for n in 4630:
		var t=n/22050.
		var noise_sample=noise.randf_range(-1.,1.)
		rumble=lerpf(rumble,noise_sample,.085)
		var resonant=sin(TAU*(132.-t*268.)*t)*exp(-t*35.)*.59
		var vibration=(rumble*1.8+sin(t*1065.)*.25)*exp(-t*24.)
		hit_bytes.encode_s16(2*n,roundi(24500.*tanh(resonant+vibration+noise_sample*exp(-t*109.))))
	thud.loop_mode=AudioStreamWAV.LOOP_DISABLED
	thud.data=hit_bytes
	contact_audio.stream=thud
	sample.data=bytes
	engine.stream=sample
	engine.volume_db=-10
	if current!="race":loop.play_cue(loop.GARAGE)

func style(bg,outline=Color.TRANSPARENT):
	var s=StyleBoxFlat.new()
	s.bg_color=bg
	s.set_corner_radius_all(7)
	s.set_border_width_all(1 if outline.a>0 else 0)
	s.border_color=outline
	return s
func block(x,y,w,h,col,parent=ui):
	var area=ColorRect.new()
	parent.add_child(area)
	area.position=Vector2(x,y)
	area.size=Vector2(w,h)
	area.color=col
	area.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return area
func shade(c1,c2):
	var g=Gradient.new()
	g.colors=PackedColorArray([c1,c1.lerp(c2,.16),c2])
	g.offsets=PackedFloat32Array([0.0,0.33,1.0])
	var t=GradientTexture2D.new()
	t.gradient=g
	var rect=TextureRect.new()
	ui.add_child(rect)
	# 手機比 16:9 寬、平板比較高，暗幕要蓋到畫面邊緣，不然兩側會看到一條直線。
	rect.position=Vector2(0,-600)
	rect.size=Vector2(1440,2010)
	rect.texture=t
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	block(-1300,-600,1300,2010,c1)
	block(1440,-600,1300,2010,c2)
# 內文字型把彎引號當全形，英文會斷成「rival’ s」。英文版改用直引號。
func latin(s):
	return str(s) if lang==0 else str(s).replace("’","'").replace("‘","'").replace("“","\"").replace("”","\"")
func txt(x,y,w,h,s,sz=24,c=WHITE,bold=false,align=0,parent=ui):
	var a=Label.new()
	parent.add_child(a)
	a.add_theme_font_override("font",FAST if bold else UI)
	a.add_theme_font_size_override("font_size",sz)
	a.add_theme_color_override("font_color",c)
	a.position=Vector2(x,y)
	a.size=Vector2(w,h)
	a.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	a.horizontal_alignment=align
	a.mouse_filter=Control.MOUSE_FILTER_IGNORE
	a.clip_text=true
	a.text=latin(s)
	return a
func para(x,y,w,h,s,sz=24,c=WHITE):
	var a=txt(x,y,w,h,s,sz,c)
	a.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	a.add_theme_constant_override("line_spacing",6)
	return a
func btn(x,y,w,h,s,cb,fill=PANEL,sz=23,fg=WHITE):
	var a=Button.new()
	ui.add_child(a)
	a.position=Vector2(x,y)
	a.size=Vector2(w,h)
	a.add_theme_font_override("font",UI)
	a.add_theme_font_size_override("font_size",sz)
	a.add_theme_color_override("font_color",INK if fill==LIME or fill==GOLD else fg)
	for state in ["normal","pressed","hover","focus","disabled"]:
		var color=fill
		if state=="pressed":color=fill.darkened(.22)
		if state=="hover":color=fill.lightened(.13)
		a.add_theme_stylebox_override(state,StyleBoxEmpty.new() if state=="focus" else style(color,Color("677c9850")))
		if fill==LIME or fill==GOLD:a.add_theme_color_override("font_"+state+"_color",INK)
	a.text=latin(s)
	a.clip_text=true
	a.focus_mode=Control.FOCUS_NONE
	if cb is Callable:a.pressed.connect(press.bind(cb))
	else:a.disabled=true
	return a
# 連點兩下時，第二下會落在剛換好的頁面上，按到不想按的東西。換頁後的一瞬間先不收。
func press(cb):
	if Time.get_ticks_msec()>=tap_from:cb.call()
func toast(s):
	msg_serial+=1
	var v=msg_serial
	var bar=block(295,632,850,56,Color("090f1af9"))
	txt(0,0,850,56,s,21,GOLD,false,1,bar)
	await get_tree().create_timer(3).timeout
	if is_instance_valid(bar)&&v<=msg_serial:bar.queue_free()

func clear(page,black_apex=false):
	if page!="race":meter.clear()
	if page not in ["wait","race","results"]:training=0;drill=null
	load_cycle+=1
	pad=null
	if page!=current:tap_from=Time.get_ticks_msec()+tap_guard
	current=page
	if page=="race":
		loop.play_cue(loop.race_cue(int(packet.cfg.track),m),true)
	elif page!="soundtrack"&&(audio_ready||scene_ready):
		loop.play_cue(loop.XUAN if black_apex||page in ["apex","board"] else loop.GARAGE)
	for n in ui.get_children():
		ui.remove_child(n)
		n.queue_free()
	active_touches.clear()
	buttons.clear()
	if page!="race":
		first_race_frame=false
		engine.stop();road_noise.stop();tires_audio.stop();contact_audio.stop()
		scene_view.material=null
		show_world(page in ["home","garage","paint","arcade","tour_car","prize","bodykit","contracts","trophy","chapter","chapter_end","atlas","bp_studio","bp_film"])
		backdrop.texture=PORT
		backdrop.modulate=Color.WHITE
		if page not in ["home","garage","paint","arcade","apex","details","tour_car","prize","bodykit","contracts","trophy","chapter","chapter_end","atlas","bp_studio","bp_film"]:shade(Color("070d19f9"),Color("0a1225d8"))

func status(title,tab=0):
	block(-1200,-500,4000,583,Color("080e1beb"))
	txt(50,13,660,55,title,30)
	txt(700,20,231,43,credits(p.gold),28,GOLD,true,2)
	txt(950,20,193,43,tr2("材料  ","Parts  ")+str(int(p.metal)),21,HINT,false,2)
	btn(1190,15,95,51,tr2("EN","繁中"),language,PANEL,20)
	btn(1298,15,94,51,tr2("設定","Settings"),settings,PANEL,20)
	if tab>=0:nav(tab)
func nav(tab):
	block(-1200,715,4000,590,Color("070d19fa"))
	var a=[tr2("首頁","Home"),tr2("車庫","Garage"),tr2("巡迴地圖","Tour map"),tr2("賽事","Races"),tr2("收藏","Collection")]
	var f=[home,garage,tour_map,races,collection]
	for i in 5:
		var selected=[0,1,4,2,3][i]==tab
		var x=54+i*269
		btn(x,722,255,75,a[i],f[i],Color("19273c") if selected else Color("080e19"),24,LIME if selected else HINT)
		if selected:block(x+48,715,159,4,LIME)
func send(a,cb):
	if busy:return
	a.tour=1
	a.series=1
	a.chronicle=1
	a.hull=1
	a.handling=20
	if device_save:
		inbox_elapsed=0.
		next_call=cb
		busy=true
		native({"op":"deviceCareer","action":a})
		return
	if url.is_empty():toast(tr2("現在連不上線，先跑本機生涯或單場試駕。","Can’t connect right now. Device career and practice still work."));return
	next_call=cb
	busy=true
	var err=req.request(url+"/api",["Content-Type: application/json","Authorization: Bearer "+token],HTTPClient.METHOD_POST,JSON.stringify(a))
	if err!=OK:busy=false;toast(tr2("連不上線，等一下再試試看","Can’t connect right now. Try again in a moment."))
func received(_result,code,_headers,body):
	busy=false
	var obj=JSON.parse_string(body.get_string_from_utf8()) if !body.is_empty() else null
	if code!=200||!(obj is Dictionary)||obj.has("error"):
		var reason=str(obj.get("error","")) if obj is Dictionary else "offline"
		var errors={
			"save":["這次沒存到，原本的進度都還在。","That didn’t save. Your earlier progress is safe."],
			"space":["手機空間滿了，存不進去。先清出一點空間再玩。","Your phone is out of storage, so nothing can be saved. Free up some space first."],
			"online":["請先切換到 Game Center。","Switch to Game Center first."],
			"ads_unavailable":["現在沒有廣告可以看，晚點再來。","No ads right now. Try again later."],
			"pending":["上一支廣告還在確認，等一下再試。","Your last ad is still being checked. Try again shortly."],
			"funds":["金幣或材料不夠","Not enough credits or materials."],
			"tickets":["券不夠了","Not enough tickets."],
			"rotation":["這週的活動換新了，回首頁再進來一次。","This week’s event has changed. Go home and open it again."],
			"locked":["還沒達到解鎖條件","Not unlocked yet."],
			"cooldown":["今天的次數用完了，或是還要再等一下","You’ve used today’s turns, or need to wait a little longer."],
			"car":["請先過前一階段，再換上指定車款","Clear the stage before this one, then switch to the featured car."],
			"invalid":["請檢查裝備和任務條件","Check your parts and the race requirements."],
			"expired":["這場比賽過期了，請重新出賽","That race has expired. Start it again."],
			"identity":["Game Center 驗證沒過，重新登入再試一次。","Game Center sign-in failed. Sign in and try again."],
			"conflict":["另一台裝置也在用這個車庫，再試一次。","Another device is using this garage. Try again."],
			"offline":["連不上線，等一下再試試看","Can’t connect right now. Try again in a moment."]}
		if reason=="unauthorized"&&!device_lab:
			p={}
			token=""
		if reason in ["space","save"]&&!unsaved.is_empty():
			save_again(reason=="space");return
		unsaved={}
		if p.is_empty():
			var broken=device_save&&reason=="save"
			welcome()
			if broken:reset_career();return
		elif current in ["race","saving"]:
			if black.running:stop_race()
			else:races()
		elif current=="ad_loading":show_pool()
		toast(l(errors.get(reason,["連線失敗，再試一次看看","Something went wrong. Please try again."])));return
	unsaved={}
	if obj.has("token"):token=obj.token
	if obj.has("rows"):board=obj.rows
	if obj.has("p"):
		ctx=obj;p=ctx.p
		if world:world.finishes21=p.get("campaign21",{}).get("finishes",{})
	if next_call.is_valid():next_call.call()
func act(a,cb):send(a,cb)
# 成績還沒存進去時留著，清出空間後可以再存一次，不用重跑。
func save_again(space):
	var request=unsaved
	confirm(tr2("手機空間滿了，這場成績還沒存進去。先清出一點空間，回來按「確認」就會再存一次。","Your phone is out of storage, so this result isn’t saved yet. Free up some space, then tap Confirm to save it.") if space else tr2("這場成績還沒存進去。按「確認」再存一次，不用重跑。","This result isn’t saved yet. Tap Confirm to try again. You won’t need to race again."),func():
		if busy:return
		clear("saving")
		txt(86,330,1200,79,tr2("正在存成績…","Saving your result…"),32,AQUA)
		send(request,results)
	,func():
		unsaved={}
		stop_race())
# 存檔讀不出來時，由玩家自己決定要不要重新開始。
func reset_career():
	confirm(tr2("這台裝置上的生涯存檔打不開。先把遊戲關掉再開一次。還是不行的話，按「確認」清掉重新開始，舊進度救不回來。","The career saved on this device won’t open. Close the game and try again. If it still fails, tap Confirm to erase it and start over. The old progress can’t be recovered."),func():
		if busy:return
		device_save=true
		clear("loading")
		send({"op":"delete"},enter_device)
	,welcome)
func practice():
	if !scene_ready:return
	clear("preparing")
	var epoch=load_cycle
	txt(100,276,1240,116,tr2("賽道準備中","Getting the track ready"),54,LIME,false,1)
	block(420,436,600,7,Color("354154"))
	var bar=block(420,436,100,7,AQUA)
	btn(520,531,400,74,tr2("返回","Back"),cancel_load)
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	if epoch!=load_cycle:return
	ensure_world()
	bar.size.x=315
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	if epoch!=load_cycle:return
	setup_audio()
	bar.size.x=520
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	if epoch!=load_cycle:return
	trace_stage("practice_request")
	native({"op":"guest","track":15 if meter.lab else track,"car":beta_car if beta_active else "c01"})
	await get_tree().create_timer(18).timeout
	if current=="preparing"&&load_cycle==epoch:
		cancel_load()
		toast(tr2("試駕沒開成，再試一次看看。","Practice didn’t start. Please try again."))

func cancel_load():
	native({"op":"stop"})
	if beta_active:beta_view()
	else:welcome()

func welcome():
	device_save=false
	beta_active=false
	clear("welcome")
	txt(70,145,1000,136,"NIGHTLINE RUSH",104,LIME,true)
	para(76,290,930,106,tr2("本機生涯可離線遊玩。Game Center 使用獨立的雲端車庫。","Play a career on this device or use your separate Game Center garage."),27)
	btn(76,466,386,82,tr2("本機生涯","Device career"),enter_device,LIME)
	btn(478,466,434,82,"Game Center",func():native({"op":"auth"}))
	if native_enabled:
		btn(76,600,355,61,tr2("隱私權政策","Privacy policy"),func():OS.shell_open(POLICY))
		btn(928,466,412,82,tr2("單場試駕","Practice offline"),practice)
		btn(928,600,412,61,tr2("試駕賽道：","Track: ")+l(C.places[track])+"   ›",cycle_practice,PANEL,20,AQUA)
		btn(1210,83,134,67,tr2("EN","繁中"),language)
	if beta_test:
		btn(478,600,434,61,tr2("廣告抽車測試","Test ad & draw"),beta_open,GOLD)
		txt(76,374,1220,45,tr2("左右滑動控制球。直線點煞車，轉向時按住甩尾，出彎按氮氣。","Steer with the stick. Tap to brake. Hold while turning to drift. Boost on exit."),22,AQUA)
	if device_lab:btn(978,600,365,61,"Device Lab",func():native({"op":"pair"}),GOLD)
	if !native_enabled:para(76,550,1080,100,tr2("電腦試玩請從 Play.cmd 啟動。","Use Play.cmd for the desktop preview."),24)
func enter_device():
	if !native_enabled||busy||!scene_ready:return
	device_save=true
	token="";p={};ctx={};pool=0;track=0;focus_stage=""
	clear("loading")
	txt(86,330,1200,79,tr2("正在打開車庫…","Opening your garage…"),32,AQUA)
	send({"op":"profile"},boot)

func switch_account():
	if busy:return
	p={};ctx={};token="";pool=0;track=0;focus_stage=""
	welcome()

func beta_open():
	if !beta_test||busy:return
	beta_return_pool=current=="pool"
	beta_active=true
	beta_message=""
	native({"op":"betaGarage"})

func beta_close():
	beta_active=false
	if beta_return_pool:show_pool()
	else:welcome()

func beta_view():
	if !beta_active||beta_targets.is_empty():return
	clear("beta")
	var id=beta_targets[posmod(beta_target,beta_targets.size())]
	txt(76,48,1000,70,"TESTFLIGHT   /   "+tr2("廣告抽車測試","REWARDED AD TEST"),38,LIME)
	btn(1156,60,206,65,tr2("返回","Back"),beta_close)
	para(78,139,1263,88,tr2("看完 Google 示範廣告可領 1 張測試券。測試券與抽到的車僅限本次試玩，關閉遊戲就會清除。","Complete a Google demo ad to earn one test ticket. Test tickets and cars reset when the app closes."),23,HINT)
	block(76,244,1289,214,PANEL)
	txt(108,263,880,61,namecar(id),35,WHITE)
	txt(108,328,1030,47,tr2("指定車 12%%   ·   材料 88%%   ·   再 %d 抽保底","Target 12%%   /   Materials 88%%   /   Guaranteed within %d draws")%(8-beta_pity),22,GOLD)
	txt(108,386,1080,48,tr2("測試券 %d 張","Test tickets  %d")%beta_tickets,25,AQUA)
	btn(1070,278,251,76,tr2("切換車款","Next target"),func():beta_target+=1;beta_view())
	txt(78,471,1260,56,beta_message,23,WHITE)
	btn(77,551,407,86,tr2("看測試廣告領券","Watch test ad"),beta_ad if !ad_loading&&!ad_playing else null,LIME if !ad_loading else PANEL)
	btn(506,551,396,86,tr2("用 1 張券抽車","Draw with 1 ticket"),request_beta_draw.bind(id) if beta_tickets>0&&!beta_draw_busy else null,GOLD if beta_tickets>0 else PANEL)
	if beta_return_pool:
		txt(931,555,409,82,tr2("回首頁試駕測試車","Reopen from launch to drive"),18,HINT)
	else:btn(924,551,441,86,tr2("試駕  ","Drive  ")+namecar(beta_car),practice,PANEL,21)
	txt(76,685,1200,43,tr2("抽中車輛後，試駕按鈕會換成新車。","The drive button selects the latest car you win."),19,HINT)

func request_beta_draw(id):
	if beta_draw_busy||beta_tickets<=0:return
	beta_draw_busy=true
	native({"op":"betaDraw","target":id})

func beta_ad():
	if ad_loading||ad_playing||!beta_test:return
	ad_loading=true
	beta_message=tr2("正在載入示範廣告…","Loading the test ad…")
	beta_view()
	native({"op":"prepareAd"})
	var epoch=load_cycle
	await get_tree().create_timer(28).timeout
	if ad_loading&&epoch==load_cycle&&current=="beta":
		ad_loading=false
		beta_message=tr2("連線逾時，請稍後再試。","Request timed out. Please retry.")
		beta_view()

func cycle_practice():
	track=0 if track==17 else (track+1 if track>=15 else 15)
	welcome()

func language():
	lang=1-lang
	if lang==0:UI=load("res://art/Noto.otf")
	var f=FileAccess.open("user://lang.txt",FileAccess.WRITE)
	if f:
		f.store_string(str(lang));f.close()
	if p.is_empty():welcome()
	else:home()
func boot():
	if !audio_ready:setup_audio()
	guest=false
	print("NL_READY ",p.car," ",ctx.allowed.size())
	var pending=tour_next()
	if pending:region=int(pending.district)
	if design_demo&&local:
		track=12
		atlas.open(self,"c01",true)
	elif arcade_preview&&local:
		if tour_preview:track=12 if OS.get_cmdline_user_args().has("--rivals")&&ctx.has("series") else 9
		arcade_menu()
	elif showroom&&local:garage()
	elif exhibition&&local:apex()
	elif device_lab:
		pool=3
		target_index=0
		show_pool()
	else:home()
	if sim_shots&&device_save:
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
		if current=="home":
			tour_brief(missions.tour11)
			await RenderingServer.frame_post_draw
			await get_tree().process_frame
			if current=="tour_brief":start_race(true)
	if qa:
		await get_tree().process_frame
		qa_start()
func change_demo(direction):
	if busy:return
	var i=posmod(p.cars.find(p.car)+direction,p.cars.size())
	act({"op":"drive","id":p.cars[i]},arcade_menu)
func next_course():
	track=(track+1)%track_count()
	arcade_menu()
func quick_sprint():
	if busy:return
	in_sprint=true
	room_code=""
	m=missions.play5 if grid_preview else missions.play0
	start_race(false)
func arcade_menu():
	in_sprint=false
	clear("arcade")
	world.garage(C.cars[p.car],active_paint(p.car),true,saved_kit(p.car),saved_film(p.car))
	world.garage_angle=-.32
	shade(Color("060a1600"),Color("060c1dfe"))
	block(60,53,6,34,LIME)
	txt(82,49,515,38,"NIGHTLINE   /   RUSH",29,WHITE,true)
	txt(65,107,650,54,tr2("同級追逐     性能 600","Equal cars     Rating 600") if grid_preview else tr2("六車自由練習","Six-car sprint"),34)
	txt(67,167,755,41,tr2("六台車性能一樣，跑進前三名。不存檔。","Six equal cars. Finish in the top three. Nothing is saved.") if grid_preview else tr2("跟五位電腦車手一起跑。離開後不存檔。","Race five computer drivers. Nothing is saved."),21,AQUA)
	block(871,66,508,645,Color("081023ec"))
	block(871,66,508,5,LIME)
	txt(907,94,417,45,tr2("第 %d 台，共 %d 台","Car %d of %d")%[1+p.cars.find(p.car),p.cars.size()],25,LIME,true)
	txt(905,150,450,57,("軒割  ·  " if p.car=="zero"&&lang==0 else "")+namecar(p.car),30)
	txt(907,214,403,33,grade(C.cars[p.car].tier)+"     "+rating(600 if grid_preview else ctx.setup.pi),23,AQUA,true)
	btn(907,270,208,59,tr2("‹   上一台","‹   Previous"),func():change_demo(-1))
	btn(1130,270,207,59,tr2("下一台   ›","Next   ›"),func():change_demo(1))
	btn(907,352,430,75,l(C.places[track])+"     TAB   ›",next_course,Color("18283c"),24)
	txt(909,450,433,43,tr2("自動油門，按住方向鍵和空白鍵甩尾。","Auto throttle. Hold a turn + SPACE."),20,WHITE)
	txt(909,493,435,41,tr2("出彎放開空白鍵，再按 Shift 噴氮氣。","Release SPACE, then boost with Shift."),20,HINT)
	btn(907,561,430,90,tr2("開始試駕","Drive")+enter_key(),quick_sprint,LIME,27)
	if grid_preview&&ctx.has("series"):btn(603,661,244,70,tr2("車手挑戰賽","Rival keys"),contracts,GOLD,23)
	if grid_preview:btn(332,661,253,70,tr2("彎道特訓","Corner school"),school,PANEL,23,AQUA)
	btn(61,661,253,70,tr2("車身圖鑑","Car index") if design_demo else tr2("前往主選單","Main menu"),func():atlas.open(self,p.car,true) if design_demo else home())
	txt(65,604,732,42,tr2("A / D  轉向       S  煞車       空白鍵  甩尾       Shift  氮氣","A / D  turn       S  brake       Space  drift       Shift  nitro"),23)
func active_paint(id):
	var z=p.paint.get(id,{})
	return z.get("sets",{}).get(str(int(z.get("active",0))),{})
func home():
	in_sprint=false;black.running=false;unsaved={}
	clear("home")
	world.garage(C.cars[p.car],active_paint(p.car),false,saved_kit(p.car),saved_film(p.car))
	shade(Color("050a16ed"),Color("05091500"))
	block(-1300,-300,4000,380,Color("060c18db"))
	block(52,25,7,31,LIME)
	txt(75,15,403,51,"NIGHTLINE   RUSH",30,WHITE,true)
	txt(489,15,410,51,(tr2("本機生涯","Device career") if local||device_save else "Game Center")+"     "+tr2("等級 %d","Level %d")%(1+int(p.xp/500)),24,HINT,true)
	txt(847,15,276,51,credits(p.gold),29,GOLD,true,2)
	btn(1155,15,97,50,tr2("EN","繁中"),language,PANEL,20)
	btn(1266,15,120,50,tr2("設定","Settings"),settings,PANEL,20)
	txt(63,133,580,39,tr2("世界系列賽     第 %d 季     第 %d 週","World Series     Season %d     Week %d")%[ctx.clock.season+1,ctx.clock.w],26,LIME,true)
	if (device_save||local)&&p.has("campaign21"):
		btn(1064,371,302,84,tr2("黑峰密令   過 %d 關","Black Apex   %d cleared")%p.campaign21.stars.size(),black.enter,Color("46211e"),24,GOLD)
	if ctx.has("chronicle"):btn(1064,281,302,74,tr2("車手列傳","Driver stories")+"    %02d/16"%book.total(),book.board,LIME,23)
	if ctx.has("series"):btn(1064,192,302,73,tr2("車手挑戰賽  〉","Rival keys   ›"),contracts,GOLD,25)
	btn(1064,107,302,66,tr2("每日與每週任務","Daily & weekly"),tasks,Color("0a1122e9"),22,AQUA)
	txt(55,157,612,147,"NIGHTLINE",128,WHITE,true)
	txt(55,261,487,141,"RUSH",132,LIME,true)
	var next=tour_next()
	block(62,413,548,109,Color("081124e0"))
	block(62,413,5,109,AQUA)
	txt(85,422,492,37,tr2("三段錄音     巡迴進度 %d / 12","The lost tapes     Tour %d / 12")%tour_wins(),20,AQUA)
	txt(85,458,507,48,(l(C.tour[next.district].place)+"     "+l(next.title)) if next else tr2("查看巡迴地圖","Explore tour map"),25,WHITE)
	btn(62,544,246,85,tr2("巡迴地圖   〉","Tour map   ›"),tour_map,LIME,26)
	btn(320,544,176,85,tr2("生涯","Career")+" "+num(min(p.cursor,80)),career,PANEL,22)
	if arcade_preview:btn(509,544,156,85,tr2("街機試駕","Arcade"),arcade_menu,PANEL,21)
	else:btn(509,544,156,85,tr2("自由練習","Sprint"),func():details(missions.play0),PANEL,21)
	if p.wallet[0]>0:btn(62,648,337,49,tr2("新手車庫   ·   剩餘 %d 抽","Rookie garage  ·  %d draws")%p.wallet[0],collection,Color("182031"),20,GOLD)
	txt(918,599,445,61,namecar(p.car),36,WHITE,false,2)
	txt(918,654,445,33,grade(C.cars[p.car].tier)+"     "+rating(ctx.setup.pi),26,LIME,true,2)
	nav(0)

func settings():
	clear("settings")
	status(tr2("設定與帳號","Settings"),-1)
	txt(78,126,1140,60,tr2("本機生涯存檔" if local||device_save else "Game Center 存檔","Device career" if local||device_save else "Game Center"),32,LIME)
	para(78,192,1120,85,tr2("輕點煞車減速，轉向時按住煞車甩尾。出彎時，手指從煞車滑到氮氣就能加速。","Tap to brake. Hold the brake while steering to drift. Slide straight to nitro on exit.")+(tr2("\n鍵盤用 A、D 轉向，S 煞車，空白鍵甩尾，Shift 氮氣，E 使用道具。","\nKeyboard: A / D steer, S brake, Space drift, Shift nitro, E item.") if OS.get_name()=="Windows" else ""),23)
	btn(78,324,350,68,tr2("音效與音樂","Audio")+"   "+(tr2("開","On") if audio_on else tr2("關","Off")),toggle_audio)
	btn(450,324,350,68,tr2("收藏與結局","Journal"),journal)
	btn(824,324,400,68,tr2("隱私權與廣告檢舉","Privacy / Report ad"),privacy)
	btn(78,438,350,68,tr2("刪除玩家資料","Delete data"),func():confirm(tr2("確定永久刪除本遊戲的車庫與進度？","Permanently delete this game profile?"),func():send({"op":"delete"},switch_account if native_enabled else func():get_tree().quit()),settings),PANEL,22,CORAL)
	if native_enabled:btn(450,438,350,68,tr2("切換車庫","Switch garage"),switch_account)
	btn(824,438,400,68,tr2("觸控設定與試按","Touch controls"),drive_settings,PANEL,24,AQUA)
	btn(78,598,302,70,tr2("回首頁","Home"),home,LIME)
	btn(450,598,350,70,tr2("配樂試聽與音量","Soundtrack"),music_room,PANEL,24,AQUA)
	btn(824,598,400,70,tr2("製作與授權","Credits & licenses"),about)

func toggle_audio():
	audio_on=!audio_on
	AudioServer.set_bus_mute(0,!audio_on)
	drive_config.set_value("audio","on",audio_on)
	if drive_config.save(DRIVE_PREFS)!=OK:push_warning("Unable to save audio setting")
	settings()

func lab_readout():
	var r=meter.last_report
	if native_enabled:native({"op":"stop"})
	clear("lab_report")
	shade(Color("02060df5"),Color("040b15fa"))
	txt(68,113,1310,70,"NIGHTLINE    /    06    /    "+str(r.platform),39,AQUA,true,1)
	txt(68,223,1310,116,"%.2f FPS"%r.fps,84,LIME,true,1)
	txt(68,386,1310,86,"P95    %.2f ms     /     MAX    %.2f ms"%[r.p95_ms,r.worst_ms],35,WHITE,false,1)
	txt(68,492,1310,84,"%.2f s     /     %d frames     /     %d over 33.3 ms"%[r.seconds,r.frames,r.over_33ms],29,WHITE,false,1)
	txt(68,596,1310,72,"6 cars    /    %d visible peak    /    %d draws    /    %d primitives"%[r.peak_visible,r.max_draws,r.max_primitives],23,HINT,false,1)

func about():
	clear("about")
	status(tr2("製作與授權","Credits & licenses"),-1)
	para(78,128,1240,430,tr2("遊戲製作：Nightline Rush / mars-tw\n四首配樂用 Google Gemini 的 Lyria 做成。\n車身彩繪、遠景和人物插畫用 OpenAI 的圖像工具做成。\n遊戲引擎：Godot Engine，MIT 授權。\n字型：Noto Sans CJK TC、Barlow Condensed，SIL Open Font License。\n原始碼：github.com/mars-tw/nightline-rush","Made by Nightline Rush / mars-tw\nThe four music tracks were made with Lyria in Google Gemini.\nCar wraps, backdrops and portraits were made with OpenAI image tools.\nEngine: Godot Engine, MIT license.\nFonts: Noto Sans CJK TC and Barlow Condensed, SIL Open Font License.\nSource code: github.com/mars-tw/nightline-rush"),24)
	btn(78,598,302,70,tr2("返回","Back"),settings,LIME)

func privacy():
	clear("privacy");status(tr2("玩家隱私","Your privacy"),-1)
	para(70,136,1240,252,tr2("登入 Game Center 後，我們會儲存車庫、進度和獎勵紀錄。你可以在設定中刪除玩家資料。觀看廣告是自願的。Google AdMob 會使用裝置識別碼、概略位置、互動與診斷資料提供非個人化廣告。獎勵無法轉讓或兌現。","Game Center sign-in saves your garage, progress and rewards online. Delete them in Settings. Ads are optional. Google AdMob uses device identifiers, coarse location, interactions and diagnostics for non-personalized ads. Rewards cannot be transferred or redeemed for cash."))
	btn(70,470,368,72,tr2("回報不當廣告","Report inappropriate ad"),func():native({"op":"report"}))
	btn(467,470,368,72,tr2("調整隱私偏好","Privacy options"),func():native({"op":"privacy"}))
	btn(856,470,370,72,tr2("完整隱私權政策","Privacy policy"),func():OS.shell_open(POLICY))
	btn(70,593,290,70,tr2("返回","Back"),settings,LIME)
func confirm(s,yes,no):
	clear("confirm")
	para(175,202,1090,228,s,32)
	btn(176,480,500,85,tr2("取消","Cancel"),no)
	btn(717,480,500,85,tr2("確認","Confirm"),yes,LIME)

func journal():
	clear("journal")
	status(tr2("車手紀錄","Journal"),0)
	txt(75,103,1280,51,tr2("信任度 %d     聯賽積分 %d     排位 %d     徽章 %d","Trust %d     Points %d     Online rank %d     Badges %d")%[p.trust,p.points,p.rating,p.badges.size()],25,LIME)
	for i in 12:
		var x=74+(i%3)*433
		var y=178+(i/3)*109
		block(x,y,414,92,PANEL)
		txt(x+15,y+12,375,67,num(i+1)+"   "+(l(C.endings[i]) if p.endings.has(float(i)) else "—"),23,GOLD if p.endings.has(float(i)) else HINT)
	txt(75,622,1240,52,tr2("每條路線有三個結局：一個要 180 分，一個要 15 點信任，最後一個隨時能選。","Each route has three endings. One needs 180 points, one needs 15 trust and one is always open."),20,HINT)
func story_now():
	for item in C.missions:
		if item.kind=="main"&&ctx.allowed.has(item.id):return item
	return {}
func career():
	mode="main"
	if p.cursor==21&&p.team<0:choice("team")
	elif p.cursor==81:choice("end")
	elif p.cursor>=82:apex()
	else:details(story_now())
func choice(kind):
	clear("choice",kind in ["end","decision","legacy"])
	status(tr2("合約與決定","Contracts & choices"),2)
	var options=[]
	var caption=""
	match kind:
		"team":
			options=C.teams
			caption=tr2("赤弦看你甩尾，蒼穹看你用氮氣，逆光看你少碰撞。接下來四站，你要跟哪一隊跑？","Crimson wants drifts, Skyline wants nitro and Afterlight wants clean driving. Who will you race for over the next four rounds?")
		"end":
			options=C.endings.slice(maxi(0,int(p.team))*3,maxi(0,int(p.team))*3+3)
			caption=tr2("第一個結局要 180 分，第二個要 15 點信任，第三個隨時都能選。\n你現在有 %d 分，信任 %d。","The first ending needs 180 points, the second 15 trust. The third is always open.\nYou have %d points and %d trust.")%[p.points,p.trust]
		"decision":
			options=[["把證據交給許岑","Give Cen the file"],["聽軒割說完","Hear Xuan out"]]
			caption=l(missions.ex10.story)
		"legacy":
			options=C.endings.slice(9)
			caption=tr2("「你贏了。報告和車鑰匙，都在這裡。接下來的路，由你選。」","“You won. The file and the keys are here. Where this goes next is up to you.”")
	para(84,138,1250,151,caption,28)
	for i in options.size():
		btn(85,322+i*107,1252,87,num(i+1)+"     "+l(options[i]),func():act({"op":kind,"id":i},journal if kind=="legacy" else (apex if kind in ["decision","end"] else career)),LIME if i==0 else PANEL,26)
func apex():
	if p.ex==10:choice("decision");return
	if p.ex==13:choice("legacy");return
	clear("apex")
	if !ZERO:ZERO=load("res://art/xuan.png")
	backdrop.texture=ZERO
	shade(Color("090a10e8"),Color("090a1000"))
	txt(62,82,875,61,tr2("黑峰島","Black Apex"),47,GOLD,true)
	txt(60,154,860,118,tr2("零號邀請函","Invitation zero"),70)
	para(67,288,645,185,l(missions.m80.story) if p.ex<=1 else l(missions["ex"+num(min(p.ex,12))].story),27)
	btn(65,540,460,94,tr2("黑峰島     第 %d 關","Black Apex     Stage %d")%min(p.ex,12),func():mode="apex";details(missions["ex"+num(min(p.ex,12))]),GOLD,27)
	btn(548,540,290,94,tr2("回溯車隊路線","Replay career"),func():confirm(tr2("保留收藏，從第三章重新選擇車隊？","Keep your collection and replay from chapter three?"),func():act({"op":"replay"},career),apex))
	if p.wins.has("ex12"):btn(851,540,420,94,tr2("軒割盃與特別活動","Xuan Cup & events"),func():listing("special"))
	nav(2)
func races():
	in_sprint=false
	clear("races")
	status(tr2("賽事中心","Race hub"),2)
	var list=[
	 [tr2("01   主線故事","01   Main story"),tr2("職業生涯","Career"),career],
	 [tr2("02   一對一","02   One on one"),tr2("山道雙人賽","1 v 1") if !device_save else tr2("連線對決","Online duel"),func():details(missions.play1)],
	 [tr2("03   真人對戰","03   Live race"),tr2("六人連線","Online grid"),func():details(missions.play2)],
	 [tr2("04   邊跑邊撿","04   Pick-ups"),tr2("六人道具賽","Item race") if !device_save else tr2("單機道具賽","Offline items"),func():details(missions.play3)],
	 [tr2("05   車手故事","05   Their stories"),tr2("車手列傳","Driver stories") if ctx.has("chronicle") else tr2("人物支線","Rivals"),book.board],
	 [tr2("06   許岑的工單","06   Cen’s jobs"),tr2("技術挑戰","Skills"),func():listing("tech")],
	 [tr2("07   賺賽季分","07   Season points"),tr2("本週活動","This week"),func():listing("event")],
	 [tr2("08   領獎勵","08   Rewards"),tr2("每日與每週","Tasks"),tasks],
	 [tr2("09   追軒割","09   Chase Xuan"),tr2("零號計時","Ghost trial"),func():details(missions.play4)],
	 [tr2("10   指定車款","10   Featured cars"),tr2("特殊車任務","Mastery"),func():listing("car")],
	 [tr2("11   隱藏賽事","11   Hidden event"),tr2("黑峰島","Black Apex") if p.cursor>=82||p.endings else "???",apex if p.endings else null],
	 [tr2("12   性能一樣","12   Equal cars"),tr2("同級追逐","Spec challenge"),func():details(missions.play5)] if ctx.has("specCup") else [tr2("12   隨便跑","12   No pressure"),tr2("自由練習","Practice"),func():details(missions.play0)]]
	for i in list.size():
		var x=55+(i%4)*336
		var y=125+int(i/4)*171
		btn(x,y,318,150,"",list[i][2],Color("d5fa43") if i==0 else PANEL)
		txt(x+24,y+15,280,44,list[i][0],24,INK if !i else HINT,true)
		txt(x+24,y+64,281,55,list[i][1],30,INK if !i else WHITE)
	if ctx.has("series"):
		btn(55,625,1314,68,tr2("車手挑戰賽：三條新賽道，第一次跑贏就拿走他的車","Rival keys: three new tracks, and a rival’s car for your first win on each"),contracts,GOLD,25)
		return
	txt(60,645,1310,46,tr2("本機生涯會自動存檔。要與真人對戰，請到設定切換至 Game Center。","Saved on this device. Switch to Game Center for live multiplayer.") if device_save else tr2("公開配對最多等 25 秒，空位由電腦車手補上。單人練習可在首頁直接開始。","Public races fill empty places with computer drivers after 25s. Practice starts immediately from Home."),20,HINT)
func listing(kind,offset=0):
	clear("list",kind=="special")
	mode=kind
	status({"special":tr2("黑峰特別賽","Black Apex events"),"side":tr2("人物支線","Rivals"),"tech":tr2("技術挑戰","Skills"),"event":l(ctx.week.theme)+"     "+tr2("賽季 %d 分","%d season points")%int(p.season.points),"car":tr2("特殊車任務","Mastery")}[kind],2)
	var list=C.missions.filter(func(v):return v.kind==kind&&ctx.allowed.has(v.id))
	if list.is_empty():para(90,218,1100,120,tr2("這裡還空空的。先跑完第一場生涯賽，或是拿到指定車款再回來。","Nothing here yet. Finish your first career race or get the featured car, then come back."),30)
	for i in mini(list.size()-offset,6):
		var entry=list[offset+i]
		var done=p.weekly.done.has(entry.id) if kind=="event" else p.wins.has(entry.id)
		btn(60,110+i*80,1319,70,("✓    " if done else "      ")+l(entry.title)+"          "+goal(entry.goal),func():details(entry),PANEL,22,LIME if done else WHITE)
	if offset>0:btn(60,611,202,65,tr2("上一頁","Previous"),func():listing(kind,offset-6))
	if offset+6<list.size():btn(1177,611,202,65,tr2("下一頁","Next"),func():listing(kind,offset+6))
	btn(576,611,290,65,tr2("返回賽事","All races"),races)
	if kind=="special"&&!device_save:btn(897,611,433,65,tr2("本季前 20 名","Season top 20"),func():send({"op":"board"},cup_board),GOLD)
func cup_board():
	clear("board");status(tr2("軒割盃     第 %d 季","Xuan Cup     Season %d")%(ctx.clock.season+1),2)
	for i in mini(board.size(),20):
		txt(77+(i/10)*662,106+i%10*49,616,44,num(i+1)+"     "+tr2("車手 ","Driver ")+str(board[i].id)+"     "+tr2("%0.3f 秒","%0.3f s")%board[i].time,25,GOLD if i<3 else WHITE)
	if !board:txt(81,180,900,51,tr2("本季還沒有完賽紀錄。","No finishes this season."))
	btn(78,625,410,60,tr2("回特別賽","Events"),func():listing("special"))
func goal(id):
	return {"finish":tr2("完成比賽","Finish"),"win":tr2("拿第一","Win"),"drift":tr2("甩尾 100 公尺","Drift 100 m"),"clean":tr2("碰撞最多兩次","Max 2 hits"),"podium":tr2("跑進前三名","Podium"),"boost":tr2("噴一次氮氣","Use nitro"),"choice":tr2("做決定","Choose")}[id]
func tasks():
	clear("tasks")
	status(tr2("每日與每週","Tasks"),2)
	var d=p.daily
	var w=p.weekly
	var t=[d.n,d.drift,d.cars.size(),d.online,w.n,w.tracks.size(),w.top,w.tech]
	var needs=[3,1500,2,1,15,5,5,1]
	var words=tr2("完成比賽|甩尾公尺|使用不同車種|真人完賽|完成比賽|不同賽道|取得前三|技術挑戰","Finish races|Metres drifted|Cars used|Race a real player|Finish races|Different tracks|Podiums|Skill events").split("|")
	if device_save:
		t[3]=d.get("clean",0)
		words[3]=tr2("碰撞不超過 2 次完賽","Finish with at most 2 hits")
	var prizes=tr2("3,000 金幣|10 份材料|1 張配件券|1 張車輛券|5 張車輛券|5 張配件券|30 份材料|徽章一枚","3,000 credits|10 materials|1 part ticket|1 car ticket|5 car tickets|5 part tickets|30 materials|A badge").split("|")
	for i in 8:
		var x=63+(i%2)*665
		var y=112+i/2*141
		var got=(d if i<4 else w).claims.has(float(i))
		btn(x,y,646,122,"",func():act({"op":"claim","id":i},tasks) if !got&&t[i]>=needs[i] else races())
		txt(x+17,y+11,560,36,(tr2("每日","Daily") if i<4 else tr2("每週","Weekly"))+"     "+prizes[i],21,HINT)
		txt(x+17,y+57,598,42,words[i]+"   "+str(int(t[i]))+" / "+str(needs[i])+("     ✓" if got else (tr2("     點一下領取","     Tap to claim") if t[i]>=needs[i] else "")),24,LIME if t[i]>=needs[i] else WHITE)
func details(v):
	if v.get("kind","")=="tour":tour_brief(v);return
	if device_save&&v.get("id","") in ["play1","play2"]:
		confirm(tr2("真人連線需要 Game Center。要回到登入畫面嗎？本機車庫會保留。","Online races use Game Center. Return to sign-in? Your device career will stay here."),switch_account,races)
		return
	if v.is_empty():races();return
	clear("details",v.kind=="apex"||v.id=="m80"||v.kind=="special")
	m=v;mode=m.kind
	if mode=="apex"||m.id=="m80":
		if !ZERO:ZERO=load("res://art/xuan.png")
		backdrop.texture=ZERO;shade(Color("020309fd"),Color("0a0a1433"))
	else:
		if mode=="open":
			if !SKY:SKY=load("res://art/harbor.png")
			backdrop.texture=SKY
		shade(Color("040919fa"),Color("0a15258a"))
	status(l(m.title),2)
	txt(64,115,960,61,l(C.places[track if mode=="open" else m.ch])+"     "+tr2("%d 公尺","%d m")%int(m.length),32,LIME)
	para(65,197,846,135,l(m.story),25)
	txt(65,339,900,54,tr2("目標   ","Objective   ")+goal(m.goal)+"          "+tr2("對手性能 %d","Rivals rated %d")%int(m.pi),24,GOLD)
	var names=[]
	for i in m.rivals:names.append(l(C.npc[i].name))
	if names:txt(65,410,1260,50,tr2("對手     ","Rivals     ")+"     ·     ".join(names),21,HINT)
	if mode=="car"&&m.stage==0:txt(65,482,831,43,tr2("完賽 %d / 3 次","Finishes %d / 3")%mini(3,p.wins.get(m.id,0)),23,AQUA)
	if mode=="open":
		if m.id=="play5":btn(828,475,275,62,tr2("彎道特訓","Corner school"),school,PANEL,23,AQUA)
		if track>=9:route_card(C.league.classes[track-12] if track>=12 else C.tour[track-9],m,915,108,430,265)
		btn(65,475,313,62,tr2("切換賽道","Next track"),func():track=(track+1)%track_count();details(m))
		if ctx.has("specCup")&&m.id in ["play0","play5"]:
			btn(399,475,400,62,tr2("切換至同級追逐","Switch to spec challenge") if m.id=="play0" else tr2("切換至自由練習","Switch to practice"),func():details(missions.play5 if m.id=="play0" else missions.play0),Color("24324b"),22,AQUA)
		if !device_save&&m.id in ["play1","play2","play3"]:
			btn(399,475,342,62,tr2("好友房號","Room")+"  "+(room_code if room_code else "—"),room_dialog)
	elif mode!="car":txt(65,481,1080,51,tr2("油門會自己踩。轉向時按住煞車就會甩尾，出彎再按氮氣。","Throttle is automatic. Hold the brake while turning to drift, then hit nitro on the way out."),21,HINT)
	btn(64,568,405,92,tr2("駕駛愛車出賽","Race my car"),func():start_race(false),LIME,28)
	if mode=="car"&&p.car!=m.car:btn(489,568,333,92,tr2("換上指定車","Select featured car"),func():act({"op":"drive","id":m.car},func():details(m)))
	if mode not in ["car","open"]:btn(489,568,333,92,tr2("免費借車","Free loaner"),func():start_race(true))
	btn(842,568,260,92,tr2("回賽事","Back"),races)
func room_dialog():
	clear("room")
	status(tr2("輸入共同房號，留空可公開配對","Shared code, blank for public matchmaking"),2)
	var edit=LineEdit.new()
	edit.position=Vector2(308,247);edit.size=Vector2(813,90)
	edit.max_length=8;edit.text=room_code
	edit.add_theme_font_size_override("font_size",36);ui.add_child(edit)
	btn(310,410,810,73,tr2("確定","Confirm"),func():room_code=edit.text.strip_edges().to_upper();details(m),LIME)

func garage():
	current_car=p.cars.find(p.car)
	car_page()
func car_page():
	clear("garage")
	var id=p.cars[current_car]
	var car=C.cars[id]
	world.garage(car,active_paint(id),true,saved_kit(id),saved_film(id))
	shade(Color("0a0e1810"),Color("090e1bde"))
	status((tr2("試駕車庫","Showroom") if showroom else tr2("車庫","Garage"))+"     "+tr2("第 %d 台，共 %d 台","Car %d of %d")%[current_car+1,p.cars.size()],1)
	block(855,110,528,560,Color("0a1121ef"))
	txt(891,135,470,60,namecar(id),33)
	txt(893,193,469,38,grade(car.tier)+"     "+rating(ctx.setup.pi if p.car==id else car.pi)+"     "+l(ORIGIN[car.source]),25,LIME,true)
	var labels=tr2("極速|加速|操控|抓地|甩尾|氮氣","Top speed|Power|Handling|Grip|Drift|Nitro").split("|")
	for i in 6:
		var value=ctx.setup.stats[i] if p.car==id else car.stats[i]
		var y=254+45*i
		txt(890,y,134,42,labels[i],20,HINT)
		block(1014,y+17,257,8,Color("313d54"))
		block(1014,y+17,257*minf(1.0,value/125),8,AQUA)
		txt(1279,y-3,72,42,"%0.1f"%value,21,WHITE,false,2)
	btn(892,555,454,79,tr2("改裝配件","Tune parts") if id==p.car else tr2("設為出賽車輛","Select car"),tuning if id==p.car else func():act({"op":"drive","id":id},garage),LIME,26)
	btn(57,572,146,76,"‹",func():current_car=posmod(current_car-1,p.cars.size());car_page(),PANEL,35)
	btn(221,572,146,76,"›",func():current_car=(current_car+1)%p.cars.size();car_page(),PANEL,35)
	if ctx.has("series"):btn(57,113,329,72,tr2("外觀改裝","Body workshop"),begin_kit.bind(id),GOLD,24)
	btn(405,113,345,72,tr2("車身圖鑑   %d 台","Car index   %d")%C.cars.size(),func():atlas.open(self,id,design_demo),PANEL,23,AQUA)
	btn(388,572,363,76,tr2("痛車貼紙","Livery studio"),paint_editor if p.car==id else null)
	txt(61,652,688,44,tr2("展示模式，進度不存檔。左右拖曳旋轉車身。","Showroom. Progress is temporary. Drag to rotate.") if showroom else tr2("在車身上左右拖曳旋轉視角","Drag across the car to rotate"),19,HINT)
func part_label(z):
	if z.src=="black21":
		var n=int(str(z.model).trim_prefix("relic"))
		return tr2("SS 級 %s   等級 %d","Class SS %s   Level %d")%[l(C.black21.parts[n].name),int(z.level)]
	return tr2("%s 級%s   等級 %d","Class %s %s   Level %d")%["SS+" if z.t==5 else C.tiers[z.t],l(C.slots[z.slot]),int(z.level)]
func tuning():
	clear("tuning")
	status(tr2("改裝","Tuning")+"     "+namecar(p.car),1)
	var arr=p.parts.filter(func(x):return x.slot==selected_slot)
	for i in 9:
		btn(57,104+64*i,251,57,l(C.slots[i]),func():selected_slot=i;part_index=0;lock=-1;tuning(),LIME if selected_slot==i else PANEL,21)
	part_index=clampi(part_index,0,maxi(0,arr.size()-1))
	var offset=part_index/6*6
	for i in mini(arr.size()-offset,6):
		var v=arr[i+offset]
		var equipped=p.equip.get(str(selected_slot),-1)==v.id
		btn(335,106+i*78,389,68,("✓  " if equipped else "")+part_label(v),func():part_index=offset+i;lock=-1;tuning(),Color("384563") if i+offset==part_index else PANEL,21,RANKS[v.t])
	if arr.is_empty():
		para(375,142,831,180,tr2("沒有這個部位的配件。可先領新手百抽，或完成技術挑戰。","No parts yet. Try rookie draws or complete skill challenges."))
		btn(374,384,338,68,tr2("前往收藏","Collection"),collection,LIME);return
	if offset>0:btn(335,590,174,69,"‹",func():part_index=offset-6;tuning())
	if offset+6<arr.size():btn(549,590,174,69,"›",func():part_index=offset+6;tuning())
	var z=arr[part_index]
	var power=([8,7,8,7,8,7,7,6,8][selected_slot]-[6,5,4,2,0,-.5][z.t])*(.5+z.level*.05)
	txt(779,111,606,61,part_label(z)+"    +%0.2f%%"%power,28,RANKS[z.t])
	txt(780,178,590,44,tr2("黑峰限定配件 · 固定屬性","Black Apex · fixed bonuses") if z.src=="black21" else tr2("點一條副屬性就能鎖住，重洗時不會變","Tap a bonus to keep it when you reroll"),20,HINT)
	for i in z.mods.size():
		var v=z.mods[i]
		var labels=tr2("起步|出彎|濕地|轉向|制動|氮氣|甩尾","Launch|Exit|Rain|Steering|Braking|Nitro|Drift").split("|")
		btn(779,238+i*60,597,53,labels[v[0]]+"    +%.1f%%"%(v[1]/10.0)+("     ◇" if lock==i else ""),func():lock=-1 if lock==i else i;tuning(),Color("344861") if lock==i else PANEL,20)
	for i in 4:
		if z.src=="black21"&&i>=2:continue
		var action=["equip","upgrade","roll","scrap"][i]
		var word=[tr2("裝備","Equip"),tr2("升級   %d 金幣","Upgrade   %d credits")%int(z.level*250),tr2("重洗   8 份材料","Reroll   8 materials"),tr2("拆解","Scrap")][i]
		var go=func():act({"op":"tune","id":z.id,"mode":action,"lock":lock},tuning)
		btn(779+(i%2)*304,446+(i/2)*83,293,69,word,go if i<3 else func():confirm(tr2("確定拆解這個配件？","Scrap this part?"),go,tuning),LIME if i==0 else PANEL,20)
	txt(779,612,615,48,tr2("性能 %d     排位賽算 %d     加成 +%.2f%%","Rating %d     Ranked %d     Bonus +%.2f%%")%[ctx.setup.pi,ctx.rankSetup.pi,ctx.rankSetup.delta*100],24,AQUA,true)
func paint_editor():
	if p.decals.is_empty():toast(tr2("在痛車池取得貼紙後即可使用。","Collect a decal first."));return
	editing={"op":"paint","position":0,"slot":0,"x":0.0,"angle":0,"decal":p.decals[0],"alpha":1.0,"scale":1.0,"mirror":false}
	paint_page()
func paint_page():
	clear("paint")
	world.garage(C.cars[p.car],editing,true,saved_kit(p.car),saved_film(p.car))
	world.garage_angle=[3.65,-.82,3.15,0.0][editing.position]
	world.camera.position=Vector3(5.8,6.4 if editing.position!=1 else 2.3,5.9)
	world.camera.look_at(Vector3(1.6,.02,-1.63))
	status(tr2("痛車工坊","Livery studio"),1)
	var fields=["decal","position","slot","scale","x","angle","alpha","mirror"]
	var labels=tr2("貼紙|部位|存檔|大小|位移|旋轉|透明度|鏡像","Decal|Area|Save|Scale|Position|Angle|Opacity|Mirror").split("|")
	for i in 8:
		var field=fields[i]
		var v=editing[field]
		if i==0:v=l(C.decals[v].name)
		if i==2:v=int(v)+1
		if i==7:v=tr2("開","On") if v else tr2("關","Off")
		if i==1:v=tr2("引擎蓋|雙側車門|車頂|後艙蓋","Hood|Both doors|Roof|Deck").split("|")[v]
		btn(875,108+62*i,510,54,labels[i]+"     "+str(v)+"     ›",func():
			match i:
				0:editing.decal=p.decals[(p.decals.find(editing.decal)+1)%p.decals.size()]
				1:editing.position=(editing.position+1)%4
				2:
					editing.slot=(int(editing.slot)+1)%5
					var preset=p.paint.get(p.car,{}).get("sets",{}).get(str(editing.slot),{})
					if preset:editing.merge(preset,true)
				3:editing.scale=.5 if editing.scale>=1.99 else editing.scale+.25
				4:editing.x=-1.0 if editing.x>=1 else editing.x+.25
				5:editing.angle=-180 if editing.angle>=180 else editing.angle+15
				6:editing.alpha=.25 if editing.alpha>=1 else editing.alpha+.25
				7:editing.mirror=!editing.mirror
			paint_page()
		,PANEL,21)
	btn(875,615,510,68,tr2("儲存塗裝","Save livery"),func():act(editing,garage),LIME)
func collection():
	if p.wallet[0]<=0&&pool==0:pool=1
	target_index=0
	if native_enabled:send({"op":"profile"},show_pool)
	else:show_pool()
func show_pool():
	target_index=0 if pool==3&&target_index>=ctx.week.fleet.size() else target_index
	clear("pool")
	status(tr2("收藏","Collection")+"     "+tr2("第 %d 週","Week %d")%ctx.clock.w+"   "+l(ctx.week.theme),3)
	var names=tr2("新手百抽|一般車輛|一般配件|限定車種|特殊改裝|痛車貼紙","Rookie|Cars|Parts|Special cars|Special parts|Decals").split("|")
	for i in 6:
		btn(58,113+i*82,273,70,names[i],func():pool=i;target_index=0;show_pool(),LIME if i==pool else PANEL,23)
	btn(58,617,273,61,tr2("補齊新手車","Rookie trials"),rookie,PANEL,21,GOLD)
	block(361,113,1016,565,Color("101a2cf8"))
	var names2=[tr2("新手專屬 SS 車","Rookie SS cars"),tr2("一般車輛","Everyday cars"),tr2("一般配件","Everyday parts")]
	var ids=[[],[],[],ctx.week.fleet,ctx.week.parts.map(func(t):return t.id),ctx.week.stickers][pool]
	var id=ids[target_index] if ids else ""
	if pool==5:
		var img=TextureRect.new()
		var atlas=AtlasTexture.new()
		atlas.atlas=load("res://art/livery.png")
		var t=int(C.decals[id].theme)
		atlas.region=Rect2(t%4*362,t/4*362,362,362)
		img.texture=atlas;img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		img.size=Vector2(223,223);img.position=Vector2(1068,263)
		img.modulate=Color.WHITE.lerp(Color(C.decals[id].color),.05*C.decals[id].shape)
		ui.add_child(img)
	var title=names2[pool] if pool<3 else (namecar(id) if pool==3 else (ctx.week.parts[target_index].name+"  "+l(C.slots[ctx.week.parts[target_index].slot]) if pool==4 else l(C.decals[id].name)))
	txt(406,142,850,70,title,40,WHITE)
	if pool>=3:
		btn(1095,149,231,61,tr2("更換目標","Switch target"),func():target_index=(target_index+1)%ids.size();show_pool(),PANEL,21)
		var has=p.cars.has(id)||p.decals.has(id)||p.parts.any(func(z):return z.model==id)
		var last=Time.get_datetime_dict_from_unix_time(int(ctx.clock.expiry/1000)+int(Time.get_time_zone_from_system().bias)*60)
		var end=tr2("%d 月 %d 日 %02d:%02d 換新","Changes on %s %d at %02d:%02d")%[last.month if !lang else "Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec".split("|")[last.month-1],last.day,last.hour,last.minute]
		txt(407,222,951,39,("%d / %d    "%[target_index+1,ids.size()])+("✓  " if has else "")+(tr2("本週絕版  ","Final release  ") if pool==3&&C.cars[id].retired else "")+end,19,GOLD)
	else:txt(408,219,896,42,(namecar("n1")+"     "+namecar("n2")+"     "+namecar("n3") if !pool else tr2("從 C 級到 SS 級都有","Everything from Class C to SS")),26,HINT,true)
	var odds=[tr2("SS 車 2%  ·  S 5%  ·  A 10%  ·  B 13%\n配件 SS 5%  ·  S 15%  ·  A 25%  ·  B 25%","SS car 2%   S 5%   A 10%   B 13%\nParts SS 5%   S 15%   A 25%   B 25%"),"SS 1.5%     S 6.5%     A 22%     B 40%     C 30%","SS 3%     S 12%     A 30%     B 35%     C 20%",tr2("指定車 12%    改色材料 88%","Car 12%    Pigment 88%"),tr2("指定配件 25%    調校材料 75%","Part 25%    Materials 75%"),tr2("指定貼紙 50%    改色材料 50%","Decal 50%    Pigment 50%")][pool]
	para(406,263,913,87,odds,22,HINT)
	var left=[30,60,30,8,4,2][pool]-p.pity[pool]
	var note=tr2("再 %d 抽保底","Guaranteed in %d")%left if pool else tr2("前 30 抽至少一台 SS 車","SS car within first 30")
	txt(406,367,899,48,note+"          "+tr2("持有 %d 張券","%d tickets")%p.wallet[mini(pool,3)],25,LIME)
	for i in (3 if !pool else (2 if pool<3 else 1)):
		var n=[1,10,int(p.wallet[0])][i]
		if n<=0||n>p.wallet[mini(pool,3)]||(i==2&&n<=10):continue
		btn(406+i*303,443,281,74,tr2("抽 %d 次","Draw %d")%n,func():act({"op":"draw","pool":pool,"count":n,"target":id,"week":ctx.clock.cycle},drawn),LIME if !i else PANEL)
	if pool>=3:
		var text=tr2("看廣告領 1 張券","Watch ad for 1 ticket")
		if device_lab:text=tr2("示範廣告領測試券","Demo ad for test ticket")
		if beta_test:text=tr2("前往獨立廣告抽車測試","Open isolated test draw")
		elif device_save&&!device_ads:text=tr2("連線車庫限定","Online garage only")
		if local:text=tr2("本機測試領 1 張券","Simulate 1 ticket")
		btn(405,552,570,76,text if beta_test else text+"    ·    %d / 5"%p.ads.n,beta_open if beta_test else (ad_dialog if (!device_save||device_ads)&&p.ads.n<5&&!ad_loading else null),Color("243348"),21,GOLD)
		txt(990,565,355,47,tr2("券與保底跨週保留","Pity carries over"),18,HINT)
	else:txt(406,550,882,68,tr2("重複車輛會轉換為 12 份材料。","Duplicate cars yield 12 materials."),21,HINT)
func ad_dialog():
	if device_save:
		var wait=mini(120,120-int((Time.get_unix_time_from_system()*1000.-p.ads.last)/1000.))
		if wait>0:toast(tr2("再等 %d 秒就能看下一支廣告。","Next ad in %d seconds.")%wait);return
	prior_tickets=p.wallet[3]
	confirm(tr2("看完廣告並通過驗證後，可領 1 張限定券。是否抽卡由你決定。沒抽中指定獎勵時可獲得材料。每天最多領 5 張，每次需間隔 120 秒。","Earn one ticket after the ad. Random draws are separate. Misses give materials. Five daily, 120s apart.")+(tr2(" 本機版僅測試發券。"," Local simulation only.") if local else ""),func():
		if local:act({"op":"previewAd"},show_pool)
		else:
			if ad_loading:show_pool();return
			ad_loading=true
			clear("ad_loading")
			txt(85,290,1270,89,tr2("正在準備廣告…","Loading ad…"),35,WHITE,false,1)
			btn(520,449,400,76,tr2("取消","Cancel"),show_pool)
			native({"op":"prepareAd","career":device_save})
			ad_watch()
	,show_pool)
# 廣告端一直沒回應時把按鈕還給玩家。
func ad_watch():
	ad_attempt+=1
	var attempt=ad_attempt
	await get_tree().create_timer(60.).timeout
	if !ad_loading||attempt!=ad_attempt:return
	ad_loading=false
	if current in ["ad_loading","pool"]:
		show_pool()
		toast(tr2("廣告等太久了，晚點再試。","The ad took too long. Try again later."))
func present_reward():
	if current!="ad_loading":return
	var intent="device" if device_save else ctx.out.intent
	show_pool()
	native({"op":"ad","intent":intent})
func refresh_ad():
	if current!="pool":return
	if p.wallet[3]>prior_tickets:
		show_pool()
		toast(tr2("限定券已入帳。","Ticket received."))
		return
	if ad_poll>=5:
		toast(tr2("廣告還在確認，等一下再回收藏頁看。","Your ad is being checked. Look in Collection again shortly."))
		return
	ad_poll+=1
	await get_tree().create_timer(1.5*ad_poll).timeout
	if current=="pool"&&!busy:send({"op":"profile"},refresh_ad)
func rookie():
	clear("rookie")
	status(tr2("新手專屬挑戰","Rookie challenges"),3)
	para(86,140,1153,124,tr2("完成 100 抽後，通過 3 個不同技術挑戰可再領第二台，6 個可領第三台。","After all 100 draws, complete 3 different skill tests for a second car and 6 for the third."))
	for i in 3:
		var id="n"+str(i+1)
		btn(85,282+107*i,1260,92,namecar(id)+("   ✓" if p.cars.has(id) else ""),func():act({"op":"rookie","id":id},rookie),PANEL,26,GOLD)
	btn(85,619,384,62,tr2("前往技術挑戰","Skill events"),func():listing("tech"),LIME)
func drawn():
	clear("drawn")
	status(tr2("抽到 %d 樣","You drew %d")%ctx.out.size(),3)
	var results=[]
	for z in ctx.out:
		var label=""
		var tier=1
		if z is Dictionary:label=part_label(z);tier=z.t
		elif C.cars.has(z):label=namecar(z);tier=C.cars[z].tier
		elif C.decals.has(z):label=l(C.decals[z].name);tier=4
		else:label=tr2("材料","Materials")+" ×"+("5" if z=="metal" else "3")
		results.append([tier,label])
	results.sort_custom(func(x,y):return x[0]>y[0])
	for i in mini(results.size(),12):
		var x=69+(i%3)*439
		var y=128+i/3*105
		var card=block(x,y,421,90,PANEL)
		block(0,0,5,90,RANKS[results[i][0]],card)
		txt(20,8,384,73,results[i][1],23,RANKS[results[i][0]],false,0,card)
		card.modulate.a=0
		create_tween().tween_property(card,"modulate:a",1,.13).set_delay(.035*i)
	txt(71,553,1160,43,tr2("依稀有度列出前 12 項，所有物品均已入庫。","Top 12 by rarity. All items are in your garage."),19,HINT)
	btn(70,613,615,70,tr2("返回卡池","Back to draws"),show_pool)
	btn(725,613,632,70,tr2("查看車庫","Garage"),garage,LIME)

func start_race(loan):
	if guest:
		clear("wait");native({"op":"trial"});return
	use_loan=loan
	reconnect=0;seq=0
	act({"op":"start","id":m.id,"loan":loan,"track":track,"code":room_code,"motion":3,"tour":1},connect_race)
func connect_race():
	clear("wait",m.kind in ["apex","special"]||m.id=="m80")
	txt(73,135,1170,94,l(m.title),45,LIME)
	waiting=txt(76,268,1240,83,tr2("正在連接賽道…","Joining the grid…"),30)
	btn(76,520,355,73,tr2("取消配對","Cancel"),stop_race)
	if native_enabled&&ctx.out.get("transport","") in ["solo","gamekit"]:
		native({"op":"race","run":ctx.out,"code":room_code});return
	socket=WebSocketPeer.new()
	socket.inbound_buffer_size=1048576
	socket.max_queued_packets=256
	var addr=url.replace("http","ws")+"/race"
	if ctx.out.has("room"):addr+="?room="+ctx.out.room+"&access="+ctx.out.access
	var err=socket.connect_to_url(addr)
	if err!=OK:stop_race();return
	packet={}
func stop_race():
	# 已經衝線、正在存成績，等結果出來再離開。
	if current=="race"&&busy:return
	if socket:socket.close();socket=null
	if native_enabled:native({"op":"stop"})
	if guest:
		guest=false;p={};packet={};mask=0
		if beta_active:beta_view()
		else:welcome()
		return
	packet={};mask=0
	if black.running:
		black.running=false
		black.brief()
	elif training:school()
	elif m.get("kind","")=="chronicle":book.open_stage(int(m.stage))
	elif m.get("kind","")=="contract":contracts()
	elif in_sprint:arcade_menu()
	elif m.get("kind","")=="tour":tour_map()
	else:races()
func handle_packet(data):
	if qa&&data.type!="state":print("PACKET ",data.type)
	match data.type:
		"wait":
			if is_instance_valid(waiting):waiting.text=tr2("已經配到 %d 位真人，%d 秒後由電腦車手補滿。","%d players so far. Computer drivers fill the rest in %ds.")%[data.players,data.seconds]
		"start":
			packet=data
			player=int(data.you);snap=data.initial;elapsed=0;last_mask=-1;packet_age=0.
			pos=snap.cars.duplicate(true)
			countdown=data.delay/1000.0
			clear("race")
			show_world(true)
			if !audio_ready:setup_audio()
			backdrop.texture=SKY
			trace_stage("track_geometry")
			world.english=lang==1
			world.race(data)
			mask=0
			engine.play()
			if world.ride:
				if !is_compatibility:scene_view.material=screen_fx
				road_noise.play()
				tires_audio.play()
			build_hud()
			meter.start(world.vehicles)
			print("NL_RACE ",data.grid.size()," ",m.id)
			trace_stage("grid_built")
			if native_enabled:
				first_race_frame=true
				wait_for_track(load_cycle)
		"state":
			if current=="race"&&int(data.tick)>int(snap.tick):
				snap=data;packet_age=0.
				if countdown>0&&Time.get_ticks_msec()>=hold_until:countdown=0.
		"result":
			if socket:socket.close();socket=null
			ctx=data.payload;p=ctx.p
			results()
		"replay":
			if guest:stop_race();return
			var finish={"op":"finish","key":ctx.out.key,"inputs":data.inputs,"proofs":data.get("proofs",[])}
			if device_save:unsaved=finish
			send(finish,results)
		"error":
			stop_race()
			toast(tr2("這場比賽斷了，成績沒有算。再跑一次看看。","The race was interrupted, so there’s no result. Try again."))
func wait_for_track(epoch):
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	if current!="race"||epoch!=load_cycle:return
	trace_stage("race_visible")
	first_race_frame=false
	last_mask=-1
	elapsed=0.

func build_hud():
	meta={}
	var desktop=OS.get_name()=="Windows"&&qa_mode not in ["mobile","tour"]
	if world.ride:
		meta.gauge=load("res://telemetry.gd").new()
		meta.gauge.mobile=!desktop
		meta.gauge.english=lang==1
		ui.add_child(meta.gauge)
	block(40,36,210,107,Color("081123de"))
	block(40,36,5,107,LIME)
	meta.place=txt(61,40,200,77,"1 / 6",53,WHITE,true)
	txt(62,107,220,36,tr2("%d 台車","%d cars")%packet.grid.size() if packet.players<2 else tr2("真人 %d   電腦 %d","%d players  %d computer")%[packet.players,packet.grid.size()-packet.players],20,AQUA,true)
	if m.id=="play5"&&!training:txt(46,369,302,43,tr2("同級賽     性能 600","Equal cars     Rating 600"),22,GOLD,true)
	if m.id in ["play1","play2","play3"]&&!device_save:txt(46,369,366,45,tr2("正式排位","Ranked") if packet.ranked else tr2("休閒賽，不計排位","Casual, not ranked"),20,GOLD)
	block(472,38,496,57,Color("081123be"))
	meta.time=txt(503,39,428,52,"",30,WHITE,true,1)
	block(468,102,504,8,Color("1e2d41"))
	meta.bar=block(468,102,8,8,LIME)
	if training&&m.id=="play5":
		drill=load("res://corner_school.gd").new().start(training,packet.cfg)
		block(471,174,498,52,Color("071329df"))
		meta.lesson=txt(478,174,484,52,"",23,WHITE,false,1)
	elif m.goal!="finish"&&!m.has("challenge"):txt(276,114,280,45,goal(m.goal),20,WHITE)
	if world.ride:attach_navigation()
	if packet.cfg.has("black21"):black.create_hud()
	if m.kind=="chronicle":
		var focus=C.npc[m.person]
		var evolution=C.stories.roster[m.person]
		meta.rival_gap=txt(42,404,308,39,"",22,AQUA)
		txt(42,367,340,41,"#"+evolution.code+"   "+l(focus.name)+"   "+tr2("第 %d 階改裝","Build %d")%(m.stage+1),22,GOLD,true)
	if packet.cfg.has("series"):
		meta.hit=txt(448,231 if m.has("challenge")||training else 173,544,44,"",24,CORAL,false,1)
		meta.hit_left=0.
	meta.speed=txt(1125,23,165,89,"",76,WHITE,true,2)
	if !world.ride:txt(1113,104,181,35,"KM / H",23,WHITE,true,2)
	btn(1320,42,70,70,"×",stop_race,Color("10182eca"),32)
	meta.count=txt(475,236 if m.has("challenge") else 188,490,154,"",118,LIME,true,1)
	meta.cue=txt(424,345,592,76,"",30,GOLD,false,1)
	if !world.ride:
		meta.nitro=block(565,737,302,9,AQUA)
		txt(527,680,386,51,tr2("氮氣","Nitro"),24,WHITE,true,1)
	var touch=[[58,608,136,127,"‹",1],[212,608,136,127,"›",2],[970,610,127,125,tr2("煞車","Brake"),4],[1113,610,127,125,tr2("甩尾","Drift"),8],[1256,610,127,125,tr2("氮氣","Nitro"),16]]
	if world.ride&&desktop:touch=[]
	if !desktop&&packet.cfg.get("arcade",0)==3:
		pad=load("res://touch_drive.gd").new()
		pad.english=lang==1
		pad.pickup=packet.cfg.items
		ui.add_child(pad)
		pad.arrange(preferences,ui.position/ui.scale)
		return
	if packet.cfg.items:touch.append([1120,489,263,91,tr2("道具","Item"),32])
	for v in touch:
		var key=btn(v[0],v[1],v[2],v[3],v[4],func():pass,Color("0d1428b3"),55 if v[5]<4 else 26,AQUA if v[5]==16 else WHITE)
		key.mouse_filter=Control.MOUSE_FILTER_IGNORE
		buttons[v[5]]=key

func controls(dt):
	if pad:
		var k=pos[player]
		return pad.sample(dt,k[2],k[5],int(k[6]),countdown,k[21])
	var value=0
	for pair in [[1,KEY_LEFT,KEY_A],[2,KEY_RIGHT,KEY_D],[4,KEY_DOWN,KEY_S],[8,KEY_SPACE,KEY_Z],[16,KEY_SHIFT,KEY_X],[32,KEY_E,KEY_C]]:
		if Input.is_key_pressed(pair[1])||Input.is_key_pressed(pair[2]):value|=pair[0]
	for i in buttons:
		for point in active_touches.values():
			if buttons[i].get_rect().has_point(point):value|=i
		buttons[i].modulate=Color("bbff50") if (value&i) else Color.WHITE
	return value

func _input(e):
	if e is InputEventKey&&e.pressed&&!e.echo:
		if e.keycode==KEY_ESCAPE:
			if current.begins_with("bp_"):black.back();return
			if current=="atlas":atlas.leave();return
			if current in ["race","wait"]:stop_race()
			elif current in ["chapter","chapter_end","atlas"]:book.board()
			elif !p.is_empty():home()
		if current=="atlas":atlas.key(e.keycode)
		elif current=="chapter":
			if e.keycode==KEY_ENTER:book.race()
			elif e.keycode in [KEY_LEFT,KEY_A]:book.open_stage(maxi(0,book.step-1))
			elif e.keycode in [KEY_RIGHT,KEY_D]:book.open_stage(mini(3,book.step+1))
		elif current=="arcade":
			if e.keycode==KEY_ENTER:quick_sprint()
			elif e.keycode in [KEY_LEFT,KEY_A]:change_demo(-1)
			elif e.keycode in [KEY_RIGHT,KEY_D]:change_demo(1)
			elif e.keycode==KEY_TAB:next_course()
		elif current=="contracts":
			if e.keycode in [KEY_LEFT,KEY_A]:select_contract(posmod(contract_index-1,3))
			elif e.keycode in [KEY_RIGHT,KEY_D]:select_contract((contract_index+1)%3)
			elif e.keycode==KEY_ENTER:enter_contract(int(p.wins.get(C.league.classes[contract_index].ids[0],0)>0))
		elif current=="results"&&training&&e.keycode==KEY_ENTER:start_race(false)
		elif current=="results"&&in_sprint&&e.keycode==KEY_ENTER:quick_sprint()
		elif current=="home"&&e.keycode==KEY_ENTER:career()
		elif current in ["details","tour_brief"]&&e.keycode==KEY_ENTER:start_race(false)
		elif current=="tour"&&e.keycode==KEY_ENTER:select_stage()
		elif current=="race"&&e.keycode==KEY_M&&meta.has("radar"):meta.radar.full=!meta.radar.full
	if current in ["home","garage","paint","arcade","tour_car","prize","bodykit","contracts","trophy","chapter","chapter_end","atlas","bp_studio","bp_film"]:
		if current=="atlas"&&atlas.close_view:return
		if e is InputEventMouseMotion&&e.button_mask==MOUSE_BUTTON_MASK_LEFT:world.garage_angle+=e.relative.x*.006
		if e is InputEventScreenDrag:world.garage_angle+=e.relative.x*.006
	if current not in ["race","drive_settings"]:return
	if pad:
		if OS.get_name()=="Windows"&&current=="drive_settings":
			if e is InputEventMouseButton&&e.button_index==MOUSE_BUTTON_LEFT:pad.contact(-1,(e.position-ui.position)/ui.scale,e.pressed)
			if e is InputEventMouseMotion&&pad.fingers.has(-1):pad.contact(-1,(e.position-ui.position)/ui.scale,true,true)
		if e is InputEventScreenTouch:pad.contact(e.index,(e.position-ui.position)/ui.scale,e.pressed&&!e.canceled,false,e.canceled)
		elif e is InputEventScreenDrag:pad.contact(e.index,(e.position-ui.position)/ui.scale,true,true)
		return
	if e is InputEventScreenTouch||e is InputEventScreenDrag:
		if e is InputEventScreenTouch&&!e.pressed:active_touches.erase(e.index)
		else:active_touches[e.index]=(e.position-ui.position)/ui.scale
	if e is InputEventMouseButton&&e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed:active_touches[-1]=(e.position-ui.position)/ui.scale
		else:active_touches.erase(-1)
	if e is InputEventMouseMotion&&active_touches.has(-1):active_touches[-1]=(e.position-ui.position)/ui.scale

func _process(dt):
	if native_enabled:flush_outbox()
	if replaying:return
	if current.begins_with("bp_"):black.advance(dt)
	if current=="drive_settings"&&pad:
		pad.sample(dt,50.,75.,1,-1.)
	if native_enabled&&scene_ready:native_events()
	if device_save&&busy:
		# 切到背景的那段時間不算在等待裡。
		inbox_elapsed+=minf(dt,.25)
		if inbox_elapsed>20.:
			busy=false
			switch_account()
			toast(tr2("讀取逾時，請重開本機生涯。","Timed out. Reopen your device career."))
	if socket:
		socket.poll()
		var state=socket.get_ready_state()
		if state==WebSocketPeer.STATE_OPEN:
			if !packet.has("sent"):
				socket.send_text(JSON.stringify({"type":"join","key":ctx.out.key,"token":token,"code":room_code}))
				packet.sent=true
			while socket&&socket.get_available_packet_count():
				var body=JSON.parse_string(socket.get_packet().get_string_from_utf8())
				if body is Dictionary:
					handle_packet(body)
					if body.type=="start":packet.sent=true
		elif state==WebSocketPeer.STATE_CLOSED:
			socket=null
			if current in ["race","wait"]&&reconnect<2:
				reconnect+=1;connect_race()
			else:stop_race();toast(tr2("連線中斷","Disconnected"))
	if current!="race"||!snap.has("cars")||first_race_frame:return
	if meter.armed&&countdown<=0.&&meter.tick(world.vehicles,Time.get_ticks_usec()):
		meter.save()
		if meter.lab:lab_readout();return
	countdown-=minf(dt,.25)
	elapsed+=dt
	packet_age+=dt
	if sim_shots&&pad:
		var seconds=snap.tick*.05
		pad.contact(30,pad.stick,seconds<.46||seconds>3.4&&seconds<5.55)
		pad.contact(30,pad.stick+Vector2(-78 if seconds<.46 else (68 if seconds>3.4 else 0),0),true,true)
		pad.contact(31,pad.brake,seconds>3.45&&seconds<5.55)
		pad.contact(32,pad.nitro,seconds>.6&&seconds<2.6||seconds>6.)
	if meter.lab&&pad:
		# The measured session uses the same two-thumb controller as a human.
		lab_driver(dt)
	mask=controls(dt)
	if sim_shots&&pad:sim_capture()
	# 等結算回覆時比賽已經結束，不用再送操作。
	if (elapsed>=.1||mask!=last_mask&&elapsed>=(.015 if pad else .042))&&!(device_save&&busy):
		last_mask=mask
		seq+=1
		var data={"type":"key","seq":seq,"mask":mask}
		if socket&&socket.get_ready_state()==WebSocketPeer.STATE_OPEN:socket.send_text(JSON.stringify(data))
		elif native_enabled:native({"op":"input","mask":mask,"ready":true})
		elapsed=0
	for i in pos.size():
		var row=snap.cars[i]
		if snap.has("black21")&&snap.black21.switch>0:
			pos[i]=row.duplicate()
			continue
		var lead=0. if row[13]>0. else minf(.064,packet_age)
		var predicted=row[0]+row[2]*lead
		var gain=1.-exp(-dt*35.)
		var forward=pos[i][0]+pos[i][2]*minf(dt,.09)
		pos[i][0]=maxf(pos[i][0],lerpf(forward,predicted,gain)) if packet_age<.08 else maxf(pos[i][0],predicted)
		pos[i][1]=lerpf(pos[i][1],row[1]+row[3]*lead,gain)
		for j in range(2,row.size()):
			if j in [2,3,4,14,15,16,17,18,23,24]:pos[i][j]=lerpf(pos[i][j],row[j],gain)
			else:pos[i][j]=row[j]
	render_race(dt)
func render_race(dt):
	if packet.cfg.has("black21"):black.update_race()
	world.drive(pos,player,dt,mask)
	var car=pos[player]
	if meta.has("radar"):update_navigation(car)
	if meta.has("rival_gap")&&pos.size()>1:
		var gap=car[0]-pos[1][0]
		meta.rival_gap.text=tr2("並排","Side by side") if absf(gap)<1. else (tr2("領先 %d 公尺","Ahead by %d m") if gap>0 else tr2("落後 %d 公尺","Behind by %d m"))%roundi(absf(gap))
		meta.rival_gap.modulate=WHITE if gap>=0 else Color("ff867b")
	if meta.has("hit"):
		var h=car[-1]
		var impact_text=""
		if absf(car[17])>.78:impact_text=tr2("撞到護欄","Hit the wall")
		elif absf(h)>=1.96:impact_text=tr2("被擦到","Side swipe")
		elif absf(absf(h)-1.)<.01:impact_text=tr2("撞到前車","Ran into the car ahead") if h<0 else tr2("被後車撞","Hit from behind")
		if !impact_text.is_empty():
			if meta.hit_left<.24:
				var side_hit=absf(h)>1.96
				contact_audio.pitch_scale=1.36 if side_hit else .87
				contact_audio.volume_db=-13. if side_hit else -8.
				contact_audio.play()
				if pad:pad.pulse(17 if side_hit else 29)
			meta.hit.text=impact_text;meta.hit_left=.46
		meta.hit_left=maxf(0.,meta.hit_left-dt)
		meta.hit.modulate.a=minf(1.,meta.hit_left*6.)
	if meta.has("lesson"):
		drill.update(snap.tick,snap.cars[player])
		meta.lesson.text="%d / %d     %s"%[drill.score,drill.bends.size(),drill.prompt(car,lang==1)]
		meta.lesson.modulate=Color("ffaf70") if drill.inside&&drill.dirty else (LIME if drill.inside&&(drill.boost if training==1 else drill.apex) else WHITE)
	if !world.ride:engine.pitch_scale=(.75+car[2]*.044+fmod(car[2],17.0)*.029)*(.83 if p.badges.has("v"+p.car+"0")||p.badges.has("engine")&&p.car=="zero" else 1.0)
	meta.speed.text=str(int(car[2]*3.6))
	meta.place.text="%d / %d"%[snap.order.find(float(player))+1,pos.size()]
	meta.time.text=tr2("%05.2f 秒     還有 %d 公尺","%05.2f s     %d m to go")%[snap.tick*.05,maxi(0,int(packet.cfg.length-car[0]))]
	meta.bar.size.x=clampf(car[0]/packet.cfg.length*504,1,504)
	if snap.has("black21"):
		var progress21=snap.black21
		if packet.cfg.black21.mode=="survive":
			meta.place.text="%d / %d"%[snap.order.find(float(player))+1,6-progress21.out.size()]
			meta.time.text=tr2("%.1f 秒     共 150 秒","%.1f s     of 150 s")%(progress21.rawTicks*.05)
			meta.bar.size.x=clampf(progress21.rawTicks/3000.*504,1,504)
		else:
			meta.time.text=tr2("%05.2f 秒     還有 %d 公尺","%05.2f s     %d m to go")%[progress21.rawTicks*.05,maxi(0,int(packet.cfg.length-car[0]))]
	if world.ride:
		meta.gauge.display(car,mask,dt,world.ride,countdown)
		loop.driving(car[23],bool(mask&4)&&car[2]>10,car[18],car[17],dt)
		var power=world.ride.dash
		screen_fx.set_shader_parameter("speed",clampf((car[2]-17.)/51.,0.,1.))
		screen_fx.set_shader_parameter("boost",power)
		screen_fx.set_shader_parameter("bend",clampf(world.ride.swing+.18*car[4],-.54,.54))
		screen_fx.set_shader_parameter("damage",absf(car[17]))
		engine.pitch_scale=(.44+car[18]*2.48)*(1. if packet.grid[player].id=="c01" else .88)
		engine.volume_db=-11.+car[18]*4.-(5. if car[20]>0 else 0.)
		road_noise.pitch_scale=.6+car[2]*.014+power*.34
		road_noise.volume_db=linear_to_db(.006+minf(1,car[2]/85.)*.45+power*.29+absf(car[17])*.21)
		tires_audio.pitch_scale=.92+.14*car[23]+.09*car[15]
		tires_audio.volume_db=linear_to_db(.001+car[23]*.29+(.16 if mask&4&&car[2]>10 else 0.)+absf(car[17])*.24)
	else:meta.nitro.size.x=car[5]*3.02
	meta.count.text=str(int(ceil(countdown))) if countdown>0 else (tr2("衝！","GO!") if countdown>-.8 else "")
	if !world.ride:
		var turn=(world.dir(car[0]+47).x-world.dir(car[0]).x)*10
		meta.cue.text=("‹‹" if turn<0 else "››") if absf(turn)>2.2 else ""
		if car[4]!=0:meta.cue.text=tr2("甩尾   %d 公尺","Drift   %d m")%car[10]
	if packet.cfg.items&&!pad:buttons[32].text=tr2("等待道具|衝刺|護盾|干擾|充能|抓地","Item|Sprint|Shield|Slow|Nitro|Grip").split("|")[int(car[6])]
func results():
	if ctx.out is Dictionary&&ctx.out.has("bp"):
		black.running=false
		black.results()
		return
	if m.get("kind","")=="chronicle":book.results();return
	if m.get("kind","")=="contract":contract_result();return
	if m.get("kind","")=="tour":tour_results(ctx.out);return
	clear("results")
	var z=ctx.out
	print("NL_RESULT ",z.time," place ",z.place," ok ",z.ok)
	status(l(m.title),2)
	txt(73,130,900,191,placing(z.place),157,LIME if z.ok else CORAL,true)
	txt(78,344,1067,82,tr2("挑戰成功","Finished") if z.ok else tr2("目標沒達成","Objective missed"),44)
	txt(80,449,1110,58,tr2("%.3f 秒     甩尾 %d 公尺     碰撞 %d 次     +%d 金幣","%.3f s     Drift %d m     Hits %d     +%d credits")%[z.time,z.drift,z.hits,z.gold],33,GOLD,true)
	if training&&drill:
		var key="%d_%d"%[track,training]
		var best=maxi(drill.score,drive_config.get_value("best",key,0))
		drive_config.set_value("best",key,best)
		if !replaying:drive_config.save(DRIVE_PREFS)
		txt(80,504,1215,47,(tr2("甩尾接氮氣","Drift boost") if training==1 else tr2("彎心走線","Apex line"))+tr2("     成功 %d / %d 彎     本機最佳 %d","     %d / %d corners     Best %d")%[drill.score,drill.bends.size(),best],24,AQUA)
		btn(950,565,375,86,tr2("換項特訓","Change drill"),school)
	var go=career if m.kind=="main" else (apex if m.kind=="apex" else races)
	if in_sprint:go=quick_sprint
	if m.id=="play5":go=func():start_race(false)
	btn(79,565,466,86,tr2("再跑一場","Race again")+enter_key() if in_sprint||m.id=="play5" else (tr2("繼續","Continue") if z.ok else tr2("再試一次","Retry")),go if z.ok||in_sprint||m.id=="play5" else func():details(m),LIME,26)
	btn(568,565,353,86,tr2("賽事中心","Races"),races)
	if in_sprint:
		btn(950,565,375,86,tr2("換車或換賽道","Change car / track"),arcade_menu)
	if qa&&qa_mode=="finish":
		loop.stop()
		await get_tree().create_timer(.2).timeout
		get_tree().quit(0 if z.ok else 1)
func native(a):
	if device_save&&a.op=="report":OS.shell_open("https://example.invalid/support");return
	if native_enabled&&a.op=="report":
		send({"op":"report"},func():toast(tr2("已收到廣告回報。","Report received.")))
		return
	if !native_enabled:toast(tr2("本機試玩未連上廣告服務。","No ad service in preview."));return
	if a.op=="ad":loop.ad_pause(true)
	# 離開比賽時，還沒送出的操作和開賽請求都作廢。操作只留最新一筆。
	if a.op=="stop":outbox=outbox.filter(func(v):return v.op not in ["input","hold","race","guest","trial"])
	elif a.op=="input"&&!outbox.is_empty()&&outbox[-1].op=="input":outbox.pop_back()
	outbox.append(a)
	flush_outbox()
# 遊戲端和原生端用一個檔案傳請求。對方拿走前一筆才放下一筆，連續送出也不會互相蓋掉。
func flush_outbox():
	if outbox.is_empty()||FileAccess.file_exists(REQUEST):return
	var a=outbox.pop_front()
	if put_request(JSON.stringify(a),a.op!="input"):return
	# 寫不進去就是空間滿了，直接告訴玩家，不要讓畫面等到逾時。
	if a.op=="deviceCareer":received(0,200,{},JSON.stringify({"error":"space"}).to_utf8_buffer())
	elif a.op not in ["input","hold","stop"]:toast(tr2("手機空間滿了，先清出一點空間。","Your phone is out of storage. Free up some space first."))
func put_request(text,verify):
	var draft=REQUEST+".tmp"
	var file=FileAccess.open(draft,FileAccess.WRITE)
	if !file:return false
	file.store_string(text);file.close()
	if verify:
		file=FileAccess.open(draft,FileAccess.READ)
		if !file||file.get_length()!=text.to_utf8_buffer().size():return false
		file.close()
	return DirAccess.rename_absolute(draft,REQUEST)==OK
func native_events():
	if !FileAccess.file_exists("user://nightline_out.json"):return
	var text=FileAccess.get_file_as_string("user://nightline_out.json")
	# 這一刻讀不到就下一格再讀，不能直接刪掉，裡面可能是剛存好的成績。
	if text.is_empty():return
	DirAccess.remove_absolute("user://nightline_out.json")
	var msg=JSON.parse_string(text)
	if !(msg is Dictionary):return
	match msg.get("type",""):
		"config":
			url=msg.url
			beta_test=msg.get("testflight",false)
			device_lab=msg.get("lab",false)
			# Career ads appear only where the native bridge can credit a device save itself.
			device_ads=msg.get("deviceAds",false)
			if current=="welcome":
				welcome()
				if msg.get("frameProbe",false):
					meter.lab=true
					meter.enabled=true
					practice()
					return
				if msg.get("capture",false):
					await RenderingServer.frame_post_draw
					await get_tree().process_frame
					if current=="welcome":
						sim_shots=true
						enter_device()
		"labcode":
			if device_lab:send({"op":"redeemTrial","pass":msg.value},func():send({"op":"profile"},boot))
		"practice":
			if current!="preparing":return
			guest=true;ctx=msg.payload;p=ctx.p;m=missions.play0
			sim_shots=msg.get("capture",false)
			handle_packet(msg.start)
		"deviceResult":
			if device_save:received(0,200,{},JSON.stringify(msg.payload).to_utf8_buffer())
		"identity":
			if device_save:return
			url=msg.endpoint
			send(msg,boot)
		"betaGarage":
			if !beta_test:return
			beta_draw_busy=false
			beta_tickets=int(msg.tickets)
			beta_pity=int(msg.pity)
			beta_cars=msg.cars
			beta_targets=msg.targets
			match msg.result:
				"ticket":beta_message=tr2("已領取 1 張測試券。","One test ticket received.")
				"ink":beta_message=tr2("抽到改色材料，保底次數已更新。","Pigment received. Guarantee updated.")
				"":pass
				_:
					if C.cars.has(msg.result):
						beta_car=msg.result
						beta_message=tr2("抽到  ","Won  ")+namecar(beta_car)
			if beta_active&&current not in ["race","preparing"]:beta_view()
		"adReady":
			ad_loading=false
			if beta_test:
				if current=="beta"&&beta_active&&!ad_playing:
					ad_playing=true
					beta_message=tr2("完整看完才會發券，提前關閉不扣券。","Watch to the end for a ticket. Closing early spends nothing.")
					beta_view()
					native({"op":"ad","intent":"testflight"})
				return
			if current=="ad_loading":
				if device_save:present_reward()
				else:act({"op":"adIntent"},present_reward)
			elif current=="pool":show_pool()
		"adDismissed":
			ad_playing=false
			loop.ad_pause(false)
			if beta_active&&current=="beta":
				if !msg.get("earned",true):beta_message=tr2("未完成觀看，測試券數量不變。","Ad not completed. No ticket was spent.")
				beta_view()
		"adUnavailable":
			ad_playing=false
			loop.ad_pause(false)
			ad_loading=false
			if current=="beta":
				beta_message=tr2("示範廣告暫時無法播放，請稍後再試。","Test ad unavailable. Please try again.")
				beta_view()
				return
			if current in ["ad_loading","pool"]:show_pool()
			if current=="pool":toast(tr2("暫時沒有可播放的廣告，請稍後再試。","No ad available. Please try again later."))
		"reward":
			if device_lab:send({"op":"demoReward","intent":msg.intent},show_pool)
			else:
				ad_poll=0
				refresh_ad()
		"gameCenterUnavailable":toast(tr2("請先到 iOS 設定登入 Game Center，再試一次。","Sign in to Game Center in Settings, then try again."))
		"message":
			# 原生端只報發生什麼事，要說什麼由這裡照玩家選的語言決定。
			var notes={
				"offline":["現在連不上線，先跑本機生涯或單場試駕。","Can’t connect right now. Device career and practice still work."],
				"practice":["試駕沒開成，再試一次看看。","Practice didn’t start. Please try again."],
				"privacy":["隱私選項現在打不開，晚點再試。","Privacy options won’t open right now. Try again later."],
				"privacy_network":["先連上網路，再打開隱私選項。","Connect to the internet, then open the privacy options."],
				"privacy_unneeded":["你所在的地區不用另外設定廣告隱私。","Your region doesn’t need extra ad privacy settings."]}
			toast(l(notes.get(msg.get("message",""),["出了點狀況，再試一次看看。","Something went wrong. Please try again."])))
		"start":
			# 已經取消的開賽不能再把人拉進賽道。
			if current=="wait":handle_packet(msg)
		_:handle_packet(msg)
func capture(path):
	if qa_dir.is_empty():return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(qa_dir+"/"+path+".png")
func qa_start():
	if !local:return
	if qa_mode=="movie":
		await run_movie()
		return
	await capture("xuan-invite" if exhibition else "home")
	if qa_mode=="mobile":
		sim_shots=true
		quick_sprint()
		for n in 300:
			await get_tree().create_timer(.07).timeout
			if shot_index>=5&&!capture_pending:break
		print("MOBILE QA ",shot_index," ",current)
		if current=="race":stop_race()
		loop.stop()
		await get_tree().create_timer(.2).timeout
		get_tree().quit(0 if shot_index>=5 else 7)
	elif qa_mode=="sprint"&&arcade_preview:
		change_demo(2)
		while busy:await get_tree().process_frame
		if p.car!="zero":get_tree().quit(2);return
		await capture("emperor")
		next_course()
		quick_sprint()
		await get_tree().create_timer(6.4).timeout
		if current!="race"||!world.ride||snap.tick<20||pos[0][2]<=1.||packet.grid[0].id!="zero"||packet.cfg.track!=1:
			get_tree().quit(1);return
		await capture("sprint")
		print("NL_ARCADE ",packet.grid[0].id," ",packet.cfg.track," ",snap.tick," ",pos[0][2])
		stop_race()
		loop.stop()
		await get_tree().create_timer(.4).timeout
		get_tree().quit(0 if current=="arcade" else 3)
	elif qa_mode=="styling":
		for id in ["c01","n1","zero"]:
			if !p.cars.has(id):p.cars.append(id)
			p.car=id
			ctx.setup.pi=C.cars[id].pi
			ctx.setup.stats=C.cars[id].stats
			garage()
			for pose in [["side",-.001],["front",-1.754],["rear",.768]]:
				world.garage_angle=pose[1]
				await get_tree().process_frame
				await capture(id+"-"+pose[0])
		loop.stop()
		await get_tree().create_timer(.4).timeout
		get_tree().quit()
	elif qa_mode=="menu":
		await get_tree().create_timer(.12).timeout
		collection();await capture("collection")
		act({"op":"draw","pool":0,"count":100,"target":"","week":0},qa_more)
	elif qa_mode in ["race","finish","multi","xuan"]:
		details(missions["play1" if qa_mode=="multi" else ("ex12" if qa_mode=="xuan" else "m01")])
		start_race(qa_mode=="xuan")
		await get_tree().create_timer(7).timeout
		if current!="race":get_tree().quit(1);return
		await capture("xuan" if qa_mode=="xuan" else "race")
		if qa_mode!="finish":
			engine.stop();loop.stop()
			await get_tree().create_timer(.2).timeout
			get_tree().quit()
		else:
			await get_tree().create_timer(65).timeout
			print("QA_TIMEOUT ",current)
			get_tree().quit(2)
	else:get_tree().quit()
func qa_more():
	drawn();await capture("drawn")
	garage();await capture("garage")
	if local&&qa:
		p.decals.append("d01");paint_editor();await capture("livery")
	tuning();await capture("parts")
	races();await capture("races")
	for k in ["side","tech","event","car","special"]:listing(k)
	rookie();tasks();journal();settings();privacy()
	for k in ["end","decision","team","legacy"]:choice(k)
	for item in C.missions:details(item)
	await get_tree().process_frame
	apex();await capture("apex")
	loop.stop()
	await get_tree().create_timer(.2).timeout
	print("NL_MENUS ", C.missions.size()," / ",p.draws)
	get_tree().quit()


# Replay true, unmodified server packets at the movie writer's fixed frame rate.
func run_movie():
	replaying=true
	var film=JSON.parse_string(FileAccess.get_file_as_string(qa_dir+"/run.json"))
	m=missions[film.id]
	handle_packet(film.packet)
	var frames=film.frames
	var fps=30
	var limit=ceili((frames.size()-1)*fps/20.)
	var step=1
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--frames="):limit=mini(limit,int(option.trim_prefix("--frames=")))
		if option=="--sample":step=15
	print("FILM_START ",Engine.get_frames_drawn()," ",limit)
	for i in range(0,limit,step):
		var t=i*20./fps
		var n=floori(t)
		snap=frames[n];mask=int(snap.mask)
		countdown=-float(i)/fps
		pos=snap.cars.duplicate(true)
		for j in pos.size():
			for col in [0,1,2,3,4,5,10,14,15,16,17,18,22,23,24]:
				pos[j][col]=lerpf(pos[j][col],frames[n+1].cars[j][col],t-n)
		render_race(1./fps if step==1 else .1)
		if step!=1:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(qa_dir+"/sample-%04d.png"%i)
		if i%90==0:print("FILM ",i,"  ",pos[player][0]," m")
		await get_tree().process_frame
	print("FILM_END ",Engine.get_frames_drawn())
	engine.stop();road_noise.stop();tires_audio.stop();contact_audio.stop();loop.stop()
	get_tree().quit()


func sim_capture():
	# Enabled only by a simulator-only native launch flag. These are the real touch HUD and race.
	var marks=[20,49,82,95,133]
	if capture_pending||shot_index>=marks.size()||snap.tick<marks[shot_index]:return
	capture_pending=true
	var n=shot_index
	shot_index+=1
	await RenderingServer.frame_post_draw
	var img=get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png((qa_dir+"/" if qa&&!qa_dir.is_empty() else "user://")+"race-%d.png"%n)
	trace_stage("shot_"+str(n)+"_tick_"+str(snap.tick))
	capture_pending=false


# Three tapes, two parallel leads in each district, and a local first-clear archive.
func track_count():
	if ctx.get("nightRoutes",0)==1:return C.places.size()
	if ctx.get("series",0)==1:return 15
	return 12 if ctx.get("tourVersion",0)==1 else 9
func tour_wins():
	var wins=0
	for district in C.tour:
		for id in district.ids:
			if p.wins.has(id):wins+=1
	return wins
func tour_stars():
	var stars=0
	for entry in p.get("tour",{}).values():stars+=int(entry.stars)
	return stars
func tour_next():
	for district in C.tour:
		for id in district.ids:
			if ctx.allowed.has(id)&&!p.wins.has(id):return missions[id]
	return {}
func score_info(id):
	return p.get("tour",{}).get(id,{"stars":0,"score":0,"tries":0,"fastest":0})
func mode_title(mode_name):
	return {"gate":tr2("車道門","Lane gates"),"zone":tr2("彎道甩尾","Drift zones"),"speed":tr2("測速門","Speed traps")}[mode_name]
func objective(v):
	var ch=v.challenge
	var desc=""
	match v.goal:
		"gate":desc=tr2("通過 %d 道發光門","Clear %d gates")%ch.target
		"zone":desc=tr2("紫色區段甩尾 %d 公尺","Drift %d m in violet zones")%ch.target
		"speed":desc=tr2("以 %d km/h 通過 %d 道測速門","Hit %d km/h at %d traps")%[ch.speed,ch.target]
	if ch.place>0:desc+=tr2("，而且跑進前 %d 名"," + top %d")%ch.place
	return desc
func route_card(district,v,x,y,w,h):
	var cfg={"track":district.ch,"seed":district.seed,"phase":int(district.seed)%12,"length":v.length,"bends":district.bends}
	if v.has("challenge"):cfg.challenge=v.challenge
	var diagram=load("res://navigator.gd").new()
	diagram.english=lang==1
	diagram.position=Vector2(x,y)
	diagram.size=Vector2(w,h)
	ui.add_child(diagram)
	diagram.bind(load("res://highway.gd").new().init(cfg),cfg,true)
func stars_row(x,y,n):
	for j in 3:
		var strip=block(x+j*31,y,23,9,GOLD if j<int(n) else Color("374860"))
		strip.rotation_degrees=-8.
func region_tab(i):
	region=i
	focus_stage=""
	tour_map()
func focus_mission(id):
	focus_stage=id
	tour_map()
func select_stage():
	if missions.has(focus_stage)&&ctx.allowed.has(focus_stage):tour_brief(missions[focus_stage])
func requirements(v):
	var missing=[]
	for id in v.requires:
		if !p.wins.has(id):missing.append(l(missions[id].title))
	return tr2("先完成「","Finish ")+("、" if !lang else " + ").join(missing)+("」" if !lang else "")
func tour_map():
	in_sprint=false
	if ctx.get("tourVersion",0)!=1:
		confirm(tr2("目前雲端車庫尚未開放巡迴。切到本機生涯即可離線遊玩，兩邊進度分開保存。","This online garage does not offer the tour yet. Switch to a separate device career?"),enter_device if native_enabled else home,home)
		return
	clear("tour")
	var district=C.tour[region]
	var ink=Color(district.color)
	status(tr2("失落的三段錄音     %d / 36 顆星","The Lost Tapes     %d of 36 stars")%tour_stars(),4)
	for i in C.tour.size():
		var area=C.tour[i]
		var amount=area.ids.filter(func(id):return p.wins.has(id)).size()
		var x=54+445*i
		var t=Color(area.color)
		btn(x,108,430,88,"",region_tab.bind(i),Color("233c51") if i==region else Color("121e31"))
		block(x,108,430,4,t if i==region else Color("36465f"))
		txt(x+21,120,48,57,num(i+1),33,t,true)
		txt(x+86,125,241,53,l(area.place),25,WHITE)
		txt(x+330,122,79,54,"%d / 4"%amount,24,t,true,2)
	if !district.ids.has(focus_stage):
		focus_stage=district.ids[0]
		for id in district.ids:
			if ctx.allowed.has(id)&&!p.wins.has(id):focus_stage=id;break
	var v=missions[focus_stage]
	var rec=score_info(v.id)
	var can=ctx.allowed.has(v.id)
	txt(58,210,635,38,tr2("任務路線","Mission route")+"     "+l(district.place),21,ink)
	for j in 4:
		var id=district.ids[j]
		var one=missions[id]
		var y=257+90*j
		var hot=id==v.id
		var allowed=ctx.allowed.has(id)
		var success=p.wins.has(id)
		var offset=26 if j in [1,2] else 0
		var x=57+offset
		if offset:block(64,y+34,18,3,Color("44546e"))
		btn(x,y,605-offset,79,"",focus_mission.bind(id),Color("243c52") if hot else Color("0e192df3"))
		block(x,y,5,79,ink if hot else Color("34485d"))
		txt(x+19,y+8,58,57,["01","2A","2B","03"][j],28,ink if allowed else HINT,true)
		txt(x+85,y+1,362,43,l(one.title),24,WHITE if allowed else HINT)
		txt(x+85,y+43,362,29,mode_title(one.goal),17,ink if allowed else HINT)
		txt(495,y+3,139,40,tr2("已通關","Cleared") if success else (tr2("可挑戰","Ready") if allowed else tr2("未解鎖","Locked")),18,GOLD if success else HINT,false,2)
		stars_row(552,y+53,score_info(id).stars)
	btn(57,624,605,66,tr2("決賽獎勵     ","Final prize     ")+namecar(district.car)+"    ›",tour_car,Color("222638"),22,GOLD)
	route_card(district,v,690,220,688,224)
	block(690,444,688,158,Color("101e33fa"))
	txt(715,453,642,49,l(v.title),28,WHITE)
	txt(715,504,650,41,objective(v),21,ink)
	var record=tr2("尚未挑戰","No attempts") if !rec.tries else tr2("跑過 %d 次     最佳 %d     ","%d runs     Best %d     ")%[rec.tries,rec.score]+(tr2("%.2f 秒","%.2f s")%rec.fastest if rec.fastest>0 else tr2("尚未達標","Not cleared"))
	txt(715,548,639,41,record if can else requirements(v),19,HINT if can else GOLD)
	btn(690,614,688,76,tr2("查看任務   〉","Mission briefing   ›") if can else tr2("完成前置任務後開放","Complete prerequisites"),select_stage if can else null,LIME if can else PANEL,25)
func tour_car():
	clear("tour_car")
	var area=C.tour[region]
	var car=C.cars[area.car]
	var mine=p.cars.has(area.car)
	world.garage(car,active_paint(area.car),true,saved_kit(area.car),saved_film(area.car))
	shade(Color("06122705"),Color("050b1aff"))
	status(tr2("巡迴獎勵車","Tour prize car")+"     "+l(area.place),4)
	block(875,119,508,545,Color("0c162af5"))
	txt(909,153,433,57,namecar(area.car),35,WHITE)
	txt(910,223,438,48,grade(car.tier)+"     "+rating(car.pi),25,Color(area.color),true)
	var spec=[tr2("短尾翼斜背跑車。加速靈敏，適合切換車道。","Fastback with a ducktail. Quick acceleration for lane changes."),tr2("高尾翼和車頂進氣口。抓地力和甩尾能力適合連續彎。","High wing and roof scoop. Extra grip and drift control for hairpins."),tr2("雙導流鰭的 GT 廠車。直線極速和氮氣輸出最強。","Twin-fin GT. The fastest of these three on boost.")][region]
	para(910,296,432,126,spec,23,HINT)
	para(910,430,432,82,tr2("已加入車庫","In your garage") if mine else tr2("完成「","Clear ")+l(missions[area.ids[3]].title)+tr2("」解鎖，無須抽卡。"," to unlock. No draw needed."),21,GOLD)
	btn(910,543,431,79,tr2("換上這台車","Drive this car") if mine else tr2("回巡迴地圖","Tour map"),equip_tour.bind(area.car) if mine else tour_map,LIME)
	if mine:
		btn(57,605,259,65,tr2("回巡迴地圖","Tour map"),tour_map)
		btn(334,605,308,65,tr2("查看錄音紀錄","Read transcript"),transcript)
	else:txt(62,581,708,73,tr2("拖曳可旋轉車身","Drag to rotate"),22,HINT)
func transcript():
	var area=C.tour[region]
	if !p.wins.has(area.ids[3]):return
	clear("archive")
	status(tr2("錄音紀錄","Tape archive")+"     "+l(area.place),4)
	txt(76,123,1280,70,tr2("第 %d 段錄音","Tape %d")%(region+1),47,Color(area.color),true)
	para(77,225,1240,140,l(area.intro),25,WHITE)
	block(78,389,1215,3,Color(area.color))
	para(77,428,1240,158,l(area.payoff),24,HINT)
	btn(78,599,361,73,tr2("回獎勵車","View prize"),tour_car,LIME)
	btn(462,599,361,73,tr2("巡迴地圖","Tour map"),tour_map)
func equip_tour(id):
	act({"op":"drive","id":id},tour_map)
func tour_brief(v):
	if !ctx.allowed.has(v.id):return
	m=v;mode="tour";region=int(m.district);focus_stage=m.id
	clear("tour_brief")
	var a=C.tour[region]
	var color=Color(a.color)
	status(l(a.place)+"     "+mode_title(m.goal),4)
	txt(62,108,819,74,l(m.title),39,WHITE)
	para(65,198,757,163,(l(a.intro)+" " if m.stage==0 else "")+l(m.story),23,HINT)
	block(62,381,765,4,color)
	txt(66,405,770,54,objective(m),24,LIME)
	var reward=namecar(m.prize) if m.prize else l(C.slots[m.slot])+"  "+C.tiers[2+region]
	txt(66,471,769,48,tr2("第一次過關送    ","First clear    ")+reward+tr2("     +%d 金幣","     +%d credits")%int(m.bonus) if !p.wins.has(m.id) else tr2("獎勵已領，可重跑刷新紀錄","First prize claimed. Replay for records."),22,GOLD)
	route_card(a,v,855,130,524,255)
	var expert=ceili(v.challenge.target*1.4) if v.goal=="zone" else mini(v.challenge.marks.size(),int(v.challenge.target)+1)
	para(858,414,515,132,tr2("過關拿一顆星。碰撞 2 次以內、達到 %d %s，各再多一顆。每顆新的星星送 3 份材料。","Clear it for one star. Keep to 2 hits for another, and reach %d %s for a third. Each new star gives 3 materials.")%[expert,tr2("公尺","m") if v.goal=="zone" else tr2("道門","gates")],20,HINT)
	btn(62,566,545,94,tr2("開 %s 出賽","Race the %s")%namecar(p.car),func():start_race(false),LIME,24)
	btn(626,566,402,94,tr2("免費借車","Free loaner")+"   "+rating(v.pi+50),func():start_race(true),PANEL,24,AQUA)
	btn(1049,566,326,94,tr2("回地圖","Back"),tour_map)
func tour_results(z):
	var prize=z.unlock!=""
	clear("prize" if prize else "results")
	var a=C.tour[int(m.district)]
	if prize:
		world.garage(C.cars[z.unlock],{},true)
		shade(Color("07112408"),Color("080e1bf8"))
	status(l(a.place)+"     "+l(m.title),4)
	var x=841 if prize else 75
	var w=529 if prize else 1290
	block(x,122,w,426,Color("09152bef"))
	txt(x+30,146,w-60,54,tr2("解鎖  ","Unlocked  ")+namecar(z.unlock) if prize else (tr2("挑戰完成","Cleared") if z.ok else tr2("目標沒達成","Try again")),31,LIME if z.ok else CORAL)
	txt(x+30,207,w-60,49,placing(z.place)+tr2("     %.2f 秒     +%d 金幣","     %.2f s     +%d credits")%[z.time,z.gold],26,WHITE,true)
	var score_line=tr2("甩尾距離","Drift distance") if m.goal=="zone" else tr2("通過門數","Gates cleared")
	txt(x+30,265,w-54,47,score_line+(tr2("   %d 公尺","   %d m")%z.score if m.goal=="zone" else "   %d / %d"%[z.score,m.challenge.marks.size()])+"    ·    +%d "%z.starGain+tr2("星","stars"),22,AQUA)
	stars_row(x+33,328,z.earned)
	var note=l(a.payoff) if prize else (objective(m)+"     "+tr2("碰撞 %d 次","Hits %d")%z.hits)
	if z.ok&&!prize&&z.first:note+=tr2("。第一次過關的配件已經放進車庫。"," · Part delivered.")
	para(x+30,360,w-60,157,note,21,HINT)
	if !prize&&z.fastest>0:txt(899,324,401,44,(tr2("新紀錄   ","New record   ") if z.record else tr2("最佳   ","Best   "))+tr2("%.3f 秒","%.3f s")%z.fastest,25,GOLD,true,2)
	btn(73,581,410,82,tr2("再跑一次","Retry"),func():start_race(use_loan))
	btn(500,581,408,82,tr2("巡迴地圖","Tour map"),tour_map)
	if prize:btn(925,581,446,82,tr2("換上新車","Equip prize car"),equip_tour.bind(z.unlock),LIME)
	elif z.ok:
		var next=tour_next()
		btn(925,581,446,82,tr2("下一關","Continue") if next else tr2("車庫","Garage"),tour_brief.bind(next) if next else garage,LIME)
	else:btn(925,581,446,82,tr2("任務提示","Briefing"),tour_brief.bind(m),LIME)


func attach_navigation():
	meta.radar=load("res://navigator.gd").new()
	meta.radar.english=lang==1
	ui.add_child(meta.radar)
	meta.radar.bind(world.course,packet.cfg)
	meta.radar.refresh(pos,player)
	if !packet.cfg.has("challenge"):return
	block(461,177,518,66,Color("071329dc"))
	meta.contract=txt(473,180,494,34,"",20,WHITE,false,1)
	meta.next_gate=txt(473,211,494,29,"",18,AQUA,false,1)

func update_navigation(k):
	meta.radar.refresh(pos,player)
	if !meta.has("contract")||k.size()<29:return
	var q=packet.cfg.challenge
	var n=int(k[26])
	var info=mode_title(q.goal)+"    %d / %d"%[int(k[25]),q.target]
	if q.place>0:info+="     "+tr2("跑進前 %d 名","Top %d")%q.place
	meta.contract.text=info
	var text=tr2("衝向終點","Finish the race")
	var c=AQUA
	if n<q.marks.size():
		var mark=q.marks[n]
		var dist=ceili(mark[0]-k[0])
		match q.goal:
			"gate":
				text=tr2("下一道門 %d 公尺     ","Next gate in %d m     ")%maxi(0,dist)+([tr2("靠左","left"),tr2("走中間","centre"),tr2("靠右","right")][int(signf(mark[1]))+1])
			"speed":
				text=tr2("測速點 %d 公尺     時速至少 %d","Speed trap in %d m     %d km/h or more")%[maxi(0,dist),q.speed]
				c=GOLD
			"zone":
				text=tr2("甩尾區還有 %d 公尺","Drift zone in %d m")%dist if dist>0 else tr2("現在甩！     剩 %d 公尺","Drift now     %d m left")%maxi(0,int(mark[1]-k[0]))
				c=Color("daacff")
	if k[28]>0:
		text=tr2("過了！","Clear!") if k[27]>0 else tr2("沒過到","Missed")
		c=LIME if k[27]>0 else CORAL
	meta.next_gate.text=text
	meta.next_gate.add_theme_color_override("font_color",c)


func tune(field):
	if preferences[field] is bool:preferences[field]=!preferences[field]
	else:preferences[field]=(preferences[field]+1)%3
	drive_config.set_value("touch",field,preferences[field])
	if drive_config.save(DRIVE_PREFS)!=OK:push_warning("Unable to save control settings")
	drive_settings()

func drive_settings():
	clear("drive_settings")
	status(tr2("觸控設定與試按","Touch controls"),-1)
	var rows=[
		["style",tr2("轉向方式","Steering"),tr2("浮動控制球|固定控制球|左右點按","Floating|Fixed|Tap arrows")],
		["response",tr2("靈敏度","Sensitivity"),tr2("穩定|標準|靈敏","Smooth|Normal|Quick")],
		["layout",tr2("按鈕大小","Button size"),tr2("小|中|大","Small|Medium|Large")],
		["mirrored",tr2("轉向用手","Steer with"),tr2("左手|右手","Left|Right")],
		["haptics",tr2("甩尾震動","Drift haptics"),tr2("關閉|開啟","Off|On")]]
	for i in rows.size():
		var k=rows[i][0]
		var x=56+268*i
		txt(x,114,251,42,rows[i][1],23,HINT,false,1)
		var enabled=i!=1||preferences.style!=2
		var choice=rows[i][2].split("|")[int(preferences[k])] if enabled else "—"
		btn(x,166,250,79,choice,tune.bind(k) if enabled else null,PANEL,25,AQUA)
	var lines=tr2("在轉向區按下再左右滑動。|從控制球中心往左右滑動。|按住左箭頭或右箭頭轉向。","Touch down and slide sideways.|Slide from the centre of the stick.|Hold either steering arrow.").split("|")
	txt(72,286,1296,53,lines[preferences.style]+tr2("轉向時按住煞車，出彎滑到氮氣。"," Hold brake to drift, slide to nitro on exit."),25,WHITE,false,1)
	txt(419,420,602,47,tr2("在這裡試按，不會消耗氮氣","Try the controls here"),22,GOLD,false,1)
	btn(554,532,332,84,tr2("完成","Done"),settings,LIME,27)
	pad=load("res://touch_drive.gd").new()
	pad.english=lang==1
	ui.add_child(pad)
	pad.arrange(preferences,ui.position/ui.scale)
	pad.hint=false


func school():
	in_sprint=false
	clear("school");status(tr2("彎道特訓","Corner school"),-1)
	m=missions.play5
	room_code=""
	txt(74,109,1294,52,l(C.places[track])+"     "+rating(600),34,LIME)
	btn(968,105,176,61,tr2("上一條","Previous"),func():track=posmod(track-1,track_count());school())
	btn(1160,105,178,61,tr2("下一條","Next"),func():track=(track+1)%track_count();school())
	for i in 2:
		var x=74+i*649
		block(x,202,618,376,Color("0d192eda"))
		block(x,202,618,4,AQUA if !i else GOLD)
		txt(x+28,223,558,65,tr2("甩尾接氮氣","Drift boost") if !i else tr2("彎心走線","Apex line"),34,WHITE)
		var desc=tr2("轉向時按住煞車，甩尾至少 24 公尺。過了彎心，照提示滑到氮氣，別碰牆。","Hold brake while turning, drift for 24 m, then slide to nitro when prompted. Avoid the walls.") if !i else tr2("在彎道中段靠內線，以至少 137 km/h 通過彎心，保持路線直到出彎，別碰牆。","Keep to the inside through the apex at 137 km/h or more. Exit without touching the wall.")
		para(x+28,296,554,104,desc,24)
		txt(x+28,402,554,44,tr2("本機最佳   %d 彎","Personal best    %d corners")%drive_config.get_value("best","%d_%d"%[track,i+1],0),22,HINT)
		btn(x+28,472,557,78,tr2("開始特訓","Start drill"),begin_drill.bind(i+1),LIME if !i else GOLD,26)
	txt(77,596,1268,50,tr2("每個彎各計一次。特訓紀錄只存在這台裝置，名次與獎勵沿用同級追逐規則。","One point per clean corner. Records stay on this device. Spec race rewards still apply."),21,HINT)
	btn(74,675,287,73,tr2("返回","Back"),arcade_menu if grid_preview else races)
	btn(382,675,323,73,tr2("觸控設定與試按","Touch controls"),drive_settings)

func begin_drill(which):
	training=which
	start_race(false)


func music_room():
	clear("soundtrack")
	status(tr2("配樂試聽與音量","Soundtrack"),-1)
	var uses=[tr2("選車與改裝","Garage"),tr2("山道與海崖","Mountain passes"),tr2("港區與市街","Port & city"),tr2("軒割與黑峰島","Xuan & Black Apex")]
	for i in 4:
		var x=76+i%2*651
		var y=128+floori(i/2.)*137
		var active=i==loop.selected
		btn(x,y,620,116,"",preview_music.bind(i),Color("143340") if active else PANEL)
		block(x,y,5,116,LIME if active else Color("385066"))
		txt(x+27,y+14,561,48,num(i+1)+"    "+l(loop.NAMES[i]),32,LIME if active else WHITE,true)
		txt(x+27,y+63,376,40,uses[i],22,HINT)
		if active:txt(x+399,y+63,190,40,tr2("播放中","Playing") if audio_on&&loop.level>0 else tr2("靜音","Muted"),21,AQUA,false,2)
	txt(76,411,1300,60,tr2("配樂音量","Music volume")+"      "+tr2("比賽時自動降低音量，保留引擎與輪胎聲。","Music dips for the engine and tires."),24,WHITE)
	for i in 5:
		btn(76+i*255,492,235,71,str(25*i)+"%" if i else tr2("關閉","Off"),set_music_level.bind(i),LIME if i==loop.level else PANEL,25)
	btn(76,623,290,76,tr2("回設定","Settings"),settings,LIME)
	txt(390,632,936,55,tr2("點一下曲名就能試聽。","Tap a track to listen.") if audio_on else tr2("遊戲已靜音，請先在設定開啟音效與音樂。","Audio muted. Enable audio in Settings."),22,HINT)

func preview_music(id):
	loop.play_cue(id,false,true)
	music_room()

func set_music_level(level):
	loop.set_level(level)
	drive_config.set_value("audio","music",loop.level)
	if drive_config.save(DRIVE_PREFS)!=OK:push_warning("Unable to save music volume")
	music_room()

# Signature builds are separate from stat-bearing equipment and applied per vehicle.
var kit_car=""
var kit_values=[]
var kit_angle=-.76
var film_id=0
var contract_index=0

func factory_kit(id):
	return C.cars[id].get("kit",[0,0,0,0,0]).duplicate()

func saved_film(id):return int(p.get("films",{}).get(id,0))

func saved_kit(id):
	return p.get("bodykits",{}).get(id,factory_kit(id)).duplicate()

func begin_kit(id):
	if !p.cars.has(id)||!ctx.has("series"):return
	kit_car=id
	kit_values=saved_kit(id)
	film_id=saved_film(id)
	kit_angle=-.73
	kit_page()

func edit_slot(i,delta):
	kit_angle=world.garage_angle
	if i==5:
		film_id=posmod(film_id+delta,6)
		kit_angle=-.71
		kit_page()
		return
	if i==2:kit_angle=-.33
	elif i==1||i==3:kit_angle=-.99
	elif i==4:kit_angle=2.64
	kit_values[i]=posmod(int(kit_values[i])+delta,int(C.league.slots[i]))
	kit_page()

func exit_kit():
	current_car=p.cars.find(kit_car)
	car_page()

func save_kit():
	if busy:return
	act({"op":"bodykit","id":kit_car,"kit":kit_values.duplicate(),"film":film_id},func():
		exit_kit()
		toast(tr2("已儲存這台車的外觀。","Build saved to this car.")))

func kit_page():
	clear("bodykit")
	var fitting=C.cars[kit_car].duplicate()
	world.garage(fitting,active_paint(kit_car),true,kit_values,film_id)
	world.garage_angle=kit_angle
	shade(Color("040b1514"),Color("060d19ce"))
	status(tr2("外觀改裝","Body workshop"),-1)
	txt(61,114,712,45,tr2("車庫第 %d 台","Car %d in your garage")%(p.cars.find(kit_car)+1),26,LIME,true)
	txt(58,141,759,86,namecar(kit_car),44,WHITE)
	txt(61,581,705,46,tr2("拖曳旋轉車身。外觀改裝不影響性能。","Drag to rotate. Cosmetic parts preserve performance."),21,HINT)
	btn(60,649,357,78,tr2("取消","Cancel"),exit_kit)
	btn(437,649,357,78,tr2("還原原廠","Factory"),func():kit_values=factory_kit(kit_car);film_id=0;kit_page(),PANEL,24,AQUA)
	block(821,106,566,652,Color("081221f5"))
	block(821,106,566,5,AQUA)
	var names=tr2("車漆|輪圈|尾翼|下空力套件|賽車拉線|車身彩繪","Paint|Wheels|Wing|Aero|Graphics|Wrap").split("|")
	var choices=[
		"|".join(paint_names()),
		tr2("原廠|鍛造五爪|白金雙肋|燻黑渦扇","Factory|Bronze 5|Twin 8|Turbofan"),
		tr2("原廠|低尾鴨翼|單層競技翼|雙層高尾翼","Factory|Ducktail|Club wing|Double GT"),
		tr2("原廠|側裙與前鏟|尾擴散器與風刀","Factory|Street lip|Diffuser kit"),
		tr2("原廠|單線|雙線|側肩拉線","Factory|Single|Twin|Shoulders"),
		l(C.cars[kit_car].livery.name)+tr2("|墨潮|閃電|花枝|銀鱗|純色","|Breaker|Voltage|Plum bloom|Silver scale|Solid")]
	for i in 6:
		var y=118+i*86
		var v=int(kit_values[i]) if i<5 else film_id
		btn(843,y,86,82,"‹",edit_slot.bind(i,-1),PANEL,39)
		btn(1279,y,86,82,"›",edit_slot.bind(i,1),PANEL,39)
		txt(938,y,333,32,names[i]+"    "+str(v+1)+" / "+str(int(C.league.slots[i]) if i<5 else 6),19,HINT,false,1)
		txt(938,y+30,333,46,choices[i].split("|")[v],26,WHITE,false,1)
		if i==0:block(965,y+78,276,5,Color(C.league.palette[v] if v else C.cars[kit_car].color))
	btn(847,642,512,86,tr2("儲存外觀","Save build"),save_kit,LIME,28)

func select_contract(i):
	contract_index=i
	contracts()

func enter_contract(stage):
	if busy:return
	var entry=C.league.classes[contract_index]
	var id=entry.ids[stage]
	if !ctx.allowed.has(id):return
	in_sprint=false;room_code="";track=int(entry.ch)
	m=missions[id]
	start_race(false)

func contracts():
	if !ctx.has("series"):races();return
	in_sprint=false
	clear("contracts")
	var a=C.league.classes[contract_index]
	var car=C.cars[a.car]
	var driver=C.npc[a.person]
	var heat=p.wins.get(a.ids[0],0)>0
	var won=p.cars.has(a.car)
	world.garage(car,{},true)
	world.garage_angle=-.59
	shade(Color("030d170a"),Color("060d19eb"))
	status(tr2("車手挑戰賽","Rival keys"),2)
	for i in 3:
		var entry=C.league.classes[i]
		var driver_name=l(C.npc[entry.person].name)
		btn(56+265*i,116,248,70,driver_name,select_contract.bind(i),LIME if contract_index==i else PANEL,23)
	txt(58,195,753,51,"#%02d     "%int(driver.number)+l(driver.name),28,AQUA,true)
	txt(55,235,791,75,car.name,46,WHITE)
	txt(60,615,747,64,tr2("已收藏這台限定車","Signature car collected") if won else tr2("六台車性能都是 600。決賽第一次跑贏，車就是你的。","All six cars are rated 600. Win the final and this one is yours."),25,GOLD)
	block(855,114,529,572,Color("071425f2"))
	block(855,114,529,4,GOLD)
	txt(880,130,485,51,l(a.place),27)
	route_card(a,missions[a.ids[1]],879,189,480,155)
	para(883,355,472,115,l(a.final if heat else a.qualifier),22,HINT)
	btn(877,475,484,79,tr2("資格賽     跑進前三名","Qualifier     Top 3")+("    ✓" if heat else ""),enter_contract.bind(0),PANEL if heat else LIME,24)
	var label=tr2("決賽     拿第一","Final     Win it") if heat else tr2("決賽     先過資格賽","Final     Qualify first")
	btn(877,571,484,82,label+("    ✓" if won else ""),enter_contract.bind(1) if heat else null,GOLD if heat else PANEL,24)

func contract_result():
	var r=ctx.out
	var a=C.league.classes[int(m.ch)-12]
	contract_index=int(m.ch)-12
	clear("trophy")
	world.garage(C.cars[a.car],{},true)
	world.garage_angle=-.62
	shade(Color("02091314"),Color("030a16eb"))
	status(l(m.title),2)
	block(839,141,531,516,Color("081426f2"))
	block(839,141,531,5,LIME if r.ok else CORAL)
	txt(862,158,482,93,placing(r.place)+tr2("     %.3f 秒","     %.3f s")%r.time,53,LIME if r.ok else WHITE,true)
	txt(864,257,480,59,C.cars[a.car].name,29,WHITE)
	var earned=r.get("unlock","")==a.car
	var message=tr2("換一條進彎的線，再跑一次。","Try a different entry line.") if !r.ok else tr2("資格賽過了，決賽在等你。","Qualified. The final is waiting.") if m.stage==0 else tr2("限定車開回車庫了！","The car is yours!") if earned else tr2("又贏一次。這台車你早就有了。","Won again. You already own this one.")
	para(864,324,474,87,message,24,GOLD)
	txt(864,413,474,46,tr2("+%d 金幣     甩尾 %d 公尺","+%d credits     Drift %d m")%[r.gold,r.drift],25,AQUA,true)
	if earned:
		btn(865,490,479,72,tr2("開上這台車","Drive this car"),func():act({"op":"drive","id":a.car},garage),LIME)
	elif r.ok&&m.stage==0:
		btn(865,490,479,72,tr2("進決賽","Enter final"),enter_contract.bind(1),LIME)
	else:btn(865,490,479,72,tr2("再跑一次","Retry"),enter_contract.bind(int(m.stage)),LIME)
	btn(865,572,479,65,tr2("查看其他車手","Other rivals"),contracts)

# Dedicated probe only. Input synthesis stops at the control surface, never writes physics.
func lab_driver(_dt):
	var row=snap.cars[player]
	var d=float(row[0])
	var v=float(row[2])
	var x=float(row[1])
	var side=float(row[3])
	var curve=world.ride.route.curve(d+v*.16)
	var pulse_turn=clampf(curve*v*v*.021,-.79,.79)
	var line=clampf(curve*104.,-1.4,1.4)
	var steer=clampf(pulse_turn+(line-x)*.23-side*.066,-1.,1.)
	var sweep=absf(curve)>.004&&v>25.&&absf(x)<4.7
	if sweep&&steer*curve>0.:steer=signf(curve)*maxf(.45,absf(steer))
	var boost=(!sweep&&v>1.&&absf(curve)<.0039&&row[5]>5.&&d<32.)||(!sweep&&row[24]>.17)||row[21]>0.
	if !pad.fingers.has(41):pad.contact(41,pad.stick,true)
	pad.contact(41,pad.stick+Vector2(steer*86.,0.),true,true)
	var button=pad.brake if sweep else pad.nitro
	if sweep||boost:
		pad.contact(42,button,true,pad.fingers.has(42))
	elif pad.fingers.has(42):pad.contact(42,button,false)
