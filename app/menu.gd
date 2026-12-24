# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
# 首頁、賽事、任務、設定、備份、賽前說明和結算。
# 動線：首頁最亮的是「繼續」。賽事只有三個入口：主線、每週、自由跑，其他賽事都收在主線裡。
const BACKUP="NIGHTLINE1"
const KEPT="user://last_backup.txt"
const HOLD=3.
var g
var k
var free_id="play0"
var copied=false
func init(game):
	g=game;k=g.kit
	return self
func t(zh,en):return g.tr2(zh,en)
func l(v):return g.l(v)

# ---- 首頁 ----
# 車子站在導覽右邊、出發卡上面，佔畫面六成。回傳輪胎著地的高度和地平線。
func stand_car(x,floor_y):
	var car=g.p.car
	var zone=Rect2(x,k.safe.y+k.BAR,k.size.x-x,floor_y-10.-k.safe.y-k.BAR)
	var foot=(zone.position.y+zone.size.y*.80)/k.size.y
	return [foot,g.world.showpiece(g.C.cars[car],g.active_paint(car),g.saved_kit(car),g.saved_film(car),k.size.x/k.size.y,zone.get_center().x/k.size.x,foot,.655)]
func home():
	g.black.running=false;g.unsaved={};g.m={};g.coach=-1
	g.clear("home")
	var car=g.p.car
	var low=k.bottom()
	var card_h=132. if k.roomy else 112.
	var x=k.left()+k.RAIL
	var stood=stand_car(x,low-card_h)
	var foot=stood[0]
	var sky=stood[1]
	# 背景跟著鏡頭走：照片的地平線對到車子的地平線，底部一定蓋滿。
	var tall=maxf(k.size.y*1.06,2.*(1.-sky)*k.size.y)*k.unit
	var wide=tall*g.PORT.get_width()/g.PORT.get_height()
	var seen=k.size*k.unit
	if wide<seen.x:tall*=seen.x/wide;wide=seen.x
	var at=Vector2(-(wide-seen.x)*.42,sky*seen.y-tall*.5)
	at.y=clampf(at.y,seen.y-tall,0.)
	g.backdrop.set_anchors_preset(Control.PRESET_TOP_LEFT)
	g.backdrop.position=at;g.backdrop.size=Vector2(wide,tall)
	g.backdrop.modulate=Color(.80,.84,.94)
	g.reflect(foot,Vector4(-at.x/wide,-at.y/tall,seen.x/wide,seen.y/tall))
	k.frame("",null,0,true,Color.TRANSPARENT)
	k.logo(Vector2(x,k.safe.y+6.),30)
	g.txt(x,k.safe.y+k.BAR-4.,240,22,g.namecar(car),16)
	g.txt(x,k.safe.y+k.BAR+17.,240,20,g.grade(g.C.cars[car].tier)+"   "+g.rating(g.ctx.setup.pi),13)
	# 背景是實景，字描一圈深色才看得清楚。
	for word in g.ui.get_children():
		if word is Label:
			word.add_theme_color_override("font_outline_color",Color("050a16d8"));word.add_theme_constant_override("outline_size",5)
	var next=g.next_up()
	var v={}
	for item in g.C.missions:
		if next[2].get_bound_arguments().has(item):v=item
	var go=t("出發","Go") if !v.is_empty()||next.size()>3 else t("去選","Choose")
	var rows=[t("繼續   ","Continue   ")+next[0],next[1],"",""]
	var ch=clampi(int((g.p.cursor-1)/10),0,8)
	var rain=false
	if !v.is_empty():
		ch=g.track if v.kind=="open" else int(v.ch)
		rain=wet(v,ch)
		rows[0]+="   "+g.ride_note(v)
		rows[2]=l(g.C.places[ch])+"   "+t("%s 公尺","%s m")%g.comma(v.length)+"   "+(t("雨天，路面濕滑","Rain, slippery") if rain else t("乾地","Dry"))
		rows[3]=prize(v)
	elif next.size()>3:
		ch=int(next[3].track);rain=ch in WET
		rows[2]=l(g.C.places[ch])+"   "+l(g.C.black21.acts[int(next[3].ch)].mode)
		rows[3]=t("第一次過關送一件零件和金幣","First clear: one part and credits")
	else:rows[2]=t("選完才會開下一段路","Your pick opens the next road");rows[3]=t("想一想再按，之後可以重看劇情","Take your time. You can replay the story later.")
	k.poster(Rect2(x,low-card_h,k.right()-x,card_h),photo(ch),rows,go,next[2],rows[0]+" "+rows[1],rain)
# 賽前說明和成績頁的背景：那條賽道的實景，左邊壓暗放字。換頁之後馬上叫。
func scene(ch):
	for n in g.ui.get_children():
		if n is TextureRect:
			g.ui.remove_child(n);n.queue_free();break
	g.backdrop.texture=photo(ch)
	g.backdrop.modulate=Color(.80,.82,.90)
	g.shade(Color("060b16f2"),Color("070d1a80"))
	g.ui.move_child(g.ui.get_child(-1),0)
const WET=[10,13,15,16,17]
func wet(v,ch):return bool(v.get("rain",false))||ch in WET
# 出發卡的底圖：每條賽道一張遊戲裡的實景。
# 只留最近用到的三張實景
var photos=[]
func photo(ch):
	for x in photos:if x[0]==ch:return x[1]
	var v=load("res://art/start/%d.jpg"%ch)
	photos.append([ch,v])
	if photos.size()>3:photos.pop_front()
	return v
# 跑完會拿到什麼。數字和 server/domain.mjs 的結算一樣：第一名 1,400 金幣，名次往後少一點。
func prize(v):
	var got=[]
	var first=!g.p.wins.has(v.id)
	if v.kind=="main"&&first:
		var car={10:"story0",30:"story%d"%(int(g.p.team)+1),70:"story4"}.get(int(v.order),"")
		if car&&!g.p.cars.has(car):got.append(t("新車 ","New car ")+g.namecar(car))
		got.append(t("配件券 1 張","1 part ticket"))
		if v.stage==9:got.append(t("車輛券 3 張","3 car tickets"))
	if first&&v.get("prize"):got.append(t("新車 ","New car ")+g.namecar(v.prize))
	elif first&&v.kind=="tour":got.append(l(g.C.slots[v.slot])+" "+g.C.tiers[mini(4,int(v.district)+2)]+t(" 級"," class"))
	var gold=560 if v.kind=="open" else 1400
	if first:gold+=[1400,3600][mini(1,int(v.stage))] if v.kind=="contract" else int(v.get("bonus",0))
	got.append(t("第一名 %s 金幣","%s credits for 1st")%g.comma(gold))
	return t("獎勵   ","Prize   ")+t("、",", ").join(got)

# ---- 賽事 ----
func cleared(kind):
	var n=0
	for v in g.C.missions:
		if v.kind==kind&&g.p.wins.has(v.id):n+=1
	return n
func amount(kind):return g.C.missions.filter(func(v):return v.kind==kind).size()
func races():
	g.clear("races")
	k.frame(t("賽事","Races"),null,1)
	var week=g.ctx.week
	var now=g.C.missions.filter(func(v):return v.kind=="event"&&g.ctx.allowed.has(v.id))
	var done=now.filter(func(v):return g.p.weekly.done.has(v.id)).size()
	var row=k.grid(k.column(k.body),3)
	var h=minf(k.body.size.y,480.)
	k.scene_card(row,photo(clampi(int((g.p.cursor-1)/10),0,8)),t("主線","Story"),t("生涯第 %d 關，共 80 關\n巡迴、車手列傳、挑戰賽、黑峰密令都在裡面","Career race %d of 80\nTour, driver stories, rival keys and Black Apex are all inside")%mini(80,int(g.p.cursor)),route,k.LIME,h)
	k.scene_card(row,photo(int(now[0].ch) if now else 9),t("每週","Weekly"),t("%s週\n過了 %d 場，共 %d 場\n賽季 %d 分","%s week\n%d of %d cleared\nSeason points %d")%[l(week.theme),done,now.size(),int(g.p.season.points)],listing.bind("event"),k.GOLD,h)
	k.scene_card(row,photo(12),t("自由跑","Free run"),t("%d 條賽道隨便挑\n自由練習、同級追逐、道具賽、計時賽、彎道特訓","Pick any of %d tracks\nPractice, equal cars, items, time trial and corner school")%g.C.places.size(),free_run,k.AQUA,h)
func route():
	g.clear("route")
	k.frame(t("主線","Story"),races)
	var list=k.grid(k.scroll(null,k.GAP,k.body),3 if k.body.size.x>820 else 2)
	var next=g.story_now()
	var island=int(g.p.cursor)>=82||!g.p.endings.is_empty()
	k.card(list,t("生涯","Career"),l(next.title) if next else (t("有個決定等你做","A choice is waiting") if int(g.p.cursor)<82 else t("八國聯賽跑完了","The eight-country league is done")),career,k.LIME,"%d / 80"%clampi(int(g.p.cursor)-1,0,80))
	k.card(list,t("巡迴：失落的三段錄音","Tour: the lost tapes"),t("三個地區，每區四場","Three regions, four races each"),g.tour.tour_map,k.AQUA,"%d / 12"%g.tour_wins())
	k.card(list,t("車手列傳","Driver stories"),t("16 位車手，每人四章","Sixteen drivers, four chapters each"),g.book.board,k.AQUA,"%d / 16"%g.book.total())
	k.card(list,t("車手挑戰賽","Rival keys"),t("第一次跑贏就拿走他的車","Win the final to take the car"),g.tour.contracts,k.GOLD,"%d / 3"%g.C.league.classes.filter(func(a):return g.p.cars.has(a.car)).size())
	k.card(list,t("黑峰密令","Black Apex files"),t("八章八十關，離線就能玩","Eight chapters, eighty stages"),g.black.enter,k.GOLD,"%d / 80"%g.p.campaign21.stars.size())
	k.card(list,t("黑峰島","Black Apex island"),t("軒割在島上等你","Xuan is waiting on the island") if island else t("主線選完結局就開放","Opens after your first ending"),apex if island else null,k.CORAL,"%d / 12"%clampi(int(g.p.ex)-1,0,12) if island else "")
	k.card(list,t("許岑的工單","Cen’s jobs"),t("九種零件，每種三關","Nine parts, three tests each"),listing.bind("tech"),k.AQUA,"%d / %d"%[cleared("tech"),amount("tech")])
	k.card(list,t("人物支線","Side races"),t("生涯路上遇到的人","People you meet on the way"),listing.bind("side"),k.AQUA,"%d / %d"%[cleared("side"),amount("side")])
	k.card(list,t("指定車款","Featured cars"),t("用新手限定車和每週限定車跑","For rookie and weekly special cars"),listing.bind("car"),k.AQUA,"%d / %d"%[cleared("car"),amount("car")])
func career():
	if int(g.p.cursor)==21&&int(g.p.team)<0:choice("team")
	elif int(g.p.cursor)==81:choice("end")
	elif int(g.p.cursor)>=82:apex()
	else:details(g.story_now())
const LISTS={"special":["黑峰特別賽","Black Apex events"],"side":["人物支線","Side races"],"tech":["許岑的工單","Cen’s jobs"],"event":["每週","Weekly"],"car":["指定車款","Featured cars"]}
func up(kind):return {"special":apex,"event":races,"open":free_run,"main":route,"apex":apex}.get(kind,route)
func listing(kind):
	g.clear("list",kind=="special")
	g.mode=kind
	k.frame(l(LISTS[kind])+(("   "+l(g.ctx.week.theme)+"   "+t("賽季 %d 分","%d points")%int(g.p.season.points)) if kind=="event" else ""),races if kind=="event" else (apex if kind=="special" else route))
	var list=g.C.missions.filter(func(v):return v.kind==kind&&g.ctx.allowed.has(v.id))
	var box=k.scroll(null,k.GAP,k.body)
	if list.is_empty():
		k.say(box,t("這裡還空空的。先跑完第一場生涯賽，或是拿到指定車款再回來。","Nothing here yet. Finish your first career race or get the featured car, then come back."),17)
		return
	if kind=="event":k.say(box,t("%s換新。每場第一次過關加 10 分，滿 160 分送賽季車。","%s. Each first clear adds 10 points. 160 points wins the season car.")%week_end(),14,k.HINT)
	var rows=k.grid(box,2)
	for entry in list:
		var ok=g.p.weekly.done.has(entry.id) if kind=="event" else g.p.wins.has(entry.id)
		k.card(rows,l(entry.title),g.goal(entry.goal),details.bind(entry),k.LIME if ok else k.AQUA,t("過了","Done") if ok else "")
func week_end():
	var last=Time.get_datetime_dict_from_unix_time(int(g.ctx.clock.expiry/1000)+int(Time.get_time_zone_from_system().bias)*60)
	return t("%d 月 %d 日 %02d:%02d ","Changes on %s %d at %02d:%02d")%[last.month if !g.lang else "Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec".split("|")[last.month-1],last.day,last.hour,last.minute]

# 賽前說明
func details(v):
	if v.is_empty():route();return
	match v.kind:
		"tour":g.tour.tour_brief(v);return
		"chronicle":g.book.person=int(v.person);g.book.open_stage(int(v.stage));return
		"contract":g.tour.contract_index=int(v.ch)-12;g.tour.contracts();return
		"open":free_id=v.id;free_run();return
	if v.goal=="choice":choice("decision");return
	g.clear("details",v.kind in ["apex","special"]||v.id=="m80")
	g.m=v;g.mode=v.kind
	if v.kind in ["apex","special"]||v.id=="m80":
		g.backdrop.texture=zero();g.shade(Color("020309f6"),Color("0a0a14b0"))
	else:scene(int(v.ch))
	k.frame(l(v.title),up(v.kind) if v.kind in ["main","apex"] else listing.bind(v.kind))
	var r=k.side(.44)
	var left=k.scroll(null,10,k.rest(r))
	k.say(left,l(g.C.places[v.ch])+"   "+t("%d 公尺","%d m")%int(v.length)+("   "+t("雨天","Rain") if v.rain else ""),16,k.LIME)
	k.say(left,l(v.story),16)
	k.say(left,t("目標：","Goal: ")+g.goal(v.goal),17,k.GOLD)
	k.road(left,v,int(v.ch),84.)
	var names=[]
	for i in v.rivals:names.append(l(g.C.npc[i].name))
	if names:k.say(left,t("對手：","Rivals: ")+(t("、",", ")).join(names),14,k.HINT)
	if v.kind=="car"&&v.stage==0:k.say(left,t("完賽 %d / 3 次","Finishes %d / 3")%mini(3,int(g.p.wins.get(v.id,0))),14,k.AQUA)
	var box=k.panel(r,8)
	k.say(box,t("對手性能 %d","Rivals rated %d")%int(v.pi),15,k.HINT)
	if v.kind=="car"&&g.p.car!=v.car:
		k.space(box)
		k.card(box,t("換上 ","Switch to ")+g.namecar(v.car),t("這場要用指定的車","This race needs the featured car"),func():g.act({"op":"drive","id":v.car},details.bind(v)),null,"","main",18,64)
		return
	var weak=g.better_loan(v)
	k.space(box)
	k.card(box,t("開自己的車","Drive your car"),"%s   "%g.namecar(g.p.car)+g.rating(g.ctx.setup.pi),go.bind(false),null if !weak else k.AQUA,"","main" if !weak else "plain",18,64)
	if g.can_borrow(v):k.card(box,t("借一台車","Borrow a car"),t("性能 %d，和對手一樣，免費","Rated %d, same as your rivals. Free")%mini(1000,int(v.pi)),go.bind(true),null if weak else k.AQUA,"","main" if weak else "plain",18,64)
	if weak:k.key(box,t("去升級配件","Upgrade parts"),g.yard.tuning,"plain",15)
func go(loan):g.start_race(loan)
func zero():
	if !g.ZERO:g.ZERO=load("res://art/xuan.png")
	return g.ZERO

# 自由跑：四種玩法、18 條賽道
const FREE=[["play0",["自由練習","Practice"]],["play5",["同級追逐","Equal cars"]],["play3",["道具賽","Items"]],["play4",["計時賽","Time trial"]]]
func free_run():
	g.training=0;g.drill=null
	g.clear("free")
	var v=g.missions[free_id]
	g.m=v;g.mode="open"
	scene(g.track)
	k.frame(t("自由跑","Free run"),races)
	var r=k.side(.46)
	var left=k.scroll(null,k.GAP,k.rest(r))
	var modes=k.grid(left,2)
	for f in FREE:k.key(modes,l(f[1]),func():free_id=f[0];free_run(),"on" if f[0]==free_id else "plain",16)
	k.say(left,l(v.story),15)
	k.say(left,t("目標：","Goal: ")+g.goal(v.goal)+"   "+t("對手性能 %d","Rivals rated %d")%int(v.pi),15,k.GOLD)
	k.key(left,t("彎道特訓","Corner school"),school,"plain",15)
	var box=k.panel(r,8)
	k.picker(box,t("賽道 %d / %d","Track %d / %d")%[g.track+1,g.C.places.size()],l(g.C.places[g.track]),func(d):g.track=posmod(g.track+d,g.C.places.size());free_run(),16)
	k.road(box,v,g.track,84.)
	k.space(box)
	k.say(box,g.ride_note(v),13,k.HINT,1)
	k.key(box,t("出賽","Race"),go.bind(false),"main",20,58)
func school():
	g.clear("school")
	g.m=g.missions.play5
	k.frame(t("彎道特訓","Corner school"),free_run)
	var box=k.scroll(null,k.GAP,k.body)
	k.picker(box,"",l(g.C.places[g.track]),func(d):g.track=posmod(g.track+d,g.C.places.size());school(),17)
	var two=k.grid(box,2)
	for i in 2:
		var v=k.panel(two,6,k.DEEP,k.AQUA if !i else k.GOLD)
		k.say(v,t("甩尾接氮氣","Drift boost") if !i else t("彎心走線","Apex line"),18)
		k.say(v,t("轉向時按住煞車，甩尾至少 24 公尺。過了彎心，照提示滑到氮氣，別碰牆。","Hold brake while turning, drift for 24 m, then slide to nitro when prompted. Stay off the walls.") if !i else t("在彎道中段靠內線，以時速 137 以上通過，保持路線到出彎，別碰牆。","Keep to the inside through the apex at 137 km/h or more and hold the line out."),14,k.HINT)
		k.say(v,t("本機最佳 %d 彎","Best: %d corners")%g.drive_config.get_value("best","%d_%d"%[g.track,i+1],0),14,k.WHITE)
		k.key(v,t("開始","Start"),drill.bind(i+1),"main" if !i else "gold",17)
func drill(which):
	g.training=which
	g.start_race(false)

# 決定、黑峰島
func choice(kind):
	var back=route if g.current=="route" else g.home
	g.clear("choice",kind in ["end","decision","legacy"])
	k.frame(t("合約與決定","Contracts and choices"),back)
	var options=[]
	var caption=""
	match kind:
		"team":
			options=g.C.teams
			caption=t("赤弦看你甩尾，蒼穹看你用氮氣，逆光看你少碰撞。接下來四站，你要跟哪一隊跑？","Crimson wants drifts, Skyline wants nitro and Afterlight wants clean driving. Who will you race for over the next four rounds?")
		"end":
			var base=maxi(0,int(g.p.team))*3
			options=g.C.endings.slice(base,base+3)
			caption=t("第一個結局要 180 分，第二個要 15 點信任，第三個隨時都能選。你現在有 %d 分，信任 %d。","The first ending needs 180 points, the second 15 trust. The third is always open. You have %d points and %d trust.")%[g.p.points,g.p.trust]
		"decision":
			options=[["把證據交給許岑","Give Cen the file"],["聽軒割說完","Hear Xuan out"]]
			caption=l(g.missions.ex10.story)
		"legacy":
			options=g.C.endings.slice(9)
			caption=t("「你贏了。報告和車鑰匙，都在這裡。接下來的路，由你選。」","“You won. The file and the keys are here. Where this goes next is up to you.”")
	var box=k.scroll(null,10,k.body)
	k.say(box,caption,17)
	for i in options.size():k.key(box,l(options[i]),func():g.act({"op":kind,"id":i},journal if kind=="legacy" else (apex if kind in ["decision","end"] else g.home)),"plain",18,56)
func apex():
	if int(g.p.ex)==10:choice("decision");return
	if int(g.p.ex)==13:choice("legacy");return
	g.clear("apex",true)
	g.backdrop.texture=zero()
	g.shade(Color("090a10ee"),Color("090a1030"))
	k.frame(t("黑峰島","Black Apex island"),route)
	var n=mini(int(g.p.ex),12)
	var v=g.missions["ex"+g.num(n)]
	var box=k.scroll(null,10,Rect2(k.body.position,Vector2(minf(k.body.size.x,440.),k.body.size.y)))
	k.say(box,t("第 %d 關","Stage %d")%n+"   "+l(v.title),20,k.GOLD)
	k.say(box,l(g.missions.m80.story) if int(g.p.ex)<=1 else l(v.story),16)
	k.key(box,t("看這一關","Open this stage"),details.bind(v),"main",18,56)
	if g.p.wins.has("ex12"):k.key(box,t("軒割盃與特別賽","Xuan Cup and events"),listing.bind("special"),"gold",16)
	if int(g.p.cursor)==82:k.key(box,t("換車隊重跑生涯","Replay the career with another team"),func():g.confirm(t("從第三章重新選車隊。車、配件和收藏都會留著。要重跑嗎？","Go back to chapter three and choose a team again. You keep your cars, parts and collection."),func():g.act({"op":"replay"},career),apex,t("重跑生涯","Replay")),"plain",15)

# ---- 任務 ----
func task_state():
	var d=g.p.daily
	var w=g.p.weekly
	return [int(d.n),int(d.drift),d.cars.size(),int(d.get("clean",0)),int(w.n),w.tracks.size(),int(w.top),int(w.tech)]
const NEEDS=[3,1500,2,1,15,5,5,1]
func ready_tasks():
	var have=task_state()
	var out=[]
	for i in 8:
		var got=(g.p.daily if i<4 else g.p.weekly).claims
		if have[i]>=NEEDS[i]&&!got.has(float(i))&&!got.has(i):out.append(i)
	return out
func claim(list):
	if list.is_empty():tasks();return
	var i=list.pop_front()
	g.sound.play("coin")
	g.act({"op":"claim","id":i},claim.bind(list))
func tasks():
	g.clear("tasks")
	k.frame(t("任務","Tasks"),null,4)
	var have=task_state()
	var ready=ready_tasks()
	var words=t("完成比賽|甩尾公尺|用不同的車|碰撞兩次以內完賽|完成比賽|跑不同賽道|跑進前三名|過技術挑戰","Finish races|Metres drifted|Different cars|Finish with 2 hits or fewer|Finish races|Different tracks|Podiums|Skill tests").split("|")
	var prizes=t("3,000 金幣|10 份材料|1 張配件券|1 張車輛券|5 張車輛券|5 張配件券|30 份材料|徽章一枚","3,000 credits|10 materials|1 part ticket|1 car ticket|5 car tickets|5 part tickets|30 materials|A badge").split("|")
	var box=k.scroll(null,k.GAP,k.body)
	if ready.size():k.key(box,t("領取 %d 份獎勵","Claim %d rewards")%ready.size() if ready.size()>1 else t("領取獎勵","Claim reward"),claim.bind(ready),"main",18,54)
	var two=k.grid(box,2)
	for half in 2:
		var v=k.panel(two,8)
		var all=range(half*4,half*4+4).all(func(i):return (g.p.daily if !half else g.p.weekly).claims.has(float(i))||(g.p.daily if !half else g.p.weekly).claims.has(i))
		k.say(v,(t("今天","Today") if !half else t("這週","This week"))+("   "+t("都做完了","all done") if all else ""),17,k.LIME if all else k.WHITE)
		for i in range(half*4,half*4+4):
			var got=(g.p.daily if i<4 else g.p.weekly).claims.has(float(i))
			var done=have[i]>=NEEDS[i]
			k.say(v,words[i]+"   %s / %s"%[g.comma(mini(have[i],NEEDS[i])),g.comma(NEEDS[i])],15,k.HINT if got else (k.LIME if done else k.WHITE))
			k.say(v,prizes[i]+("   "+t("領過了","claimed") if got else ""),13,k.HINT if got else k.GOLD)
			k.progress(v,have[i]/float(NEEDS[i]),k.HINT if got else k.LIME)

# ---- 結算 ----
func why(z):
	match g.m.goal:
		"podium","win":return t("要跑進前三名，這次第 %d 名。","You needed the top three and finished %s.")%(int(z.place) if !g.lang else g.placing(z.place)) if g.m.goal=="podium" else t("要拿第一名，這次第 %d 名。","You needed first place and finished %s.")%(int(z.place) if !g.lang else g.placing(z.place))
		"clean":return t("最多碰撞 2 次，這次撞了 %d 次。進彎前先點一下煞車。","2 hits at most, and you had %d. Tap the brake before a bend.")%int(z.hits)
		"drift":return t("要甩滿 100 公尺，這次甩了 %d 公尺。轉向時按住煞車。","You needed 100 m of drift and had %d. Hold the brake while turning.")%int(z.drift)
		"boost":return t("要噴一次氮氣，直線按住「氮氣」就會噴。","Use nitro at least once. Hold Nitro on a straight.")
	return ""
func results(z):
	g.clear("results",g.m.kind in ["apex","special"])
	scene(g.track if g.m.kind=="open" else int(g.m.ch))
	k.frame(l(g.m.title),null,-1)
	var r=k.side(.46)
	var left=k.scroll(null,6,k.rest(r))
	k.say(left,g.placing(z.place),46,k.LIME if z.ok else k.CORAL,0,true)
	k.say(left,t("過關了","Cleared") if z.ok else t("這次沒過","Not this time"),20)
	if !z.ok:k.say(left,why(z),15,k.GOLD)
	k.say(left,t("%.2f 秒   甩尾 %d 公尺   碰撞 %d 次","%.2f s   Drift %d m   Hits %d")%[z.time,z.drift,z.hits],15)
	var got=g.gained
	k.say(left,t("+%s 金幣","+%s credits")%g.comma(z.gold)+("   "+t("+%d 份材料","+%d materials")%got.metal if got.get("metal",0)>0 else ""),17,k.GOLD)
	var won=rewards(got)
	if won:k.say(left,t("拿到 ","You got ")+t("、",", ").join(won),15,k.AQUA)
	for id in got.get("cars",[]):k.say(left,t("%s 開回車庫了！","The %s is yours!")%g.namecar(id),18,k.LIME)
	var box=k.panel(r,8)
	if g.training&&g.drill:
		var key="%d_%d"%[g.track,g.training]
		var best=maxi(g.drill.score,g.drive_config.get_value("best",key,0))
		g.drive_config.set_value("best",key,best)
		if !g.replaying:g.drive_config.save(g.DRIVE_PREFS)
		k.say(left,t("特訓成功 %d / %d 彎，本機最佳 %d","Drill: %d of %d corners. Best %d")%[g.drill.score,g.drill.bends.size(),best],15,k.AQUA)
		k.space(box)
		k.key(box,t("再練一次","Again"),g.again,"main",20,60)
		k.key(box,t("換一項特訓","Change drill"),school)
		k.key(box,t("回首頁","Home"),g.home)
		return
	if !z.ok&&g.can_borrow(g.m)&&!g.use_loan&&int(g.ctx.setup.pi)<int(g.m.pi):
		k.say(box,t("你的車性能 %d，對手 %d。","Your car is rated %d. Rivals are %d.")%[int(g.ctx.setup.pi),int(g.m.pi)],14,k.HINT)
	k.space(box)
	var next=follow_up() if z.ok else []
	if next:
		k.card(box,t("下一場","Next race"),next[0]+"   "+next[1],next[2],null,"","main",22,72)
		k.key(box,t("再跑一次","Run it again"),g.again)
	else:
		k.card(box,t("再跑一次","Race again"),t("馬上重新起跑","Straight back to the grid"),g.again,null,"","main",22,72)
		if g.m.kind=="open":k.key(box,t("換賽道或玩法","Change track or mode"),free_run)
	var low=k.line(box)
	if got.get("cars",[]).size():k.key(low,t("開這台","Drive it"),func():g.act({"op":"drive","id":got.cars[0]},g.garage))
	k.key(low,t("升級配件","Upgrade"),g.yard.tuning)
	k.key(low,t("回首頁","Home"),g.home)
# 這場拿到的券和配件，車另外寫。
func rewards(got):
	var out=[]
	var names=t("新手券 %d 張|車輛券 %d 張|配件券 %d 張|限定券 %d 張","Rookie tickets: %d|Car tickets: %d|Part tickets: %d|Special tickets: %d").split("|")
	var wallet=got.get("wallet",[0,0,0,0])
	for i in [2,1,0,3]:if wallet[i]>0:out.append(names[i]%wallet[i])
	for x in got.get("parts",[]):out.append(t("配件 ","")+g.yard.part_label(x))
	return out
# 過關後的下一場。支線和工單接同一類的下一關，沒有了才回到主線。
func follow_up():
	if g.m.kind=="open":return []
	if g.m.kind in ["side","tech","event","car"]:
		for v in g.C.missions:
			if v.kind==g.m.kind&&g.ctx.allowed.has(v.id)&&!(g.p.weekly.done.has(v.id) if v.kind=="event" else g.p.wins.has(v.id))&&(v.kind!="car"||v.car==g.p.car):return [l(LISTS[v.kind]),l(v.title),g.go_race.bind(v)]
	return g.next_up()

# ---- 詢問 ----
# how 可以帶 risk（哪一顆會丟東西或播廣告，預設是 yes）和 hold（那一顆要按住幾秒）。
# 會丟東西的那一顆不會出現在手指剛按過的位置，連點兩下最多按到「不要」。
func confirm(s,yes,no,yes_text="",no_text="",how={}):
	var from=g.tap_spot
	g.clear("confirm")
	var x=k.left()+14
	var w=k.right()-x-14
	var words=k.column(Rect2(x,k.safe.y+14,w,k.bottom()-k.safe.y-96),0)
	words.alignment=BoxContainer.ALIGNMENT_CENTER
	k.say(words,s,17 if s.length()<(110 if !g.lang else 260) else 15)
	var half=(w-24)*.5
	var spots=[Rect2(x,k.bottom()-64,half,58),Rect2(x+half+24,k.bottom()-64,half,58)]
	if spots[0 if how.get("risk","yes")=="no" else 1].grow(g.TAP_NEAR*.5).has_point(from):spots.reverse()
	var no_say=no_text if no_text else t("取消","Cancel")
	var yes_say=yes_text if yes_text else t("確認","Confirm")
	if !how.has("hold"):
		k.place(no_say,no,spots[0],"plain",18)
		k.place(yes_say,yes,spots[1],"main",18)
		return
	k.place(no_say,no,spots[0],"main",18)
	hold_key(spots[1],how.hold,yes,how.says)

# 刪掉就救不回來：最亮的是「取消」，刪除要按住三秒，手指放開或滑出按鈕就重新算。
func delete_data():
	var p=g.p
	var words=t("這台手機上的生涯會全部刪掉：","This erases the career on this phone:")
	words+="\n"+t("・車庫裡的 %d 台車、%d 個配件、%d 張貼紙","· %d cars, %d parts and %d decals")%[p.cars.size(),p.parts.size(),p.decals.size()]
	words+="\n"+t("・金幣 %s、材料 %s，還有全部的抽卡券","· %s credits, %s materials and every draw ticket")%[g.comma(p.gold),g.comma(p.metal)]
	words+="\n"+t("・每一條賽事的進度、星星、紀錄和獎勵","· Progress, stars, records and rewards in every event")
	words+="\n"+t("刪掉就救不回來。怕後悔的話，先回上一頁做一份備份碼。觸控和聲音設定會留著。","This can’t be undone. Make a backup code first if you’re not sure. Touch and sound settings stay.")
	erase_page(t("刪除玩家資料","Delete data"),words,func():
		g.send({"op":"delete"},func():
			g.p={};g.ctx={}
			g.open_career()
			g.toast(t("資料已經刪掉了，從頭開始。","Your data has been deleted. Starting fresh.")))
	,settings)
# 存檔讀不出來時，由玩家自己決定要不要重新開始。
func reset_career():
	erase_page(t("存檔打不開","Your save won’t open"),t("先把遊戲關掉再開一次。有備份碼的話，可以貼上來救回進度。\n都不行，再清掉這台手機上的生涯從頭開始。車庫、金幣、材料、抽卡券、關卡進度和獎勵會全部刪掉，救不回來。","Close the game and open it again first. If you have a backup code, paste it to get your progress back.\nIf nothing works, you can erase the career on this phone and start over. Your garage, credits, materials, tickets, progress and rewards will all be deleted for good."),func():
		g.send({"op":"delete"},g.open_career)
	,g.open_career,t("再試一次","Try again"),backup)
func erase_page(title,words,yes,no,no_text="",extra=null):
	g.clear("erase")
	k.frame(title,null,-1,false)
	var row=k.bottom()-68
	var box=k.scroll(null,8,Rect2(k.body.position,Vector2(k.body.size.x,row-k.body.position.y-10)))
	k.say(box,words,16)
	if extra:k.key(box,t("貼上備份碼","Paste a backup code"),extra,"plain",16)
	var half=(k.body.size.x-24)*.5
	k.place(no_text if no_text else t("取消，留著資料","Cancel, keep my data"),no,Rect2(k.body.position.x,row,half,62),"main",18)
	hold_key(Rect2(k.body.position.x+half+24,row,half,62),HOLD,yes,[t("按住 3 秒刪除","Hold 3 seconds to delete"),t("正在刪除…","Deleting…")])
# 要按住才會執行的鍵。says 是平常和執行中的字。
func hold_key(at,seconds,yes,says):
	var key=k.place("",func():pass,at,"danger",17)
	g.erase={"key":key,"bar":g.block(at.position.x,at.end.y-5,0,5,k.CORAL),"wide":at.size.x,"held":0.,"sent":false,"yes":yes,"hold":seconds,"says":says}
	erase_tick(0.)
func erase_tick(dt):
	var e=g.erase
	if !is_instance_valid(e.get("key"))||e.key.is_queued_for_deletion():return
	if e.sent:
		if g.busy:return
		# 還留在這一頁就是沒做成，回到可以再按的樣子。
		e.sent=false;e.held=0.
	var on=e.key.get_draw_mode() in [BaseButton.DRAW_PRESSED,BaseButton.DRAW_HOVER_PRESSED]
	e.held=e.held+minf(dt,.1) if on&&!g.busy else 0.
	e.bar.size.x=e.wide*clampf(e.held/e.hold,0.,1.)
	e.key.text=g.latin((t("繼續按住…  %d","Keep holding…  %d")%ceili(e.hold-e.held) if e.hold>1.5 else t("繼續按住…","Keep holding…")) if on else e.says[0])
	if e.held>=e.hold:
		e.sent=true
		e.key.text=g.latin(e.says[1])
		e.yes.call()

# ---- 設定 ----
func settings():
	g.clear("settings")
	k.frame(t("設定","Settings"),g.home)
	var box=k.scroll(null,k.GAP,k.body)
	var rows=k.grid(box,3 if k.body.size.x>820 else 2)
	k.key(rows,t("聲音：","Sound: ")+(t("開","On") if g.audio_on else t("關","Off")),func():g.toggle_audio();settings())
	k.key(rows,t("配樂與音量","Music"),music_room)
	k.key(rows,t("觸控設定","Touch controls"),drive_settings)
	k.key(rows,t("Language：English","語言：繁體中文"),g.language)
	k.key(rows,t("備份碼，換手機用","Backup code"),backup)
	k.key(rows,t("車手紀錄與結局","Driver record"),journal)
	k.key(rows,t("隱私權與廣告","Privacy and ads"),privacy)
	k.key(rows,t("製作與授權","Credits & licenses"),about)
	var gap=Control.new();gap.custom_minimum_size=Vector2(0,16);box.add_child(gap)
	k.key(box,t("刪除玩家資料","Delete data"),delete_data,"danger")
func about():
	g.clear("about")
	k.frame(t("製作與授權","Credits & licenses"),settings)
	var box=k.scroll(null,10,k.body)
	k.say(box,t("遊戲製作：Nightline Rush / mars-tw\n四首配樂用 Google Gemini 的 Lyria 做成。\n車身彩繪、遠景和人物插畫用 OpenAI 的圖像工具做成。\n遊戲引擎：Godot Engine，MIT 授權。\n字型：Noto Sans CJK TC、Barlow Condensed，SIL Open Font License。\n原始碼：github.com/mars-tw/nightline-rush","Made by Nightline Rush / mars-tw\nThe four music tracks were made with Lyria in Google Gemini.\nCar wraps, backdrops and portraits were made with OpenAI image tools.\nEngine: Godot Engine, MIT license.\nFonts: Noto Sans CJK TC and Barlow Condensed, SIL Open Font License.\nSource code: github.com/mars-tw/nightline-rush"),16)
func privacy():
	g.clear("privacy")
	k.frame(t("隱私權與廣告","Privacy and ads"),settings)
	var box=k.scroll(null,10,k.body)
	k.say(box,t("車庫、進度和設定只存在這台手機，不用登入，也不會傳給我們。只有你自己按下看廣告時才會連線，由 Google AdMob 使用裝置識別碼、概略位置、互動與診斷資料提供非個人化廣告。獎勵無法轉讓或兌現。到設定選「刪除玩家資料」，或移除 App，就會清掉全部紀錄。","Your garage, progress and settings stay on this phone. There is no sign-in and nothing is sent to us. The game connects only when you choose to watch an ad. Google AdMob then uses device identifiers, approximate location, interactions and diagnostics to serve non-personalized ads. Rewards have no cash value. Delete everything from Settings, or by removing the app."),16)
	var two=k.grid(box,2)
	k.key(two,t("完整隱私權政策","Full privacy policy"),func():OS.shell_open(g.site+"/privacy"))
	k.key(two,t("廣告隱私選項","Ad privacy options"),func():g.native({"op":"privacy"}))
	k.key(two,t("回報不當廣告","Report an ad"),func():OS.shell_open(g.site+"/support"))
func journal():
	g.clear("journal")
	k.frame(t("車手紀錄","Driver record"),settings)
	var box=k.scroll(null,k.GAP,k.body)
	k.say(box,t("信任度 %d     聯賽積分 %d     徽章 %d     等級 %d","Trust %d     Points %d     Badges %d     Level %d")%[g.p.trust,g.p.points,g.p.badges.size(),1+int(g.p.xp/500)],16,k.LIME)
	k.say(box,t("每條路線有三個結局：一個要 180 分，一個要 15 點信任，最後一個隨時能選。","Each route has three endings. One needs 180 points, one needs 15 trust and one is always open."),14,k.HINT)
	var list=k.grid(box,3 if k.body.size.x>620 else 2)
	for i in 12:
		var ok=g.p.endings.has(float(i))||g.p.endings.has(i)
		var v=k.panel(list,0,k.PANEL)
		k.say(v,"%d   "%(i+1)+(l(g.C.endings[i]) if ok else t("還沒走到","Not reached")),15,k.GOLD if ok else k.HINT)
func music_room():
	g.clear("soundtrack")
	k.frame(t("配樂與音量","Music"),settings)
	var uses=[t("選車與改裝","Garage"),t("山道與海崖","Mountain passes"),t("港區與市街","Port and city"),t("軒割與黑峰島","Xuan and Black Apex")]
	var box=k.scroll(null,k.GAP,k.body)
	k.say(box,t("音量","Volume"),15,k.HINT)
	k.tabs(box,[t("關","Off"),"25%","50%","75%","100%"],g.loop.level,func(i):
		g.loop.set_level(i)
		g.drive_config.set_value("audio","music",g.loop.level)
		if g.drive_config.save(g.DRIVE_PREFS)!=OK:push_warning("Unable to save music volume")
		music_room())
	k.say(box,t("點一下曲名就能試聽。","Tap a track to listen.") if g.audio_on else t("聲音關著，先到設定打開。","Sound is off. Turn it on in Settings."),14,k.HINT)
	var list=k.grid(box,2)
	for i in 4:k.card(list,l(g.loop.NAMES[i]),uses[i],func():g.loop.play_cue(i,false,true);music_room(),k.LIME if i==g.loop.selected else k.AQUA,t("播放中","Playing") if i==g.loop.selected&&g.audio_on&&g.loop.level>0 else "","on" if i==g.loop.selected else "plain")
func tune(field):
	if g.preferences[field] is bool:g.preferences[field]=!g.preferences[field]
	else:g.preferences[field]=(g.preferences[field]+1)%3
	g.drive_config.set_value("touch",field,g.preferences[field])
	if g.drive_config.save(g.DRIVE_PREFS)!=OK:push_warning("Unable to save control settings")
	drive_settings()
func drive_settings():
	g.clear("drive_settings")
	k.frame(t("觸控設定","Touch controls"),settings,-1,false)
	var rows=[
		["style",t("轉向","Steering"),t("浮動控制球|固定控制球|左右點按","Floating|Fixed|Tap arrows")],
		["response",t("靈敏度","Response"),t("穩定|標準|靈敏","Smooth|Normal|Quick")],
		["layout",t("按鈕大小","Buttons"),t("小|中|大","Small|Medium|Large")],
		["mirrored",t("轉向用手","Steer with"),t("左手|右手","Left|Right")],
		["haptics",t("甩尾震動","Haptics"),t("關|開","Off|On")]]
	var top=k.column(Rect2(k.body.position,Vector2(k.body.size.x,100)),8)
	var h=k.line(top)
	for row in rows:
		var on=row[0]!="response"||g.preferences.style!=2
		k.key(h,row[1]+"\n"+(row[2].split("|")[int(g.preferences[row[0]])] if on else "—"),tune.bind(row[0]) if on else null,"plain",14,56)
	var lines=t("在左邊按下，再左右滑動。|從控制球中心往左右滑動。|按住左箭頭或右箭頭轉向。","Touch down on the left and slide sideways.|Slide from the centre of the stick.|Hold either arrow.").split("|")
	k.say(top,lines[g.preferences.style]+t("可以在下面試按。"," Try it below."),14,k.HINT,1)
	g.pad=load("res://touch_drive.gd").new()
	g.pad.english=g.lang==1
	g.ui.add_child(g.pad)
	g.pad.arrange(g.preferences,k)
	g.pad.hint=false

# ---- 備份碼：把整份進度變成一段文字，貼到另一台手機就能接著玩 ----
func pack(save):
	return "%s-%s-%s"%[BACKUP,save.sha256_text().left(8),Marshalls.raw_to_base64(save.to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)).replace("+",".").replace("/","_").replace("=","")]
# 回傳 [存檔文字, 錯誤說明]
func unpack(code):
	code=str(code)
	for junk in [" ","\n","\r","\t","\u200b","　"]:code=code.replace(junk,"")
	if code.is_empty():return ["",t("剪貼簿是空的。先在原本的手機按「複製備份碼」，再把那段文字複製過來。","The clipboard is empty. Tap Copy backup code on the other phone, then copy that text here.")]
	var parts=code.split("-")
	if !code.begins_with("NIGHTLINE"):return ["",t("這不是夜線競速的備份碼。備份碼的開頭是 NIGHTLINE。","That isn’t a Nightline Rush backup code. Codes start with NIGHTLINE.")]
	if parts[0]!=BACKUP:return ["",t("這段備份碼是比較新的版本做的，先更新遊戲再貼一次。","This backup code comes from a newer version. Update the game, then try again.")]
	var broken=t("這段備份碼少了幾個字，或是被改過。回去把整段重新複製一次。","Part of this code is missing or changed. Copy the whole code again.")
	if parts.size()!=3||parts[1].length()!=8:return ["",broken]
	var body=parts[2].replace(".","+").replace("_","/")
	if body.length()%4==1:return ["",broken]
	while body.length()%4:body+="="
	var raw=Marshalls.base64_to_raw(body)
	if raw.size()<20||raw[0]!=31||raw[1]!=139:return ["",broken]
	var save=raw.decompress_dynamic(2000000,FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
	if save.is_empty()||save.sha256_text().left(8)!=parts[1]:return ["",broken]
	return [save,""]
func summary(save):
	return t("主線過 %d 關，%d 台車，%s 金幣","%d story races cleared, %d cars, %s credits")%[clampi(int(save.get("cursor",1))-1,0,80),save.get("cars",[]).size(),g.comma(save.get("gold",0))]
func backup():
	g.clear("backup")
	var fresh=g.p.is_empty()
	k.frame(t("備份碼","Backup code"),g.open_career if fresh else settings)
	var box=k.scroll(null,10,k.body)
	k.say(box,t("換手機時，在舊手機複製備份碼，傳給自己，再到新手機貼上，就能接著玩。備份碼裡有你的車、配件、金幣和全部進度。","To change phones, copy the code on your old phone, send it to yourself and paste it on the new one. The code holds your cars, parts, credits and all progress."),15)
	if !fresh:
		k.say(box,t("現在這份：","This career: ")+summary(g.p),14,k.AQUA)
		k.key(box,t("複製好了，去貼給自己","Copied. Now send it to yourself") if copied else t("複製備份碼","Copy backup code"),copy_code,"on" if copied else "main",18,56)
	k.key(box,t("貼上備份碼","Paste a backup code"),paste_code,"main" if fresh else "plain",17,52)
	if FileAccess.file_exists(KEPT):k.key(box,t("換回貼上之前的那份進度","Go back to the progress you had before pasting"),func():ask_restore(FileAccess.get_file_as_string(KEPT)),"plain",15)
	copied=false
func copy_code():
	g.send({"op":"export"},func():
		var code=pack(str(g.reply.get("save","")))
		DisplayServer.clipboard_set(code)
		g.set_meta("code",code)
		copied=true
		backup())
func paste_code():ask_restore(g.get_meta("paste","") if g.has_meta("paste") else DisplayServer.clipboard_get())
func ask_restore(code):
	var got=unpack(code)
	if got[1]:
		g.confirm(got[1],paste_code,backup,t("再貼一次","Paste again"),t("返回","Back"))
		return
	var next=JSON.parse_string(got[0])
	if !(next is Dictionary):
		g.confirm(t("這段備份碼裡的資料不完整，沒有換掉你的進度。","The data in this backup code is incomplete. Your progress was not changed."),paste_code,backup,t("再貼一次","Paste again"),t("返回","Back"))
		return
	var words=t("這段備份：","This backup: ")+summary(next)
	if !g.p.is_empty():words+="\n"+t("現在這份：","Current career: ")+summary(g.p)+"\n\n"+t("要換成備份那一份嗎？現在這份會先留起來，隨時換得回來。","Switch to the backup? Your current career is kept first, so you can switch back.")
	g.confirm(words,restore.bind(got[0]),backup,t("換成這份","Switch"),t("不要換","Keep mine"))
func restore(save):
	var write=func():g.send({"op":"import","save":save},func():
		g.home()
		g.toast(t("進度換好了。","Your progress is ready.")))
	if g.p.is_empty():write.call();return
	# 先把現在這份存成備份，寫不進去就不換。
	g.send({"op":"export"},func():
		var f=FileAccess.open(KEPT+".new",FileAccess.WRITE)
		var now=pack(str(g.reply.get("save","")))
		if f:f.store_string(now);f.close()
		if !f||FileAccess.get_file_as_string(KEPT+".new")!=now||DirAccess.rename_absolute(KEPT+".new",KEPT)!=OK:
			backup();g.toast(t("手機空間滿了，現在這份留不住，所以沒有換。先清出一點空間。","Your phone is out of storage, so your current career couldn’t be kept. Nothing was changed."));return
		write.call())
