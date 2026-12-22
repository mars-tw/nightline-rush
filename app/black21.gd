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
func plate(x,y,w,h,text,call,color=NAVY,sz=23,fg=CREAM):
	var bright=color==LIME||color==GOLD
	var control=g.btn(x,y,w,h,text,call,color,sz,INK if bright else fg)
	if bright:
		for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
			control.add_theme_color_override(state,INK)
	return control
func title(page,text,exit_to):
	speaking=false
	g.clear(page,true)
	g.block(-1400,-220,4300,303,INK)
	g.block(54,24,6,38,GOLD)
	g.txt(80,14,875,57,text,32,CREAM)
	g.txt(928,18,238,50,"%03d  /  240    ★"%sum_stars(),23,LIME,false,2)
	plate(1196,11,184,62,t("返回","Back"),exit_to,NAVY,22)
func face(who,emotion,x,y,size):
	var tex=load("res://art/black21/cast%d.png"%floori(who/4.))
	var sprite=AtlasTexture.new()
	sprite.atlas=tex
	var box=Vector2(tex.get_size())*.25
	sprite.region=Rect2(box*Vector2(emotion,who%4)+Vector2.ONE*2.,box-Vector2.ONE*4.)
	sprite.filter_clip=true
	var view=TextureRect.new()
	view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	view.texture=sprite
	view.position=Vector2(x,y)
	view.size=Vector2.ONE*size
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	g.ui.add_child(view)
	return view
func enter():
	if !(g.local||g.device_save)||!g.p.has("campaign21"):return
	running=false
	if save.stars.is_empty():
		talk(db.prologue,hub)
	else:hub()
func hub():
	job=-1;elite=false;outro=-1;running=false;in_gallery=false
	title("bp_hub",t("第十秒    /    黑峰密令","SECOND TEN     /     BLACK APEX"),g.home)
	g.txt(58,96,910,45,t("戰役進度   %02d / 80      證據   %d / 8      組車   %d / 8","CHAPTERS   %02d / 80       CLUES   %d / 8       BUILDS   %d / 8")%[save.stars.size(),save.evidence.size(),save.built.size()],23,DIM)
	g.txt(914,96,461,45,t("本機存檔  /  離線","DEVICE CAREER  /  OFFLINE"),19,CYAN,false,2)
	for n in 8:
		var x=58+n%4*333
		var y=153+floori(n/4.)*231
		var open=can(n*10)
		var act=db.acts[n]
		var amount=count(n)
		g.block(x,y,319,214,NAVY if open else Color("0c1629"))
		face(n*2+1,3 if amount==10 else 0,x+180,y+1,136).modulate.a=1. if open else .45
		g.txt(x+15,y+11,146,44,"/  "+g.num(n+1),29,GOLD if open else DIM,true)
		g.txt(x+15,y+63,164,46,l(act.mode),19,CYAN if open else DIM)
		g.txt(x+15,y+101,144,30,"%02d  /  10"%amount,19,CREAM,true)
		g.block(x,y+137,319,4,Color("223047"))
		if amount>0:g.block(x,y+137,31.9*amount,4,LIME)
		plate(x,y+143,319,71,l(act.name) if open else t("完成上一章","Clear prior chapter"),chapter.bind(n) if open else null,Color("1b3546") if open else INK,20)
	plate(58,625,316,73,t("午夜委託  ·  %d/3","Dispatch   %d/3")%save.daily.won.size(),daily,LIME)
	plate(391,625,316,73,t("組裝工坊","Assembly"),workshop.bind(mini(7,floori(save.stars.size()/10.))),NAVY,23,GOLD)
	plate(724,625,316,73,t("證物與過場","Archive"),gallery)
	plate(1057,625,319,73,t("最終決定","Final call"),endings if val(save.stars,79)>0 else null,BRICK)
	g.txt(60,717,1325,51,t("每關首通送一件組件。每章十件可組一台車。精英挑戰只掉落改裝配件。","One component per first clear. Assemble ten into a car. Elite races award tuning parts."),20,DIM)
func chapter(n):
	ch=n;job=-1;elite=false;in_gallery=false
	var act=db.acts[ch]
	title("bp_chapter",g.num(ch+1)+"     "+l(act.name),hub)
	for j in 10:
		var i=ch*10+j
		var x=54+(j%2)*411
		var y=115+floori(j/2.)*106
		var stars=val(save.stars,i)
		plate(x,y,394,88,"",select.bind(i,false,-1) if can(i) else null,Color("1b3549") if can(i) else INK)
		g.txt(x+12,y+3,49,80,g.num(j+1),24,GOLD if can(i) else DIM,true)
		g.txt(x+69,y+4,315,46,l(db.stages[i].title),21,CREAM if can(i) else DIM)
		g.txt(x+69,y+48,307,30,("★".repeat(stars)+"   "+l(db.pieces[j])) if stars>0 else (t("首通  •  ","Clear  •  ")+l(db.pieces[j]) if can(i) else t("尚未解鎖","Locked")),17,LIME if stars>0 else DIM)
	g.block(898,115,485,511,NAVY)
	face(2*ch,0,918,133,144);face(2*ch+1,1,1073,133,144)
	g.txt(918,284,448,48,g.namecar(act.car),26,CREAM,true)
	g.txt(918,335,448,40,t("已收集 %d 件   /   10","Parts secured   %d / 10")%count(ch),21,GOLD)
	plate(918,384,443,69,t("檢查組件","View assembly"),workshop.bind(ch),Color("21374b"))
	var decided=val(save.choice,ch)
	plate(918,464,443,70,(t("路線  /  ","Route  /  ")+l(act.options[decided-1])) if decided else t("第 05 關後決策","Choice after stage 05"),choose if val(save.stars,ch*10+4)>0 else null,BRICK,20)
	g.txt(918,547,441,62,l(act.proof) if has(save.evidence,ch) else t("第 08 關  /  穿越金門取得證據","Stage 08  /  Scan the gold gate"),19,CYAN)
	for h in 3:
		var i=ch*10+[3,7,9][h]
		var label=t("精英 ","Elite ")+g.num(i%10+1)+"   /   "+l(db.parts[3*ch+h].name)
		plate(54+h*445,666,430,80,label,select.bind(i,true,-1) if count(ch)==10 else null,Color("293352"),20,GOLD)
	g.txt(54,625,835,37,t("本章全通後開放三場精英挑戰","Three elite trials open after all ten stages."),19,DIM)
func daily():
	title("bp_daily",t("午夜委託   /   每日三場","MIDNIGHT DISPATCH   /   DAILY"),hub)
	g.txt(75,101,1271,61,t("每天台灣時間 00:00 更新。每場達標可領 1,700 CR 和 6 份材料。","Resets at 00:00 Taiwan time. Earn 1,700 CR and 6 materials for each success."),23,GOLD)
	for n in 3:
		var j=save.daily.jobs[n]
		var i=int(j.level)
		var y=187+n*159
		face(i/10*2,1,68,y,136)
		g.block(204,y,1167,136,NAVY)
		g.txt(237,y+13,778,57,l(db.acts[i/10].mode)+"    /    "+l(g.C.places[j.track]),30,CREAM)
		g.txt(237,y+72,748,41,t("今日限一次領取  ·  ","One reward today  ·  ")+(t("雨天","Rain") if int(j.seed)%2||int(j.track) in [10,13,15,16,17] else t("乾地","Dry")),21,CYAN)
		var done=has(save.daily.won,n)
		plate(1060,y+29,280,78,t("已領取","Claimed") if done else t("接受委託","Accept"),null if done else select.bind(i,false,n),NAVY if done else LIME)
	g.txt(75,687,1290,55,t("每日委託不占用故事進度。故事關可隨時重玩。","Daily runs are independent from all story chapters."),22,DIM)
func select(i,e=false,d=-1):
	index=i;ch=floori(i/10.);elite=e;job=d;loan=true
	pair=["c01","c04"]
	brief()
func choose():
	title("bp_choice",t("選擇調查路線","CHOOSE A LEAD"),chapter.bind(ch))
	var act=db.acts[ch]
	for j in 2:
		var x=74+j*662
		g.block(x,120,625,513,NAVY)
		face(ch*2+j,1,x+184,137,244)
		g.txt(x+30,389,555,49,l(g.C.npc[ch*2+j].name),27,CYAN,false,1)
		g.para(x+33,446,558,70,l(act.leads[j]),24)
		plate(x+21,533,586,80,l(act.options[j]),send.bind({"type":"choice","index":ch*10+4,"option":j+1},chapter.bind(ch)),GOLD if j==0 else LIME)
	g.txt(80,664,1260,58,t("決定第八關的取證路線。回到章節地圖可以改選。","This changes the evidence lane in stage 08. You may choose again."),22,DIM,false,1)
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
func objective():
	match mode():
		0:return t("以 87 km/h 以上通過至少一道藍門。被兩車堵住五秒即失敗。","Pass a blue gate at 87 km/h or faster. Avoid being boxed in for five seconds.")
		1:return t("前三個車位是我方。依名次得 10、7、5、3、2、1 分。過線時團隊分數須領先，平手看頭車。","Our team starts in slots 1–3. Places score 10/7/5/3/2/1. Lead on points at the line. First place breaks ties.")
		2:return t("每 30 秒淘汰最後一名。撐過五輪，最後一對一衝刺。","Last place drops every 30 seconds. Survive all five cuts, including the final duel.")
		3:return t("在時間內送達，貨物完整度至少 %d%%。避免追撞與擦撞。","Deliver before time runs out with at least %d%% integrity. Avoid contact.")%(74 if elite else 55)
		4:return t("中點交換區自動交車，計時暫停 1.2 秒。兩車接力跑進前 %d 名。","Swap cars midway. The timer pauses for 1.2s. Finish in the top %d.")%(2 if elite else 3)
		5:return [t("極速達到 %d km/h","Reach %d km/h")%(239 if elite else 210),t("車速高於 80 km/h 時直線點煞一次。","Tap the brake on a straight above 80 km/h."),t("累計有效甩尾 %d m","Drift %d m through bends")%(240 if elite else 110),t("抓地測試，碰撞最多 %d 次。","Grip test. At most %d collisions.")%(4 if elite else 7)][index%4]
	return t("擊敗軒割，奪得第一。","Beat Xuan for first.") if index==79&&step_index()==2 else (t("取得第一。","Take first place.") if elite else t("突破黑峰車隊，跑進前三名。","Break through the Black Apex grid. Finish top three."))
func brief():
	var m=db.stages[index]
	var act=db.acts[ch]
	title("bp_brief",("ELITE   " if elite else ("DAILY   " if job>=0 else g.num(ch+1)+"  /  "+g.num(index%10+1)+"     "))+l(m.title),daily if job>=0 else chapter.bind(ch))
	var who=ch*2+1 if ch<7 else [10,11,12,13,14,10,11,13,14,15][index%10]
	face(who,1,60,112,406)
	g.block(60,518,406,120,NAVY)
	g.txt(79,530,372,48,l(g.C.npc[who].name),29,GOLD)
	g.txt(79,585,372,37,g.C.npc[who].alias,21,DIM,true)
	g.txt(510,102,858,57,l(g.C.places[route()]),33,CREAM)
	var stage=("    /    "+str(step_index()+1)+" / 3") if index in [19,79] else ""
	g.txt(510,163,866,42,l(db.acts[mode()].mode)+stage,24,CYAN)
	g.para(510,214,863,121,objective(),25)
	var note=t("首次達標送","First clear grants")+"  "+l(db.pieces[index%10])
	if index%10==7&&job<0:note=l(act.leads[maxi(0,val(save.choice,ch)-1)])
	if elite:
		var prize=db.parts[ch*3+[3,7,9].find(index%10)]
		note=l(prize.name)+"   /   "+(t("重複轉材料","Duplicates become material") if has(save.collection,index) else t("掉落 25%%，最多再 %d 場","25%% drop, ≤ %d more clears")%(4-val(save.pity,index)))
	if job>=0:note=t("今日委託    +1,700 CR    +6 材料","Daily    +1,700 CR    +6 materials")
	g.para(510,343,868,74,note,23,GOLD)
	g.txt(510,420,860,49,t("紅色路障要閃避。精英最多撞一次路障。","Avoid red barricades. Elite allows one barrier impact.") if elite||mode() in [0,2] else t("三星  /  達標、少碰撞、快速完賽","Three stars  /  Objective, clean run and pace"),20,DIM)
	if mode()==4:
		for j in 2:plate(510+440*j,501,418,73,str(j+1)+"   "+g.namecar(pair[j])+"   ›",change_car.bind(j),NAVY,21,CYAN)
	elif mode()==5:plate(510,501,854,73,t("修復試車    REGALIA LM","RESTORATION    REGALIA LM"),workshop.bind(ch))
	else:plate(510,501,856,73,t("免費借車   /   同級調校","Free loan   /   Equal tune") if loan else g.namecar(g.p.car),func():loan=!loan;brief(),NAVY,24,CYAN)
	plate(510,603,419,85,t("直接起跑","Race now"),launch,GOLD)
	plate(949,603,418,85,t("劇情開始","Play story") if job<0 else t("查看今日委託","All dispatches"),story if job<0 else daily,LIME)
	g.txt(62,712,1310,52,t("比賽中左手轉向，右手按住煞車甩尾，滑向氮氣。","Steer with your left thumb. Turn and hold brake to drift. Slide to nitro."),20,DIM)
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
	g.in_sprint=false;g.training=0;g.room_code="";g.reconnect=0;g.seq=0;g.guest=false
	g.m=g.missions.play0;g.track=route()
	running=true
	send({"type":"start","index":index,"elite":elite,"job":job,"loan":loan,"first":pair[0],"second":pair[1]},g.connect_race)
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
		for i in lines.size():lines[i]=[lines[i][0],lines[i][g.lang+1],0 if i!=2 else 2]
	line=0;after=callback
	draw_line21()
func draw_line21():
	g.clear("bp_dialog",true)
	speaking=true;clock=0.
	var row=lines[line]
	var who=int(row[0])
	var color=GOLD if who==15 else CYAN
	g.block(0,0,1440,810,INK)
	var view=face(who,int(row[2]),66,85,618)
	view.modulate.a=.36
	g.create_tween().tween_property(view,"modulate:a",1.,.24)
	g.block(66,702,618,5,color)
	g.block(684,85,681,622,NAVY)
	g.txt(733,128,522,45,"BLACK APEX    /    "+g.num(line+1)+"   •   "+g.num(lines.size()),20,DIM,true)
	g.txt(733,202,590,66,l(g.C.npc[who].name),40,color)
	g.txt(733,276,570,40,g.C.npc[who].alias+"    /    "+g.num(g.C.npc[who].number),19,CREAM,true)
	g.para(733,344,575,193,row[1],30)
	plate(731,592,148,77,t("略過","Skip"),skip,NAVY,22)
	plate(890,592,160,77,t("自動","Auto"),toggle_auto,GOLD if auto else NAVY,22)
	plate(1063,592,257,77,t("繼續   〉","Continue   ›"),forward,LIME,23)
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
		"bp_hub":g.home()
		"bp_brief","bp_choice","bp_result":daily() if job>=0 else chapter(ch)
		_:hub()
func gallery():
	title("bp_gallery",t("證物室   /   過場回顧","ARCHIVE   /   REPLAY"),hub)
	var a=db.acts[ch]
	plate(60,109,120,75,"‹",change_archive.bind(-1))
	plate(1258,109,120,75,"›",change_archive.bind(1))
	g.txt(200,110,1040,72,g.num(ch+1)+"     "+l(a.name),33,GOLD,false,1)
	var labels=t("序幕|分歧|首領|交車","Opening|Fork|Rival|Delivery").split("|")
	for i in 4:
		var x=62+333*i
		face(2*ch+i%2,i,x,210,308)
		var ok=unlocked_movie(i)
		plate(x,522,308,76,labels[i] if ok else t("尚未解鎖","Locked"),show_film.bind(i,gallery) if ok else null,NAVY,22,CYAN)
	g.txt(69,631,870,62,t("證據  /  ","Evidence  /  ")+(l(a.proof) if has(save.evidence,ch) else t("通過第八關金門","Scan the gate in stage 08")),24,LIME)
	plate(995,635,369,76,t("重看序章","Replay prologue"),talk.bind(db.prologue,gallery),GOLD)
func change_archive(n):
	ch=posmod(ch+n,8);gallery()
func workshop(n):
	ch=n
	var a=db.acts[ch]
	var owned=has(save.built,ch)
	var pcs=count(ch)
	title("bp_studio",t("傳奇工坊","ASSEMBLY")+"    /    "+g.namecar(a.car),chapter.bind(ch) if can(ch*10) else hub)
	var car=g.C.cars[a.car].duplicate(true)
	if !owned:car.clay=true
	g.world.garage(car,{},false,g.saved_kit(a.car),g.saved_film(a.car))
	g.world.garage_angle=.36
	g.world.camera.fov=36.8
	g.world.camera.position=Vector3(6.12,2.29,5.85)
	g.world.camera.look_at(Vector3(1.40,.62,-1.44))
	if !owned:
		film.game=g;film.chapter=ch
		film.reveal(g.world,pcs)
	g.block(872,102,508,594,Color("071425ec"))
	plate(61,106,110,65,"‹",workshop.bind(posmod(ch-1,8)))
	plate(735,106,112,65,"›",workshop.bind((ch+1)%8))
	g.txt(195,109,510,58,t("第 %02d 章    /    %d 件","CHAPTER %02d    /    %d parts")%[ch+1,pcs],24,CREAM,false,1)
	for j in 10:
		var y=118+j*43
		var done=val(save.stars,ch*10+j)>0
		g.txt(898,y,444,42,("✓   " if done else "—   ")+g.num(j+1)+"    "+l(db.pieces[j]),21,LIME if done else DIM)
	var name=t("組裝並交車","Build and collect") if pcs==10 else t("還缺 %d 件","Missing %d parts")%(10-pcs)
	plate(894,587,465,80,t("設為出賽車","Drive this car") if owned else name,equip.bind(a.car) if owned else (build if pcs==10 else null),LIME if pcs==10 else NAVY)
	plate(68,649,329,77,t("精英配件","Elite parts"),collection,NAVY,22,CYAN)
	if owned:plate(416,649,425,77,t("輪換三星外觀","Cycle star finishes"),cycle_style,GOLD)
	if owned&&ch==7&&save.get("imperator",false):plate(412,550,429,76,t("黑金典藏","Imperial black and gold"),set_style.bind(-1),BRICK,22,GOLD)
func build():
	send({"type":"build","index":ch*10+9},func():show_film(3,workshop.bind(ch)))
func equip(id):g.act({"op":"drive","id":id},g.garage)
func cycle_style():
	var styles=[0]
	for j in 10:
		if has(save.cosmetics,ch*10+j+1):styles.append(ch*10+j+1)
	if styles.size()==1:g.toast(t("本章三星關卡會解鎖外觀","Earn three stars to unlock a finish."));return
	var at=styles.find(int(save.get("finishes",{}).get(db.acts[ch].car,0)))
	set_style(styles[(at+1)%styles.size()])
func set_style(v):
	send({"type":"look","index":ch*10,"style":v},workshop.bind(ch))
func collection():
	title("bp_collection",t("精英配件","ELITE PARTS")+"    /    %d   ·   24"%save.collection.size(),workshop.bind(ch))
	for n in 8:
		g.txt(55,106+n*76,314,66,g.num(n+1)+"    "+l(db.acts[n].name),19,DIM)
		for j in 3:
			var p=db.parts[n*3+j]
			var label=("✓   " if has(save.collection,p.level) else "")+l(p.name)
			plate(367+j*339,108+n*76,326,65,label,select.bind(int(p.level),true,-1) if count(n)==10 else null,NAVY,19,LIME if has(save.collection,p.level) else CREAM)
	g.txt(58,718,1310,52,t("每場達標 25% 掉落，連續三次未得則第四次必得。重複轉 12 份材料。","25% on each clear. Guaranteed after three misses. Duplicates convert to 12 materials."),19,GOLD)
func endings():
	title("bp_ending",t("終點以後","AFTER THE FLAG"),hub)
	face(15,0,56,117,515)
	g.txt(626,130,749,55,t("選擇可以改變，收集進度會保留。","Revisit any choice. Keep your collection."),25,CREAM)
	for n in 3:
		var ok=n<2||save.built.size()==8&&save.evidence.size()==8&&sum_stars()>=180
		var title_text=("✓   " if has(save.endings,n) else "")+(l(db.endings[n][0]) if ok else "???")
		plate(625,211+n*113,734,92,title_text,settle_end.bind(n) if ok else null,GOLD if ok&&n==2 else NAVY,28)
	g.para(628,580,724,145,t("隱藏結局   /   證據 %d/8   ·   限定車 %d/8   ·   星星 %d/180\n解鎖 X-01 黑金典藏外觀。","Secret ending   /   Clues %d/8   ·   Cars %d/8   ·   Stars %d/180\nUnlock the X-01 imperial finish.")%[save.evidence.size(),save.built.size(),sum_stars()],22,CYAN)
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
	title("bp_result",t("任務完成","CLEARED") if r.ok else t("任務未達標","TRY AGAIN"),daily if job>=0 else chapter.bind(ch))
	face(2*ch+1,3 if r.ok else 2,63,129,470)
	g.txt(571,110,796,83,l(db.stages[index].title),40,CREAM)
	g.txt(576,211,813,65,"P%d    /    %.2f s    /    %d m    /    %d CR    +%d MAT"%[r.place,r.time,r.bp.distance,r.gold,r.metal],24,CYAN,true)
	var note=objective()
	if !r.ok:
		var reasons={"boxed":t("被堵住","Boxed in"),"crew":t("隊伍積分不足","Team points"),"cargo":t("貨物受損","Damaged cargo"),"time":t("時間到","Timeout"),"knockout":t("已淘汰","Eliminated"),"barrier":t("撞上太多路障","Too many barriers")}
		note=reasons.get(r.bp.reason,t("再試一次","Try again"))+"    /    "+note
	elif r.has("next"):note=t("下一站已存檔。繼續第 %d 戰。","Checkpoint saved. Continue to leg %d.")%(r.next+1)
	elif job>=0:note=t("今天這張委託已結清。","Today’s dispatch is settled.")
	elif elite:
		note=l(r.part.name) if r.has("part") else (t("重複限定配件  +12 材料","Duplicate  +12 materials") if r.get("duplicate",false) else t("最多再完成 %d 次必得。","Guaranteed within %d more clears.")%(4-val(save.pity,index)))
	else:
		note="★".repeat(int(r.stars))+"   /   "+(t("已領取 ","Collected ")+l(db.pieces[index%10]) if r.first else t("已記錄最佳成績","Personal best saved"))
		if r.has("evidence"):note+="\n"+l(db.acts[ch].proof)
		if r.has("cosmetic"):note+="\n"+t("工坊已解鎖三星外觀","Workshop finish unlocked")
	g.para(575,297,778,178,note,26,GOLD)
	if !r.ok||r.has("next"):plate(575,514,766,83,t("繼續","Continue") if r.ok else t("重試本場","Retry"),brief,LIME)
	elif job>=0:plate(575,514,766,83,t("返回委託","More jobs"),daily,LIME)
	elif elite:plate(575,514,766,83,t("重複挑戰","Race again"),brief,LIME)
	elif index%10==4:plate(575,514,766,83,t("選擇情報","Choose a lead"),choose,LIME)
	elif index%10==9:plate(575,514,766,83,t("組裝工坊","Assembly"),workshop.bind(ch),LIME)
	else:plate(575,514,766,83,t("下一關   ›","Next stage   ›"),select.bind(index+1,false,-1),LIME)
	plate(575,622,369,72,t("章節地圖","Chapters"),hub)
	if index==79&&val(save.stars,79)>0:plate(971,622,370,72,t("選擇結局","Choose ending"),endings,GOLD)
	elif !elite&&job<0:plate(971,622,370,72,t("再跑一次","Run again"),brief)
func create_hud():
	switched=false
	g.meta.bp_chip=g.block(485,229,470,43,Color("061020da"))
	display=g.txt(486,228,468,45,"",19,CYAN,false,1)
	g.meta.bp_event=g.txt(337,313,766,66,"",29,GOLD,false,1)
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
			msg=t("警戒 %d   /   脫逃 %d   /   %ds","HEAT %d   /   ESCAPES %d   /   %ds")%[int(m.heat),m.escaped,remain]
			if m.pinned>0:note=t("脫困","MOVE")+"   %.1f"%(5.-m.pinned/20.)
		"crew":
			msg=t("我方 %d    對    %d 敵隊","TEAM %d    /    %d RIVALS")%[m.points[0],m.points[1]]
		"survive":
			msg=t("場上 %d 台    /    淘汰倒數 %.1fs","%d LEFT    /    CUT IN %.1fs")%[6-m.out.size(),m.remaining]
			if m.remaining<=5.:note=t("最後一名將被淘汰","LAST PLACE OUT")+"    %d"%ceili(m.remaining)
			g.meta.place.text="%d / %d"%[g.snap.order.find(0.)+1,6-m.out.size()]
		"cargo":
			msg=t("貨物 %d%%   /   最低 %d%%   /   %ds","CARGO %d%%   /   MIN %d%%   /   %ds")%[m.integrity,b.minCargo,remain]
		"relay":
			msg=t("第二棒","LEG 2") if switched else t("交車還有 %d m","SWAP IN %d m")%maxi(0,int(b.length*.5-dist))
			if m.switch>0:note=t("交接完成","HANDOFF")+"    /    "+g.namecar(b.second.id)
		"restore":
			msg={"speed":"%.0f KM/H"%m.fast,"brake":t("煞車已測試","BRAKE OK") if m.brake else t("80 km/h 後點煞","BRAKE ABOVE 80"),"drift":"DRIFT   %d m"%g.pos[0][10],"grip":"CONTACT   %d"%g.pos[0][11]}[b.exam]
		"apex":
			msg=l(g.C.npc[b.focus].name)+"    /    "+("P1" if b.duel||b.elite else "TOP 3")
	for barrier in b.barriers:
		if barrier[0]>dist&&barrier[0]-dist<136.:
			note=("‹   " if barrier[1]<0 else "   ›   ")+t("避開路障","OPEN LANE")+"    %d m"%(barrier[0]-dist)
	if b.proof>0&&absf(b.proof-dist)<175:
		if m.proof:note=t("已掃描證物","CLUE SCANNED")
		elif b.proof>dist:note=t("金色掃描門","SCAN")+"   "+("›" if b.story==2 else "‹")+"   %d m"%(b.proof-dist)
	display.text=msg
	display.modulate=g.CORAL if remain<=10&&b.mode!="survive" else CYAN
	g.meta.bp_event.text=note
