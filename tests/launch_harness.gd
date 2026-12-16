extends SceneTree
# Real Godot client on a desktop test surface, with the OS switch and native mailbox redirected.
# This exercise never replaces the physical-device or Simulator gate.
var client
var folder
var fixture
var failed=false
func _initialize():call_deferred("exercise")
func check(ok,title):
	if !ok:
		failed=true
		printerr("CHECK FAILED ",title)
func incoming(msg):
	var f=FileAccess.open(folder+"/nightline_out.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(msg));f.close()
func next_command(op):
	for i in range(110):
		await process_frame
		var path=folder+"/nightline_req.json"
		if !FileAccess.file_exists(path):continue
		var msg=JSON.parse_string(FileAccess.get_file_as_string(path))
		DirAccess.remove_absolute(path)
		if msg.op==op:return msg
		check(false,"unexpected command "+msg.op)
	check(false,"missing command "+op)
	return {}
func shot(name):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder+"/"+name+".png")
	await process_frame
func exercise():
	folder=OS.get_cmdline_user_args()[-1].replace("\\","/")
	fixture=JSON.parse_string(FileAccess.get_file_as_string(folder+"/frames7.json"))
	var source=FileAccess.get_file_as_string("res://main.gd")
	source=source.replace('native_enabled=OS.get_name()=="iOS"','native_enabled=true')
	source=source.replace("user://",folder+"/")
	var code=GDScript.new()
	code.source_code=source
	if code.reload()!=OK:quit(4);return
	client=Node.new()
	client.set_script(code)
	root.add_child(client)
	await next_command("config")
	check(client.world==null&&!client.audio_ready&&client.current=="welcome","deferred 3D and sound")
	incoming({"type":"config","url":"https://example.invalid","testflight":true})
	await process_frame
	await shot("landing")
	client.beta_open()
	await next_command("betaGarage")
	incoming(fixture.initial)
	for i in 3:await process_frame
	check(client.current=="beta"&&client.beta_tickets==0,"initial beta wallet")
	client.beta_ad()
	await next_command("prepareAd")
	incoming({"type":"adUnavailable"})
	for i in 3:await process_frame
	check(!client.ad_loading&&client.beta_tickets==0,"no ticket on failed test ad")
	client.beta_ad()
	await next_command("prepareAd")
	incoming({"type":"adReady"})
	var ad=await next_command("ad")
	check(ad.get("intent")=="testflight"&&client.beta_tickets==0,"no wallet credit until callback")
	incoming(fixture.credit)
	for i in 3:await process_frame
	check(client.beta_tickets==1,"one ticket after callback")
	await shot("credited")
	client.request_beta_draw(fixture.target)
	await next_command("betaDraw")
	incoming(fixture.draw)
	for i in 3:await process_frame
	check(client.beta_car==fixture.target&&client.beta_tickets==0,"pity result can be selected")
	client.practice()
	var start=await next_command("guest")
	check(start.get("car")==fixture.target&&client.world!=null,"load before starting the trial")
	incoming(fixture.practice)
	var first=await next_command("input")
	check(first.get("ready",false)&&client.pad!=null&&!client.first_race_frame,"first presented frame precedes the start message")
	await shot("race")
	client.stop_race()
	await next_command("stop")
	check(client.current=="beta","return to test garage")
	client.beta_close()
	check(client.current=="welcome","exit to title")
	client.practice()
	client.cancel_load()
	await next_command("stop")
	for i in 5:await process_frame
	check(client.current=="welcome"&&!FileAccess.file_exists(folder+"/nightline_req.json"),"cancel prevents stale starts")
	client.loop.stop()
	print("BOOT_AND_REWARD_FLOW ",!failed)
	await create_timer(.2).timeout
	quit(1 if failed else 0)
