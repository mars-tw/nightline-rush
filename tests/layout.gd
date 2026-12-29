extends SceneTree
# 由 layout.mjs 啟動。把每一頁在每種螢幕上排出來，量真正的點數。平板整體放大 1.25 倍，量的時候換算回點。
const SIZES={"iPhone SE 667×375":[667,375,0,0,0,0],"iPhone 844×390":[844,390,47,0,47,21],"iPhone 932×430":[932,430,59,0,59,21],"小 Android 640×360":[640,360,0,0,0,0],"iPad mini 1133×744":[1133,744,0,24,0,20],"iPad 1024×768":[1024,768,0,24,0,0],"iPad 1366×1024":[1366,1024,0,24,0,20]}
var g
var d
var out=""
var size_name=""
var zoom=1.
var result={"sizes":[],"pages":0,"buttons":0,"labels":0,"least_font":99,"least_button":[999.,999.],"least_gap":999.,"home":0,"issues":[],"words":[]}
func arg(name):
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+name+"="):return a.trim_prefix("--"+name+"=")
	return ""
func _initialize():
	process_frame.connect(func():RenderingServer.frame_post_draw.emit())
	run.call_deferred()
func bad(kind,page,text,more=""):
	result.issues.append({"kind":kind,"page":page,"size":size_name,"lang":g.lang,"text":str(text),"more":str(more)})
func rect(c):return Rect2(c.get_global_rect().position/g.ui.scale,c.get_global_rect().size/g.ui.scale)
func clip_of(c):
	var p=c.get_parent()
	while p&&p!=g.ui:
		if p is ScrollContainer:return p
		p=p.get_parent()
	return null
func inside(child,parent):
	var p=child
	while p:
		if p==parent:return true
		p=p.get_parent()
	return false
func text_box(l):
	# 字真正佔的範圍
	var r=rect(l)
	var font=l.get_theme_font("font");var sz=l.get_theme_font_size("font_size")
	var lines=maxi(1,l.get_line_count())
	var w=0.
	for part in str(l.text).split("\n"):w=maxf(w,font.get_string_size(part,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x)
	var h=lines*font.get_height(sz)+(lines-1)*l.get_theme_constant("line_spacing")
	if l.autowrap_mode!=TextServer.AUTOWRAP_OFF:w=minf(w,r.size.x)
	var at=r.position
	if l.horizontal_alignment==1:at.x+=(r.size.x-w)*.5
	elif l.horizontal_alignment==2:at.x+=r.size.x-w
	at.y+=(r.size.y-h)*.5 if l.vertical_alignment==1 else 0.
	return Rect2(at,Vector2(w,h))
func look(page):
	for i in 3:await process_frame
	result.pages+=1
	var screen=Rect2(Vector2.ZERO,g.kit.size)
	var safe=Rect2(g.kit.safe.x,g.kit.safe.y,g.kit.size.x-g.kit.safe.x-g.kit.safe.z,g.kit.size.y-g.kit.safe.y)
	var cover=g.sheet if is_instance_valid(g.sheet) else null
	var keys=[];var labels=[]
	for c in g.ui.find_children("*","",true,false):
		if !c.is_visible_in_tree()||c.is_queued_for_deletion():continue
		if cover&&!inside(c,cover):continue
		var over=c.get_parent()
		while over&&over!=g.ui&&!over.has_meta("toast"):over=over.get_parent()
		if over&&over!=g.ui:
			result.words.append({"lang":g.lang,"page":page,"text":c.text})
			if c is Label&&text_box(c).size.y>over.size.y+2:bad("內容比面板高",page,c.text,over.size)
			continue
		if c is Button:keys.append(c)
		elif c is Label&&!str(c.text).strip_edges().is_empty():labels.append(c)
	var spots=[]
	for b in keys:
		var r=rect(b);var name=b.text if b.text else str(b.get_meta("say",""))
		result.buttons+=1
		if b.text:result.words.append({"lang":g.lang,"page":page,"text":b.text})
		var w=r.size.x*zoom;var h=r.size.y*zoom
		result.least_button=[minf(result.least_button[0],w),minf(result.least_button[1],h)]
		if w<47.9||h<47.9:bad("按鈕太小",page,name,"%.0f×%.0f"%[w,h])
		var clip=clip_of(b)
		var seen=r
		if clip:
			var frame=rect(clip)
			if r.position.x<frame.position.x-1||r.end.x>frame.end.x+1:bad("按鈕左右出界",page,name,str(r)+" 框 "+str(frame))
			seen=r.intersection(frame)
			if seen.size.y<4:seen=Rect2()
		elif !safe.grow(1.).encloses(r):bad("按鈕出界",page,name,str(r))
		if b.text:
			var font=b.get_theme_font("font");var sz=b.get_theme_font_size("font_size")
			result.least_font=minf(result.least_font,sz*zoom)
			if sz*zoom<11:bad("字太小",page,name,sz*zoom)
			var room=r.size.x-16.
			var need=0.
			var lines=0
			for part in b.text.split("\n"):
				var wide=font.get_string_size(part,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
				lines+=ceili(maxf(1.,wide)/maxf(1.,room)-.001) if b.autowrap_mode!=TextServer.AUTOWRAP_OFF else 1
				need=maxf(need,wide)
			if b.autowrap_mode==TextServer.AUTOWRAP_OFF&&need>room+1:bad("按鈕切字",page,name,"要 %.0f 有 %.0f"%[need,room])
			if lines*font.get_height(sz)>r.size.y+1:bad("按鈕切字",page,name,"%d 行放不進 %.0f"%[lines,r.size.y])
		if seen.has_area():spots.append([b,seen,name])
	for i in spots.size():
		for j in range(i+1,spots.size()):
			var a=spots[i][1];var b=spots[j][1]
			if clip_of(spots[i][0])!=clip_of(spots[j][0])&&(clip_of(spots[i][0])||clip_of(spots[j][0])):
				if a.grow(-1).intersects(b.grow(-1)):bad("按鈕重疊",page,spots[i][2],spots[j][2])
				continue
			var dx=maxf(maxf(a.position.x-b.end.x,b.position.x-a.end.x),0.);var dy=maxf(maxf(a.position.y-b.end.y,b.position.y-a.end.y),0.)
			var gap=maxf(dx,dy)*zoom
			if dx==0.||dy==0.:
				result.least_gap=minf(result.least_gap,gap)
				if gap<7.9:bad("按鈕太近" if gap>0 else "按鈕重疊",page,spots[i][2],spots[j][2]+" 隔 %.1f"%gap)
	var texts=[]
	for l in labels:
		result.labels+=1
		result.words.append({"lang":g.lang,"page":page,"text":l.text})
		var sz=l.get_theme_font_size("font_size")*zoom
		result.least_font=minf(result.least_font,sz)
		if sz<11:bad("字太小",page,l.text,sz)
		var box=text_box(l);var r=rect(l)
		if l.autowrap_mode==TextServer.AUTOWRAP_OFF&&box.size.x>r.size.x+1.5&&l.text_overrun_behavior==TextServer.OVERRUN_NO_TRIMMING&&l.clip_text:bad("切字",page,l.text,"要 %.0f 有 %.0f"%[box.size.x,r.size.x])
		if l.autowrap_mode==TextServer.AUTOWRAP_OFF&&l.text_overrun_behavior!=TextServer.OVERRUN_NO_TRIMMING&&box.size.x>r.size.x+1.5:bad("標題放不下",page,l.text,"要 %.0f 有 %.0f"%[box.size.x,r.size.x])
		if l.autowrap_mode!=TextServer.AUTOWRAP_OFF&&box.size.y>r.size.y+3:bad("切字",page,l.text,"要高 %.0f 有 %.0f"%[box.size.y,r.size.y])
		var clip=clip_of(l)
		var seen=box
		if clip:
			seen=box.intersection(rect(clip))
			if box.position.x<rect(clip).position.x-2||box.end.x>rect(clip).end.x+2:bad("文字左右出界",page,l.text)
		elif !Rect2(safe.position,safe.size).grow(2.).encloses(box):bad("文字出界",page,l.text,str(box))
		if seen.size.y>4:texts.append([l,seen])
		# 容器裡的內容不能比面板高
		var holder=l.get_parent()
		while holder&&holder!=g.ui&&!(holder is ScrollContainer):
			if holder.has_meta("seat")&&holder.size.y>holder.get_meta("seat").size.y+2:bad("內容比面板高",page,l.text,"%.0f 塞進 %.0f"%[holder.size.y,holder.get_meta("seat").size.y]);break
			holder=holder.get_parent()
	for i in texts.size():
		for j in range(i+1,texts.size()):
			if texts[i][1].grow(-2).intersects(texts[j][1].grow(-2)):bad("文字重疊",page,texts[i][0].text,texts[j][0].text.left(40))
		for s in spots:
			if !inside(texts[i][0],s[0])&&texts[i][1].grow(-2).intersects(s[1].grow(-1)):bad("文字被按鈕蓋住",page,texts[i][0].text,s[2].left(30))
	for s in spots:
		var p=s[0].get_parent()
		while p&&p!=g.ui&&!(p is ScrollContainer):
			if p.has_meta("seat")&&p.size.y>p.get_meta("seat").size.y+2:bad("內容比面板高",page,s[2],"%.0f 塞進 %.0f"%[p.size.y,p.get_meta("seat").size.y]);break
			p=p.get_parent()
func state(name):
	g.busy=false;g.ctx=d.packs[name].duplicate(true);g.p=g.ctx.p
	g.world.finishes21=g.p.get("campaign21",{}).get("finishes",{})
func show_race(r):
	g.m=g.missions[r.id];g.mode=g.m.kind;g.track=int(r.track);g.training=int(r.training);g.replaying=true
	g.black.running=r.label.begins_with("bp")
	g.handle_packet(r.start.duplicate(true));g.countdown=-1.
	for f in r.frames:
		g.snap=f;g.pos=f.cars.duplicate(true);g.render_race(.05)
	# 倒數時中間是大數字，名字要先收起來。
	g.countdown=2.;g.render_race(.05)
	for car in g.world.vehicles:
		var name_tag=car.get_node_or_null("RacerTag")
		if name_tag&&name_tag.visible:bad("倒數時還有名字","比賽 "+r.label,name_tag.text)
	g.countdown=-1.;g.render_race(.05)
	names_ok(r)
	# 起跑那一刻五台車最擠，名字最容易疊
	g.pos=r.start.initial.cars.duplicate(true);g.world.ride.init_done=false
	for n in 30:g.render_race(.05)
	names_ok(r)
func names_ok(r):
	# 車手名字：看得到的就要看得清楚，遠的不顯示。
	var eye=g.world.camera;var shown=[]
	for i in g.world.vehicles.size():
		var tag=g.world.vehicles[i].get_node_or_null("RacerTag")
		if !tag||!tag.visible||!g.world.vehicles[i].visible:continue
		var reach=-eye.to_local(tag.global_position).z
		var points=tag.font_size*tag.pixel_size/(reach*2.*tan(deg_to_rad(eye.fov*.5)))*g.kit.size.y*zoom
		result.least_font=minf(result.least_font,points)
		if points<11.:bad("車手名字太小","比賽 "+r.label,tag.text,"%.1f"%points)
		var s=eye.unproject_position(tag.global_position);var wide=tag.font.get_string_size(tag.text,HORIZONTAL_ALIGNMENT_LEFT,-1,tag.font_size).x*points/zoom/tag.font_size   # 位置用介面點數，字高也要換回介面點數
		var box=Rect2(s.x/eye.get_viewport().size.y*g.kit.size.y-wide*.5,s.y/eye.get_viewport().size.y*g.kit.size.y-points/zoom*.5,wide,points/zoom)
		for other in shown:if other.intersects(box):bad("車手名字疊在一起","比賽 "+r.label,tag.text)
		shown.append(box)
		if g.pos[i][0]-g.pos[g.player][0]>26.5:bad("遠處還掛著名字","比賽 "+r.label,tag.text)
func run():
	out=arg("out");d=JSON.parse_string(FileAccess.get_file_as_string(out+"/fixture.json"))
	g=load("res://main.tscn").instantiate();g.set("tap_guard",0);root.add_child(g)
	for i in 600:
		await process_frame
		if g.scene_ready:break
	g.device_ads=true;g.replaying=true
	for name in SIZES:
		if arg("sizes")&&!arg("sizes").split(",").has(name):continue
		size_name=name;result.sizes.append(name)
		var v=SIZES[name]
		g.kit.force=Vector2(v[0],v[1]);g.kit.force_safe=Vector4(v[2],v[3],v[4],v[5]);g.reflow()
		zoom=1.25 if g.kit.roomy else 1.
		for lang in 2:
			g.lang=lang
			await walk()
	var f=FileAccess.open(out+"/layout.json",FileAccess.WRITE);f.store_string(JSON.stringify(result));f.close()
	g.loop.stop();g.quiet();await create_timer(.2).timeout;quit()
func walk():
	for s in ["fresh","mid","rich"]:
		state(s)
		g.home();await look("首頁 "+s)
		if s=="fresh":result.home=g.ui.find_children("*","Button",true,false).filter(func(b):return b.is_visible_in_tree()&&!b.disabled).size()
		for x in [["賽事",g.races],["主線",g.menu.route],["每週",g.menu.listing.bind("event")],["工單",g.menu.listing.bind("tech")],["支線",g.menu.listing.bind("side")],["指定車款",g.menu.listing.bind("car")],["車庫",g.garage],["任務",g.tasks],["設定",g.settings],["製作",g.menu.about],["隱私",g.menu.privacy],["紀錄",g.menu.journal],["配樂",g.menu.music_room],["觸控",g.menu.drive_settings],["備份",g.menu.backup],["刪除",g.menu.delete_data],["壞檔",g.menu.reset_career],["特訓",g.menu.school],["巡迴",g.tour.tour_map],["巡迴車",g.tour.tour_car],["挑戰賽",g.tour.contracts],["列傳",g.book.board],["新手車",g.yard.rookie],["圖鑑",g.atlas.open.bind(g,"c01")],["密令",g.black.hub],["委託",g.black.daily]]:
			x[1].call();await look(x[0]+" "+s)
		for i in 6:g.yard.pool=i;g.yard.target=0;g.yard.show_pool();await look("收藏%d %s"%[i,s])
		for i in 4:
			var id=["play0","play5","play3","play4"][i]
			for n in [0,9,15]:g.track=n;g.details(g.missions[id]);await look("自由跑 "+id)
		g.track=0
		for i in 9:g.yard.slot=i;g.yard.part_index=99;g.yard.tuning();await look("改裝%d %s"%[i,s])
		for id in ["m01","m24a","s000","t00","a010","vw010","ex01"]:
			if g.missions.has(id)&&(id!="vw010"):g.details(g.missions[id]);await look("說明 %s %s"%[id,s])
	state("rich")
	g.yard.ad_dialog();await look("看廣告說明")
	g.menu.apex();await look("黑峰島");g.menu.listing("special");await look("特別賽")
	for k in ["team","end","decision","legacy"]:g.menu.choice(k);await look("決定 "+k)
	g.yard.paint_editor();await look("貼紙");g.yard.begin_kit("w01");await look("外觀")
	for v in g.C.missions:
		if v.kind in ["car","event"]&&v.stage==0||v.kind in ["special","apex"]:g.details(v);await look("說明 "+v.id)
	for i in 80:
		if i%7==0:g.details(g.missions[g.C.missions.filter(func(v):return v.kind=="main")[i].id]);await look("說明 主線%d"%i)
	for i in 3:
		g.tour.region=i;g.tour.focus="";g.tour.tour_map();await look("巡迴 %d"%i);g.tour.tour_car();await look("巡迴車 %d"%i);g.tour.transcript();await look("錄音 %d"%i)
		for id in g.C.tour[i].ids:g.tour.tour_brief(g.missions[id]);await look("巡迴說明 "+id)
		g.tour.contract_index=i;g.tour.contracts();await look("挑戰賽 %d"%i)
	for i in 16:
		g.book.person=i
		for j in [0,3]:g.book.open_stage(j);await look("列傳 %d-%d"%[i,j])
	g.book.epilogue();await look("終章")
	for i in g.p.cars.size():
		if i%6==0:g.yard.car_index=i;g.yard.car_page();await look("車庫 "+g.p.cars[i])
	for i in 5:g.atlas.select_group(i);await look("圖鑑 %d"%i)
	for i in 8:
		g.black.chapter(i);await look("密令章 %d"%i);g.black.workshop(i);await look("工坊 %d"%i);g.black.ch=i;g.black.gallery();await look("過場 %d"%i);g.black.ch=i;g.black.choose();await look("線索 %d"%i)
	g.black.ch=0;g.black.collection();await look("精英配件");g.black.endings();await look("結局")
	for i in 80:
		if i%3==0:g.black.select(i,false,-1);await look("密令說明 %d"%i)
		if i%10==9:g.black.select(i,true,-1);await look("精英說明 %d"%i)
	for i in 3:g.black.select(int(g.p.campaign21.daily.jobs[i].level),false,i);await look("委託說明")
	for i in [0,33,66,79]:
		g.black.select(i,false,-1);g.black.talk(g.C.black21.stages[i].lines.map(func(s):return [i%16,g.l(s),0]),g.black.hub);await look("對話 %d"%i);g.black.skip()
	g.black.ch=2;g.black.show_film(3,g.black.hub);await look("過場影片");g.black.film.finish()
	state("drawn");g.yard.drawn();await look("抽到")
	state("rich");g.yard.pool=5;g.ctx.out=["metal5","metal3"];g.yard.drawn();await look("抽到貼紙")
	# 成績頁
	var z={"time":78.123,"place":2,"hits":13,"drift":1240,"boost":0,"gold":12345,"ok":true,"first":true,"score":4,"unlock":"","earned":2,"starGain":2,"record":true,"fastest":77.123,"bonus":3600}
	for id in ["m01","m05","ex02","t01","play5","tour11","tour14","heat0","crown1","d003","d154"]:
		for ok in [true,false]:
			if !g.missions.has(id):continue
			state("rich");g.m=g.missions[id];g.use_loan=false;g.training=0;g.black.running=false;g.ctx.out=z.merged({"ok":ok,"place":1 if ok else 6,"unlock":g.m.prize if ok&&g.m.get("prize") else ""},true);g.results();await look("成績 %s %s"%[id,ok])
	# 主線大關：車、券、配件一次拿最多的樣子
	state("rich");g.m=g.missions.m10;g.ctx.out=z.duplicate();g.gained={"cars":["story0"],"parts":[g.p.parts[0]],"wallet":[0,3,1,0],"metal":4};g.results();await look("成績 拿到新車");g.gained={}
	for i in [0,4,9,33,79]:
		for reason in ["","boxed","cargo","drift"]:
			state("rich");g.black.index=i;g.black.ch=int(i/10.);g.black.elite=false;g.black.job=-1
			g.black.last_reply={"bp":{"distance":1234,"reason":reason},"time":123.4,"place":2,"gold":2345,"metal":12,"stars":3,"ok":reason=="","first":true,"evidence":1,"cosmetic":1}
			g.black.summary();await look("密令成績 %d %s"%[i,reason])
	# 比賽畫面：平常、暫停、離開
	for r in d.races:
		state("rich");show_race(r);await look("比賽 "+r.label)
	state("fresh");g.coach=0;show_race(d.races[5])
	for i in 4:g.coach=i;g.mask=0;g.teach(0.);await look("教學 %d"%i)
	g.coach=-1;g.replaying=false;g.first_race_frame=false;g.pause_race();g.paused=true;await look("暫停");g.leave_sheet();await look("要離開嗎")
	g.replaying=true;g.paused=false;g.black.running=false;g.training=0;g.packet={}
	state("rich");g.m=g.missions.m01;g.connect_race();await look("準備賽道")
	for reason in ["save","funds","tickets","rotation","backup","invalid"]:g.home();g.received({"error":reason});await look("訊息 "+reason);g.msg_serial+=1
