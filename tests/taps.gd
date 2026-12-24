extends "layout.gd"
# 連點測試：每一頁的每顆按鈕，在同一個位置點第二下（隔 200 到 450 毫秒），不能按到換過來的那一頁。
# TAPS=1 GODOT=<執行檔> node tests/layout.mjs。時間用假的時鐘，用真的滑鼠事件點。
var clock=1000000
var fails={}
var taps=0
var opened={}
func at_button(b):
	var clip=clip_of(b)
	if clip:clip.ensure_control_visible(b)
	await process_frame
	var r=b.get_global_rect()
	if clip:r=r.intersection(clip.get_global_rect())
	return r.get_center() if r.size.x>6&&r.size.y>6 else null
func finger(at):
	for down in [true,false]:
		var e=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.position=at;e.global_position=at
		if down:
			var m=InputEventMouseMotion.new();m.position=at;m.global_position=at;root.push_input(m,true)
		root.push_input(e,true)
	await process_frame
func buttons():
	var top=g.sheet if is_instance_valid(g.sheet) else g.ui
	return top.find_children("*","Button",true,false).filter(func(b):return b.is_visible_in_tree()&&!b.disabled&&!b.is_queued_for_deletion())
func saying(b):return str(b.text if b.text else b.get_meta("say","")).replace("\n"," ")
# 原生端的回覆：抽獎給抽到的那份，其他給同一份存檔。開賽不回，停在準備畫面。
func answer(name):
	if !g.busy||g.current in ["wait","saving"]:return
	g.received(d.packs["drawn" if g.current=="pool" else name].duplicate(true))
	await process_frame
func open(name,cb):
	g.busy=false;g.ad_loading=false;g.black.running=false;g.replaying=true;state(name)
	g.tap_spot=Vector2(-999,-999);g.tap_from=0;g.tap_drawn=0;clock+=5000
	cb.call();clock+=5000
	for i in 2:await process_frame
func sweep(name,page,cb):
	await open(name,cb)
	var total=buttons().size();opened[page]=total
	for n in total:
		await open(name,cb)
		var list=buttons()
		if n>=list.size():break
		var b=list[n];var said=saying(b);var at=await at_button(b)
		if at==null:continue
		var before=g.current;var box=b.get_global_rect()
		g.tap_spot=Vector2(-999,-999)
		await finger(at)
		if g.tap_spot.x<0:continue
		await answer(name)
		# 按完那一刻的狀態留著，五種間隔都從這裡開始算。
		var start=clock;var mark=[g.tap_spot,g.tap_box,g.tap_from,g.tap_drawn]
		for gap in [200,260,330,400,450]:
			g.tap_spot=mark[0];g.tap_box=mark[1];g.tap_from=mark[2];g.tap_drawn=mark[3];clock=start+gap;taps+=1
			var under=null
			for x in buttons():
				var seen=x.get_global_rect();var clip=clip_of(x)
				if clip:seen=seen.intersection(clip.get_global_rect())
				if seen.has_point(at):under=x
			var same=under&&g.current==before&&under.get_global_rect().is_equal_approx(box)
			var says=saying(under) if under else ""
			var fired=[0]
			g.tap_seen=func():fired[0]+=1
			await finger(at)
			g.tap_seen=Callable()
			if !fired[0]:continue
			if !same:
				var key="%s｜%s → %s｜%s"%[page,said.left(24),g.current,says.left(24)]
				fails[key]=fails.get(key,[])+[gap]
			break
func run():
	out=arg("out");d=JSON.parse_string(FileAccess.get_file_as_string(out+"/fixture.json"))
	g=load("res://main.tscn").instantiate();g.tap_clock=func():return clock
	root.add_child(g)
	for i in 600:
		await process_frame
		if g.scene_ready:break
	g.device_ads=true
	# 反過來驗這支測試：--guard=250 是舊的保護時間，應該要抓到錯
	if arg("guard"):g.tap_guard=int(arg("guard"))
	for size in ["iPhone SE 667×375","iPhone 844×390","iPad mini 1133×744"]:
		if arg("sizes")&&!arg("sizes").split(",").has(size):continue
		var v=SIZES[size];g.kit.force=Vector2(v[0],v[1]);g.kit.force_safe=Vector4(v[2],v[3],v[4],v[5]);g.reflow()
		var was=taps
		await every_page()
		print("連點 ",size,"：",opened.size()," 頁，",taps-was," 次")
		await other_place(size)
		await safe_confirm(size)
	for key in fails:print("沒過 ",key,"  間隔 ",fails[key])
	if taps<1500:fails["點的次數太少，測試沒跑完整"]=[taps]
	print("過   每一頁的每顆按鈕連點都不會按到下一頁" if fails.is_empty() else "沒過 共 %d 處"%fails.size())
	g.loop.stop();g.quiet();await create_timer(.2).timeout;quit(1 if fails.size() else 0)
func every_page():
	var y=g.yard;var bk=g.black
	for s in ["fresh","rich"]:
		await sweep(s,"首頁 "+s,g.home)
		for x in [["賽事",g.races],["主線",g.menu.route],["每週",g.menu.listing.bind("event")],["工單",g.menu.listing.bind("tech")],["車庫",g.garage],["任務",g.tasks],["設定",g.settings],["自由跑",g.menu.free_run],["特訓",g.menu.school],["日誌",g.menu.journal],["製作",g.menu.about],["隱私",g.menu.privacy],["備份",g.menu.backup],["刪除資料",g.menu.delete_data],["觸控設定",g.menu.drive_settings],["配樂",g.menu.music_room],["新手車",g.yard.rookie],["列傳",g.book.board],["圖鑑",g.atlas.open.bind(g,"c01")],["委託",g.black.daily],["壞檔",g.menu.reset_career],["密令",g.black.hub]]:
			await sweep(s,x[0]+" "+s,x[1])
		for i in 6:await sweep(s,"收藏%d %s"%[i,s],func():y.pool=i;y.target=0;y.show_pool())
		await sweep(s,"說明 "+s,func():g.details(g.missions.m01))
	for i in 3:await sweep("rich","改裝%d"%i,func():y.slot=i;y.part_index=1;y.lock=-1;y.tuning())
	await sweep("rich","看廣告說明",y.ad_dialog)
	await sweep("rich","貼紙",y.paint_editor);await sweep("rich","外觀",y.begin_kit.bind("w01"));await sweep("drawn","抽到",y.drawn)
	for i in ["team","end","decision","legacy"]:await sweep("rich","決定 "+i,g.menu.choice.bind(i))
	await sweep("rich","黑峰島",g.menu.apex)
	for i in 2:
		await sweep("rich","巡迴 %d"%i,func():g.tour.region=i;g.tour.focus="";g.tour.tour_map())
	await sweep("rich","巡迴車",g.tour.tour_car);await sweep("rich","錄音",g.tour.transcript);await sweep("rich","巡迴說明",g.tour.tour_brief.bind(g.missions[g.C.tour[0].ids[0]]))
	await sweep("rich","挑戰賽",func():g.tour.contract_index=0;g.tour.contracts())
	await sweep("rich","列傳章節",func():g.book.person=0;g.book.open_stage(0))
	for x in [["章",func():bk.chapter(0)],["工坊",func():bk.workshop(0)],["過場",func():bk.ch=0;bk.gallery()],["線索",func():bk.ch=0;bk.choose()],["精英配件",bk.collection],["結局",bk.endings],["說明",func():bk.select(3,false,-1)]]:await sweep("rich","密令"+x[0],x[1])
	var z={"time":78.1,"place":1,"hits":3,"drift":124,"boost":0,"gold":1234,"ok":true,"first":true,"score":4,"unlock":"","earned":2,"starGain":2,"record":true,"fastest":77.1,"bonus":3600}
	for id in ["m05","t01","play5","tour11"]:
		for ok in [true,false]:await sweep("rich","成績 %s %s"%[id,ok],func():g.m=g.missions[id];g.use_loan=false;g.training=0;g.ctx.out=z.merged({"ok":ok},true);g.results())
	await sweep("rich","存不進去",func():g.unsaved={"op":"finish"};g.save_again(true))
	await sweep("rich","暫停",func():show_race(d.races[5]);g.replaying=false;g.first_race_frame=false;g.pause_race();g.paused=true)
	await sweep("rich","要離開嗎",func():show_race(d.races[5]);g.replaying=false;g.first_race_frame=false;g.pause_race();g.paused=true;g.leave_sheet())
	g.paused=false
# 換頁後馬上按別的位置，要立刻有反應。
func other_place(size):
	await open("rich",g.home)
	var b=buttons().filter(func(x):return saying(x).contains("賽事"))[0]
	var was=b.get_global_rect().get_center()
	await finger(await at_button(b));clock+=120
	var card=buttons().filter(func(x):return x.get_global_rect().get_center().distance_to(was)>200.*g.ui.scale.x)[0]
	var fired=[0]
	g.tap_seen=func():fired[0]+=1
	await finger(await at_button(card));g.tap_seen=Callable()
	if !fired[0]:fails["換頁 0.12 秒後按別的位置沒反應 "+size]=[120]
# 會丟東西或播廣告的那一顆，不會出現在剛按過的位置。拆解要按住。
func safe_confirm(size):
	for spot in [Vector2(.25,.9),Vector2(.75,.9)]:
		for x in [["看廣告",g.yard.ad_dialog,"看廣告"],["拆解",func():g.yard.slot=0;g.yard.part_index=1;g.yard.tuning();g.confirm("x",func():fails["輕點就拆掉了 "+size]=[0],g.home,"","留著",{"hold":1.,"says":["按住拆解","正在拆解…"]}),"按住拆解"],["放棄成績",func():g.unsaved={"op":"finish"};g.save_again(true),"放棄這場"]]:
			await open("rich",g.home)
			g.tap_spot=g.kit.size*spot;x[1].call()
			await process_frame
			var b=buttons().filter(func(v):return saying(v)==x[2])[0]
			if (b.get_global_rect().get_center()/g.ui.scale-g.kit.size*spot).x*(spot.x-.5)>0.:fails["%s 的按鈕疊在剛按過的位置 %s"%[x[0],size]]=[0]
			if x[0]=="拆解":
				clock+=2000;await finger(b.get_global_rect().get_center())
				for i in 5:g._process(.05)
