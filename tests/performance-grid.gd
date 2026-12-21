# SPDX-License-Identifier: AGPL-3.0-only
# Real wall-clock intervals on the current renderer. No fixed fps, movie writer or frame interpolation benchmark.
extends SceneTree
var g
func _initialize():call_deferred("run")
func run():
	var args=OS.get_cmdline_user_args()
	var path=args[-1]
	var f=JSON.parse_string(FileAccess.get_file_as_string(path+"/fleet.json"))
	var c=f.clips[0]
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 240:
		await process_frame
		if g.p.has("car"):break
	if g.p.is_empty():quit(2);return
	g.replaying=true;g.lang=0;g.qa_mode="tour";g.showroom=false
	g.ctx=c.profile;g.p=g.ctx.p
	g.m=g.missions.play5;g.track=c.track
	g.handle_packet(c.start)
	g.native_enabled=true
	g.fit_camera()
	g.native_enabled=false
	g.meter.enabled=true
	g.meter.start(g.world.vehicles)
	if !g.meter.armed:quit(3);return
	var start=Time.get_ticks_usec()
	var previous=start
	var all_six=0
	var sampled=0
	for i in 4000:
		var t=Time.get_ticks_usec()
		var n=int((t-start)/50000.)%c.frames.size()
		var a=c.frames[n]
		g.snap=a;g.pos=a.cars.duplicate(true);g.mask=int(a.mask);g.countdown=-(t-start)/1000000.
		g.render_race(minf(.10,maxf(.001,(t-previous)*.000001)))
		previous=t
		await RenderingServer.frame_post_draw
		var ended=Time.get_ticks_usec()
		if ended-start>=2000000:
			sampled+=1
			if g.world.vehicles.all(func(x):return x.visible):all_six+=1
		if g.meter.tick(g.world.vehicles,ended):
			var r=g.meter.last_report
			r.renderer=RenderingServer.get_video_adapter_name()
			r.viewport=str(g.vp.size);r.six_frames=all_six;r.sampled=sampled
			r.device_test=false
			print("FRAME_RESULT ",JSON.stringify(r))
			g.lab_readout()
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(path+"/desktop-times.png")
			g.clear("wait");g.loop.stop();g.queue_free()
			await process_frame
			await create_timer(.36).timeout
			quit(0 if all_six>0 else 5);return
		await process_frame
	quit(4)
