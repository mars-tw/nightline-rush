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
	g.txt(928,18,238,50,"★   %d / 240"%sum_stars(),23,LIME,false,2)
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
	title("bp_hub",t("黑峰密令：第十秒","Black Apex: the tenth second"),g.home)
	g.txt(58,96,910,45,t("過關   %d / 80      證據   %d / 8      組好的車   %d / 8","Stages   %d / 80       Clues   %d / 8       Cars built   %d / 8")%[save.stars.size(),save.evidence.size(),save.built.size()],23,DIM)
	g.txt(914,96,461,45,t("離線就能玩，進度存在這台裝置","Plays offline, saved on this device"),19,CYAN,false,2)
	for n in 8:
		var x=58+n%4*333
		var y=153+floori(n/4.)*231
		var open=can(n*10)
		var act=db.acts[n]
		var amount=count(n)
		g.block(x,y,319,214,NAVY if open else Color("0c1629"))
		face(n*2+1,3 if amount==10 else 0,x+180,y+1,136).modulate.a=1. if open else .45
		g.txt(x+15,y+11,146,44,t("第 %d 章","Chapter %d")%(n+1),25,GOLD if open else DIM,true)
		g.txt(x+15,y+63,164,46,l(act.mode),19,CYAN if open else DIM)
		g.txt(x+15,y+101,144,30,"%d / 10"%amount,19,CREAM,true)
		g.block(x,y+137,319,4,Color("223047"))
		if amount>0:g.block(x,y+137,31.9*amount,4,LIME)
		plate(x,y+143,319,71,l(act.name) if open else t("先過上一章","Clear prior chapter"),chapter.bind(n) if open else null,Color("1b3546") if open else INK,20)
	plate(58,625,316,73,t("午夜委託   %d / 3","Night jobs   %d / 3")%save.daily.won.size(),daily,LIME)
	plate(391,625,316,73,t("組裝工坊","Workshop"),workshop.bind(mini(7,floori(save.stars.size()/10.))),NAVY,23,GOLD)
	plate(724,625,316,73,t("證物與過場","Clues & scenes"),gallery)
	plate(1057,625,319,73,t("最終決定","Final call"),endings if val(save.stars,79)>0 else null,BRICK)
	g.txt(60,717,1325,51,t("每關第一次過關送一件組件，集滿十件就能組一台車。精英挑戰只掉改裝配件。","Your first clear of each stage gives one component. Ten build a car. Elite races only drop tuning parts."),20,DIM)
func chapter(n):
	ch=n;job=-1;elite=false;in_gallery=false
	var act=db.acts[ch]
	title("bp_chapter",t("第 %d 章     ","Chapter %d     ")%(ch+1)+l(act.name),hub)
	for j in 10:
		var i=ch*10+j
		var x=54+(j%2)*411
		var y=115+floori(j/2.)*106
		var stars=val(save.stars,i)
		plate(x,y,394,88,"",select.bind(i,false,-1) if can(i) else null,Color("1b3549") if can(i) else INK)
		g.txt(x+12,y+3,49,80,g.num(j+1),24,GOLD if can(i) else DIM,true)
		g.txt(x+69,y+4,315,46,l(db.stages[i].title),21,CREAM if can(i) else DIM)
		g.txt(x+69,y+48,307,30,("★".repeat(stars)+"   "+l(db.pieces[j])) if stars>0 else (t("過關送：","Clear for: ")+l(db.pieces[j]) if can(i) else t("尚未解鎖","Locked")),17,LIME if stars>0 else DIM)
	g.block(898,115,485,511,NAVY)
	face(2*ch,0,918,133,144);face(2*ch+1,1,1073,133,144)
	g.txt(918,284,448,48,g.namecar(act.car),26,CREAM,true)
	g.txt(918,335,448,40,t("零件收集   %d / 10","Parts collected   %d / 10")%count(ch),21,GOLD)
	plate(918,384,443,69,t("檢查組件","View assembly"),workshop.bind(ch),Color("21374b"))
	var decided=val(save.choice,ch)
	plate(918,464,443,70,(t("路線：","Lead: ")+l(act.options[decided-1])) if decided else t("過了第 5 關再選","Choose after stage 5"),choose if val(save.stars,ch*10+4)>0 else null,BRICK,20)
	g.txt(918,547,441,62,l(act.proof) if has(save.evidence,ch) else t("第 8 關穿過金色掃描門，就會拿到證據","Drive through the gold gate in stage 8 for a clue"),19,CYAN)
	for h in 3:
		var i=ch*10+[3,7,9][h]
		var label=t("精英第 %d 關     ","Elite stage %d     ")%(i%10+1)+l(db.parts[3*ch+h].name)
		plate(54+h*445,666,430,80,label,select.bind(i,true,-1) if count(ch)==10 else null,Color("293352"),20,GOLD)
	g.txt(54,625,835,37,t("十關都過了，就開放三場精英挑戰","Three elite trials open after all ten stages."),19,DIM)
func daily():
	title("bp_daily",t("午夜委託：每天三場","Night jobs: three a day"),hub)
	g.txt(75,101,1271,61,t("每天半夜 00:00 換新委託（台灣時間）。每場過關拿 1,700 金幣和 6 份材料。","New jobs at 00:00 Taiwan time. Each one you clear pays 1,700 credits and 6 materials."),23,GOLD)
	for n in 3:
		var j=save.daily.jobs[n]
		var i=int(j.level)
		var y=187+n*159
		face(i/10*2,1,68,y,136)
		g.block(204,y,1167,136,NAVY)
		g.txt(237,y+13,778,57,l(db.acts[i/10].mode)+"     "+l(g.C.places[j.track]),30,CREAM)
		g.txt(237,y+72,748,41,t("今天只能領一次     ","One reward today     ")+(t("雨天","Rain") if int(j.seed)%2||int(j.track) in [10,13,15,16,17] else t("乾地","Dry")),21,CYAN)
		var done=has(save.daily.won,n)
		plate(1060,y+29,280,78,t("已領取","Claimed") if done else t("接受委託","Accept"),null if done else select.bind(i,false,n),NAVY if done else LIME)
	g.txt(75,687,1290,55,t("每日委託跟故事進度分開算。故事關隨時可以重跑。","Daily jobs don’t touch your story progress. Replay story stages any time."),22,DIM)
func select(i,e=false,d=-1):
	index=i;ch=floori(i/10.);elite=e;job=d;loan=true
	pair=["c01","c04"]
	brief()
func choose():
	title("bp_choice",t("選一條線索追","Choose a lead"),chapter.bind(ch))
	var act=db.acts[ch]
	for j in 2:
		var x=74+j*662
		g.block(x,120,625,513,NAVY)
		face(ch*2+j,1,x+184,137,244)
		g.txt(x+30,389,555,49,l(g.C.npc[ch*2+j].name),27,CYAN,false,1)
		g.para(x+33,446,558,70,l(act.leads[j]),24)
		plate(x+21,533,586,80,l(act.options[j]),send.bind({"type":"choice","index":ch*10+4,"option":j+1},chapter.bind(ch)),GOLD if j==0 else LIME)
	g.txt(80,664,1260,58,t("這會決定第八關的金色掃描門在左邊還是右邊。回章節地圖可以改選。","This decides whether the gold scan gate in stage 8 is on the left or the right. You can change it from the chapter map."),22,DIM,false,1)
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
		0:return t("時速 87 以上，衝過至少一道藍門。被兩台車夾住，五秒開不動就失敗。","Hit at least one blue gate at 87 km/h or more. If two cars pin you for five seconds, you fail.")
		1:return t("前三格是我方。名次換分數：10、7、5、3、2、1。過線時我方總分要比較高，平手就看誰拿第一。","Slots 1–3 are our team. Places score 10/7/5/3/2/1. Have more points at the line. If it’s a tie, whoever is first wins.")
		2:return t("每 30 秒淘汰最後一名。撐過五輪，留到最後就贏。","Last place is cut every 30 seconds. Survive all five and be the last one running.")
		3:return t("時間內送到，貨物完整度至少剩 %d%%。追撞、擦撞都會扣。","Deliver in time with at least %d%% of the cargo intact. Every bump costs you.")%(74 if elite else 55)
		4:return t("跑到一半會自動換第二台車，計時停 1.2 秒。兩台接力，跑進前 %d 名。","You switch to the second car automatically at halfway. The timer pauses for 1.2s. Finish in the top %d.")%(2 if elite else 3)
		5:return [t("把時速拉到 %d km/h","Reach %d km/h")%(239 if elite else 210),t("時速 80 以上，在直線踩一次煞車。","Tap the brake once on a straight, above 80 km/h."),t("整場甩尾加起來滿 %d 公尺","Drift %d m in total")%(240 if elite else 110),t("測抓地力，整場最多碰 %d 次。","Grip test. No more than %d hits.")%(4 if elite else 7)][index%10%4]
	return t("一對一，贏過軒割。","One on one. Beat Xuan.") if index==79&&step_index()==2 else (t("拿第一。","Take first place.") if elite else t("衝出黑峰車隊，跑進前三名。","Break through the Black Apex grid. Finish top three."))
func brief():
	var m=db.stages[index]
	var act=db.acts[ch]
	title("bp_brief",(t("精英挑戰     ","Elite     ") if elite else (t("每日委託     ","Night job     ") if job>=0 else t("第 %d 章 第 %d 關     ","Chapter %d, stage %d     ")%[ch+1,index%10+1]))+l(m.title),daily if job>=0 else chapter.bind(ch))
	var who=ch*2+1 if ch<7 else [10,11,12,13,14,10,11,13,14,15][index%10]
	face(who,1,60,112,406)
	g.block(60,518,406,120,NAVY)
	g.txt(79,530,372,48,l(g.C.npc[who].name),29,GOLD)
	g.txt(79,585,372,37,t("%d 號車","Car no. %d")%int(g.C.npc[who].number),21,DIM,true)
	g.txt(510,102,858,57,l(g.C.places[route()]),33,CREAM)
	var stage=t("     第 %d 場，共 3 場","     Race %d of 3")%(step_index()+1) if index in [19,79] else ""
	g.txt(510,163,866,42,l(db.acts[mode()].mode)+stage,24,CYAN)
	g.para(510,214,863,121,objective(),25)
	var note=t("第一次過關送","First clear gives")+"  "+l(db.pieces[index%10])
	if index%10==7&&job<0:note=l(act.leads[maxi(0,val(save.choice,ch)-1)])
	if elite:
		var prize=db.parts[ch*3+[3,7,9].find(index%10)]
		note=l(prize.name)+t("：",": ")+(t("重複轉材料","Duplicates become material") if has(save.collection,index) else t("掉落 25%%，最多再 %d 場一定給","25%% drop, guaranteed within %d more")%(4-val(save.pity,index)))
	if job>=0:note=t("今天的委託     1,700 金幣和 6 份材料","Tonight’s job     1,700 credits and 6 materials")
	g.para(510,343,868,74,note,23,GOLD)
	g.txt(510,420,860,49,t("看到紅色路障就閃。精英挑戰最多只能撞一次。","Dodge the red barricades. Elite runs allow only one hit on them.") if elite||mode() in [0,2] else t("三顆星：過關、最多碰 2 次、跑得夠快","Three stars: clear it, 2 hits or fewer, and be quick"),20,DIM)
	if mode()==4:
		for j in 2:plate(510+440*j,501,418,73,str(j+1)+"   "+g.namecar(pair[j])+"   ›",change_car.bind(j),NAVY,21,CYAN)
	elif mode()==5:plate(510,501,854,73,t("這場開修復中的 REGALIA LM","You drive the restored REGALIA LM"),workshop.bind(ch))
	else:plate(510,501,856,73,t("免費借車，性能跟對手一樣","Free loaner, tuned to match your rivals") if loan else g.namecar(g.p.car),func():loan=!loan;brief(),NAVY,24,CYAN)
	plate(510,603,419,85,t("直接起跑","Race now"),launch,GOLD)
	plate(949,603,418,85,t("劇情開始","Play story") if job<0 else t("查看今日委託","All dispatches"),story if job<0 else daily,LIME)
	g.txt(62,712,1310,52,t("左手轉向，右手按住煞車就甩尾，手指滑到氮氣就加速。","Steer with your left thumb. Hold brake while turning to drift, then slide to nitro."),20,DIM)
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
	g.block(-1300,-600,4040,2010,INK)
	var view=face(who,int(row[2]),66,85,618)
	view.modulate.a=.36
	g.create_tween().tween_property(view,"modulate:a",1.,.24)
	g.block(66,702,618,5,color)
	g.block(684,85,681,622,NAVY)
	g.txt(733,128,522,45,t("黑峰密令     %d / %d","Black Apex     %d / %d")%[line+1,lines.size()],20,DIM,true)
	g.txt(733,202,590,66,l(g.C.npc[who].name),40,color)
	g.txt(733,276,570,40,t("%d 號車","Car no. %d")%int(g.C.npc[who].number),19,CREAM,true)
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
	title("bp_gallery",t("證物與過場","Clues and cutscenes"),hub)
	var a=db.acts[ch]
	plate(60,109,120,75,"‹",change_archive.bind(-1))
	plate(1258,109,120,75,"›",change_archive.bind(1))
	g.txt(200,110,1040,72,t("第 %d 章     ","Chapter %d     ")%(ch+1)+l(a.name),33,GOLD,false,1)
	var labels=t("序幕|分歧|首領|交車","Opening|Fork|Rival|Delivery").split("|")
	for i in 4:
		var x=62+333*i
		face(2*ch+i%2,i,x,210,308)
		var ok=unlocked_movie(i)
		plate(x,522,308,76,labels[i] if ok else t("尚未解鎖","Locked"),show_film.bind(i,gallery) if ok else null,NAVY,22,CYAN)
	g.txt(69,631,870,62,t("證據：","Clue: ")+(l(a.proof) if has(save.evidence,ch) else t("第 8 關穿過金色掃描門就有","drive through the gold gate in stage 8")),24,LIME)
	plate(995,635,369,76,t("重看序章","Replay prologue"),talk.bind(db.prologue,gallery),GOLD)
func change_archive(n):
	ch=posmod(ch+n,8);gallery()
func workshop(n):
	ch=n
	var a=db.acts[ch]
	var owned=has(save.built,ch)
	var pcs=count(ch)
	title("bp_studio",t("組裝工坊","Workshop")+"     "+g.namecar(a.car),chapter.bind(ch) if can(ch*10) else hub)
	g.world.garage(g.C.cars[a.car],{},false,g.saved_kit(a.car),g.saved_film(a.car))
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
	g.txt(195,109,510,58,t("第 %d 章     收集 %d 件","Chapter %d     %d parts")%[ch+1,pcs],24,CREAM,false,1)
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
	if styles.size()==1:g.toast(t("拿到三星的關卡，才會解鎖外觀。","Earn three stars to unlock a finish."));return
	var at=styles.find(int(save.get("finishes",{}).get(db.acts[ch].car,0)))
	set_style(styles[(at+1)%styles.size()])
func set_style(v):
	send({"type":"look","index":ch*10,"style":v},workshop.bind(ch))
func collection():
	title("bp_collection",t("精英配件     %d / 24","Elite parts     %d / 24")%save.collection.size(),workshop.bind(ch))
	for n in 8:
		g.txt(55,106+n*76,314,66,str(n+1)+"    "+l(db.acts[n].name),19,DIM)
		for j in 3:
			var p=db.parts[n*3+j]
			var label=("✓   " if has(save.collection,p.level) else "")+l(p.name)
			plate(367+j*339,108+n*76,326,65,label,select.bind(int(p.level),true,-1) if count(n)==10 else null,NAVY,19,LIME if has(save.collection,p.level) else CREAM)
	g.txt(58,718,1310,52,t("每次過關有 25% 機率掉落，連三次沒掉，第四次一定給。重複的換成 12 份材料。","25% on each clear. Miss three times and the fourth is guaranteed. Duplicates become 12 materials."),19,GOLD)
func endings():
	title("bp_ending",t("衝線之後","After the flag"),hub)
	face(15,0,56,117,515)
	g.txt(626,130,749,55,t("想反悔隨時可以重選，收集進度不會不見。","Change your mind any time. Your collection stays."),25,CREAM)
	for n in 3:
		var ok=n<2||save.built.size()==8&&save.evidence.size()==8&&sum_stars()>=180
		var title_text=("✓   " if has(save.endings,n) else "")+(l(db.endings[n][0]) if ok else "???")
		plate(625,211+n*113,734,92,title_text,settle_end.bind(n) if ok else null,GOLD if ok&&n==2 else NAVY,28)
	g.para(628,580,724,145,t("隱藏結局要湊齊：證據 %d/8、限定車 %d/8、星星 %d/180。\n湊齊之後，X-01 會多一套黑金外觀。","The secret ending needs clues %d/8, cars %d/8 and stars %d/180.\nIt also unlocks a black and gold X-01.")%[save.evidence.size(),save.built.size(),sum_stars()],22,CYAN)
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
	title("bp_result",t("過關了","Cleared") if r.ok else t("這次沒過","Not this time"),daily if job>=0 else chapter.bind(ch))
	face(2*ch+1,3 if r.ok else 2,63,129,470)
	g.txt(571,110,796,83,l(db.stages[index].title),40,CREAM)
	g.txt(576,211,813,65,g.placing(r.place)+t("     %.2f 秒     %d 公尺     +%d 金幣     +%d 材料","     %.2f s     %d m     +%d credits     +%d materials")%[r.time,r.bp.distance,r.gold,r.metal],24,CYAN,true)
	var note=objective()
	if !r.ok:
		var reasons={"boxed":t("被兩台車卡死了","Boxed in"),"escape":t("一道藍門都沒衝過","No blue gate cleared"),"crew":t("我方總分輸了","Outscored"),"cargo":t("貨撞壞了","Cargo damaged"),"time":t("時間到了","Out of time"),"knockout":t("排最後，被淘汰了","Last place, cut"),"barrier":t("撞太多次路障","Too many barriers"),"relay":t("接力的名次不夠前面","Not far enough up"),"speed":t("極速沒拉上去","Not fast enough"),"brake":t("忘了踩煞車","No brake test"),"drift":t("甩得不夠長","Not enough drift"),"grip":t("碰太多次了","Too many hits"),"place":t("名次不夠前面","Not far enough up")}
		note=reasons.get(r.bp.reason,t("再來一次","Try again"))+t("。",". ")+note
	elif r.has("next"):note=t("這一場存好了，接著跑第 %d 場。","Checkpoint saved. On to race %d.")%(r.next+1)
	elif job>=0:note=t("今天這張委託結清了。","Today’s job is settled.")
	elif elite:
		note=l(r.part.name) if r.has("part") else (t("這件你有了，換成 12 份材料","You already had this one, so here are 12 materials") if r.get("duplicate",false) else t("這次沒掉，最多再 %d 次一定給。","Nothing this time. Guaranteed within %d more clears.")%(4-val(save.pity,index)))
	else:
		note="★".repeat(int(r.stars))+"     "+(t("拿到 ","Collected ")+l(db.pieces[index%10]) if r.first else t("已記錄最佳成績","Personal best saved"))
		if r.has("evidence"):note+="\n"+l(db.acts[ch].proof)
		if r.has("cosmetic"):note+="\n"+t("工坊已解鎖三星外觀","Workshop finish unlocked")
	g.para(575,297,778,178,note,26,GOLD)
	if !r.ok||r.has("next"):plate(575,514,766,83,t("繼續","Continue") if r.ok else t("重試本場","Retry"),brief,LIME)
	elif job>=0:plate(575,514,766,83,t("返回委託","More jobs"),daily,LIME)
	elif elite:plate(575,514,766,83,t("重複挑戰","Race again"),brief,LIME)
	elif index%10==4:plate(575,514,766,83,t("選擇情報","Choose a lead"),choose,LIME)
	elif index%10==9:plate(575,514,766,83,t("組裝工坊","Workshop"),workshop.bind(ch),LIME)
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
			msg=t("警戒 %d 級     衝過 %d 道藍門     %d 秒","Alert %d     Gates %d     %d s")%[int(m.heat),m.escaped,remain]
			if m.pinned>0:note=t("快衝出去","Break out")+"   %.1f"%(5.-m.pinned/20.)
		"crew":
			msg=t("我方 %d 分     對手 %d 分","Us %d     Them %d")%[m.points[0],m.points[1]]
		"survive":
			msg=t("場上剩 %d 台     %.1f 秒後淘汰","%d left     next cut in %.1f s")%[6-m.out.size(),m.remaining]
			if m.remaining<=5.:note=t("最後一名要出局了","Last place goes out")+"    %d"%ceili(m.remaining)
			g.meta.place.text="%d / %d"%[g.snap.order.find(0.)+1,6-m.out.size()]
		"cargo":
			msg=t("貨物 %d%%     最少要 %d%%     %d 秒","Cargo %d%%     keep %d%%     %d s")%[m.integrity,b.minCargo,remain]
		"relay":
			msg=t("換第二台了","Second car") if switched else t("再 %d 公尺換車","Swap in %d m")%maxi(0,int(b.length*.5-dist))
			if m.switch>0:note=t("換車！     ","Swapped!     ")+g.namecar(b.second.id)
		"restore":
			msg={"speed":t("最快時速 %.0f","Top speed %.0f km/h")%m.fast,"brake":t("煞車沒問題","Brakes are good") if m.brake else t("時速 80 以上踩一次煞車","Brake once above 80 km/h"),"drift":t("甩尾 %d 公尺","Drift %d m")%g.pos[0][10],"grip":t("碰撞 %d 次","Hits %d")%g.pos[0][11]}[b.exam]
		"apex":
			msg=l(g.C.npc[b.focus].name)+"     "+(t("拿第一","Finish first") if b.duel||b.elite else t("跑進前三名","Finish top three"))
	for barrier in b.barriers:
		if barrier[0]>dist&&barrier[0]-dist<136.:
			note=("‹   " if barrier[1]<0 else "   ›   ")+t("路障，往這邊閃","Barrier, go this way")+t("     %d 公尺","     %d m")%(barrier[0]-dist)
	if b.proof>0&&absf(b.proof-dist)<175:
		if m.proof:note=t("證據掃到了","Clue scanned")
		elif b.proof>dist:note=t("金色掃描門","Gold gate")+"   "+("›" if b.story==2 else "‹")+t("   %d 公尺","   %d m")%(b.proof-dist)
	display.text=msg
	display.modulate=g.CORAL if remain<=10&&b.mode!="survive" else CYAN
	g.meta.bp_event.text=note
