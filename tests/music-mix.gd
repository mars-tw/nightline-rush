# Verify the actual MP3s in an exported pack, then meter Godot's real audio buses.
extends SceneTree
var g
var meters=[]
var problems=[]
var result={"hashes":{},"levels":[],"tracks":[]}
var folder

func _initialize():call_deferred("run")
func check(ok,why):
	if !ok:
		problems.append(why)
		printerr("CHECK FAILED ",why)

func meter(label,players):
	var i=AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(i,label)
	var tap=AudioEffectCapture.new()
	tap.buffer_length=2.
	AudioServer.add_bus_effect(i,tap)
	for p in players:p.bus=label
	meters.append(tap)

func measure(tap):
	var count=tap.get_frames_available()
	if count==0:return -100.
	var values=tap.get_buffer(count)
	var power=0.
	for v in values:power+=v.length_squared()
	return snappedf(linear_to_db(maxf(.00001,sqrt(power/(count*2.)))),.1)

func hold_frame(clip,n,seconds):
	var a=clip.frames[n]
	g.snap=a;g.pos=a.cars.duplicate(true)
	g.countdown=-float(n)*.05;g.mask=int(a.mask)
	var t=0.
	while t<seconds:
		await process_frame
		var dt=minf(.10,g.get_process_delta_time())
		t+=dt
		g.render_race(dt)

func sample(clip,n,key):
	await hold_frame(clip,n,1.2)
	for tap in meters:tap.clear_buffer()
	await hold_frame(clip,n,.60)
	var levels=meters.map(measure)
	var d={"track":clip.track,"state":key,"music_dbfs":levels[0],"engine_dbfs":levels[1],"tires_dbfs":levels[2],"slip":clip.frames[n].cars[0][23]}
	print("LEVEL ",d)
	result.levels.append(d)
	check(levels[0]>-65&&levels[1]-levels[0]>=6.,"engine headroom "+key)
	if key=="drift":check(levels[2]-levels[0]>=5.,"tire headroom")
	if key=="brake":check(levels[2]-levels[0]>=3.,"braking headroom")

func run():
	folder=OS.get_cmdline_user_args()[-1]
	var clips=JSON.parse_string(FileAccess.get_file_as_string(folder+"/thumb-film.json"))
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 220:
		await process_frame
		if g.p.has("car"):break
	if g.p.is_empty():quit(2);return
	g.replaying=true;g.lang=0;g.qa_mode="tour";g.showroom=false
	var music=g.loop
	music.set_level(3)
	meter("Score",music.engines)
	meter("Motor",[g.engine])
	meter("Tires",[g.tires_audio])
	g.home()
	await create_timer(.86).timeout
	check(music.selected==0,"home")
	var start=music.engines[music.foreground].get_playback_position()
	g.garage()
	await create_timer(.13).timeout
	check(music.engines[music.foreground].get_playback_position()>start,"continuous menu playback")
	g.music_room()
	if OS.get_cmdline_user_args().has("--screens"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder+"/jukebox.png")
	for i in 4:
		g.preview_music(i)
		var stream=music.engines[music.foreground].stream as AudioStreamMP3
		check(stream!=null&&stream.loop&&stream.get_length()>60,"master "+str(i))
		var digest=HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(stream.data)
		result.hashes[music.FILES[i]]=digest.finish().hex_encode()
		await create_timer(.18).timeout
		if i==1:check(music.mixes.min()>0.&&music.mixes.max()<1.,"crossfade")
	music.set_level(0)
	check(music.engines[music.foreground].stream_paused,"music mute")
	music.set_level(3)
	music.ad_pause(true);music.app_pause(true);music.ad_pause(false)
	check(music.engines[music.foreground].stream_paused,"pause during ad")
	music.app_pause(false)
	check(!music.engines[music.foreground].stream_paused,"resume")
	g.settings()
	check(music.selected==0,"leave preview")
	g.details(g.missions.m80)
	check(music.selected==3,"rival intro")
	g.home()
	for clip in clips:
		g.ctx=clip.profile;g.p=g.ctx.p;g.track=clip.track;g.m=g.missions[clip.id]
		g.handle_packet(clip.packet)
		var expected=[2,1,2,2,1,2,2,1,3,1,1,2][int(clip.track)]
		check(music.selected==expected&&music.racing,"course "+str(clip.track))
		result.tracks.append([clip.track,music.selected])
		if clip.track in [10.,11.,8.]:
			await hold_frame(clip,0,3.)
			for state in ["straight","drift","brake"]:
				var n=0
				for a in clip.frames:
					if a.cars[0][2]<35.:continue
					if state=="straight"&&absf(a.cars[0][23])<.01&&!(int(a.mask)&12)||state=="drift"&&a.cars[0][23]>.78||state=="brake"&&int(a.mask)&4:
						n=int(a.tick);break
				check(n>0,"sample "+state)
				if n:await sample(clip,n,state)
		g.clear("results")
		check(music.selected==0&&!music.racing,"results")
		await process_frame
	result.errors=problems
	var file=FileAccess.open(folder+"/levels.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"  "));file.close()
	print("SOUNDTRACK_OK ",problems.is_empty()," ",result.levels.size()," samples")
	g.clear("wait");music.stop()
	await process_frame
	await process_frame
	quit(0 if problems.is_empty() else 1)
