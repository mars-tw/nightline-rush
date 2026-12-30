extends Node
# 遊戲主程式：存檔往返、3D 場景、聲音、比賽畫面與暫停。選單頁面在 menu.gd、yard.gd、tour.gd，版面工具在 kit.gd。
const FAST=preload("res://art/Speed.ttf")
const WHITE=Color("f6f8ff")
const HINT=Color("b7c5df")
const INK=Color("080d19")
const PANEL=Color("141e32f5")
const LIME=Color("d5fa43")
const CORAL=Color("ff6846")
const GOLD=Color("ffcd6b")
const AQUA=Color("75ecfa")
const RANKS=[Color("c3d3e4"),Color("7aceff"),Color("b69aff"),GOLD,CORAL,LIME]
const DRIVE_PREFS="user://drive.cfg"
const REQUEST="user://nightline_req.json"
const POLICY="https://example.invalid/privacy"
# 看 3D 車子的頁面。其他頁面用車庫照片當背景。
# 每種車身的引擎高低：大車低沉，原型車尖
const VOICES={"muscle":.88,"box":.92,"saloon":.93,"longnose":.94,"estate":.95,"hatch":1.05,"wedge":1.04,"mid":1.08,"barchetta":1.1,"bridge":1.1,"prototype":1.15,"crown":1.15}
const STAGE=["home","garage","paint","wrap_preview","tour_car","prize","bodykit","contracts","trophy","chapter","chapter_end","atlas","bp_studio","bp_film","ss_select","duel34","events35","studio35"]
var UI:Font
var PORT:Texture2D
var SKY:Texture2D
var ZERO:Texture2D
var C:Dictionary
var p={}
var ctx={}
var missions={}
var kit=preload("res://kit.gd").new()
var menu=preload("res://menu.gd").new()
var yard=preload("res://yard.gd").new()
var roster=preload("res://car_roster.gd").new()
var tour=preload("res://tour.gd").new()
var black=preload("res://black21.gd").new()
var book=preload("res://driver_book.gd").new()
var events=preload("res://events35.gd").new()
var photos=preload("res://photos35.gd").new()
var duels=preload("res://duels34.gd").new()
var atlas=preload("res://body_atlas.gd").new()
var loop=preload("res://soundtrack.gd").new()
var meter=preload("res://frame_probe.gd").new()
var world
var vp:SubViewport
var ui=Control.new()
var backdrop=TextureRect.new()
var scene_view:TextureRect
var mirror_view:TextureRect
var mirror_vp:SubViewport
# 首頁太吃力時改成省電畫質：關掉倒影，車子算小一點。每次開遊戲重新判斷。
var home_lite=false
# 比賽畫質：0 全開，1 倒影畫粗一點，2 關倒影，3 再關反鋸齒，4 解析度降到 600。當場降，只降不升，下次開遊戲重新判斷
var race_tier=0
const RACE_LAST=4
var race_slow=0
var road_vp:SubViewport
# 沒有 Metal 或 Vulkan 的裝置改用相容繪圖。寬螢幕會再縮一點，手機上實際約 540 以上。
var compat_height=600.
# 跑不動就一段一段降：先關反鋸齒，再把 600 降到 480、360。到 360 就停，寬螢幕手機實際約 326，仍高過以前的 288。只降不升，下次開遊戲重新判斷。
const COMPAT_SCALE=[1.,1.,.8,.6]
var compat_tier=0
var compat_wait=1.
var compat_gaps=[]
var race_time=0.
var race_frames=0
var home_time=0.
var home_frames=[]
var screen_fx
var studio_finish:ShaderMaterial
var is_compatibility=false
var scene_ready=false
var audio_ready=false
const Words=preload("res://world_locale.gd")
var lang=0
var current="boot"
var site=POLICY.trim_suffix("/privacy")
var native_enabled=false
var device_ads=false
var busy=false
var next_call:Callable
var reply={}
var outbox=[]
var unsaved={}
var inbox_elapsed=0.
var load_cycle=0
# 連點兩下：換頁後半秒內，同一個位置的第二下不算。按別的位置照常，馬上有反應。
var tap_guard=500
var tap_from=0
var tap_spot=Vector2(-999.,-999.)
var tap_box=Rect2()
var tap_drawn=0
# 防連點用自己的時鐘。手機卡住時真實時間照走，卡完第二下才送到，用真實時間算就擋不住。
# 換頁後要等新的一頁畫出來才開始走，每格最多算 0.1 秒。
var tap_ticks=0
var tap_last=0
var tap_fresh=false
var tap_limit=0
var tap_clock=func():return tap_ticks
func run_taps():
	var now=Time.get_ticks_msec()
	if tap_fresh:tap_fresh=false
	else:tap_ticks+=mini(now-tap_last,100)
	tap_last=now
var tap_seen=Callable()
const TAP_NEAR=56.
var msg_serial=0
var preferences={"style":0,"response":1,"mirrored":false,"layout":1,"haptics":true,"corner_assist":true}
var drive_config=ConfigFile.new()
var audio_on=true
var music_vol=0.75
var sfx_vol=1.0
var engine_vol=1.0
# 比賽
var m={}
var mode="main"
var track=0
var use_loan=false
var packet={}
var snap={}
var pos=[]
var player=0
var mask=0
var last_mask=-1
var elapsed=0.
var packet_age=0.
var countdown=0.
var hold_until=0
var first_race_frame=false
var replaying=false
var highlight=preload("res://highlight30.gd").new()
var paused=false
var sheet:Control
var training=0
var drill
var clean_run=preload("res://steady_run.gd").new()
var coach=-1
var coach_time=0.
var pad
var meta={}
var sound=preload("res://night_audio.gd").new()
# 廣告
var prior_tickets=0
var ad_poll=0
var ad_loading=false
var ad_attempt=0
var erase={}

func tr2(zh,en):
	return Words.text(zh,en,lang==1)
func l(arr):return Words.pair(arr,lang==1)
func num(x):return str(int(x)).pad_zeros(2)
# 給人看的說法都集中在這裡。存檔、規則和素材用的代號照舊，但是不直接印到畫面上。
const ORIGIN={
	"standard":["街道跑車","Street car"],"rookie":["新手限定車","Rookie exclusive"],"story":["生涯獎勵車","Career reward"],
	"rival":["黑峰車手的車","Black Apex car"],"apex":["軒割的座車","Xuan’s car"],"weekly":["每週限定車","Weekly special"],
	"season":["賽季獎勵車","Season reward"],"tour":["巡迴獎勵車","Tour prize"],"signature":["挑戰賽獎勵車","Rival prize"],
	"legend":["車手列傳獎勵車","Driver story prize"],"black21":["黑峰密令限定車","Black Apex build"]}
func grade(tier):return tr2("%s 級","Class %s")%C.tiers[int(tier)]
func rating(pi):return tr2("性能 %d","Rating %d")%int(pi)
func comma(n):
	var s=str(int(n));var out=""
	while s.length()>3:
		out=","+s.right(3)+out;s=s.left(-3)
	return s+out
func credits(n):return tr2("金幣 ","Credits ")+comma(n)
func placing(n):return ["1st","2nd","3rd","4th","5th","6th"][clampi(int(n)-1,0,5)] if lang==1 else tr2("第 %d 名","Rank %d")%int(n)
func paint_names():return tr2("原廠色|熔岩橘|海水綠|鈷藍|珍珠白|琥珀金|極光紫|曜石黑|櫻桃紅|螢光綠","Factory|Ember|Lagoon|Cobalt|Pearl|Amber|Ultraviolet|Obsidian|Cherry|Lime").split("|")
func namecar(id):
	var s=C.cars[id].name
	return tr2(s,s.replace("赤焰 ","Blaze ").replace("夜鷹 ","Night ").replace("雪狼 ","Wolf "))
func goal(id,mission={}):
	var drift_need=int(mission.get("driftGoal",100)) if mission is Dictionary else 100
	var clean_max=int(mission.get("cleanMax",2)) if mission is Dictionary else 2
	var clean_zh=tr2("碰撞最多兩次","No more than 2 hits") if clean_max==2 else tr2("碰撞最多 %d 次","No more than %d hits")%clean_max
	return {"finish":tr2("跑完全程","Finish the race"),"win":tr2("拿第一名","Finish first"),"drift":tr2("甩尾 %d 公尺","Drift %d m")%drift_need,"clean":clean_zh,"podium":tr2("跑進前三名","Finish top three"),"boost":tr2("噴一次氮氣","Use nitro once"),"choice":tr2("做決定","Make a choice"),
		"gate":tr2("車道門","Lane gates"),"zone":tr2("彎道甩尾","Drift zones"),"speed":tr2("測速門","Speed traps")}[id]
func mode_title(id):return goal(id)
func objective(v):
	var ch=v.challenge
	var desc=""
	match v.goal:
		"gate":desc=tr2("通過 %d 道發光門","Clear %d gates")%ch.target
		"zone":desc=tr2("紫色區段甩尾 %d 公尺","Drift %d m in violet zones")%ch.target
		"speed":desc=tr2("以 %d km/h 通過 %d 道測速門","Hit %d km/h at %d traps")%[ch.speed,ch.target]
	if ch.place>0:desc+=tr2("，而且跑進前 %d 名"," + top %d")%ch.place
	return desc

func _notification(what):
	if what==NOTIFICATION_APPLICATION_PAUSED&&is_instance_valid(loop):
		loop.app_pause(true)
	if what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN]&&is_instance_valid(loop):
		loop.app_pause(false)
		loop.resume_playback()
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		if erase.has("held"):erase.held=0.
		if is_instance_valid(pad):pad.reset()
		mask=0;last_mask=-1
		# 接電話、切到別的 App，回來時停在暫停畫面，按了才繼續。
		if current=="race"&&!first_race_frame&&!replaying:pause_race()
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:go_back()
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		loop.stop();quiet()
		await get_tree().create_timer(.10).timeout
		get_tree().quit()
# Android 的返回鍵：一次退一層。比賽中是暫停。
func go_back():
	if photos.saving:return
	if is_instance_valid(photos.panel):photos.close();return
	match current:
		"studio35":yard.kit_page()
		"events35":menu.world_lobby()
		"highlight":highlight.finish(self)
		"race":
			if paused:resume_race()
			else:pause_race()
		"loading","saving","ad_loading","boot":return
		"wait":stop_race()
		"home":confirm(tr2("要離開遊戲嗎？進度已經存好了。","Quit the game? Your progress is saved."),func():get_tree().quit(),home)
		_:
			if busy:return
			for b in ui.find_children("*","Button",true,false):
				if b.get_meta("look","")=="quiet"&&b.is_visible_in_tree():b.pressed.emit();return
			home()

func _ready():
	native_enabled=OS.get_name() in ["iOS","Android"]||OS.has_feature("web")||OS.get_cmdline_user_args().has("--native-bridge")
	get_tree().auto_accept_quit=false
	is_compatibility=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	if OS.get_name() in ["iOS","Android"]:
		# The UI and 3D buffers are independent of the Retina framebuffer.
		get_window().content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
		# 相容繪圖把小圖放大時不會柔化，會變成一格一格，所以介面直接用螢幕的解析度畫
		if is_compatibility:get_window().content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		get_window().msaa_3d=Viewport.MSAA_DISABLED
	for part in [kit,menu,yard,roster,tour,book,duels,events,photos]:part.init(self)
	black.g=self
	var cl=CanvasLayer.new()
	cl.layer=-15
	add_child(cl)
	cl.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mirror_view=TextureRect.new()
	mirror_view.visible=false
	mirror_view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mirror_view.stretch_mode=TextureRect.STRETCH_SCALE
	cl.add_child(mirror_view)
	mirror_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene_view=TextureRect.new()
	scene_view.visible=false
	scene_view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	scene_view.stretch_mode=TextureRect.STRETCH_SCALE
	cl.add_child(scene_view)
	scene_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl=CanvasLayer.new()
	add_child(cl)
	cl.add_child(ui)
	ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(reflow)
	for part in [loop,sound]:add_child(part)
	lang=Words.startup()
	var had_cfg=drive_config.load(DRIVE_PREFS)==OK
	if had_cfg:
		for option in preferences:
			var saved=drive_config.get_value("touch",option,preferences[option])
			if typeof(saved)==typeof(preferences[option]):
				preferences[option]=saved if saved is bool else clampi(saved,0,2)
	if !drive_config.get_value("audio","v26_migrated",false):
		var old_music=drive_config.get_value("audio","music",3)
		if (old_music is int&&old_music==0)||(old_music is float&&old_music<=0.001):
			music_vol=0.0
		else:
			var old_v=loop.LEVELS[clampi(int(old_music),0,4)] if old_music is int else clampf(float(old_music),0.,1.)
			music_vol=maxf(0.75,old_v)
		sfx_vol=clampf(float(drive_config.get_value("audio","sfx_vol",1.0)),0.,1.)
		engine_vol=clampf(float(drive_config.get_value("audio","engine_vol",1.0)),0.,1.)
		drive_config.set_value("audio","v26_migrated",true)
		drive_config.set_value("audio","music_vol",music_vol)
		drive_config.set_value("audio","sfx_vol",sfx_vol)
		drive_config.set_value("audio","engine_vol",engine_vol)
		drive_config.set_value("audio","music",0 if music_vol<=0.001 else clampi(roundi(music_vol*4.),1,4))
		if had_cfg:drive_config.save(DRIVE_PREFS)
	else:
		music_vol=clampf(float(drive_config.get_value("audio","music_vol",0.75)),0.,1.)
		sfx_vol=clampf(float(drive_config.get_value("audio","sfx_vol",1.0)),0.,1.)
		engine_vol=clampf(float(drive_config.get_value("audio","engine_vol",1.0)),0.,1.)
	loop.set_volume(music_vol)
	sound.set_volumes(sfx_vol,engine_vol)
	roster.sort_mode=clampi(int(drive_config.get_value("garage","sort",0)),0,roster.SORTS.size()-1)
	yard.scrap_tier=clampi(int(drive_config.get_value("garage","scrap_tier",0)),0,2)
	audio_on=drive_config.get_value("audio","on",true)!=false
	AudioServer.set_bus_mute(0,!audio_on)
	reflow()
	# 先畫一張便宜的標題，再載入字型、場景和聲音。
	txt(0,kit.size.y*.5-52,kit.size.x,60,"NIGHTLINE RUSH",46,LIME,true,1)
	await drawn_frame()
	UI=load("res://art/Noto.otf")
	# 斜體數字字型沒有中文字，缺的字用內文字型補，數字和中文才能寫在同一行。
	var speed:Font=FAST
	speed.fallbacks=[UI]
	C=JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
	for item in C.missions:missions[item.id]=item
	loading()
	await drawn_frame()
	ensure_world()
	await drawn_frame()
	setup_audio()
	scene_ready=true
	start_post()
	if native_enabled:native({"op":"config"})
	else:
		clear("boot")
		kit.say(kit.column(Rect2(40,40,kit.size.x-80,kit.size.y-80)),tr2("這份程式要在手機上執行。電腦上請用測試外殼啟動。","This build runs on a phone. Use the test shell on a computer."))
func drawn_frame():
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
func loading(words=""):
	clear("loading")
	txt(0,kit.size.y*.5-58,kit.size.x,50,"NIGHTLINE RUSH",40,LIME,true,1)
	txt(20,kit.size.y*.5+4,kit.size.x-40,32,words if words else tr2("正在打開車庫…","Opening your garage…"),16,AQUA,false,1)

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
func show_world(enabled):
	scene_view.visible=enabled
	if enabled:
		ensure_world()
		fit_camera()
	if world:
		world.visible=enabled
		vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
		if !enabled&&!(current=="results"&&highlight.ready(self)):world.clear()
	if mirror_vp:mirror_vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if road_vp:road_vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
	mirror_view.visible=false
func fit_camera(page=current):
	if !vp:return
	if page=="highlight"||page=="results"&&highlight.ready(self):page="race"
	var area=get_viewport().get_visible_rect().size
	var ratio=clampf(area.x/maxf(area.y,1.),1.20,2.55)
	var plain=compat_height*COMPAT_SCALE[compat_tier]
	var height=plain if is_compatibility else ((600. if race_tier>3 else 720.) if native_enabled else 900.)
	if page in ["home","wrap_preview","paint"]:height=plain if is_compatibility else (720. if home_lite else 864.)
	elif page!="race":ratio=16./9.
	# Preserve subpixel garage shadows across the transparent composite.
	# Leave the racing resolution and device antialiasing budget unchanged.
	var inspect_car=page!="race"&&!is_compatibility
	vp.use_hdr_2d=inspect_car
	# 車身邊緣和細線要反鋸齒才不會斷成虛線。跟不上的手機自動關掉。
	var lite=home_lite if page=="home" else race_tier>2
	if is_compatibility:vp.msaa_3d=Viewport.MSAA_2X if compat_tier==0 else Viewport.MSAA_DISABLED
	else:vp.msaa_3d=Viewport.MSAA_DISABLED if native_enabled&&lite else (Viewport.MSAA_2X if page=="race" else Viewport.MSAA_4X)   # 比賽時車在動，兩倍就夠，首頁近看用四倍
	if inspect_car:scene_view.material=studio_finish
	elif scene_view.material==studio_finish:scene_view.material=null
	var budget=height*height*16./9.
	var actual=minf(height,sqrt(budget/ratio))
	vp.size=Vector2i(roundi(ratio*actual),roundi(actual))
	road_vp_size()
	scene_view.stretch_mode=TextureRect.STRETCH_SCALE if page in ["race","home","wrap_preview","paint"] else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
# 首頁濕地板的倒影：倒過來的車另外算一張小圖，墊在車子底下。
func reflect(line,ground):
	home_time=0.;home_frames=[]
	if is_compatibility||home_lite:return
	if !mirror_vp:
		mirror_vp=SubViewport.new()
		mirror_vp.transparent_bg=true
		mirror_vp.world_3d=vp.find_world_3d()
		var eye=Camera3D.new()
		eye.name="Eye"
		mirror_vp.add_child(eye)
		add_child(mirror_vp)
		eye.current=true
		var wet=ShaderMaterial.new()
		wet.shader=preload("res://art/ui/wet.gdshader")
		wet.set_shader_parameter("ground",PORT)
		mirror_view.material=wet
		mirror_view.texture=mirror_vp.get_texture()
	mirror_vp.use_hdr_2d=vp.use_hdr_2d
	mirror_vp.size=vp.size/2
	mirror_vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	mirror_view.material.set_shader_parameter("line",line)
	mirror_view.material.set_shader_parameter("crop",ground)
	world.mirror(mirror_vp.get_node("Eye"))
	mirror_view.visible=true
# 進首頁先等一秒讓畫面穩定，再看三秒。平均不到 50 格，或每二十格就有一格超過 1/30 秒，就降級。
func watch_home(dt):
	if home_lite||is_compatibility||OS.has_feature("web"):return
	home_time+=dt
	if home_time<1.||dt>.25:return
	home_frames.append(dt)
	if home_time<4.||home_frames.size()<30:return
	var total=0.
	for x in home_frames:total+=x
	var sorted=home_frames.duplicate();sorted.sort()
	var slow=total/home_frames.size()>1./50.||sorted[int(sorted.size()*.95)]>1./30.
	home_time=1.;home_frames=[]
	if slow:lighten()
# 比賽開跑三秒後看五秒。平均不到 50 格，下一場開始就關掉反鋸齒，正在跑的這場不動，免得頓一下。
# 首頁那台車的模型和彩繪一直留著。以前離開首頁就丟掉，回來再解一次貼圖，每次卡一格約 90 毫秒。
# 第一次還沒有，就趁比賽結算時在背景先載好。
var pantry={}
var fetching=[]
func home_needs():
	var car=str(p.car);var list=["res://art/garage.png","res://motors/platform/Showroom/hardware.glb","res://motors/platform/Showroom/%s.glb"%car,"res://motors/platform/Parts/%s.glb"%car]
	var film=saved_film(car)
	if film!=5:list.append("res://art/lacquer/panel%d.png"%(4 if film else int(C.cars[car].livery.panel)))
	return list
func stock(wait=false):
	if p.is_empty():return
	var needs=home_needs()
	for path in pantry.keys():if !needs.has(path):pantry.erase(path)
	for path in needs:
		if pantry.has(path)||fetching.has(path)||!ResourceLoader.exists(path):continue
		if wait:pantry[path]=load(path)
		elif ResourceLoader.load_threaded_request(path)==OK:fetching.append(path)
	if wait:return
	for file in ResourceLoader.list_directory("res://art/ui"):
		var path="res://art/ui/"+file
		if file.ends_with(".png")&&!kit.shelf.has(file.get_basename())&&!fetching.has(path)&&ResourceLoader.load_threaded_request(path)==OK:fetching.append(path)
# 比賽和首頁的畫布大小、色彩格式、反鋸齒都不同，切換時要重配一大塊顯示記憶體，回首頁就會卡一格。
# 趁玩家在看成績，先在背後換好、畫一次。看不到，也不影響成績頁。
func warm_home():
	if current!="results"||is_compatibility||p.is_empty():return
	if highlight.ready(self):return
	while look_left.size():
		await show_swatch(look_left.pop_front())
		if current!="results":return
	ensure_world()
	fit_camera("home")
	var low=kit.bottom()-(132. if kit.roomy else 112.)
	var stood=menu.stand_car(kit.left()+kit.RAIL,low)
	world.visible=true
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	if home_lite:return
	reflect(stood[0],Vector4(0.,0.,1.,1.))
	mirror_view.visible=false
	mirror_vp.render_target_update_mode=SubViewport.UPDATE_ONCE
func unpack_stock():
	for path in fetching.duplicate():
		var state=ResourceLoader.load_threaded_get_status(path)
		if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		fetching.erase(path)
		if state!=ResourceLoader.THREAD_LOAD_LOADED:continue
		if path.begins_with(kit.ART):kit.shelf[path.get_file().get_basename()]=ResourceLoader.load_threaded_get(path)
		else:pantry[path]=ResourceLoader.load_threaded_get(path)
	if fetching.is_empty():warm_home()
func watch_race(dt):
	if race_tier>=RACE_LAST||is_compatibility||OS.has_feature("web"):return
	race_time+=dt
	if race_time<2.:return
	race_frames+=1
	if dt>1./40.:race_slow+=1
	var span=race_time-2.
	if span<3.:return
	var pace=race_frames/span
	# 平均不到 50 格，或每十格就有一格慢到 40 格以下，就降一段；不到 38 格一次降兩段
	if pace<50.||race_slow>race_frames*.1:
		race_tier=mini(race_tier+(2 if pace<38. else 1),RACE_LAST)
		if world.ride:world.ride.low_fx=race_tier>1
		print("NL_RACE_TIER ",race_tier," ",roundi(pace))
		if race_tier==1:road_vp_size()
		else:dry_road()
		if race_tier>2:fit_camera()
	race_time=0.;race_frames=0;race_slow=0
# 濕路面的倒影：同一個場景用翻到路面下的鏡頭再拍一張小圖。
func wet_road():
	if is_compatibility||race_tier>1||!world.ride:return
	if !world.course.shiny():
		dry_road();return
	if !road_vp:
		road_vp=SubViewport.new()
		road_vp.world_3d=vp.find_world_3d()
		var eye=Camera3D.new()
		eye.name="Eye"
		eye.cull_mask=0xFFFFF&~4
		eye.near=.3;eye.far=560.
		road_vp.add_child(eye)
		add_child(road_vp)
		eye.current=true
	road_vp_size()
	road_vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var camera=road_vp.get_node("Eye")
	camera.environment=world.camera.environment
	world.ride.eye=camera
	world.course.mat.set_shader_parameter("mirror",road_vp.get_texture())
	world.course.mat.set_shader_parameter("mirror_on",1.)
func road_vp_size():
	if road_vp:road_vp.size=Vector2i(Vector2(vp.size)*(.42 if race_tier==0 else .26))
func dry_road():
	if road_vp:road_vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if world&&world.ride:world.ride.eye=null
	if world&&world.course:world.course.mat.set_shader_parameter("mirror_on",0.)
# 相容繪圖的手機差很多，所以看實際每格花多久，馬上降，不等下一場。等一秒穩定，再看兩秒。
# 平均不到 45 格降一段，不到 24 格降兩段。慢到一格超過四分之一秒的也算進去。
func watch_compat(dt):
	if !is_compatibility||compat_tier>=COMPAT_SCALE.size()-1||OS.has_feature("web"):return
	if compat_wait>0.:
		compat_wait-=dt;compat_gaps=[]
		return
	compat_gaps.append(dt)
	var total=0.
	for x in compat_gaps:total+=x
	if total<2.||compat_gaps.size()<5:return
	# 單獨頓一下不算慢，用中間那格和平均一起看
	var sorted=compat_gaps.duplicate();sorted.sort()
	var usual=minf(total/sorted.size(),sorted[int(sorted.size()*.75)])
	compat_gaps=[]
	if usual<1./45.:return
	compat_tier=mini(compat_tier+(2 if usual>1./24. else 1),COMPAT_SCALE.size()-1)
	compat_wait=1.
	print("NL_COMPAT ",compat_tier," ",roundi(1./usual))
	fit_camera()
func lighten():
	home_lite=true
	print("NL_HOME 省電畫質")
	mirror_view.visible=false
	if mirror_vp:mirror_vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
	world.drop_mirror()
	fit_camera()
func reflow():
	kit.measure()
	ui.scale=Vector2.ONE*kit.unit
	ui.position=Vector2.ZERO
	ui.size=kit.size
	if is_instance_valid(pad):pad.arrange(preferences,kit)
	fit_camera()

func setup_audio():
	if audio_ready:return
	audio_ready=true
	sound.load_set("res://audio/night")
	# 引擎、雨、配樂和撞擊一起響時總音量會超過上限，最後擋一道
	if AudioServer.get_bus_effect_count(0)==0:
		var guard=AudioEffectHardLimiter.new()
		guard.ceiling_db=-1.2
		AudioServer.add_bus_effect(0,guard)
	sound.set_volumes(sfx_vol,engine_vol)
	loop.set_volume(music_vol)
	if current!="race":loop.play_cue(loop.GARAGE)
func quiet():sound.quiet()

# ---- 基本元件（單位是點） ----
func style(bg,outline=Color.TRANSPARENT):
	var s=StyleBoxFlat.new()
	s.bg_color=bg
	s.set_corner_radius_all(9)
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
# 整個畫面的漸層暗幕，c1 在左、c2 在右。
func shade(c1,c2):
	var fade=Gradient.new()
	fade.colors=PackedColorArray([c1,c1.lerp(c2,.16),c2])
	fade.offsets=PackedFloat32Array([0.0,0.33,1.0])
	var t=GradientTexture2D.new()
	t.gradient=fade
	var rect=TextureRect.new()
	ui.add_child(rect)
	rect.position=Vector2(-2,-2)
	rect.size=kit.size+Vector2(4,4)
	rect.texture=t
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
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
# 連點兩下時，第二下會落在剛換好的頁面上，按到不想按的東西。換頁後的一瞬間先不收。
func press(cb,b=null):
	var spot=tap_place(b)
	var box=b.get_global_rect() if is_instance_valid(b) else Rect2()
	var now=tap_clock.call()
	# 同一頁重畫後，手指底下換成別的按鈕也不算。還是同一顆（加減、切換）就照常連按。
	var moved=now<tap_drawn&&(box.position-tap_box.position).length()+(box.size-tap_box.size).length()>4.
	if tap_guard>0&&(now<tap_from||moved)&&spot.distance_to(tap_spot)<TAP_NEAR:
		# 連點三四下時，手停下來才算新的一下。一直不停的話，最多擋兩秒，不會永遠沒反應
		tap_from=mini(maxi(tap_from,now+300),tap_limit)
		return
	tap_spot=spot;tap_box=box
	if tap_seen.is_valid():tap_seen.call()
	if current!="race":sound.play("ui_tap",-6.)
	cb.call()
# 手指按下去的位置（介面點數），從按下的那一刻記。用程式觸發時沒有手指，拿按鈕中央。
var tap_down=Vector2(-999.,-999.)
func note_tap(event):
	if event is InputEventMouseButton&&event.pressed&&event.button_index==MOUSE_BUTTON_LEFT:tap_down=ui.make_input_local(event).position
func tap_place(b):
	if !is_instance_valid(b):return tap_down
	var box=b.get_global_rect()
	return tap_down if box.has_point(tap_down*ui.scale) else box.get_center()/ui.scale
func hold_taps():
	tap_fresh=true
	tap_from=tap_clock.call()+tap_guard;tap_limit=tap_from+1500
func toast(s):
	msg_serial+=1
	var v=msg_serial
	var w=minf(kit.right()-kit.left(),560.)
	var bar=kit.panel(Rect2((kit.size.x-w)*.5,kit.safe.y+3,w,kit.HIT),0,Color("090f1afa"),Color("677c9880"))
	var shell=bar.get_parent()
	shell.z_index=20
	shell.mouse_filter=Control.MOUSE_FILTER_IGNORE
	shell.set_meta("toast",true)
	kit.say(bar,s,15,GOLD,1)
	await get_tree().create_timer(3.2).timeout
	if is_instance_valid(shell)&&v<=msg_serial:shell.queue_free()

func clear(page,black_apex=false):
	if current=="race"&&world&&world.ride&&world.ride.cockpit:
		world.ride.cockpit=false
		if player<world.vehicles.size():world.vehicles[player].visible=true
	if page not in ["race","results","highlight"]:highlight.reset()
	if page!="race":meter.clear()
	if page not in ["wait","race","results"]:training=0;drill=null
	load_cycle+=1
	pad=null;sheet=null;paused=false
	tap_drawn=tap_clock.call()+tap_guard;tap_limit=tap_drawn+1500;tap_fresh=true
	# 這幾頁會自己換成同名的另一頁
	if page!=current||page in ["confirm","list","book"]:hold_taps()
	current=page
	if page=="race":
		loop.play_cue(loop.race_cue(int(packet.cfg.track),m),true)
	if audio_ready&&page!="race":
		if page in ["garage","tuning","paint","bodykit"]:sound.garage()
		else:sound.quiet()
	if page!="race"&&page!="soundtrack"&&audio_ready:
		loop.play_cue(loop.XUAN if black_apex||page=="apex" else loop.GARAGE)
	if audio_ready:loop.resume_playback()
	for n in ui.get_children():
		ui.remove_child(n)
		n.queue_free()
	scene_view.offset_left=0;scene_view.offset_right=0
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if page!="race":
		first_race_frame=false
		scene_view.material=null
		show_world(page in STAGE||page=="highlight")
		backdrop.texture=PORT
		backdrop.modulate=Color.WHITE
		if page not in STAGE&&page not in ["apex","highlight"]:shade(Color("070d19f7"),Color("0a1225ec"))

# ---- 存檔往返 ----
func send(a,cb):
	if busy:return
	a.merge({"tour":1,"series":1,"chronicle":1,"hull":1,"handling":20})
	inbox_elapsed=0.
	next_call=cb
	busy=true
	native({"op":"deviceCareer","action":a})
# 花錢、花券的動作做完會回到同一頁，按鈕還在原位，連點不能再花一次。
func act(a,cb):
	send(a,(func():hold_taps();cb.call()) if a.op in ["tune","draw","rookie","claim_decal","exchange_decal","redeem","redeem_ss","cosmetic27"] else cb)
func received(obj):
	busy=false
	if !(obj is Dictionary):obj={"error":"save"}
	if obj.has("error"):
		var reason=str(obj.error)
		var errors={
			"save":["這次沒存到，原本的進度都還在。","That didn’t save. Your earlier progress is safe."],
			"space":["手機空間滿了，存不進去。先清出一點空間再玩。","Your phone is out of storage, so nothing can be saved. Free up some space first."],
			"funds":["金幣或材料不夠。","Not enough credits or materials."],
			"tickets":["券不夠了。","Not enough tickets."],
			"rotation":["這週的活動換新了，回首頁再進來一次。","This week’s event has changed. Go home and open it again."],
			"locked":["還沒達到解鎖條件。","Not unlocked yet."],
			"cooldown":["今天的次數用完了，或是還要再等一下。","You’ve used today’s turns, or need to wait a little longer."],
			"car":["請先過前一階段，再換上指定車款。","Clear the stage before this one, then switch to the featured car."],
			"invalid":["請檢查裝備和任務條件。","Check your parts and the race requirements."],
			"expired":["這場比賽過期了，請重新出賽。","That race has expired. Start it again."],
			"backup":["這段備份碼裡的資料不完整，沒有換掉你的進度。","The data in this backup code is incomplete. Your progress was not changed."],
			"backup_new":["這段備份碼是比較新的版本做的，先更新遊戲再貼一次。","This backup code comes from a newer version. Update the game, then try again."],
			"code_locked":["輸入錯誤次數過多，請稍等一分鐘後再試。","Too many wrong attempts. Please wait a minute and try again."],
			"code_expired":["這組兌換碼已經過期，無法領取。","This code has expired."],
			"code_used":["這組兌換碼已經領過了，不能重複領取。","This code has already been redeemed on this save."],
			"code_invalid":["兌換碼不正確，請再檢查一次。","Invalid code. Please check and try again."]}
		if reason in ["space","save"]&&!unsaved.is_empty():
			save_again(reason=="space");return
		unsaved={}
		if p.is_empty():
			tell_shown()
			if reason=="space":loading(l(errors.space));kit.place(tr2("再試一次","Try again"),open_career,Rect2(kit.size.x*.5-120,kit.size.y*.5+56,240,54),"main",18)
			else:menu.reset_career()
			return
		if current in ["race","saving","wait"]:leave_race()
		elif current=="ad_loading":yard.show_pool()
		toast(l(errors.get(reason,["出了點狀況，再試一次看看。","Something went wrong. Please try again."])));return
	var finished=unsaved.get("op","")=="finish"
	unsaved={}
	reply=obj
	if obj.has("p"):
		gained=haul(p,obj.p) if finished&&!p.is_empty() else {}
		ctx=obj;p=ctx.p
		if world:world.finishes21=p.get("campaign21",{}).get("finishes",{})
	if next_call.is_valid():next_call.call()
# 這場多了什麼：拿存檔前後兩份來比，存檔真的給了什麼，成績頁就寫什麼。
var gained={}
func haul(old,now):
	var had={}
	for x in old.parts:had[int(x.id)]=true
	return {"cars":now.cars.filter(func(id):return !old.cars.has(id)),"parts":now.parts.filter(func(x):return !had.has(int(x.id))),
		"wallet":range(4).map(func(i):return int(now.wallet[i])-int(old.wallet[i])),"metal":int(now.metal)-int(old.metal)}
# 成績還沒存進去時留著，清出空間後可以再存一次，不用重跑。
func save_again(space):
	var request=unsaved
	confirm(tr2("手機空間滿了，這場成績還沒存進去。先清出一點空間，回來按「再存一次」，不用重跑。","Your phone is out of storage, so this result isn’t saved yet. Free up some space, then tap Save again. You won’t need to race again.") if space else tr2("這場成績還沒存進去。按「再存一次」，不用重跑。","This result isn’t saved yet. Tap Save again. You won’t need to race again."),func():
		if busy:return
		loading(tr2("正在存成績…","Saving your result…"));current="saving"
		send(request,results)
	,func():
		unsaved={}
		leave_race(),tr2("再存一次","Save again"),tr2("放棄這場","Drop this result"),{"risk":"no"})
func open_career():
	loading()
	send({"op":"profile"},boot)
func boot():
	if !audio_ready:setup_audio()
	print("NL_READY ",p.car," ",ctx.allowed.size())
	var pending=tour_next()
	if pending:tour.region=int(pending.district)
	# 第一次打開直接開第一場，跑完才看到首頁。
	await first_look()
	if is_new():
		m=missions.m01;mode="main"
		go_race(m)
	else:home()
# 手機遇到一種新材質要當場編著色器，一種要 0.1 到 0.6 秒，關掉再開也可能要重編。
# 所以每次打開都在載入畫面一次畫一種，畫一種進度條走一格，已經編過的一閃就過。
# 新玩家直接進第一場，只編比賽用的，首頁用的留到看成績時在背後編。老玩家先看到首頁，先編首頁的。
# 清單要和畫面上實際用到的一致，tests/mailbox.gd 的 inventory 會核對。
const LOOK_BOTH=["motors/lacquer.gdshader","sign"]
const LOOK_RACE=["horizon.gdshader","landmarks35.gdshader","festival37.gdshader","asphalt.gdshader","track_trim.gdshader","verge.gdshader","street24.gdshader","rim24.gdshader","jet24.gdshader","street24/spray29.gdshader","smoke","glow","tag","velocity.gdshader"]
const LOOK_HOME=["motors/polished_floor.gdshader","motors/stitched35.gdshader","motors/windshield35.gdshader","flare","motors/showroom.gdshader","art/ui/card.gdshader","art/ui/wet.gdshader"]
const LOOK_LATER=["canopy.gdshader"]   # 山路和海邊的樹，第一場沒有
const LOOK_FLAT=["velocity.gdshader","motors/showroom.gdshader","art/ui/card.gdshader","art/ui/wet.gdshader"]
const LOOK_PATIENCE=9000
var look_left=[]
func first_look():
	if is_compatibility:return
	ensure_world()
	var newcomer=is_new()
	fit_camera("race" if newcomer else "home")
	var curtain=raise_curtain()
	await drawn_frame()
	var began=Time.get_ticks_msec()
	look_left=LOOK_BOTH+(LOOK_RACE if newcomer else LOOK_HOME+LOOK_RACE+LOOK_LATER)
	var total=float(look_left.size())
	while look_left.size()&&Time.get_ticks_msec()-began<LOOK_PATIENCE:
		var next=look_left.pop_front()
		if next==LOOK_RACE[0]:fit_camera("race")
		await show_swatch(next,curtain)
		curtain.get_node("Lit").size.x=curtain.get_meta("wide")*(1.-look_left.size()/total)
	if newcomer:look_left+=LOOK_HOME+LOOK_LATER
	print("NL_LOOK ",Time.get_ticks_msec()-began," ms, left ",look_left.size())
	curtain.queue_free()
# 用這種材質畫一小塊，等它真的畫出來。看不到，也不會留下東西。
func show_swatch(kind,curtain=null):
	var patch
	if kind in LOOK_FLAT:
		patch=ColorRect.new();patch.size=Vector2(2.,2.);patch.color=Color(1.,1.,1.,.02);patch.mouse_filter=Control.MOUSE_FILTER_IGNORE
		patch.material=ShaderMaterial.new();patch.material.shader=load("res://"+kind)
		(curtain if curtain else ui).add_child(patch)
	else:
		if kind in ["sign","tag"]:
			patch=Label3D.new();patch.text="N";patch.pixel_size=.001
			if kind=="tag":patch.no_depth_test=true;patch.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		else:
			patch=MeshInstance3D.new();patch.mesh=QuadMesh.new()
			if kind=="flare":patch.material_override=world.flare_glass()
			elif kind in ["smoke","glow"]:patch.material_override=preload("res://slipstream.gd").film(kind=="glow")
			else:patch.material_override=ShaderMaterial.new();patch.material_override.shader=load("res://"+kind)
		vp.add_child(patch)
		var eye=vp.get_camera_3d()
		if eye:patch.global_position=eye.global_position-eye.global_basis.z*3.
		vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	await drawn_frame()
	patch.queue_free()
func raise_curtain():
	var curtain=CanvasLayer.new()
	curtain.layer=60
	var picture=TextureRect.new()
	picture.texture=load("res://art/launch.jpg")
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.add_child(picture)
	var u=kit.unit
	var wide=(kit.right()-kit.left()-36.)*u
	var at=Vector2((kit.left()+18.)*u,(kit.bottom()-24.)*u)
	for name in ["Dark","Lit"]:
		var box=Control.new()
		box.name=name;box.clip_contents=true;box.position=at;box.size=Vector2(wide if name=="Dark" else 0.,12.*u)
		var bar=TextureRect.new()
		bar.texture=kit.art("bar" if name=="Dark" else "bar_on");bar.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;bar.size=Vector2(wide,12.*u)
		if name=="Lit":bar.modulate=LIME
		box.add_child(bar);curtain.add_child(box)
	curtain.set_meta("wide",wide)
	var words=Label.new()
	words.text=tr2("正在準備賽道和車漆…","Getting the track and the paint ready…")
	words.add_theme_font_override("font",UI);words.add_theme_font_size_override("font_size",roundi(17*u))
	words.add_theme_color_override("font_outline_color",Color("050a16d8"));words.add_theme_constant_override("outline_size",roundi(5*u))
	words.position=at-Vector2(0.,34.*u);words.size=Vector2(wide,30.*u)
	curtain.add_child(words)
	add_child(curtain)
	return curtain
func is_new():return int(p.get("intro31",4))==0&&p.wins.is_empty()&&int(p.xp)==0&&int(p.draws)==0&&int(p.daily.n)==0

# ---- 頁面入口 ----
func home():menu.home();stock(true)
func races():menu.races()
func tasks():menu.tasks()
func settings():menu.settings()
func details(v):menu.details(v)
func garage():yard.garage()
func collection():yard.collection()
func confirm(s,yes,no,yes_text="",no_text="",how={}):menu.confirm(s,yes,no,yes_text,no_text,how)
func claimable():return !p.is_empty()&&menu.ready_tasks().size()>0

func active_paint(id):
	var z=p.paint.get(id,{})
	return z.get("sets",{}).get(str(int(z.get("active",0))),{})
func full_kit(parts):
	var kit_values=parts.duplicate()
	while kit_values.size()<C.league.slots.size():kit_values.append(0)
	return kit_values
func factory_kit(id):return full_kit(C.cars[id].get("kit",[]))
func saved_film(id):
	var wraps=p.get("wraps",[])
	var def_wrap=0 if wraps.has(0)||wraps.has(0.0) else 5
	return int(p.get("films",{}).get(id,def_wrap))
func saved_kit(id):return full_kit(p.get("bodykits",{}).get(id,C.cars[id].get("kit",[])))
func story_now():
	for item in C.missions:
		if item.kind=="main"&&ctx.allowed.has(item.id):return item
	return {}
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
func requirements(v):
	var missing=[]
	for id in v.requires:
		if !p.wins.has(id):missing.append(l(missions[id].title))
	return tr2("先完成「","Finish ")+("、" if !lang else " + ").join(missing)+("」" if !lang else "")
func language(index:int):
	lang=Words.select_language(index)
	settings()
func toggle_audio():
	audio_on=!audio_on
	AudioServer.set_bus_mute(0,!audio_on)
	drive_config.set_value("audio","on",audio_on)
	if drive_config.save(DRIVE_PREFS)!=OK:push_warning("Unable to save audio setting")
func save_audio_vols():
	drive_config.set_value("audio","v26_migrated",true)
	drive_config.set_value("audio","music_vol",music_vol)
	drive_config.set_value("audio","sfx_vol",sfx_vol)
	drive_config.set_value("audio","engine_vol",engine_vol)
	drive_config.set_value("audio","music",loop.level)
	if !replaying&&drive_config.save(DRIVE_PREFS)!=OK:push_warning("Unable to save audio volumes")
func set_music_vol(v:float,save=true):
	music_vol=clampf(v,0.,1.)
	loop.set_volume(music_vol)
	if save:save_audio_vols()
func set_sfx_vol(v:float,save=true):
	sfx_vol=clampf(v,0.,1.)
	sound.set_volumes(sfx_vol,engine_vol)
	sound.preview_sfx()
	if save:save_audio_vols()
func set_engine_vol(v:float,save=true):
	engine_vol=clampf(v,0.,1.)
	sound.set_volumes(sfx_vol,engine_vol)
	sound.preview_engine()
	if save:save_audio_vols()

# ---- 下一場是哪一場。首頁的「繼續」和打完的「下一場」都問這裡 ----
func next_up():
	if int(p.cursor)==21&&int(p.team)<0:return [tr2("選一支車隊","Choose a team"),tr2("接下來四站跟誰跑，由你決定","Decide who you race for next"),menu.choice.bind("team")]
	var v=story_now()
	if v:return [tr2("主線第 %d 關","Story race %d")%int(v.order),l(v.title),go_race.bind(v)]
	if int(p.cursor)==81:return [tr2("選一個結局","Choose an ending"),tr2("合約談完了，換你決定","The deal is done. Your call."),menu.choice.bind("end")]
	if int(p.ex)==10:return [tr2("做一個決定","Make a choice"),l(missions.ex10.title),menu.choice.bind("decision")]
	if int(p.ex)==13:return [tr2("最後的決定","The last choice"),tr2("報告和車鑰匙都在這裡","The file and the keys are here"),menu.choice.bind("legacy")]
	var x="ex"+num(p.ex)
	if missions.has(x)&&ctx.allowed.has(x):return [tr2("黑峰島第 %d 關","Black Apex stage %d")%int(p.ex),l(missions[x].title),go_race.bind(missions[x])]
	v=tour_next()
	if v:return [tr2("巡迴","Tour"),l(v.title),go_race.bind(v)]
	for r in C.stories.roster:
		for id in r.ids:
			if ctx.allowed.has(id)&&!p.wins.has(id):return [tr2("車手列傳","Driver stories"),l(missions[id].title),go_race.bind(missions[id])]
	for a in C.league.classes:
		for id in a.ids:
			if ctx.allowed.has(id)&&!p.wins.has(id):return [tr2("車手挑戰賽","Rival keys"),l(missions[id].title),go_race.bind(missions[id])]
	var n=black.frontier()
	if n<80:return [tr2("黑峰密令","Black Apex"),black.stage_name(n),black.resume.bind(n),C.black21.stages[n]]
	return [tr2("自由跑","Free run"),menu.race_title(missions.play5)+"   "+l(C.places[track]),go_race.bind(missions.play5)]
# 主線不再借滿配車，開自己的車跑；只有劇情或特定模式才開放借車。
func can_borrow(v):return v.kind in ["apex","tech","side","event","special","tour"]
func better_loan(v):return can_borrow(v)&&int(ctx.setup.pi)<mini(1000,int(v.pi))
func ride_note(v):
	if better_loan(v):return tr2("這場先借你一台快車","Fast loaner included")
	if v.kind in ["contract","chronicle"]||v.id=="play5":return tr2("這場用指定的車","This race uses a set car")
	return tr2("開你的 %s","In your %s")%namecar(p.car)
func go_race(v):
	if v.id=="m04"&&int(p.get("intro31",4))==3&&!p.get("introTuned",false):
		menu.intro_tune()
		return
	m=v;mode=m.kind
	if m.kind=="chronicle":
		book.person=int(m.person);book.step=int(m.stage)
	if m.kind=="contract":tour.contract_index=int(m.ch)-12
	if m.kind=="tour":tour.region=int(m.district)
	if m.kind in ["contract","chronicle"]:track=int(m.ch)
	start_race(better_loan(m))
func start_race(loan):
	if m.id=="m04"&&int(p.get("intro31",4))==3&&!p.get("introTuned",false):
		menu.intro_tune()
		return
	# 新手中途離開，從首頁回第一場時也給相同提示，不多開一頁。
	coach=0 if m.id=="m01"&&int(p.get("intro31",4))==0&&!replaying else -1
	coach_time=0.
	use_loan=loan
	var action={"op":"start","id":m.id,"loan":loan,"track":track,"motion":3,"tour":1,"cornerAssist":bool(preferences.get("corner_assist",true)),"forecast":menu.forecast if m.kind=="open"&&!training else 0}
	if m.has("duel34"):
		action.duel34=int(m.duel34)
		action.forecast=int(duels.card(m.duel34).get("weather",0))
	if m.has("event35"):
		action.event35=m.event35
		action.opponent35=int(m.opponent35)
		action.forecast=0
	if m.has("trial35"):
		action.trial35=m.trial35
		action.forecast=0
	if m.has("cup37"):
		action.cup37=int(m.cup37)
		action.forecast=0
	act(action,connect_race)
func connect_race():
	clear("wait",m.kind in ["apex","special"]||m.id=="m80")
	packet={}
	menu.scene(track if m.kind=="open" else int(m.ch))
	var v=kit.column(Rect2(kit.left()+14,kit.size.y*.24,kit.right()-kit.left()-28,kit.size.y*.6),10)
	kit.say(v,menu.race_title(m) if !black.running else black.stage_name(black.index),24,LIME)
	kit.say(v,tr2("正在暖胎，馬上就好…","Warming the tyres…"),16,WHITE)
	if m.kind=="open":kit.say(v,tr2("對手是電腦車手","Computer opponents"),16,AQUA)
	if m.kind!="open":kit.say(v,tr2("目標：","Goal: ")+(objective(m) if m.has("challenge") else goal(m.goal,m)),16,GOLD)
	kit.place(tr2("取消","Cancel"),stop_race,Rect2(kit.left()+14,kit.bottom()-58,140,50),"plain",16)
	native({"op":"race","run":ctx.out,"code":""})
# 同一場再來一次，不經過任何頁面。
func again():
	native({"op":"stop"})
	if black.running||ctx.get("out") is Dictionary&&ctx.out.has("bp"):black.launch()
	elif training:start_race(false)
	else:start_race(use_loan)
func stop_race():
	# 已經衝線、正在存成績，等結果出來再離開。
	if current=="race"&&busy:return
	leave_race()
func leave_race():
	native({"op":"stop"})
	packet={};mask=0;paused=false;coach=-1
	if black.running:
		black.running=false
		black.brief()
	elif m.is_empty():home()
	elif m.has("trial35"):yard.return_trial()
	elif m.has("cup37"):menu.cup.enter()
	elif m.has("event35"):events.enter()
	elif m.has("duel34"):duels.brief(m.duel34)
	elif training:menu.school()
	elif m.kind=="chronicle":book.open_stage(int(m.stage))
	elif m.kind=="contract":tour.contracts()
	elif m.kind=="tour":tour.tour_map()
	elif m.kind=="open":menu.change_track()
	elif is_new():home()
	else:details(m)

# ---- 暫停 ----
func pause_race():
	if current!="race"||busy||paused||first_race_frame||replaying:return
	paused=true
	native({"op":"pause"})
	if is_instance_valid(pad):pad.reset()
	mask=0;last_mask=-1
	sound.hold(true)
	pause_sheet()
func new_sheet():
	hold_taps()
	if is_instance_valid(sheet):sheet.queue_free()
	sheet=Control.new()
	sheet.size=kit.size
	sheet.mouse_filter=Control.MOUSE_FILTER_STOP
	sheet.z_index=10
	ui.add_child(sheet)
	block(-4,-4,kit.size.x+8,kit.size.y+8,Color("050a14d9"),sheet)
	var w=minf(360.,kit.right()-kit.left())
	var v=VBoxContainer.new()
	v.add_theme_constant_override("separation",10)
	v.alignment=BoxContainer.ALIGNMENT_CENTER
	v.position=Vector2((kit.size.x-w)*.5,kit.safe.y+8)
	v.size=Vector2(w,kit.bottom()-kit.safe.y-8)
	sheet.add_child(v)
	return v
func pause_sheet():
	hold_taps()
	if is_instance_valid(sheet):sheet.queue_free()
	sheet=Control.new()
	sheet.size=kit.size
	sheet.mouse_filter=Control.MOUSE_FILTER_STOP
	sheet.z_index=10
	ui.add_child(sheet)
	block(-4,-4,kit.size.x+8,kit.size.y+8,Color("050a14d9"),sheet)
	var avail=kit.right()-kit.left()
	var wide=avail>=580.
	var total_w=minf(680.,avail) if wide else minf(360.,avail)
	var area=Rect2((kit.size.x-total_w)*.5,kit.safe.y+8,total_w,kit.bottom()-kit.safe.y-8)
	var host:Control
	if wide:
		var h=HBoxContainer.new()
		h.add_theme_constant_override("separation",16)
		h.alignment=BoxContainer.ALIGNMENT_CENTER
		h.position=area.position;h.size=area.size
		sheet.add_child(h)
		var left=VBoxContainer.new()
		left.add_theme_constant_override("separation",8)
		left.alignment=BoxContainer.ALIGNMENT_CENTER
		left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		h.add_child(left)
		var right=VBoxContainer.new()
		right.add_theme_constant_override("separation",8)
		right.alignment=BoxContainer.ALIGNMENT_CENTER
		right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		h.add_child(right)
		host=left
		kit.volume_panel(right,tr2("音量","Volume"))
	else:
		var s=ScrollContainer.new()
		s.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		s.position=area.position;s.size=area.size
		sheet.add_child(s)
		var v=VBoxContainer.new()
		v.add_theme_constant_override("separation",8)
		v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		s.add_child(v)
		host=v
	kit.say(host,tr2("暫停","Paused"),24,WHITE,1)
	if m.has("cup37"):kit.say(host,menu.cup.hint(),14,HINT,1)
	elif m.has("event35"):kit.say(host,events.hint(),14,HINT,1)
	elif m.has("trial35"):kit.say(host,tr2("十秒試跑，不扣資源。離開就回到改裝畫面。","Free 10 s test. Exit to return to your build."),14,HINT,1)
	elif m.has("duel34"):kit.say(host,l(duels.card(m.duel34).hint),14,HINT,1)
	else:kit.say(host,(objective(m) if m.has("challenge") else (goal_done() if goal_met(pos[player]) else goal(m.goal,m))) if !black.running else black.objective(),14,HINT,1)
	kit.key(host,tr2("繼續","Resume"),resume_race,"main",19,52)
	kit.key(host,tr2("重跑這場","Restart race"),again,"plain",16,48)
	kit.key(host,tr2("離開","Leave"),leave_sheet,"danger",16,48)
	if is_new():kit.key(host,tr2("我有備份碼","I have a backup code"),func():leave_race();menu.backup(),"plain",15,48)
	if !wide:kit.volume_panel(host,tr2("音量","Volume"))
func leave_sheet():
	var v=new_sheet()
	kit.say(v,tr2("要離開這場嗎？","Leave this race?"),22,WHITE,1)
	kit.say(v,tr2("跑到一半的成績不會算。","A race you don’t finish isn’t counted."),15,HINT,1)
	kit.key(v,tr2("留下來跑完","Keep racing"),resume_race,"main",19,56)
	var gap=Control.new();gap.custom_minimum_size=Vector2(0,10);v.add_child(gap)
	kit.key(v,tr2("離開這場","Leave race"),leave_race,"danger",17,50)
func resume_race():
	if !paused:return
	if is_instance_valid(sheet):sheet.queue_free()
	sheet=null
	paused=false
	countdown=3.
	if world&&world.ride:world.ride.puffs.clear()   # 暫停前冒的煙，車停著倒數時會蒙在車上
	hold_until=Time.get_ticks_msec()+2500
	native({"op":"hold"})
	sound.hold(false)

# ---- 比賽畫面 ----
func handle_packet(data):
	match data.type:
		"start":
			highlight.reset()
			packet=data
			player=int(data.you);snap=data.initial;elapsed=0;last_mask=-1;packet_age=0.
			pos=snap.cars.duplicate(true)
			countdown=data.delay/1000.0
			if !replaying:clean_run.prepare(m,packet.cfg,training,drive_config)
			clear("race")
			show_world(true)
			if !audio_ready:setup_audio()
			backdrop.texture=SKY
			world.english=lang==1
			world.race(data)
			highlight.begin(self)
			if world.ride:world.ride.field_height=kit.size.y
			wet_road()
			mask=0
			var ride_car=C.cars[packet.grid[player].id]
			sound.grade="top" if int(ride_car.tier)>=4 else "street"
			var weight=clampf((float(packet.grid[player].get("mass35",1420))-1020.)/930.,0.,1.)
			if world.ride:world.ride.weight35=weight
			sound.weight35=weight
			sound.tune=VOICES.get(str(ride_car.shell.shape),1.)
			sound.wet=world.course.rainfall if packet.cfg.has("front") else (1. if packet.cfg.wet else 0.)
			sound.race_start()
			if world.ride&&(!is_compatibility||packet.cfg.has("front")):
				world.ride.attach_lens(screen_fx,is_compatibility||race_tier>1)
				scene_view.material=screen_fx
			build_hud()
			meter.start(world.vehicles)
			race_time=0.;race_frames=0;race_slow=0
			print("NL_RACE ",data.grid.size()," ",m.id)
			if native_enabled&&!replaying:
				first_race_frame=true
				wait_for_track(load_cycle)
		"state":
			if current=="race"&&int(data.tick)>int(snap.tick):
				snap=data;packet_age=0.
				highlight.capture(data,player,mask)
				if countdown>0&&Time.get_ticks_msec()>=hold_until:countdown=0.
		"replay":
			unsaved={"op":"finish","key":ctx.out.key,"inputs":data.inputs,"proofs":[]}
			send(unsaved,results)
		"error":
			leave_race()
			toast(tr2("這場比賽斷了，成績沒有算。再跑一次看看。","The race was interrupted, so there’s no result. Try again."))
func wait_for_track(epoch):
	await drawn_frame()
	if current!="race"||epoch!=load_cycle:return
	first_race_frame=false
	last_mask=-1
	elapsed=0.
const DriverView=preload("res://motors/cabin36.gd")

func toggle_cockpit():
	if current!="race"||paused||!world.ride||!meta.has("view36"):return
	var ride=world.ride
	var inside=!ride.cockpit
	if inside&&!DriverView.seat(self):return
	ride.cockpit=inside
	meta.cabin36.visible=inside
	if is_instance_valid(pad):pad.set_cockpit(inside)
	meta.view_text36.text=tr2("追車","Chase") if inside else tr2("座艙","Cabin")
	meta.view36.set_meta("say",meta.view_text36.text)
	meta.view_text36.add_theme_color_override("font_color",LIME if inside else WHITE)

# 左上名次、鏡頭和小地圖，中間時間，右上時速和暫停。手指的位置在 touch_drive.gd。
func build_hud():
	meta={}
	var x=kit.left()
	var y=kit.safe.y+8
	var mid=kit.size.x*.5
	if world.ride:
		meta.gauge=load("res://telemetry.gd").new()
		meta.gauge.english=lang==1
		meta.gauge.fit(kit)
		ui.add_child(meta.gauge)
		var caption=tr2("座艙","Cabin")
		meta.view36=kit.metal(Rect2(x+106,y,58,48),toggle_cockpit,"quiet","key",caption)
		meta.view_text36=txt(0,0,58,48,caption,14,WHITE,false,1,meta.view36)
	kit.glass(Rect2(x-2,y,100,46))
	block(x+4,y+9,2.5,28,LIME)
	meta.place=txt(x+13,y+1,82,43,"1 / 6",27,WHITE,true)
	var w=minf(250.,minf(kit.size.x*.34,2.*minf(mid-x-172.,kit.right()-mid-192.)))
	kit.glass(Rect2(mid-w*.5,y,w,39))
	var meters=maxi(0,int(packet.cfg.length-pos[player][0]))
	meta.time=txt(mid-w*.5+4,y+2,w-8,26,tr2("還有 %d 公尺","%d m to go")%meters,16,WHITE,false,1)
	if packet.cfg.has("duel34")||m.has("event35")||m.has("trial35")||m.has("cup37"):
		duels.hud_tick=-1
		duels.hud_tone=WHITE
		meta.time.add_theme_font_override("font",UI)
		meta.time.add_theme_font_size_override("font_size",14)
	meta.bar_w=w-16.
	meta.bar=kit.led_bar(Rect2(mid-meta.bar_w*.5,y+27,meta.bar_w,8),LIME)
	var under=y+44
	if training&&m.id=="play5":
		drill=load("res://corner_school.gd").new().start(training,packet.cfg)
		kit.glass(Rect2(mid-w*.6,under,w*1.2,30))
		meta.lesson=txt(mid-w*.6+4,under,w*1.2-8,28,"",14,WHITE,false,1)
	elif coach<0&&m.goal!="finish"&&!m.has("challenge")&&!packet.cfg.has("black21"):
		meta.goal=txt(mid-w*.5,under,w,22,goal(m.goal,m),14,WHITE,false,1)
		meta.goal_left=2.5
	if world.ride:attach_navigation(x,y+52,under)
	if packet.cfg.has("black21"):black.create_hud(mid,under)
	if m.kind=="chronicle"&&!packet.cfg.has("black21"):
		meta.rival_gap=txt(x,y+166,150,20,"",14,AQUA)
	if packet.cfg.has("series"):
		meta.hit=txt(mid-120,under+58,240,24,"",15,CORAL,false,1)
		meta.hit_left=0.
	if packet.cfg.has("sectors"):
		meta.radio=txt(mid-169,under+57,338,25,"",17,WHITE,false,1)
		meta.radio.add_theme_constant_override("outline_size",5)
		meta.radio.add_theme_color_override("font_outline_color",INK)
		meta.cue=0
	var b=kit.metal(Rect2(kit.right()-50,y,50,48),pause_race,"quiet","key",tr2("暫停","Pause"))
	var bars=kit.picture(b,kit.art("icon_pause"),30)
	bars.position=Vector2(10,9);bars.size=Vector2(30,30)
	meta.count=txt(mid-120,kit.size.y*.30,240,86,"",70,LIME,true,1)
	meta.launch32=txt(mid-180,kit.size.y*.30+80,360,26,"",16,GOLD,false,1)
	meta.launch32.add_theme_constant_override("outline_size",5)
	meta.launch32.add_theme_color_override("font_outline_color",INK)
	if coach>=0:
		var row_width=minf(354.,kit.right()-kit.left()-172.)
		var left=mid-row_width*.5
		meta.coach_box=kit.glass(Rect2(left,under+2,row_width-74.,kit.HIT))
		meta.coach=txt(left+6,under+2,row_width-86.,kit.HIT,"",18,GOLD,false,1)
		meta.coach_skip=kit.place(tr2("略過","Skip"),skip_coach,Rect2(left+row_width-66.,under+2,66.,kit.HIT),"quiet",15)
	if clean_run.enabled&&!replaying:
		var band=minf(264.,kit.right()-kit.left()-218.)
		meta.steady_back=kit.glass(Rect2(mid-band*.5,under+2,band,38))
		meta.steady=txt(mid-band*.5+4,under+2,band-8,38,"",16,AQUA,false,1)
		meta.steady_back.hide()
		meta.steady.hide()
	pad=load("res://touch_drive.gd").new()
	pad.english=lang==1
	pad.pickup=packet.cfg.items
	ui.add_child(pad)
	pad.arrange(preferences,kit)
	ui.move_child(b,-1)
	teach(0.)
# 第一場的教學，一次一行，做到了才換下一行。
func skip_coach():
	coach=-1
	if is_instance_valid(pad):pad.lesson=""
	for id in ["coach","coach_box","coach_skip"]:
		if is_instance_valid(meta.get(id)):meta[id].hide()

func steer_prompt():
	if pad.style==2:return tr2("點左右箭頭轉向","Tap arrows to steer")
	if pad.mirrored:return tr2("右下滑動轉向","Slide at bottom right")
	return tr2("左下滑動轉向","Slide at bottom left")

func teach(dt):
	if coach<0||!meta.has("coach"):return
	# 只拿真實操作推進提示，煞車輕點不算甩尾，沒油時不催玩家按氮氣。
	var car=pos[player]
	if countdown>0.:
		if coach==0:
			meta.coach.text=tr2("車會自動加速","Auto acceleration") if countdown>1.4 else steer_prompt()
		pad.lesson="stick" if coach==0&&countdown<=1.4 else "countdown"
		return
	coach_time+=dt
	var done=[(mask&3)!=0,pad.slide||car[10]>=1.,(mask&16)!=0||car[12]>0,coach_time>1.8][coach]
	if done:
		coach+=1
		coach_time=0.
	if coach>=4:
		skip_coach()
		return
	pad.lesson=""
	match coach:
		0:
			meta.coach.text=steer_prompt()
			pad.lesson="stick"
		1:
			if car[2]<16.:
				meta.coach.text=tr2("車會自動加速","Auto acceleration")
			else:
				meta.coach.text=tr2("轉彎時按住煞車","Hold Brake while turning")
				pad.lesson="brake"
		2:
			if car[5]<1.45:
				meta.coach.text=tr2("甩尾補充氮氣","Drift to refill nitro")
			else:
				meta.coach.text=tr2("放開煞車，點氮氣","Release Brake, tap Nitro")
				pad.lesson="nitro"
		3:meta.coach.text=tr2("衝向終點！","Head for the finish!")
func controls(dt):
	if !pad:return 0
	var k=pos[player]
	return pad.sample(dt,k[2],k[5],int(k[6]),countdown,k[21])
func _input(e):
	note_tap(e)
	if current in STAGE:
		if is_instance_valid(photos.panel):return
		if current=="atlas"&&atlas.close_view:return
		if e is InputEventMouseMotion&&e.button_mask==MOUSE_BUTTON_MASK_LEFT:world.garage_angle+=e.relative.x*.006
		if e is InputEventScreenDrag:world.garage_angle+=e.relative.x*.006
	if !is_instance_valid(pad)||paused:return
	if e is InputEventScreenTouch:pad.contact(e.index,e.position/ui.scale,e.pressed&&!e.canceled,false,e.canceled)
	elif e is InputEventScreenDrag:pad.contact(e.index,e.position/ui.scale,true,true)
# 第一個能操作的畫面真的畫出來了，才請原生端收掉開場圖。
var told_shown=false
var shown_frames=0
func tell_shown():
	if told_shown:return
	told_shown=true;native({"op":"shown"})
func watch_shown():
	if current in ["","loading","wait","boot"]||current=="race"&&first_race_frame:shown_frames=0;return
	shown_frames+=1
	if shown_frames>2:tell_shown()
func _process(dt):
	run_taps()
	if native_enabled&&scene_ready&&!told_shown:watch_shown()
	if native_enabled:flush_outbox()
	if replaying:return
	if current.begins_with("bp_"):black.advance(dt)
	if current in ["erase","confirm"]:menu.erase_tick(dt)
	if fetching.size():unpack_stock()
	roster.step_thumbs()
	if current=="home":
		watch_home(dt);watch_compat(dt)
	if current=="drive_settings"&&pad:pad.sample(dt,50.,75.,1,-1.)
	if native_enabled&&scene_ready:native_events()
	if current=="highlight":
		highlight.tick(self,dt)
		return
	if busy:
		# 切到背景的那段時間不算在等待裡。
		inbox_elapsed+=minf(dt,.25)
		if inbox_elapsed>20.:
			busy=false
			p={};ctx={}
			tell_shown();loading(tr2("存檔一直沒有回應。","Your save isn’t responding."))
			kit.place(tr2("再試一次","Try again"),open_career,Rect2(kit.size.x*.5-120,kit.size.y*.5+56,240,54),"main",18)
	if current!="race"||!snap.has("cars")||first_race_frame||paused:return
	if meter.armed&&countdown<=0.&&meter.tick(world.vehicles,Time.get_ticks_usec()):meter.save()
	if countdown<=0.:watch_race(dt)
	watch_compat(dt)
	countdown-=minf(dt,.25)
	elapsed+=dt
	packet_age+=dt
	mask=controls(dt)
	# 等結算回覆時比賽已經結束，不用再送操作。
	if (elapsed>=.1||mask!=last_mask&&elapsed>=.015)&&!busy:
		last_mask=mask
		native({"op":"input","mask":mask,"ready":true})
		elapsed=0
	follow(dt)
	render_race(dt)
	teach(dt)
func follow(dt):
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
# 做到一次就算數的目標，做到了就說一聲再收起來。數字和過關判定用的是同一份。
func goal_met(car):return m.goal=="boost"&&car[12]>=1||m.goal=="drift"&&car[10]>=int(m.get("driftGoal",100))
func goal_done():return tr2("氮氣用過了","Nitro used") if m.goal=="boost" else tr2("甩滿 %d 公尺了","%d m drifted")%int(m.get("driftGoal",100))
func watch_goal(car,dt):
	if !meta.has("goal")||!meta.goal.visible||!goal_met(car):return
	meta.goal.text=goal_done()
	meta.goal.add_theme_color_override("font_color",LIME)
	if countdown<=0.:meta.goal_left-=dt
	if meta.goal_left<=0.:meta.goal.visible=false
# Timing is shared with server/race.mjs. Use simulation ticks so pause and
# replay cannot trigger the same call twice. Impact warnings take priority.
func road_radio(car):
	var q=packet.cfg
	meta.fork_hint=false
	var z=clampi(floori(car[0]*5./q.length),0,4)
	var name=l(q.sectors[z].name)
	var tick=int(snap.black21.rawTicks if snap.has("black21") else snap.tick)
	var cue=floori(tick/480.)
	var words=""
	var tint=AQUA
	if cue>0&&tick%480<62:
		words=[tr2("氮氣補給 +50","Nitro +50"),tr2("氮氣補給 +33","Nitro +33"),tr2("護盾啟動 3 秒","Shield for 3 s"),tr2("加速！氮氣 +18","Boost! Nitro +18")][cue%4]
		if cue>int(meta.cue):
			sound.play("lap",-4.)
			meta.cue=cue
	elif car[0]>q.length-480.:
		words=tr2("最後直線，衝！","Final push!")
		tint=LIME
	elif car[0]>=q.straight[0]-90.&&car[0]<q.straight[0]+135.:
		words=tr2("直線，開氮氣！","Straight · hit nitro!")
	else:
		for turn in [q.signature]:
			var dist=turn[0]-car[0]
			if dist>210.||dist< -turn[1]*.62:continue
			var inside=tr2("靠右","Right") if turn[2]>0 else tr2("靠左","Left")
			words=inside+"  "+tr2("貼彎心補氮氣","Apex nitro")
			tint=GOLD
		if words==""&&car[0]-q.sectors[z].at<180.:
			words=tr2("第 %d 段","Sector %d")%(z+1)
	if snap.has("fork32"):
		var fs=snap.fork32
		var id=int(fs.lanes[player])
		var found=int(fs.found)
		meta.fork_hint=fs.denied||id!=0
		if fs.denied:
			words=tr2("錯過甩尾入口","Missed the drift entry")
			for f in q.forks32:
				if !f.drift&&absf(car[0]-f.z)<90.:
					words=tr2("柵欄沒撞開","Gate held")
					break
			tint=CORAL
		elif id:
			var f=q.forks32[id-1]
			name=l(preload("res://forks32.gd").names[int(f.type)])
			words=tr2("碰到障礙，減速了","Obstacle hit") if fs.foul else (tr2("靠左閃","Dodge left") if f.obstacle>0 else tr2("靠右閃","Dodge right"))
			if !fs.foul&&car[0]>f.z+f.span*.54:words=tr2("前方匯入主線","Merging ahead")
			tint=CORAL if fs.foul else GOLD
		elif found&&snap.tick-fs.at<52&&!p.get("passages32",{}).has("%d-%d"%[q.track,found]):
			meta.fork_hint=true
			var f=q.forks32[found-1]
			name=tr2("發現密道！","Secret route!")
			words=l(preload("res://forks32.gd").names[int(f.type)])
			tint=LIME
			if meta.get("found32",0)!=found:
				meta.found32=found
				sound.play("lap",-1.)
				if pad:pad.pulse(36)
				var glow=meta.radio.create_tween()
				meta.radio.pivot_offset=meta.radio.size*.5
				glow.tween_property(meta.radio,"scale",Vector2.ONE*1.18,.14)
				glow.tween_property(meta.radio,"scale",Vector2.ONE,.28)
		else:
			for f in q.forks32:
				if f.z<car[0]||f.z-car[0]>150.:continue
				if f.hidden&&!p.get("passages32",{}).has("%d-%d"%[q.track,f.id]):continue
				meta.fork_hint=true
				name=tr2("右側密道","Right fork") if f.side>0 else tr2("左側密道","Left fork")
				words=(tr2("甩尾進入","Drift in") if f.drift else tr2("加速撞開柵欄","Smash gate"))+"  %d m"%ceili(f.z-car[0])
				tint=GOLD
	meta.radio.text=name+"   "+words if words!="" else ""
	meta.radio.modulate=tint
	meta.radio.visible=countdown< -1.&&meta.get("hit_left",0.)<=0.
func update_clean_run():
	if !meta.has("steady")||replaying:return
	# 只採 20 Hz 運算結果，不拿畫面外插值計距。
	if countdown<=0.:
		var row=snap.cars[player]
		clean_run.sample(int(snap.tick),float(row[0]),int(row[11]))
	var visible_hint=coach<0&&countdown<-.85&&(!meta.has("goal")||!meta.goal.visible)&&!meta.get("fork_hint",false)&&meta.get("hit_left",0.)<=0.
	var line=clean_run.prompt(lang==1) if visible_hint else ""
	meta.steady.visible=line!=""
	meta.steady_back.visible=meta.steady.visible
	if meta.steady.text!=line:meta.steady.text=line
	meta.steady.modulate=LIME if clean_run.note=="won"&&clean_run.last_tick<clean_run.note_until else WHITE

func render_race(dt):
	if packet.cfg.has("black21"):
		black.update_race()
		if world.ride&&world.ride.cockpit&&meta.cabin_id36!=packet.grid[player].id:
			if !DriverView.seat(self):toggle_cockpit()
	if world.ride:world.ride.names=countdown<=-.8
	if world.ride:
		var forks=world.course.forks
		var frame=snap.get("fork32",{})
		forks.lanes=frame.get("lanes",[])
		forks.current=forks.active(player)
		forks.draw_gate(self,frame)
	world.drive(pos,player,dt,mask)
	if packet.cfg.items&&is_instance_valid(pad):pad.items_tick(self,dt)
	var car=pos[player]
	if world.ride&&world.ride.cockpit:
		meta.cabin36.update_light(world.ride,car,mask)
	watch_goal(car,dt)
	if meta.has("radar"):update_navigation(car)
	if meta.has("rival_gap")&&pos.size()>1:
		var gap=car[0]-pos[1][0]
		meta.rival_gap.text=tr2("並排","Side by side") if absf(gap)<1. else (tr2("領先 %d 公尺","Ahead by %d m") if gap>0 else tr2("落後 %d 公尺","Behind by %d m"))%roundi(absf(gap))
		meta.rival_gap.modulate=WHITE if gap>=0 else Color("ff867b")
	if meta.has("hit"):
		var h=car[-1]
		var impact_text=""
		if absf(car[17])>.78:
			impact_text=tr2("柵欄沒撞開","Gate held") if snap.get("fork32",{}).get("denied",false) else tr2("撞到護欄","Hit the wall")
		elif absf(h)>=1.96:impact_text=tr2("被擦到","Side swipe")
		elif absf(absf(h)-1.)<.01:impact_text=tr2("撞到前車","Ran into the car ahead") if h<0 else tr2("被後車撞","Hit from behind")
		if !impact_text.is_empty():
			if meta.hit_left<.24:
				var side_hit=absf(h)>1.96
				# 撞護欄的聲音由 sound.drive 放
				if absf(car[17])<=.78:sound.contact(side_hit)
				if pad:pad.pulse(17 if side_hit else 29)
			meta.hit.text=impact_text;meta.hit_left=.46
		meta.hit_left=maxf(0.,meta.hit_left-dt)
		meta.hit.modulate.a=minf(1.,meta.hit_left*6.)
	if meta.has("radio"):road_radio(car)
	update_clean_run()
	if packet.cfg.items&&pad&&pad.items_banner():
		if meta.has("radio")&&!meta.fork_hint:meta.radio.visible=false
	if meta.has("lesson"):
		drill.update(snap.tick,snap.cars[player])
		meta.lesson.text="%d / %d     %s"%[drill.score,drill.bends.size(),drill.prompt(car,lang==1)]
		meta.lesson.modulate=Color("ffaf70") if drill.inside&&drill.dirty else (LIME if drill.inside&&(drill.boost if training==1 else drill.apex) else WHITE)
	meta.place.text="%d / %d"%[snap.order.find(float(player))+1,pos.size()]
	var remaining=maxi(0,int(packet.cfg.length-car[0]))
	meta.time.text=tr2("還有 %d 公尺","%d m to go")%remaining if coach>=0||meta.time.size.x<186 else tr2("%05.2f 秒   還有 %d 公尺","%05.2f s   %d m to go")%[snap.tick*.05,remaining]
	if m.has("cup37"):menu.cup.hud()
	elif snap.has("duel34"):duels.hud()
	elif snap.has("event35"):events.hud()
	elif m.has("trial35"):meta.time.text=tr2("試跑剩 %.1f 秒","Test run   %.1f s")%(float(snap.get("trial35",200))*.05)
	meta.bar.size.x=clampf((snap.tick/200. if m.has("trial35") else car[0]/packet.cfg.length)*meta.bar_w,1,meta.bar_w)
	if snap.has("black21"):
		var progress21=snap.black21
		if packet.cfg.black21.mode=="survive":
			meta.place.text="%d / %d"%[snap.order.find(float(player))+1,6-progress21.out.size()]
			meta.time.text=tr2("%.1f 秒   共 150 秒","%.1f s   of 150 s")%(progress21.rawTicks*.05)
			meta.bar.size.x=clampf(progress21.rawTicks/3000.*meta.bar_w,1,meta.bar_w)
		else:
			meta.time.text=tr2("%05.2f 秒   還有 %d 公尺","%05.2f s   %d m to go")%[progress21.rawTicks*.05,maxi(0,int(packet.cfg.length-car[0]))]
	if world.ride:
		meta.gauge.display(car,mask,dt,world.ride,countdown)
		loop.driving(car[23],bool(mask&4)&&car[2]>10,car[18],car[17],dt)
		var power=world.ride.dash
		screen_fx.set_shader_parameter("speed",clampf((car[2]-17.)/51.,0.,1.))
		screen_fx.set_shader_parameter("boost",power)
		screen_fx.set_shader_parameter("bend",clampf(world.ride.swing+.18*car[4],-.54,.54))
		screen_fx.set_shader_parameter("damage",absf(car[17]))
		if world.ride.route.night||world.ride.route.forecast:sound.wet=world.ride.route.rainfall
		sound.drive(car,mask,power,dt,countdown,snap.tick-world.course.forks.broken_at<4)
		pass_by()
	meta.launch32.text=tr2("看到「衝！」再按氮氣","Tap nitro just after GO") if coach<0&&countdown>0.&&snap.tick==0 else (tr2("完美起步！","Perfect start!") if snap.get("perfect32",false) else "")
	meta.count.text=str(int(ceil(countdown))) if countdown>0 else (tr2("衝！","GO!") if countdown>-.8 else "")
# 近身超車和被超過各有聲音。用前後距離變號判斷，離太遠的不算。
var side_by=[]
var gate_rang=false
func pass_by():
	if side_by.size()!=pos.size():side_by=[];side_by.resize(pos.size())
	for i in pos.size():
		if i==player:continue
		if world.ride&&world.course.forks.active(i)!=world.course.forks.current:continue
		var gap=pos[i][0]-pos[player][0]
		var before=side_by[i]
		side_by[i]=gap
		if before==null||countdown>0.||absf(gap)>6.||absf(pos[i][1]-pos[player][1])>4.5:continue
		if before>0.&&gap<=0.:sound.play("near_miss",-3.)
		elif before<0.&&gap>=0.:sound.play("rival_pass",-3.)
func attach_navigation(x,y,under):
	if preferences.get("mirrored",false):x=kit.right()-106.
	kit.glass(Rect2(x-4,y-4,114,114))
	meta.radar=load("res://navigator.gd").new()
	meta.radar.english=lang==1
	ui.add_child(meta.radar)
	meta.radar.position=Vector2(x,y)
	meta.radar.size=Vector2(106,106)
	meta.radar.bind(world.course,packet.cfg)
	meta.radar.refresh(pos,player)
	if !packet.cfg.has("challenge"):return
	var w=minf(300.,kit.size.x*.42)
	kit.glass(Rect2(kit.size.x*.5-w*.5,under-1,w,48))
	meta.contract=txt(kit.size.x*.5-w*.5+4,under+1,w-8,21,"",14,WHITE,false,1)
	meta.next_gate=txt(kit.size.x*.5-w*.5+4,under+22,w-8,21,"",14,AQUA,false,1)
func update_navigation(k):
	meta.radar.refresh(pos,player)
	if !meta.has("contract")||k.size()<29:return
	var q=packet.cfg.challenge
	var n=int(k[26])
	var info=mode_title(q.goal)+"    %d / %d"%[int(k[25]),q.target]
	if q.place>0:info+="   "+tr2("跑進前 %d 名","Top %d")%q.place
	meta.contract.text=info
	var text=tr2("衝向終點","Finish the race")
	var c=AQUA
	if n<q.marks.size():
		var mark=q.marks[n]
		var dist=ceili(mark[0]-k[0])
		match q.goal:
			"gate":
				text=tr2("下一道門 %d 公尺   ","Next gate in %d m   ")%maxi(0,dist)+([tr2("靠左","left"),tr2("走中間","centre"),tr2("靠右","right")][int(signf(mark[1]))+1])
			"speed":
				text=tr2("測速點 %d 公尺   時速至少 %d","Speed trap in %d m   %d km/h or more")%[maxi(0,dist),q.speed]
				c=GOLD
			"zone":
				text=tr2("甩尾區還有 %d 公尺","Drift zone in %d m")%dist if dist>0 else tr2("現在甩！   剩 %d 公尺","Drift now   %d m left")%maxi(0,int(mark[1]-k[0]))
				c=Color("daacff")
	if k[28]>0:
		text=tr2("過了！","Clear!") if k[27]>0 else tr2("沒過到","Missed")
		c=LIME if k[27]>0 else CORAL
		if !gate_rang&&k[27]>0:sound.play("lap",-3.)
	gate_rang=k[28]>0
	meta.next_gate.text=text
	meta.next_gate.add_theme_color_override("font_color",c)
func results():
	if m.has("trial35"):
		leave_race()
		return
	if ctx.out is Dictionary&&ctx.out.has("bp"):
		black.running=false
		black.results()
		return
	if !replaying:clean_run.finish(ctx.out,drive_config,DRIVE_PREFS)
	coach=-1
	sound.play("win" if ctx.out.ok else "lose")
	stock()
	if fetching.is_empty():warm_home.call_deferred()
	print("NL_RESULT ",ctx.out.time," place ",ctx.out.place," ok ",ctx.out.ok)
	if m.has("event35"):
		events.results(ctx.out)
		return
	if m.has("duel34"):
		duels.results(ctx.out)
		return
	match str(m.get("kind","")):
		"chronicle":book.results()
		"contract":tour.contract_result()
		"tour":tour.tour_results(ctx.out)
		_:menu.results(ctx.out)

# ---- 原生端 ----
func native(a):
	if !native_enabled:return
	if a.op=="ad":loop.ad_pause(true)
	post_lock.lock()
	# 離開比賽時，還沒送出的操作和開賽請求都作廢。操作只留最新一筆。
	if a.op=="stop":outbox=outbox.filter(func(v):return v.op not in ["input","hold","pause","race"])
	elif a.op=="input"&&!outbox.is_empty()&&outbox[-1].op=="input":outbox.pop_back()
	outbox.append(a)
	post_lock.unlock()
	# 暫停、開賽、存檔這些少見又要馬上到的，當場就送；每秒好幾筆的操作交給背景。
	if !post||a.op!="input":
		send_mail();flush_outbox()
# 收發在背景執行緒做。比賽時每秒二十筆狀態，在主執行緒讀檔、刪檔、解析，會讓畫面忽快忽慢。
# 規則和以前一樣：讀完才刪、讀到空的下次再讀、寫不進去要告訴玩家。沒有執行緒的環境照舊在主執行緒做。
var post:Thread
var post_lock=Mutex.new()
var send_lock=Mutex.new()
var post_on=false
var post_wait=8000
var inbox=[]
var undelivered=[]
func start_post():
	if post||!native_enabled||!OS.has_feature("threads"):return
	post_on=true;post=Thread.new();post.start(post_loop)
func stop_post():
	post_on=false
	if post:post.wait_to_finish();post=null
func post_loop():
	while post_on:
		var msg=read_mail()
		if msg is Dictionary:
			post_lock.lock();inbox.append(msg);post_lock.unlock()
		send_mail()
		OS.delay_usec(post_wait)
func _exit_tree():stop_post()
func read_mail():
	if !FileAccess.file_exists("user://nightline_out.json"):return null
	var text=FileAccess.get_file_as_string("user://nightline_out.json")
	# 這一刻讀不到就下一次再讀，不能直接刪掉，裡面可能是剛存好的成績。
	if text.is_empty():return null
	DirAccess.remove_absolute("user://nightline_out.json")
	return JSON.parse_string(text)
func send_mail():
	send_lock.lock();send_one();send_lock.unlock()
func send_one():
	post_lock.lock()
	if outbox.is_empty()||FileAccess.file_exists(REQUEST):post_lock.unlock();return
	var a=outbox.pop_front()
	post_lock.unlock()
	if put_request(JSON.stringify(a),a.op!="input"):return
	post_lock.lock();undelivered.append(a);post_lock.unlock()
# 遊戲端和原生端用一個檔案傳請求。對方拿走前一筆才放下一筆，連續送出也不會互相蓋掉。
func flush_outbox():
	if !post:send_mail()
	if undelivered.is_empty():return
	post_lock.lock();var failed=undelivered;undelivered=[];post_lock.unlock()
	# 寫不進去就是空間滿了，直接告訴玩家，不要讓畫面等到逾時。
	for a in failed:
		if a.op=="deviceCareer":received({"error":"space"})
		elif a.op not in ["input","hold","pause","stop"]:toast(tr2("手機空間滿了，先清出一點空間。","Your phone is out of storage. Free up some space first."))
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
	post_wait=1500 if current in ["race","wait"] else 8000
	var mail=[]
	if post:
		if inbox.is_empty():return
		post_lock.lock();mail=inbox;inbox=[];post_lock.unlock()
	else:
		var one=read_mail()
		if one is Dictionary:mail=[one]
	for msg in mail:take_mail(msg)
func take_mail(msg):
	match msg.get("type",""):
		"config":
			if str(msg.get("site","")).begins_with("https://"):site=msg.site
			# 只有原生端能把廣告獎勵寫進存檔時，才出現看廣告的按鈕。
			device_ads=msg.get("deviceAds",false)
			meter.enabled=msg.get("frameProbe",false)
			open_career()
		"deviceResult":received(msg.payload)
		"adReady":
			ad_loading=false
			if current=="ad_loading":yard.present_reward()
			elif current=="pool":yard.show_pool()
		"adDismissed":loop.ad_pause(false)
		"audioPause":loop.app_pause(true)
		"audioResume":
			loop.app_pause(false)
			loop.resume_playback()
		"adUnavailable":
			loop.ad_pause(false)
			ad_loading=false
			if current in ["ad_loading","pool","tuning","results"]:
				yard.ad_failed()
		"reward":
			ad_poll=0
			yard.refresh_ad()
		"message":
			# 原生端只報發生什麼事，要說什麼由這裡照玩家選的語言決定。
			var notes={
				"privacy":["隱私選項現在打不開，晚點再試。","Privacy options won’t open right now. Try again later."],
				"privacy_network":["先連上網路，再打開隱私選項。","Connect to the internet, then open the privacy options."],
				"share_failed":["打不開分享選單，照片還在遊戲相簿裡。","Could not share. Your shot is still in the album."],
				"privacy_unneeded":["你所在的地區不用另外設定廣告隱私。","Your region doesn’t need extra ad privacy settings."]}
			toast(l(notes.get(msg.get("message",""),["出了點狀況，再試一次看看。","Something went wrong. Please try again."])))
		"start":
			# 已經取消的開賽不能再把人拉進賽道。
			if current=="wait":handle_packet(msg)
		_:handle_packet(msg)
