# SPDX-License-Identifier: AGPL-3.0-only
# Campaign navigation owns no inventory. Every award goes through the career transaction.
extends RefCounted
const FILM=preload("res://black21_film.gd")
const INK=Color("07101e")
const NAVY=Color("111e33")
const GOLD=Color("ffc468")
const CYAN=Color("64edee")
const LIME=Color("d3f957")
const DIM=Color("93a9c6")
const BRICK=Color("4d2630")
const CREAM=Color("f4f6fd")
var g
var k:
	get:return g.kit
var ch=0
var index=0
var job=-1
var elite=false
var running=false
var loan=true
var pair=["c01","c04"]
var film=FILM.new()
var lines=[]
var line=0
var auto=false
var clock=0.
var after=Callable()
var speaking=false
var display
var switched=false
var style=0
var outro=-1
var in_gallery=false
var last_reply={}
var met=false
var db:
	get:return g.C.black21
var save:
	get:return g.p.campaign21
func t(a,b):return g.tr2(a,b)
func l(v):return g.l(v)
func val(dict,i):return int(dict.get(str(int(i)),0))
func has(arr,i):
	for v in arr:
		if int(v)==i:return true
	return false
func sum_stars():
	var s=0
	for v in save.stars.values():s+=int(v)
	return s
func count(chapter):
	var n=0
	for i in 10:
		if val(save.stars,chapter*10+i)>0:n+=1
	return n
func can(i):
	if i>0&&val(save.stars,i-1)==0:return false
	return i%10<=4||val(save.choice,floori(i/10.))>0
func unlocked_movie(which):
	return can(ch*10+[0,4,9,9][which])&&(which<3||has(save.built,ch))
func portrait(who,emotion):
	var sprite=AtlasTexture.new()
	sprite.atlas=load("res://art/black21/cast%d.png"%floori(who/4.))
	var box=Vector2(sprite.atlas.get_size())*.25
	sprite.region=Rect2(box*Vector2(emotion,who%4)+Vector2.ONE*2.,box-Vector2.ONE*4.)
	sprite.filter_clip=true
	return sprite
func face(parent,who,emotion,size):return k.picture(parent,portrait(who,emotion),size)
func title(page,text,exit_to):
	speaking=false
	g.clear(page,true)
	k.frame(text,exit_to)
# 還沒過的第一關。全部過完回傳 80。
func frontier():
	for i in 80:
		if val(save.stars,i)==0:return i
	return 80
func stage_name(i):return t("第 %d 章第 %d 關   ","Chapter %d, stage %d   ")%[int(i/10.)+1,int(i)%10+1]+l(db.stages[i].title)
func resume(i):
	index=i;ch=floori(i/10.);elite=false;job=-1;loan=true;pair=["c01","c04"]
	if can(i):launch()
	else:choose()
func enter():
	running=false
	if save.stars.is_empty()&&save.seen.is_empty()&&!met:
		met=true
		talk(db.prologue,hub)
	else:hub()
func hub():
	job=-1;elite=false;outro=-1;running=false;in_gallery=false
	title("bp_hub",t("黑峰密令   過 %d / 80","Black Apex   %d / 80")%save.stars.size(),g.menu.route)
	var box=k.scroll(null,k.GAP,k.body)
	var n=frontier()
	if n<80:k.card(box,t("接著跑","Continue"),stage_name(n),select.bind(n,false,-1),null,"","main",20,62)
	var list=k.grid(box,2 if k.body.size.x<760 else 4)
	for i in 8:
		var act=db.acts[i]
		var open=can(i*10)
		k.card(list,t("第 %d 章   ","Chapter %d   ")%(i+1)+(l(act.name) if open else t("先過上一章","Clear the last one")),l(act.mode),chapter.bind(i) if open else null,LIME if count(i)==10 else CYAN,"%d / 10"%count(i),"plain",15,58)
	var row=k.grid(box,2 if k.body.size.x<760 else 4)
	k.key(row,t("午夜委託 %d / 3","Night jobs %d / 3")%save.daily.won.size(),daily,"gold" if save.daily.won.size()<3&&save.stars.size()>0&&n==80 else "plain",15)
	k.key(row,t("組裝工坊","Workshop"),workshop.bind(mini(7,floori(save.stars.size()/10.))),"plain",15)
	k.key(row,t("證物與過場","Clues and scenes"),gallery,"plain",15)
	k.key(row,t("最終決定","Final call"),endings if val(save.stars,79)>0 else null,"plain",15)
func chapter(n):
	ch=n;job=-1;elite=false;in_gallery=false
	var act=db.acts[ch]
	title("bp_chapter",t("第 %d 章   ","Chapter %d   ")%(ch+1)+l(act.name),hub)
	var r=k.side(.40,240.)
	var list=k.scroll(null,k.GAP,k.rest(r))
	for j in 10:
		var i=ch*10+j
		var stars=val(save.stars,i)
		k.card(list,"%d   "%(j+1)+l(db.stages[i].title),(k.stars(stars)+"   "+l(db.pieces[j])) if stars>0 else (t("過關送：","Clear for: ")+l(db.pieces[j]) if can(i) else t("還沒開","Locked")),select.bind(i,false,-1) if can(i) else null,LIME if stars>0 else CYAN,"","plain",15,54)
	k.say(list,t("十關都過了，就開放三場精英挑戰","Clear all ten to open three elite trials"),13,DIM)
	for h in 3:
		var i=ch*10+[3,7,9][h]
		k.card(list,t("精英第 %d 關","Elite stage %d")%(i%10+1),t("可能掉：","Can drop: ")+l(db.parts[3*ch+h].name),select.bind(i,true,-1) if count(ch)==10 else null,GOLD,t("有了","Owned") if has(save.collection,i) else "","plain",15,54)
	var box=k.panel(r,8)
	var row=k.line(box)
	face(row,2*ch,0,64);face(row,2*ch+1,1,64)
	var words=k.scroll(box,8)
	k.say(words,g.namecar(act.car),17)
	k.say(words,t("零件 %d / 10，集滿就能組這台車","Parts %d / 10. Collect all to build it")%count(ch),14,GOLD)
	k.say(words,l(act.proof) if has(save.evidence,ch) else t("第 8 關穿過金色掃描門，就會拿到證據","Drive through the gold gate in stage 8 for a clue"),14,CYAN)
	k.key(box,t("看零件和組車","Parts and build"),workshop.bind(ch),"plain",15)
	var decided=val(save.choice,ch)
	k.key(box,(t("線索：","Lead: ")+l(act.options[decided-1])) if decided else t("線索：過第 5 關再選","Lead: choose after stage 5"),choose if val(save.stars,ch*10+4)>0 else null,"plain",14)
func daily():
	title("bp_daily",t("午夜委託","Night jobs"),hub)
	var box=k.scroll(null,k.GAP,k.body)
	k.say(box,t("每天半夜 12 點換三件新委託（台灣時間）。每件至少有 1,700 金幣和 6 份材料，跑完依時間結算。","Three new jobs at midnight, Taiwan time. Each clear pays at least 1,700 credits and 6 materials, based on race time."),15,GOLD)
	for n in 3:
		var j=save.daily.jobs[n]
		var i=int(j.level)
		var done=has(save.daily.won,n)
		k.card(box,l(db.acts[i/10].mode)+"   "+l(g.C.places[j.track]),t("雨天","Rain") if int(j.seed)%2||int(j.track) in [10,13,15,16,17] else t("乾地","Dry"),null if done else select.bind(i,false,n),LIME if done else GOLD,t("領過了","Claimed") if done else t("接","Accept"),"plain",17,62)
	if save.daily.won.size()==3:k.say(box,t("今天的委託都跑完了。","Today’s jobs are done."),16,LIME)
func select(i,e=false,d=-1):
	index=i;ch=floori(i/10.);elite=e;job=d;loan=true
	pair=["c01","c04"]
	brief()
func choose():
	title("bp_choice",t("選一條線索追","Choose a lead"),chapter.bind(ch))
	var act=db.acts[ch]
	var box=k.scroll(null,10,k.body)
	k.say(box,t("這會決定第 8 關的金色掃描門在左邊還是右邊，之後可以改。","This decides which side the gold gate in stage 8 is on. You can change it later."),14,DIM)
	var row=k.grid(box,2)
	for j in 2:
		var v=k.panel(row,8)
		var top=k.line(v)
		face(top,ch*2+j,1,72)
		k.say(top,l(g.C.npc[ch*2+j].name),17,CYAN)
		k.say(v,l(act.leads[j]),15)
		k.key(v,l(act.options[j]),send.bind({"type":"choice","index":ch*10+4,"option":j+1},chapter.bind(ch) if val(save.stars,ch*10+5)>0 else select.bind(ch*10+5,false,-1)),"plain",16,54)
func send(req,cb):
	if g.busy:return
	req.op="bp"
	g.act(req,cb)
func step_index():
	if !(index in [19,79]):return 0
	return int(save.series.get(("e" if elite else "n")+str(index),0))
func mode():
	if ch==6:return [0,3,4,5,2,0,1,3,4,0][index%10]
	return ch
func route():
	if job>=0:return int(save.daily.jobs[job].track)
	if index==79:return [8,15,8][step_index()]
	if index==19:return [1,13,14][step_index()]
	return int(db.stages[index].track)
func route_scale():
	var old=1880+step_index()*185 if index in [19,79] else 3050+160*(index%10%4)+ch*45
	return float(g.C.roads.lengths[route()])/old
func objective():
	match mode():
		0:return t("時速 87 以上，衝過至少一道藍門。被兩台車夾住，五秒開不動就失敗。","Hit at least one blue gate at 87 km/h or more. If two cars pin you for five seconds, you fail.")
		1:return t("前三格是我方。名次換分數：10、7、5、3、2、1。過線時我方總分要比較高，平手就看誰拿第一。","Slots 1–3 are our team. Places score 10/7/5/3/2/1. Have more points at the line. If it’s a tie, whoever is first wins.")
		2:return t("每 30 秒淘汰最後一名。撐過五輪，留到最後就贏。","Last place is cut every 30 seconds. Survive all five and be the last one running.")
		3:return t("時間內送到，貨物完整度至少剩 %d%%。追撞、擦撞都會扣。","Deliver in time with at least %d%% of the cargo intact. Every bump costs you.")%(74 if elite else 55)
		4:return t("跑到一半會自動換第二台車，計時停 1.2 秒。兩台接力，跑進前 %d 名。","You switch to the second car automatically at halfway. The timer pauses for 1.2s. Finish in the top %d.")%(2 if elite else 3)
		5:return [t("把時速拉到 %d km/h","Reach %d km/h")%(239 if elite else 210),t("時速 80 以上，在直線踩一次煞車。","Tap the brake once on a straight, above 80 km/h."),t("整場甩尾加起來滿 %d 公尺","Drift %d m in total")%(10*ceili((24 if elite else 11)*route_scale())),t("測抓地力，整場最多碰 %d 次。","Grip test. No more than %d hits.")%ceili((4 if elite else 7)*route_scale())][index%10%4]
	return t("一對一，贏過軒割。","One on one. Beat Xuan.") if index==79&&step_index()==2 else (t("拿第一。","Take first place.") if elite else t("衝出黑峰車隊，跑進前三名。","Break through the Black Apex grid. Finish top three."))
func brief():
	var act=db.acts[ch]
	title("bp_brief",(t("精英   ","Elite   ") if elite else (t("午夜委託   ","Night job   ") if job>=0 else ""))+stage_name(index),daily if job>=0 else chapter.bind(ch))
	g.menu.scene(route())
	var r=k.side(.44)
	var left=k.scroll(null,8,k.rest(r))
	var who=ch*2+1 if ch<7 else [10,11,12,13,14,10,11,13,14,15][index%10]
	var top=k.line(left,12)
	face(top,who,1,84)
	var words=k.stack(top,2)
	k.say(words,l(g.C.npc[who].name)+t("，%d 號車",", car %d")%int(g.C.npc[who].number),16,GOLD)
	k.say(words,l(g.C.places[route()])+"   "+l(db.acts[mode()].mode)+(t("   第 %d 場，共 3 場","   Race %d of 3")%(step_index()+1) if index in [19,79] else ""),14,CYAN)
	var length=int(g.C.roads.lengths[route()])
	var limit=150 if mode()==2 else mini(240,ceili(length/(55. if elite else 50.))+(7 if mode()==3 else 12))
	k.say(left,(t("生存 150 秒","Survive 150 s") if mode()==2 else g.menu.minutes32(route()))+"  ·  "+t("%s 公尺　限時 %d 秒","%s m · %d s limit")%[g.comma(length),limit],15,CYAN)
	if job<0:
		var best=save.get("bests",{}).get(("e" if elite else "n")+"%d-%d"%[index,step_index()],0)
		var old=g.p.get("legacy32",{}).get("black",{}).get(("e" if elite else "n")+"%d-%d"%[index,step_index()],0)
		if old:k.say(left,t("舊賽道 %.2f 秒","Old track %.2f s")%old,14,CYAN)
		if best:k.say(left,t("最佳 %.2f 秒","Best %.2f s")%best,14,CYAN)
	k.say(left,objective(),16)
	var note=t("第一次過關送","First clear gives")+" "+l(db.pieces[index%10])
	if index%10==7&&job<0:note=l(act.leads[maxi(0,val(save.choice,ch)-1)])
	if elite:
		var prize=db.parts[ch*3+[3,7,9].find(index%10)]
		note=l(prize.name)+t("：",": ")+(t("你有了，重複的換成 12 份材料","you own it, duplicates become 12 materials") if has(save.collection,index) else t("四分之一機會掉落，最多再 %d 場一定給","25%% drop, guaranteed within %d more")%(4-val(save.pity,index)))
	if job>=0:note=t("過關至少拿 1,700 金幣和 6 份材料","Clear it for at least 1,700 credits and 6 materials")
	k.say(left,note,15,GOLD)
	if elite:k.say(left,t("看到紅色路障就閃，精英挑戰最多撞一次。","Dodge the red barricades. Elite runs allow only one hit."),14,DIM)
	elif job<0:
		var pace=t("跑超過 %d 公尺","over %d m")%floori(length*.65) if mode()==2 else t("%.1f 秒內完賽","finish within %.1f s")%(floorf((length/61.+9.)*10.)/10.)
		k.say(left,t("三星條件為過關、碰撞最多 %d 次、%s。","Three stars for a clear, no more than %d hits, and %s.")%[2 if mode()==2 else ceili(2*route_scale()),pace],14,DIM)
	var box=k.panel(r,8)
	if mode()==4:
		for j in 2:k.card(box,g.namecar(pair[j]),t("第 %d 棒，按一下換車","Leg %d. Tap to change")%(j+1),change_car.bind(j),CYAN,"","plain",16,54)
	elif mode()==5:k.say(box,t("這場開修復中的 REGALIA LM","You drive the restored REGALIA LM"),15,CYAN)
	else:
		var rent=k.card(box,t("借一台車","Borrow a car"),t("性能和對手一樣，免費","Same rating as your rivals. Free"),func():loan=true;brief(),CYAN,"","on" if loan else "plain",16,54)
		var mine=k.card(box,g.namecar(g.p.car),t("自己的車，","Your car, ")+g.rating(g.ctx.setup.pi),func():loan=false;brief(),CYAN,"","on" if !loan else "plain",16,54)
		k.done(rent if loan else mine)
	k.space(box)
	if job<0:k.key(box,t("先看劇情","Play the story first"),story,"plain",16)
	k.key(box,t("出賽","Race"),launch,"main",20,58)
func change_car(slot):
	var list=g.p.cars.duplicate()
	for id in ["c01","c04","c05"]:
		if !list.has(id):list.append(id)
	var n=list.find(pair[slot])
	while true:
		n=(n+1)%list.size()
		if list[n]!=pair[1-slot]:break
	pair[slot]=list[n]
	brief()
func launch():
	if g.busy:return
	g.training=0;g.coach=-1
	g.m=g.missions.play0;g.mode="open";g.track=route()
	running=true
	send({"type":"start","index":index,"elite":elite,"job":job,"loan":loan,"first":pair[0],"second":pair[1],"cornerAssist":bool(g.preferences.get("corner_assist",true))},g.connect_race)
func story():
	var j=index%10
	var a=db.acts[ch]
	var cards=[]
	if j==4&&val(save.stars,index)>0:
		choose()
		return
	for i in 3:cards.append([int(a.actors[i%2]),l(db.stages[index].lines[i]),[0,1,2][i]])
	var run=func():talk(cards,launch)
	if j in [0,4,9]&&step_index()==0:
		show_film([0,4,9].find(j),run)
	else:run.call()
func talk(script,callback):
	lines=script.duplicate(true)
	if lines.size()&&lines[0][1]==db.prologue[0][1]:
		for i in lines.size():lines[i]=[lines[i][0],t(lines[i][1],lines[i][2]),0 if i!=2 else 2]
		# 這條線一開始就能跑。還沒贏過軒割的人，許岑不會說「上次你跑贏軒割」。
		if !g.p.wins.has("ex12"):lines[0][1]=t("三年前那場事故，大家都算在我頭上。這本是當天的簿子，可是少了一頁。","Everyone blamed me for the crash three years ago. This is the logbook from that day, and a page is missing.")
	line=0;after=callback
	draw_line21()
func draw_line21():
	g.clear("bp_dialog",true)
	speaking=true;clock=0.
	var row=lines[line]
	var who=int(row[0])
	var color=GOLD if who==15 else CYAN
	g.block(-200,-200,k.size.x+400,k.size.y+400,INK)
	var side_length=minf(k.size.y,k.size.x*.44)
	var view=TextureRect.new()
	view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.texture=portrait(who,int(row[2]))
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	g.ui.add_child(view)
	view.position=Vector2(k.left(),(k.size.y-side_length)*.5);view.size=Vector2.ONE*side_length
	view.modulate.a=.36
	g.create_tween().tween_property(view,"modulate:a",1.,.24)
	var x=k.left()+side_length+18
	var w=k.right()-x
	var foot=k.bottom()-58
	var v=k.scroll(null,8,Rect2(x,k.safe.y+16,w,foot-k.safe.y-26))
	k.say(v,l(g.C.npc[who].name),22,color)
	k.say(v,row[1],19)
	var h=k.line(k.column(Rect2(x,foot,w,56)))
	k.key(h,t("略過","Skip"),skip,"plain",15,54)
	k.key(h,t("自動","Auto"),toggle_auto,"on" if auto else "plain",15,54)
	var on=k.key(h,t("繼續 %d / %d","Next %d / %d")%[line+1,lines.size()],forward,"main",17,54);on.size_flags_stretch_ratio=1.7
func toggle_auto():
	auto=!auto;draw_line21()
func forward():
	if !speaking:return
	line+=1
	if line==lines.size():skip()
	else:draw_line21()
func skip():
	speaking=false
	var done=after
	after=Callable()
	if done.is_valid():done.call()
func advance(dt):
	if g.current=="bp_dialog"&&auto&&speaking:
		clock+=dt
		if clock>clampf(lines[line][1].length()*(.064 if g.lang else .133),2.8,8.):forward()
	elif g.current=="bp_film":film.tick(dt)
func show_film(slot,done):
	speaking=false
	film.start(g,ch,slot,done)
func back():
	match g.current:
		"bp_dialog":skip()
		"bp_film":film.finish()
func gallery():
	title("bp_gallery",t("證物與過場","Clues and scenes"),hub)
	var a=db.acts[ch]
	var box=k.scroll(null,k.GAP,k.body)
	k.picker(box,"",t("第 %d 章   ","Chapter %d   ")%(ch+1)+l(a.name),change_archive,17)
	var labels=t("序幕|分歧|首領|交車","Opening|Fork|Rival|Delivery").split("|")
	var row=k.grid(box,4)
	for i in 4:
		var v=k.stack(row,6)
		face(v,2*ch+i%2,i,84)
		var ok=unlocked_movie(i)
		k.key(v,labels[i] if ok else t("還沒開","Locked"),show_film.bind(i,gallery) if ok else null,"plain",15)
	k.say(box,t("證據：","Clue: ")+(l(a.proof) if has(save.evidence,ch) else t("第 8 關穿過金色掃描門就有","drive through the gold gate in stage 8")),15,LIME)
	k.key(box,t("重看序章","Replay the prologue"),talk.bind(db.prologue,gallery),"plain",15)
func change_archive(n):
	ch=posmod(ch+n,8);gallery()
func workshop(n):
	ch=posmod(n,8)
	var a=db.acts[ch]
	var owned=has(save.built,ch)
	var pcs=count(ch)
	title("bp_studio",t("組裝工坊   ","Workshop   ")+g.namecar(a.car),chapter.bind(ch) if can(ch*10) else hub)
	g.world.garage(g.C.cars[a.car],{},false,g.saved_kit(a.car),g.saved_film(a.car))
	g.world.garage_angle=.36
	g.world.camera.fov=36.8
	g.world.camera.position=Vector3(6.12,2.29,5.85)
	g.world.camera.look_at(Vector3(1.40,.62,-1.44))
	if !owned:
		film.game=g;film.chapter=ch
		film.reveal(g.world,pcs)
	var box=k.panel(k.side(.46),8)
	k.picker(box,t("第 %d 章","Chapter %d")%(ch+1),t("零件 %d / 10","Parts %d / 10")%pcs,func(d):workshop(ch+d),16)
	var v=k.scroll(box,3)
	for j in 10:
		var done=val(save.stars,ch*10+j)>0
		var piece=k.line(v,6)
		if done:k.picture(piece,k.art("check"),16)
		k.say(piece,l(db.pieces[j]),14,LIME if done else DIM)
	k.key(box,t("精英配件","Elite parts"),collection,"plain",15)
	if owned:
		var row=k.line(box)
		k.key(row,t("換三星外觀","Star finish"),cycle_style,"plain",15)
		if ch==7&&save.get("imperator",false):k.key(row,t("黑金典藏","Black and gold"),set_style.bind(-1),"plain",15)
	k.key(box,t("開這台","Drive this car") if owned else (t("組裝交車","Build and collect") if pcs==10 else t("還缺 %d 件","%d parts missing")%(10-pcs)),equip.bind(a.car) if owned else (build if pcs==10 else null),"main",18,54)
func build():
	send({"type":"build","index":ch*10+9},func():show_film(3,workshop.bind(ch)))
func equip(id):g.act({"op":"drive","id":id},g.garage)
func cycle_style():
	var styles=[0]
	for j in 10:
		if has(save.cosmetics,ch*10+j+1):styles.append(ch*10+j+1)
	if styles.size()==1:g.toast(t("拿到三星的關卡，才會解鎖外觀。","Earn three stars to unlock a finish."));return
	var at=styles.find(int(save.get("finishes",{}).get(db.acts[ch].car,0)))
	set_style(styles[(at+1)%styles.size()])
func set_style(v):
	send({"type":"look","index":ch*10,"style":v},workshop.bind(ch))
func collection():
	title("bp_collection",t("精英配件   %d / 24","Elite parts   %d / 24")%save.collection.size(),workshop.bind(ch))
	var box=k.scroll(null,k.GAP,k.body)
	k.say(box,t("章節十關都過了才開放。每次過關四分之一機會掉落，連三次沒掉，第四次一定給。重複的換成 12 份材料。","Opens when a chapter is complete. 25% on each clear, and the fourth is guaranteed after three misses. Duplicates become 12 materials."),14,GOLD)
	var list=k.grid(box,2 if k.body.size.x<760 else 3)
	for i in 24:
		var item=db.parts[i]
		var n=int(i/3.)
		k.card(list,l(item.name),t("第 %d 章 精英第 %d 關","Chapter %d, elite stage %d")%[n+1,int(item.level)%10+1],select.bind(int(item.level),true,-1) if count(n)==10 else null,LIME if has(save.collection,item.level) else CYAN,t("有了","Owned") if has(save.collection,item.level) else "","plain",15,54)
func endings():
	title("bp_ending",t("衝線之後","After the flag"),hub)
	var box=k.scroll(null,10,k.body)
	k.say(box,t("想反悔隨時可以重選，收集進度不會不見。","Change your mind any time. Your collection stays."),15)
	for n in 3:
		var ok=n<2||save.built.size()==8&&save.evidence.size()==8&&sum_stars()>=180
		k.card(box,l(db.endings[n][0]) if ok else t("隱藏結局","Secret ending"),"" if ok else t("證據 %d / 8、限定車 %d / 8、星星 %d / 180","Clues %d / 8, cars %d / 8, stars %d / 180")%[save.evidence.size(),save.built.size(),sum_stars()],settle_end.bind(n) if ok else null,GOLD if n==2 else CYAN,t("選過","Chosen") if has(save.endings,n) else "","plain",18,58)
func settle_end(n):
	outro=n
	send({"type":"ending","option":n},ending_movie)
func ending_movie():
	ch=7
	var e=db.endings[outro]
	var list=[[14,l(e[1]),0],[15,l(e[2]),2],[0,l(e[3]),3]]
	show_film(4+outro,talk.bind(list,endings))
func results():
	var r=g.ctx.out
	last_reply=r
	if r.ok&&job<0&&!elite&&!r.has("next"):
		var cards=[]
		for j in range(3,6):cards.append([ch*2+j%2,l(db.stages[index].lines[j]),3 if j==5 else 0])
		talk(cards,summary)
	else:summary()
func summary():
	var r=last_reply
	title("bp_result",stage_name(index),null)
	g.menu.scene(route())
	var side=k.side(.46)
	var left=k.scroll(null,7,k.rest(side))
	k.say(left,t("過關了","Cleared") if r.ok else t("這次沒過","Not this time"),30,LIME if r.ok else g.CORAL)
	var note=objective()
	if !r.ok:
		var reasons={"boxed":t("被兩台車卡死了","Boxed in"),"escape":t("一道藍門都沒衝過","No blue gate cleared"),"crew":t("我方總分輸了","Outscored"),"cargo":t("貨撞壞了","Cargo damaged"),"time":t("時間到了","Out of time"),"knockout":t("排最後，被淘汰了","Last place, cut"),"barrier":t("撞太多次路障","Too many barriers"),"relay":t("接力的名次不夠前面","Not far enough up"),"speed":t("極速沒拉上去","Not fast enough"),"brake":t("忘了踩煞車","No brake test"),"drift":t("甩得不夠長","Not enough drift"),"grip":t("碰太多次了","Too many hits"),"place":t("名次不夠前面","Not far enough up")}
		note=reasons.get(r.bp.reason,t("再來一次","Try again"))+t("。",". ")+note
	elif r.has("next"):note=t("這一場存好了，接著跑第 %d 場。","Checkpoint saved. On to race %d.")%(r.next+1)
	elif job>=0:note=t("今天這張委託結清了。","Today’s job is settled.")
	elif elite:
		note=l(r.part.name) if r.has("part") else (t("這件你有了，換成 12 份材料","You already had this one, so here are 12 materials") if r.get("duplicate",false) else t("這次沒掉，最多再 %d 次一定給。","Nothing this time. Guaranteed within %d more clears.")%(4-val(save.pity,index)))
	else:
		k.star_row(left,r.stars)
		note=(t("拿到 ","Collected ")+l(db.pieces[index%10]) if r.first else t("最佳 %.2f 秒","Best %.2f s")%r.get("best",r.time))
		if r.has("evidence"):note+="\n"+l(db.acts[ch].proof)
		if r.has("cosmetic"):note+="\n"+t("工坊已解鎖三星外觀","Workshop finish unlocked")
	k.say(left,note,16,GOLD)
	k.say(left,g.placing(r.place)+t("   %.1f 秒   %d 公尺","   %.1f s   %d m")%[r.time,r.bp.distance],15,CREAM)
	if r.gold:k.say(left,t("+%s 金幣   +%d 份材料","+%s credits   +%d materials")%[g.comma(r.gold),r.metal],16,GOLD)
	var row=k.line(left)
	face(row,2*ch+1,3 if r.ok else 2,84);k.space(row)
	var box=k.panel(side,8)
	k.space(box)
	var after=[]
	if !r.ok:after=[t("再跑一次","Race again"),t("馬上重新起跑","Straight back to the grid"),launch]
	elif r.has("next"):after=[t("下一場","Next race"),t("接著跑第 %d 場","On to race %d")%(int(r.next)+1),launch]
	elif job>=0:after=[t("看其他委託","More jobs"),t("今天過了 %d / 3","%d of 3 today")%save.daily.won.size(),daily]
	elif elite:after=[t("再跑一次","Race again"),t("精英挑戰可以一直跑","Elite trials can be repeated"),launch]
	elif index==79:after=[t("選擇結局","Choose an ending"),t("八十關都跑完了","All eighty stages are done"),endings]
	elif index%10==4&&val(save.choice,ch)==0:after=[t("選一條線索","Choose a lead"),t("選完接著跑第 6 關","Then on to stage 6"),choose]
	else:after=[t("下一場","Next race"),stage_name(index+1),resume.bind(index+1)]
	k.card(box,after[0],after[1],after[2],null,"","main",21,68)
	if r.ok&&!elite&&job<0&&!r.has("next")&&index%10==9:k.key(box,t("去工坊組車","Build the car"),workshop.bind(ch),"gold",16)
	elif r.ok&&!elite&&job<0&&!r.has("next")&&index<79&&can(index+1):k.key(box,t("先看下一關的劇情","Next stage’s story first"),func():select(index+1);story(),"plain",15)
	elif r.ok:k.key(box,t("再跑一次","Run it again"),launch,"plain",15)
	var low=k.line(box)
	k.key(low,t("章節","Chapter"),chapter.bind(ch),"plain",15)
	k.key(low,t("回首頁","Home"),g.home,"plain",15)
func create_hud(mid,under):
	switched=false
	var w=minf(330.,k.size.x*.46)
	g.meta.bp_chip=k.glass(Rect2(mid-w*.5,under-1,w,30))
	display=g.txt(mid-w*.5+4,under,w-8,26,"",14,CYAN,false,1)
	g.meta.bp_event=g.txt(mid-190,under+28,380,28,"",18,GOLD,false,1)
	var data=g.packet.cfg.black21
	if data.mode=="crew":
		for i in [1,2]:g.world.vehicles[i].get_node("RacerTag").modulate=CYAN
func update_race():
	var b=g.packet.cfg.black21
	var m=g.snap.get("black21",g.packet.initial.get("black21",{}))
	if m.is_empty()||!is_instance_valid(display):return
	g.meta.radar.out21=m.out.map(func(n):return int(n))
	g.world.ride.withdrawn21=m.out.map(func(n):return int(n))
	if m.get("swapped",false)&&!switched:
		g.world.exchange21(b.second)
		g.packet.grid[0].id=b.second.id
		switched=true
	if g.countdown>0.:
		display.text=l(db.acts[b.ch].mode)
		return
	var dist=g.pos[0][0]
	var remain=maxi(0,ceili(b.limit-m.rawTicks/20.))
	var msg=""
	var note=""
	match b.mode:
		"hunt":
			msg=t("警戒 %d 級   衝過 %d 道藍門   %d 秒","Alert %d   Gates %d   %d s")%[int(m.heat),m.escaped,remain]
			if m.pinned>0:note=t("快衝出去","Break out")+"   %.1f"%(5.-m.pinned/20.)
		"crew":
			msg=t("我方 %d 分   對手 %d 分","Us %d   Them %d")%[m.points[0],m.points[1]]
		"survive":
			msg=t("場上剩 %d 台   %.1f 秒後淘汰","%d left   next cut in %.1f s")%[6-m.out.size(),m.remaining]
			if m.remaining<=5.:note=t("最後一名要出局了","Last place goes out")+"    %d"%ceili(m.remaining)
			g.meta.place.text="%d / %d"%[g.snap.order.find(0.)+1,6-m.out.size()]
		"cargo":
			msg=t("貨物 %d%%   最少要 %d%%   %d 秒","Cargo %d%%   keep %d%%   %d s")%[m.integrity,b.minCargo,remain]
		"relay":
			msg=t("換第二台了","Second car") if switched else t("再 %d 公尺換車","Swap in %d m")%maxi(0,int(b.length*.5-dist))
			if m.switch>0:note=t("換車！   ","Swapped!   ")+g.namecar(b.second.id)
		"restore":
			msg={"speed":t("最快時速 %.0f","Top speed %.0f km/h")%m.fast,"brake":t("煞車沒問題","Brakes are good") if m.brake else t("時速 80 以上踩一次煞車","Brake once above 80 km/h"),"drift":t("甩尾 %d / %d 公尺","Drift %d / %d m")%[g.pos[0][10],b.driftGoal],"grip":t("碰撞 %d / %d 次","Hits %d / %d")%[g.pos[0][11],b.cleanMax]}[b.exam]
		"apex":
			msg=l(g.C.npc[b.focus].name)+"   "+(t("拿第一","Finish first") if b.duel||b.elite else t("跑進前三名","Finish top three"))
	for barrier in b.barriers:
		if barrier[0]>dist&&barrier[0]-dist<136.:
			note=("‹   " if barrier[1]<0 else "   ›   ")+t("路障，往這邊閃","Barrier, go this way")+t("   %d 公尺","   %d m")%(barrier[0]-dist)
	if b.proof>0&&absf(b.proof-dist)<175:
		if m.proof:note=t("證據掃到了","Clue scanned")
		elif b.proof>dist:note=t("金色掃描門","Gold gate")+"   "+("›" if b.story==2 else "‹")+t("   %d 公尺","   %d m")%(b.proof-dist)
	display.text=msg
	display.modulate=g.CORAL if remain<=10&&b.mode!="survive" else CYAN
	g.meta.bp_event.text=note
