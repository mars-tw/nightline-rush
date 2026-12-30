# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
# 首頁、賽事、任務、設定、備份、賽前說明和結算。
# 「繼續」接著跑完整比賽。衝刺賽只能從賽事頁最下方進入。
const BACKUP="NIGHTLINE1"
const KEPT="user://last_backup.txt"
const HOLD=3.
var g
var k
var cup=preload("res://cup37.gd").new()
var free_id="play0"
var forecast=0
const SKY_NAMES=[["原賽道天氣","Track weather"],["大雨","Downpour"],["起霧","Fog"],["下雪","Snow"]]
const SKY_HINTS=[["天氣","Weather"],["積水，提前煞車","Wet · brake early"],["濕滑，彎前放慢","Damp · slow down"],["積雪，抓地最低","Snow · least grip"]]
var copied=false
var last_result={}
var defeat_acted=false
var defeat_before_pi=0
var defeat_after_pi=0
var defeat_note=""
var redeem_busy=false
var redeem_status=""
var redeem_ok=false
var redeem_edit:LineEdit
func init(game):
	g=game;k=g.kit
	cup.init(g)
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
	var intro=int(g.p.get("intro31",4))
	if intro>=4:
		# 保留自選賽道入口。快速開賽沿用本次選的路線，恢復該路線預設天氣。
		var quick_width=clampf((k.right()-x)*.235,122.,202.)
		var rows_world=[t("六車競速　·　自由選賽道","Six-car race · Pick a track"),t("飆車世界","Race World"),t("山海錦標賽　·　追逐與甩尾","Coast Cup · Pursuit · Drift"),t("18 條賽道　·　單機","18 tracks · Offline")]
		k.poster(Rect2(x,low-card_h,k.right()-x-quick_width-k.GAP,card_h),photo(g.track),rows_world,t("進入","Enter"),world_lobby,rows_world[1])
		var quick=k.column(Rect2(k.right()-quick_width,low-card_h,quick_width,card_h),k.GAP)
		k.key(quick,t("直接開跑","Quick race"),quick_race,"main",17,(card_h-k.GAP)*.5)
		if cup.active():k.key(quick,t("繼續錦標賽","Resume cup"),cup.enter,"gold",16,(card_h-k.GAP)*.5)
		else:k.key(quick,t("挑戰宿敵","Rivals"),g.events.enter,"gold",16,(card_h-k.GAP)*.5)
		return
	var next=g.next_up()
	var v={}
	for item in g.C.missions:
		if next[2].get_bound_arguments().has(item):v=item
	var go=t("出發","Go") if !v.is_empty()||next.size()>3 else t("去選","Choose")
	var rows=[t("繼續   新手第 %d / 4 場","Continue   Rookie %d / 4")%(intro+1),next[1],"",""]
	var ch=clampi(int((g.p.cursor-1)/10),0,8)
	var rain=false
	if !v.is_empty():
		ch=g.track if v.kind=="open" else int(v.ch)
		rain=wet(v,ch)
		rows[0]+="   "+g.ride_note(v)
		var selected_sky=forecast if v.kind=="open" else int(v.get("weather",0))
		var weather_note=l(SKY_NAMES[selected_sky]) if selected_sky else (t("雨天，路面濕滑","Rain, slippery") if rain else t("乾地","Dry"))
		rows[2]=l(g.C.places[ch])+"   "+t("%s 公尺","%s m")%g.comma(g.C.roads.lengths[ch] if v.kind=="open" else v.length)+"   "+weather_note
		rows[3]=l(v.story)
	elif next.size()>3:
		ch=int(next[3].track);rain=ch in WET
		rows[2]=l(g.C.places[ch])+"   "+l(g.C.black21.acts[int(next[3].ch)].mode)
		rows[3]=t("第一次過關送一件零件和金幣","First clear: one part and credits")
	else:rows[2]=t("選完才會開下一段路","Your pick opens the next road");rows[3]=t("想一想再按，之後可以重看劇情","Take your time. You can replay the story later.")
	k.poster(Rect2(x,low-card_h,k.right()-x,card_h),photo(ch),rows,go,next[2],rows[0]+" "+rows[1],rain)
# 賽前說明和成績頁的背景：那條賽道的實景，左邊壓暗放字。換頁之後馬上叫。
func intro_tune():
	g.clear("intro_tune")
	scene(0)
	k.frame(t("新手第 4 場　試試新配件","Rookie 4   Test your build"),g.home)
	var box=k.panel(k.body,10)
	k.space(box)
	k.say(box,t("先裝好引擎配件","Fit an engine part"),25,k.LIME,1)
	k.say(box,t("這次免費。已裝好的配件會保留。","Free of charge. Installed parts stay in place."),16,k.WHITE,1)
	k.say(box,t("跑完這一場，就能進飆車世界。","Finish this race to open Race World."),16,k.AQUA,1)
	k.space(box)
	k.key(box,t("裝好就出發","Fit and race"),func():
		if g.busy:return
		g.act({"op":"introTune"},func():g.sound.play("wrench");g.go_race(g.missions.m04)),"main",20,56)
func quick_race():
	if g.busy:return
	forecast=0
	free_id="play0"
	g.training=0
	g.coach=-1
	g.go_race(g.missions[free_id])

func world_lobby():
	g.clear("world_lobby")
	k.frame(t("飆車世界　｜　電腦對手","Race World   /   Computer opponents"),g.home)
	var page=k.column(k.body)
	var cards=k.grid(page,3)
	var h=minf(k.body.size.y-k.HIT-k.GAP,480.)
	k.scene_card(cards,photo(g.track),l(FREE["play0"]),t("你和 5 位電腦車手\n自選賽道、天氣和車款","You and 5 computer drivers\nChoose a track, weather and car"),world_mode.bind("play0"),k.LIME,h)
	k.scene_card(cards,photo(14),l(FREE["play5"]),t("六台車性能相同\n靠走線和氮氣搶第一","Six equal cars\nTime your nitro to take the lead"),world_mode.bind("play5"),k.AQUA,h)
	k.scene_card(cards,photo(13),t("山海錦標賽","Coast Cup"),cup.teaser(),cup.enter,k.GOLD,h)
	var links=k.grid(page,4)
	k.key(links,t("追逐與甩尾","Pursuit & drift"),g.events.enter,"main",15)
	k.key(links,t("夜線戰帖","Night letters")+"   %d / %d"%[g.duels.total(),g.C.duels34.size()*3],g.duels.enter,"gold",14)
	k.key(links,t("每週賽事","Weekly"),listing.bind("event"),"plain",15)
	k.key(links,t("其他賽事與主線","Story & races"),races,"plain",15)
func world_mode(id):
	free_id=id
	free_run()
func scene(ch):
	for n in g.ui.get_children():
		if n is TextureRect:
			g.ui.remove_child(n);n.queue_free();break
	g.backdrop.texture=photo(ch)
	g.backdrop.modulate=Color(.80,.82,.90)
	g.shade(Color("060b16f2"),Color("070d1a80"))
	g.ui.move_child(g.ui.get_child(-1),0)
const WET=[10,13,15,16,17]
func wet(v,ch):return bool(v.get("rain",false))||ch in WET||int(v.get("weather",0))>0||(v.kind=="open"&&forecast>0)
# 出發卡的底圖：每條賽道一張遊戲裡的實景。
# 只留最近用到的三張實景
var photos=[]
func photo(ch):
	for x in photos:if x[0]==ch:return x[1]
	var v=load("res://art/start/%d.jpg"%ch)
	photos.append([ch,v])
	if photos.size()>3:photos.pop_front()
	return v
# 依一般 S 級車的預估時間顯示獎勵。結算只算比賽時間。
func minutes32(track):
	return t("約 %d 分鐘","About %d min")%int(g.C.roads.routes[track].seconds/60.)
func duration32(v):
	if v.id=="play6":return t("約 45 秒","About 45 s")
	if v.get("story31",false):return t("約 40 到 60 秒","About 40–60 s")
	return minutes32(g.track if v.kind=="open" else int(v.ch))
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
	if v.get("oldLength",0)>0:gold=maxi(gold,ceili(gold*(45. if v.get("story31",false)||v.id=="play6" else g.C.roads.routes[g.track if v.kind=="open" else int(v.ch)].seconds)*130./v.oldLength))
	got.append(t("第一名約 %s 金幣","Est. %s credits for 1st")%g.comma(gold))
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
	var page=k.column(k.body)
	var row=k.grid(page,3)
	var h=minf(k.body.size.y-k.HIT-k.GAP,480.)
	k.scene_card(row,photo(clampi(int((g.p.cursor-1)/10),0,8)),t("主線","Story"),t("生涯第 %d 關，共 80 關\n巡迴、車手列傳、挑戰賽、黑峰密令","Career race %d of 80\nTour, stories, rival keys and Black Apex")%mini(80,int(g.p.cursor)),route,k.LIME,h)
	k.scene_card(row,photo(int(now[0].ch) if now else 9),t("每週","Weekly"),t("%s週\n過了 %d 場，共 %d 場\n賽季 %d 分","%s week\n%d of %d cleared\nSeason points %d")%[l(week.theme),done,now.size(),int(g.p.season.points)],listing.bind("event"),k.GOLD,h)
	k.scene_card(row,photo(12),t("自由跑","Free run"),t("%d 條賽道隨便挑\n六車競速、同級追逐、道具賽、計時賽、彎道特訓","Pick any of %d tracks\nSix-car race, equal cars, items, time trial and drills")%g.C.places.size(),free_run,k.AQUA,h)
	k.key(page,t("衝刺賽　約 45 秒","Sprint · About 45 seconds"),free_run.bind(true),"plain",16)
func route():
	g.clear("route")
	k.frame(t("主線","Story"),races)
	var list=k.grid(k.scroll(null,k.GAP,k.body),3 if k.body.size.x>820 else 2)
	var next=g.story_now()
	k.card(list,t("生涯","Career"),l(next.title) if next else (t("有個決定等你做","A choice is waiting") if int(g.p.cursor)<82 else t("八國聯賽跑完了","The eight-country league is done")),career,k.LIME,"%d / 80"%clampi(int(g.p.cursor)-1,0,80))
	k.card(list,t("巡迴：失落的三段錄音","Tour: the lost tapes"),t("三個地區，每區四場","Three regions, four races each"),g.tour.tour_map,k.AQUA,"%d / 12"%g.tour_wins())
	k.card(list,t("車手列傳","Driver stories"),t("16 位車手，每人四章","Sixteen drivers, four chapters each"),g.book.board,k.AQUA,"%d / 16"%g.book.total())
	k.card(list,t("車手挑戰賽","Rival keys"),t("第一次跑贏就拿走他的車","Win the final to take the car"),g.tour.contracts,k.GOLD,"%d / 3"%g.C.league.classes.filter(func(a):return g.p.cars.has(a.car)).size())
	k.card(list,t("黑峰密令","Black Apex files"),t("八章八十關，離線就能玩","Eight chapters, eighty stages"),g.black.enter,k.GOLD,"%d / 80"%g.p.campaign21.stars.size())
	k.card(list,t("黑峰島","Black Apex island"),t("軒割在島上等你","Xuan is waiting on the island"),apex,k.CORAL,"%d / 12"%clampi(int(g.p.ex)-1,0,12))
	k.card(list,t("許岑的工單","Cen’s jobs"),t("九種零件，每種三關","Nine parts, three tests each"),listing.bind("tech"),k.AQUA,"%d / %d"%[cleared("tech"),amount("tech")])
	k.card(list,t("人物支線","Side races"),t("生涯路上遇到的人","People you meet on the way"),listing.bind("side"),k.AQUA,"%d / %d"%[cleared("side"),amount("side")])
	k.card(list,t("指定車款","Featured cars"),t("用新手限定車和每週限定車跑","For rookie and weekly special cars"),listing.bind("car"),k.AQUA,"%d / %d"%[cleared("car"),amount("car")])
func career():
	if int(g.p.cursor)==21&&int(g.p.team)<0:choice("team")
	elif int(g.p.cursor)==81:choice("end")
	elif int(g.p.cursor)>=82:apex()
	else:details(g.story_now())
const LISTS={"special":["黑峰特別賽","Black Apex events"],"side":["人物支線","Side races"],"tech":["許岑的工單","Cen’s jobs"],"event":["每週","Weekly"],"car":["指定車款","Featured cars"]}
const Guests=preload("res://paddock.gd")
func up(kind):return {"special":apex,"event":races,"open":free_run,"main":route,"apex":apex}.get(kind,route)
func listing(kind):
	g.clear("list",kind=="special")
	g.mode=kind
	k.frame(l(LISTS[kind])+(("   "+l(g.ctx.week.theme)+"   "+t("賽季 %d 分","%d points")%int(g.p.season.points)) if kind=="event" else ""),races if kind=="event" else (apex if kind=="special" else route))
	var list=g.C.missions.filter(func(v):return v.kind==kind&&g.ctx.allowed.has(v.id))
	var box=k.scroll(null,k.GAP,k.body)
	if list.is_empty():
		k.say(box,t("拿到指定車款後就能出賽。","Get a featured car to enter."),17)
		return
	if kind=="event":k.say(box,t("%s換新。每場第一次過關加 10 分，滿 160 分送賽季車。","%s. Each first clear adds 10 points. 160 points wins the season car.")%week_end(),14,k.HINT)
	var rows=k.grid(box,2)
	for entry in list:
		var ok=g.p.weekly.done.has(entry.id) if kind=="event" else g.p.wins.has(entry.id)
		if entry.has("guest"):
			var guest=g.C.guests[int(entry.guest)]
			var line=k.line(rows,4)
			k.picture(line,Guests.tile(int(guest.sheet),0),52)
			k.card(line,"%02d   "%(int(entry.stage)+1)+l(guest.name),l(SKY_NAMES[int(entry.weather)])+" · "+g.goal(entry.goal,entry)+" · "+duration32(entry),details.bind(entry),k.LIME if ok else Color(guest.color),t("過了","Done") if ok else "")
		else:k.card(rows,l(entry.title),g.goal(entry.goal,entry)+" · "+duration32(entry),details.bind(entry),k.LIME if ok else k.AQUA,t("過了","Done") if ok else "")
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
		"open":
			if v.id!="play6":free_id=v.id
			free_run(v.id=="play6");return
	if v.goal=="choice":choice("decision");return
	g.clear("details",v.kind in ["apex","special"]||v.id=="m80")
	g.m=v;g.mode=v.kind
	if v.kind in ["apex","special"]||v.id=="m80":
		g.backdrop.texture=zero();g.shade(Color("020309f6"),Color("0a0a14b0"))
	else:scene(int(v.ch))
	k.frame(l(v.title),up(v.kind) if v.kind in ["main","apex"] else listing.bind(v.kind))
	var r=k.side(.44)
	var left=k.scroll(null,10,k.rest(r))
	var sky=int(v.get("weather",0))
	var climate=l(SKY_NAMES[sky]) if sky else (t("雨天","Rain") if v.rain else "")
	k.say(left,l(g.C.places[v.ch])+"   "+t("%d 公尺","%d m")%int(v.length)+"   "+climate,16,k.LIME)
	best_line(left,v)
	if v.has("guest"):Guests.encounter(g,left,v)
	else:k.say(left,l(v.story),16)
	k.say(left,t("目標：","Goal: ")+g.goal(v.goal,v),17,k.GOLD)
	if v.has("guest"):k.say(left,l(v.story),14,k.HINT)
	k.road(left,v,int(v.ch),84.)
	var names=[]
	for i in v.rivals:names.append(l(g.C.npc[i].name))
	if v.has("guest"):names[0]=l(g.C.guests[int(v.guest)].name)
	if names:k.say(left,t("對手：","Rivals: ")+(t("、",", ")).join(names),14,k.HINT)
	if v.kind=="car"&&v.stage==0:k.say(left,t("完賽 %d / 3 次","Finishes %d / 3")%mini(3,int(g.p.wins.get(v.id,0))),14,k.AQUA)
	var box=k.panel(r,8)
	k.say(box,duration32(v),15,k.HINT)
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
# 大廳、選單、載入與結算共用顯示名，賽事資料與舊成績仍用原本的 id。
const FREE={
	"play0":["六車競速","Six-car race"],
	"play5":["同級追逐","Equal cars"],
	"play3":["道具賽","Items"],
	"play4":["計時賽","Time trial"]
}
func race_title(mission):
	return l(FREE.get(mission.id,mission.title))
func change_track():
	if FREE.has(g.m.id):free_id=g.m.id
	free_run(g.m.id=="play6")

func free_run(sprint=false):
	g.training=0;g.drill=null
	g.clear("free")
	var v=g.missions["play6" if sprint else free_id].duplicate()
	if !sprint:v.length=g.C.roads.lengths[g.track]
	g.m=v;g.mode="open"
	scene(g.track)
	k.frame(t("衝刺賽　約 45 秒","Sprint · About 45 seconds") if sprint else t("自由跑　｜　電腦對手","Free run   /   Computer opponents"),races)
	var r=k.side(.46)
	var left=k.scroll(null,k.GAP,k.rest(r))
	if !sprint:
		var modes=k.grid(left,2)
		for id in FREE:k.key(modes,l(FREE[id]),world_mode.bind(id),"on" if id==free_id else "plain",16)
	var info32=g.C.roads.routes[g.track]
	k.say(left,duration32(v)+"   ·   "+l(info32.difficulty)+"   ·   "+t("%s 公尺","%s m")%g.comma(v.length),16,k.LIME)
	if v.id=="play3":k.say(left,t("切線撞亮箱，最多存兩件。按道具就能用。","Hit glowing boxes. Hold two. Tap to use."),15)
	else:k.say(left,t("看到「衝！」再按氮氣，就能完美起步。","Tap nitro just after GO for a perfect start."),15)
	k.say(left,t("目標：","Goal: ")+g.goal(v.goal,v)+"   "+(t("限時 90 秒","90 s limit") if sprint else t("限時 4 分鐘","4 min limit")),15,k.GOLD)
	if !sprint:
		var pair=k.grid(left,2)
		k.key(pair,t("彎道特訓","Corner school"),school,"plain",15)
		k.key(pair,t("密道圖鑑","Secret routes")+" %d/36"%g.p.get("passages32",{}).size(),passages32,"plain",15)
	best_line(left,v,g.track)
	var box=k.panel(r,8)
	k.picker(box,t("賽道 %d / %d","Track %d / %d")%[g.track+1,g.C.places.size()],l(g.C.places[g.track]),func(d):g.track=posmod(g.track+d,g.C.places.size());free_run(sprint),16)
	k.picker(box,l(SKY_HINTS[forecast]),l(SKY_NAMES[forecast]),func(d):forecast=posmod(forecast+d,SKY_NAMES.size());free_run(sprint),16)
	if r.size.y>=285.:k.road(box,v,g.track,minf(84.,r.size.y-236.))
	k.space(box)
	if r.size.y>=236.:k.say(box,g.ride_note(v),13,k.HINT,1)
	k.key(box,t("出賽","Race"),go.bind(false),"main",20,58)
func passages32():
	g.clear("passages32")
	k.frame(t("密道圖鑑","Secret routes"),free_run)
	var found=g.p.get("passages32",{})
	var body=k.scroll(null,k.GAP,k.body)
	k.say(body,t("留意路邊的燈光。從岔路開回主線，就能記下密道。","Watch the roadside lights. Rejoin the course to log a route."),15,k.HINT)
	var list=k.grid(body,2 if k.body.size.x>640. else 1)
	for i in g.C.places.size():
		var clues=[]
		for j in g.C.roads.routes[i].cuts.size():
			var cut=g.C.roads.routes[i].cuts[j]
			var key="%d-%d"%[i,j+1]
			var direction=t("右","R") if cut[2]>0 else t("左","L")
			var title=l(preload("res://forks32.gd").names[(i*2+j)%6])
			clues.append(("%s  %d m  %s"%[title,cut[0],direction]) if found.has(key) else t("未發現","Undiscovered"))
		k.card(list,l(g.C.places[i])+"   "+minutes32(i),"  /  ".join(clues),select32.bind(i),k.AQUA,"","plain",15,72)
func select32(i):
	g.track=i
	free_run()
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
		var key="%d_%d"%[g.track,i+1]
		var old=g.drive_config.get_value("best31",key,g.drive_config.get_value("best",key,0))
		k.say(v,t("本機最佳 %d 彎","Best: %d corners")%g.drive_config.get_value("best32",key,0)+(t("　舊賽道 %d 彎"," · Old track: %d corners")%old if old else ""),14,k.WHITE)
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
	k.say(box,l(v.story),16)
	k.key(box,t("看這一關","Open this stage"),details.bind(v),"main",18,56)
	if g.p.wins.has("ex12"):k.key(box,t("軒割盃與特別賽","Xuan Cup and events"),listing.bind("special"),"gold",16)
	if int(g.p.cursor)==82:k.key(box,t("換車隊重跑生涯","Replay the career with another team"),func():g.confirm(t("從第三章重新選車隊。車、配件和收藏都會留著。要重跑嗎？","Go back to chapter three and choose a team again. You keep your cars, parts and collection."),func():g.act({"op":"replay"},career),apex,t("重跑生涯","Replay")),"plain",15)

# ---- 任務 ----
func task_state():
	var d=g.p.daily
	var w=g.p.weekly
	return [int(d.n),int(d.drift),int(d.get("nitro",0)),int(w.n),w.tracks.size(),int(w.top)]
const NEEDS=[1,30,1,5,3,3]
const REWARD_IDS=[[0],[1],[2,3],[4],[5],[6,7]]
func ready_tasks():return []
func tasks():
	g.clear("tasks")
	k.frame(t("任務　達成就自動入帳","Tasks · Rewards paid automatically"),null,4)
	var have=task_state()
	var words=t("完賽|甩尾公尺|使用氮氣|完賽|跑不同賽道|跑進前三名","Finish a race|Metres drifted|Use nitro|Finish races|Different tracks|Podiums").split("|")
	var prizes=t("3,000 金幣|10 份材料|1 張配件券|1 張車輛券|5 張車輛券|5 張配件券|30 份材料|徽章一枚","3,000 credits|10 materials|1 part ticket|1 car ticket|5 car tickets|5 part tickets|30 materials|A badge").split("|")
	var box=k.scroll(null,k.GAP,k.body)
	var two=k.grid(box,2)
	for half in 2:
		var v=k.panel(two,5)
		var claimed=(g.p.daily if !half else g.p.weekly).claims
		k.say(v,t("今天","Today") if !half else t("這週","This week"),17,k.LIME if !half else k.AQUA)
		for i in range(half*3,half*3+3):
			var pending=REWARD_IDS[i].filter(func(id):return !claimed.has(float(id))&&!claimed.has(id))
			var got=pending.is_empty()
			var count=NEEDS[i] if got else mini(have[i],NEEDS[i])
			k.say(v,words[i]+"   %d / %d"%[count,NEEDS[i]],15,k.HINT if got else k.WHITE)
			var names=(REWARD_IDS[i] if got else pending).map(func(id):return prizes[id])
			k.say(v," + ".join(names)+(t("　已入帳"," · Paid") if got else ""),13,k.HINT if got else k.GOLD)
			k.progress(v,count/float(NEEDS[i]),k.HINT if got else k.LIME)

# ---- 結算（含戰敗即時升級推薦與動畫回饋）----
func estimate_time_gain(pi_a:float,st_a:Array,pi_b:float,st_b:Array,length:float)->float:
	var va=40.+pi_a*.040+float(st_a[0])*.115
	var vb=40.+pi_b*.040+float(st_b[0])*.115
	if va<=1.||vb<=va:return 0.
	return maxf(0.,length/va-length/vb)
func why(z):
	if z.get("dnf",false):return t("時間到了，這場沒跑完。","Time ran out before the finish.")
	var gap=float(z.get("gap",0.))
	match g.m.goal:
		"podium","win":
			if gap>0.01:return t("差 %.2f 秒就追上第一名","%.2f s behind first place")%gap
			return t("只差一點就進前三名，這次第 %d 名","Almost top three — finished %s")%(int(z.place) if !g.lang else g.placing(z.place)) if g.m.goal=="podium" else t("只差一步就能奪冠，這次第 %d 名","So close to 1st — finished %s")%(int(z.place) if !g.lang else g.placing(z.place))
		"clean":return t("再少撞 %d 次就能達標（這次 %d 次），進彎前輕點煞車更穩。","%d fewer hits to clear (%d this run). Tap brake before bends.")%[maxi(1,int(z.hits)-int(g.m.get("cleanMax",2))),int(z.hits)]
		"drift":return t("差 %d 公尺甩尾就達標（這次 %d 公尺）。","%d m more drift to clear (%d m this run).")%[maxi(1,int(g.m.get("driftGoal",100))-int(z.drift)),int(z.drift)]
		"boost":return t("差一次氮氣衝刺就能達標，直線按住「氮氣」就會噴。","Use nitro once on a straight to clear.")
	return ""
func best_part_upgrade():
	var p=g.p
	var cur_pi=int(g.ctx.setup.pi)
	var cur_st=g.ctx.setup.stats
	var length=float(g.m.get("length",2400.))
	# 1) 背包裡有比目前更好、未裝上的配件 → 一鍵換上（免費）
	var best_equip={}
	var best_gain=0.
	for s in 9:
		var eq_id=int(p.equip.get(str(s),-1))
		var eq_sc=-1.
		for x in p.parts:
			if int(x.id)==eq_id:eq_sc=g.yard.part_score(x);break
		for x in p.parts:
			if int(x.slot)!=s||int(x.id)==eq_id:continue
			var sc=g.yard.part_score(x)
			if sc>eq_sc+0.01:
				var diff_sc=sc-maxf(0.,eq_sc)
				if diff_sc>best_gain:
					best_gain=diff_sc;best_equip=x
	if !best_equip.is_empty():
		var est_pi=mini(1080,cur_pi+maxi(1,roundi(best_gain*3.2)))
		var next_st=cur_st.duplicate()
		var st_idx=int(g.C.bonuses.partSlotStat[int(best_equip.slot)])
		next_st[st_idx]=float(next_st[st_idx])+best_gain
		var sec=maxf(0.1,estimate_time_gain(cur_pi,cur_st,est_pi,next_st,length))
		return {"mode":"equip","part":best_equip,"pi_gain":est_pi-cur_pi,"sec":sec,"cost_text":t("免費一鍵換上","Free one-tap equip")}
	# 2) 材料與金幣夠升級身上最划算的配件 → 一鍵升級
	var best_up={}
	var best_ratio=-1.
	for s in 9:
		var eq_id=int(p.equip.get(str(s),-1))
		if eq_id<0:continue
		for x in p.parts:
			if int(x.id)!=eq_id||int(x.level)>=10:continue
			var cost=int(x.level)*250
			if int(p.gold)>=cost&&int(p.metal)>=2:
				var gain=([8,7,8,7,8,7,7,6,8][s]-[6,5,4,2,0,0][int(x.t)])*.05
				var ratio=gain/float(maxi(1,cost))
				if ratio>best_ratio:
					best_ratio=ratio;best_up={"part":x,"cost":cost,"gain":gain}
	if !best_up.is_empty():
		var x=best_up.part
		var est_pi=mini(1080,cur_pi+maxi(1,roundi(float(best_up.gain)*3.5)))
		var next_st=cur_st.duplicate()
		var st_idx=int(g.C.bonuses.partSlotStat[int(x.slot)])
		next_st[st_idx]=float(next_st[st_idx])+float(best_up.gain)
		var sec=maxf(0.1,estimate_time_gain(cur_pi,cur_st,est_pi,next_st,length))
		return {"mode":"upgrade","part":x,"pi_gain":est_pi-cur_pi,"sec":sec,"cost_text":t("%s 金幣＋2 材料","%s credits + 2 mat.")%g.comma(best_up.cost)}
	return {}
func best_car_switch():
	var p=g.p
	if p.cars.size()<2:return {}
	var ch=g.track if g.m.kind=="open" else int(g.m.ch)
	var is_wet=wet(g.m,ch)
	var cur_id=str(p.car)
	var cur_pv=g.yard.preview_setup(cur_id,g.saved_kit(cur_id),g.saved_film(cur_id))
	var cur_score=float(cur_pv.pi)+(float(cur_pv.stats[3])*1.4 if is_wet else float(cur_pv.stats[0])*.8+float(cur_pv.stats[2])*.6)
	var best={}
	var best_score=cur_score+4.
	var length=float(g.m.get("length",2400.))
	for cid in p.cars:
		if str(cid)==cur_id:continue
		var pv=g.yard.preview_setup(cid,g.saved_kit(cid),g.saved_film(cid))
		var sc=float(pv.pi)+(float(pv.stats[3])*1.4 if is_wet else float(pv.stats[0])*.8+float(pv.stats[2])*.6)
		if sc>best_score&&int(pv.pi)>int(cur_pv.pi):
			best_score=sc
			var sec=maxf(0.1,estimate_time_gain(float(cur_pv.pi),cur_pv.stats,float(pv.pi),pv.stats,length))
			best={"id":cid,"pi_gain":int(pv.pi)-int(cur_pv.pi),"sec":sec,"wet":is_wet,"grip_diff":roundi(float(pv.stats[3])-float(cur_pv.stats[3]))}
	return best
func after_defeat_ad():
	defeat_before_pi=int(g.ctx.setup.pi)
	defeat_after_pi=int(g.ctx.setup.pi)
	defeat_note=t("已啟用下一場加強：開局滿氮氣＋金幣兩倍！","Next-race boost ready: full launch nitro + 2x credits!")
	results(last_result,true)
func results(z,keep_upgrade_fx=false):
	if z is Dictionary&&z.has("cup37"):
		cup.results(z)
		return
	if z is Dictionary&&z.has("event35"):
		g.events.results(z)
		return
	last_result=z.duplicate(true) if z is Dictionary else {}
	if !keep_upgrade_fx:
		defeat_acted=false
		defeat_before_pi=int(g.ctx.setup.pi)
		defeat_after_pi=int(g.ctx.setup.pi)
		defeat_note=""
	g.clear("results",g.m.kind in ["apex","special"])
	if z.ok&&g.highlight.ready(g):
		podium_finish(z,keep_upgrade_fx)
		return
	scene(g.track if g.m.kind=="open" else int(g.m.ch))
	k.frame(race_title(g.m),null,-1)
	var is_defeat=!z.ok&&!(g.training&&g.drill)
	var r=k.side(.54,324.) if is_defeat else k.side(.50,310.)
	var left_area=k.rest(r)
	var left_rect=Rect2(left_area.position,Vector2(left_area.size.x,maxf(120.,left_area.size.y-124.))) if is_defeat else left_area
	var left=k.scroll(null,5 if is_defeat else 6,left_rect)
	var podium=k.line(left,8)
	var beat=left.create_tween().set_parallel() if !keep_upgrade_fx else null
	var accent=k.LIME if z.ok else k.GOLD
	var flag=k.art("icon_races_on" if z.ok else "icon_races")
	if beat:k.lit_icon(podium,flag,38 if is_defeat else 52,accent,beat,.06)
	else:k.picture(podium,flag,38)
	var rank=k.say(podium,g.placing(z.place),36 if is_defeat else 44,accent,0,true)
	if g.highlight.ready(g):
		var replay_button=k.key(podium,t("看重播","Replay"),g.highlight.play.bind(g),"on",15)
		replay_button.size_flags_horizontal=Control.SIZE_FILL
		replay_button.custom_minimum_size.x=84.
	var outcome=k.say(left,t("過關了","Cleared") if z.ok else why(z),16 if is_defeat else 18,k.WHITE if z.ok else k.GOLD)
	var invitation=g.clean_run.invitation(g.lang==1)
	if invitation!="":k.say(left,invitation,16,k.LIME)
	var clean=g.clean_run.summary(g.lang==1)
	if clean!="":k.say(left,clean,15,k.AQUA)
	var times=k.say(left,t("%.2f 秒   甩尾 %d 公尺   碰撞 %d 次","%.2f s   Drift %d m   Hits %d")%[z.time,z.drift,z.hits],14 if is_defeat else 15)
	var got=g.gained
	var gold_line=t("+%s 金幣","+%s credits")%g.comma(z.gold)+("  "+t("（雙倍加強）","(2x boost)") if bool(z.get("boosted",false)) else "")
	if got.get("metal",0)>0:gold_line+="   "+t("+%d 份材料","+%d materials")%got.metal
	var payout=k.say(left,gold_line,15 if is_defeat else 16,k.GOLD)
	if z.get("autoClaims",[]):k.say(left,t("任務獎勵已入帳","Task rewards collected"),14,k.LIME)
	if g.m.has("guest"):Guests.encounter(g,left,g.m,z)
	if beat:
		# 名次和獎勵全程顯示實際數字。操作升級卡重畫本頁時不重播入帳聲。
		k.illuminate(beat,rank,0.,.12)
		k.illuminate(beat,outcome,.085)
		k.illuminate(beat,times,.16)
		k.illuminate(beat,payout,.28,.26)
		if z.gold>0||got.get("metal",0)>0:
			beat.tween_callback(g.sound.play.bind("coin",-6.)).set_delay(.42)
		elif is_defeat:
			beat.tween_callback(g.sound.play.bind("ui_back",-10.)).set_delay(.28)
		if got.get("cars",[]).size()>0:
			beat.tween_callback(g.sound.play.bind("unlock",-7.)).set_delay(.74)
	var won=rewards(got)
	if won:k.say(left,t("拿到 ","You got ")+t("、",", ").join(won),16,k.AQUA)
	for id in got.get("cars",[]):k.say(left,t("%s 開回車庫了！","The %s is yours!")%g.namecar(id),17,k.LIME)
	if bool(z.get("freeBoost",false)):
		var gift=k.panel(left,4,Color("1a2e22f0"),k.LIME,10)
		k.say(gift,t("連跑三場辛苦了！送你一次免費加強","Tough 3-race streak! Free boost granted"),15,k.LIME)
		k.say(gift,t("下一場開局氮氣滿格＋金幣兩倍，直接按「再跑一次」就會生效。","Next race starts with full nitro and 2x credits. Hit Race again to use it."),13,k.WHITE)
	var box=k.panel(r,k.GAP,k.DEEP,Color.TRANSPARENT,10 if is_defeat else 12)
	if g.training&&g.drill:
		var key="%d_%d"%[g.track,g.training]
		var best=g.drive_config.get_value("best32",key,0)
		if !z.get("dnf",false):
			best=maxi(g.drill.score,best)
			g.drive_config.set_value("best32",key,best)
		if !g.replaying:g.drive_config.save(g.DRIVE_PREFS)
		k.say(left,t("特訓成功 %d / %d 彎，本機最佳 %d","Drill: %d of %d corners. Best %d")%[g.drill.score,g.drill.bends.size(),best],15,k.AQUA)
		k.space(box)
		k.key(box,t("再練一次","Again"),g.again,"main",20,60)
		k.key(box,t("換一項特訓","Change drill"),school)
		k.key(box,t("回首頁","Home"),g.home)
		return
	if !z.ok:
		var cards_box=k.scroll(box,k.GAP)
		if defeat_note!="":
			var fx_box=k.panel(cards_box,4,Color("152a3af0"),k.LIME,10)
			k.say(fx_box,defeat_note,14,k.LIME)
			var bar=k.progress(fx_box,clampf(float(defeat_before_pi)/1080.,0.05,1.),k.LIME)
			var target_fill=clampf(float(defeat_after_pi)/1080.,0.05,1.)
			if defeat_after_pi>defeat_before_pi:
				var tw=g.create_tween()
				tw.tween_method(func(v):
					if is_instance_valid(bar):bar.fill=v;bar.queue_redraw()
				,bar.fill,target_fill,0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			k.say(fx_box,t("目前性能：%d","Current rating: %d")%defeat_after_pi+(("  (+%d)"%(defeat_after_pi-defeat_before_pi)) if defeat_after_pi>defeat_before_pi else ""),13,k.AQUA)
		var cards_shown=0
		# 卡 1：馬上變強（一鍵換上更好配件 / 一鍵升級最划算配件）
		var up=best_part_upgrade()
		if !up.is_empty()&&!defeat_acted:
			cards_shown+=1
			var part_obj=up.part
			var title_c=t("馬上變強：一鍵換上 ","Power up: Equip ") if up.mode=="equip" else t("馬上變強：一鍵升級 ","Power up: Upgrade ")
			title_c+=g.yard.part_label(part_obj)
			var sub_c=t("性能 +%d・大約快 %.1f 秒（%s）","Rating +%d · ~%.1f s faster (%s)")%[int(up.pi_gain),float(up.sec),up.cost_text]
			k.card(cards_box,title_c,sub_c,func():
				if g.busy||defeat_acted:return
				defeat_acted=true
				defeat_before_pi=int(g.ctx.setup.pi)
				g.sound.play("wrench")
				g.act({"op":"tune","id":part_obj.id,"mode":up.mode,"lock":-1},func():
					defeat_after_pi=int(g.ctx.setup.pi)
					defeat_note=t("已強化：%s（性能 %d → %d）","Upgraded: %s (Rating %d → %d)")%[g.yard.part_label(part_obj),defeat_before_pi,defeat_after_pi]
					results(last_result,true)),k.LIME,t("馬上用","Apply"),"plain",14,52)
		# 卡 2：看廣告加強（僅在有廣告且今日未滿 5 次時顯示）
		var ad_left=5-int(g.p.ads.n)
		if g.device_ads&&ad_left>0&&!g.ad_loading:
			cards_shown+=1
			var boost_sec=maxf(0.4,float(g.m.get("length",2400.))/1600.)
			k.card(cards_box,t("看廣告加強（今日剩 %d / 5 次）","Watch ad to boost (%d / 5 left)")%ad_left,t("限定券＋下場滿氮氣與金幣兩倍・快 %.1f 秒","1 special ticket + full nitro & 2x credits · ~%.1f s")%boost_sec,func():
				if g.busy:return
				g.yard.ad_dialog(after_defeat_ad),k.GOLD,t("觀看","Watch"),"plain",14,52)
		# 卡 3：換台更適合這條賽道的車
		var sw=best_car_switch()
		if !sw.is_empty()&&!defeat_acted:
			cards_shown+=1
			var sw_id=str(sw.id)
			var extra_s=t("、濕地抓地 %+d"," · Wet grip %+d")%int(sw.grip_diff) if bool(sw.wet)&&int(sw.grip_diff)>0 else ""
			k.card(cards_box,t("換台車：%s","Switch car: %s")%g.namecar(sw_id),t("性能 +%d%s・大約快 %.1f 秒","Rating +%d%s · ~%.1f s faster")%[int(sw.pi_gain),extra_s,float(sw.sec)],func():
				if g.busy||defeat_acted:return
				defeat_acted=true
				defeat_before_pi=int(g.ctx.setup.pi)
				g.sound.play("car_door")
				g.act({"op":"drive","id":sw_id},func():
					defeat_after_pi=int(g.ctx.setup.pi)
					defeat_note=t("已換開：%s（性能 %d → %d）","Switched to %s (Rating %d → %d)")%[g.namecar(sw_id),defeat_before_pi,defeat_after_pi]
					results(last_result,true)),k.AQUA,t("換車","Switch"),"plain",14,52)
		if cards_shown==0&&defeat_note=="":
			k.say(cards_box,t("進彎前輕點煞車，出彎更快！也可以回車庫調整改裝與外觀加成。","Tap brake before corners for faster exits, or tune parts & looks in the garage."),14,k.HINT)
		var actions=k.column(Rect2(left_area.position.x,left_area.end.y-118.,left_area.size.x,118.),k.GAP)
		k.card(actions,t("再跑一次","Race again"),t("直接重跑同一場","Restart this race right away"),g.again,null,"","main",18,52)
		var low_f=k.line(actions)
		k.key(low_f,t("升級配件","Upgrade"),g.yard.tuning,"plain",14,48)
		k.key(low_f,t("回首頁","Home"),g.home,"plain",14,48)
		return
	k.space(box)
	var next=follow_up()
	if next:
		# 亮框上下有光條。用一行置中的描邊字，賽道名稱放不下時只留動作。
		var caption=next[0]
		if next[2].get_method() in [&"go_race",&"details",&"resume"]:
			caption=t("下一場","Next race")
			var named=caption+"   "+next[1]
			if g.UI.get_string_size(g.latin(named),HORIZONTAL_ALIGNMENT_LEFT,-1,20).x<=r.size.x-84.:
				caption=named
		k.key(box,caption,next[2],"main",20,72)
		k.key(box,t("再跑一次","Run it again"),g.again)
	else:
		k.key(box,t("再跑一次","Race again"),g.again,"main",20,72)
		if g.m.kind=="open":k.key(box,t("換賽道","Change track"),change_track)
	var low=k.line(box)
	if got.get("cars",[]).size():k.key(low,t("開這台","Drive it"),func():g.act({"op":"drive","id":got.cars[0]},g.garage))
	k.key(low,t("升級配件","Upgrade"),g.yard.tuning)
	k.key(low,t("回首頁","Home"),g.home)
func podium_finish(z,returning):
	# Show the real finish, with the player's wrap, kit and weather intact.
	for n in g.ui.get_children():
		if n is TextureRect:n.visible=false
	g.highlight.settle(g,.265)
	g.shade(Color("040c1b19"),Color("081020ab"))
	k.frame(race_title(g.m),null,-1)
	var r=k.side(.47,290.)
	var view=k.rest(r)
	var win=int(z.place)==1
	var accent=k.GOLD if win else k.LIME
	var header=k.panel(Rect2(view.position,Vector2(view.size.x,65)),1,Color("071120de"),Color.TRANSPARENT,6)
	var line=k.line(header,6)
	var beat=header.create_tween().set_parallel() if !returning else null
	if beat:k.lit_icon(line,k.art("icon_races_on"),44,accent,beat,.04)
	else:k.picture(line,k.art("icon_races_on"),44)
	var rank=k.say(line,g.placing(z.place),32,accent,0,true)
	var watch=k.key(line,t("看重播","Replay"),g.highlight.play.bind(g),"on",15,48)
	watch.size_flags_horizontal=Control.SIZE_FILL
	watch.custom_minimum_size.x=94.
	var invitation=g.clean_run.invitation(g.lang==1)
	var strip_h=64. if invitation!="" else 45.
	var strip=k.panel(Rect2(view.position.x,view.end.y-strip_h,view.size.x,strip_h),0,Color("061124e6"),Color.TRANSPARENT,7)
	if invitation!="":k.say(strip,invitation,16,k.LIME,1)
	k.say(strip,t("%.2f 秒   甩尾 %d 公尺   碰撞 %d 次","%.2f s   Drift %d m   Hits %d")%[z.time,z.drift,z.hits],14,k.WHITE,1)
	var box=k.panel(r,6,Color("081326f2"),Color.TRANSPARENT,10)
	var info=k.scroll(box,5)
	var prize=k.say(info,t("奪冠","VICTORY") if win else t("達成目標","OBJECTIVE MET"),22,accent,0,true)
	var got=g.gained
	var money="+"+g.credits(z.gold)
	if z.get("boosted",false):money+=t("（已加倍）"," (boost included)")
	if got.get("metal",0)>0:money+=t("    材料 +%d","    Materials +%d")%int(got.metal)
	var clean=g.clean_run.summary(g.lang==1)
	if clean!="":k.say(info,clean,16,k.AQUA)
	var payout=k.say(info,money,17,k.WHITE)
	if z.get("autoClaims",[]):k.say(info,t("任務獎勵已入帳","Task rewards collected"),14,k.LIME)
	var extras=rewards(got)
	for id in got.get("cars",[]):extras.append(t("新車 ","New car ")+g.namecar(id))
	if extras:k.say(info,t("、",", ").join(extras),16,k.AQUA)
	if g.m.has("guest"):Guests.encounter(g,info,g.m,z)
	if beat:
		k.illuminate(beat,rank,0.,.12)
		k.illuminate(beat,prize,.11)
		k.illuminate(beat,payout,.23,.2)
		beat.tween_callback(g.sound.play.bind("coin",-6.)).set_delay(.34)
		if got.get("cars",[]):beat.tween_callback(g.sound.play.bind("unlock",-7.)).set_delay(.64)
	var next=follow_up()
	var action=k.line(box)
	if next:k.key(action,next[0] if last_result.get("introDone",false)||g.m.id=="m03"&&int(g.p.get("intro31",4))==3 else t("下一場","Next race"),next[2],"main",18,51)
	k.key(action,t("再跑一次","Again"),g.again,"plain" if next else "main",16,51)
	var nav=k.line(box)
	if got.get("cars",[]):k.key(nav,t("開這台","Drive it"),func():g.act({"op":"drive","id":got.cars[0]},g.garage),"gold",13)
	elif g.m.kind=="open":k.key(nav,t("換賽道","Change track"),change_track,"plain",14)
	elif g.m.kind=="event":k.key(nav,t("每週賽事","Weekly"),listing.bind("event"),"plain",14)
	k.key(nav,t("升級配件","Upgrade"),g.yard.tuning,"plain",14)
	k.key(nav,t("回首頁","Home"),g.home,"plain",14)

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
	if g.m.id=="m04"&&last_result.get("introDone",false):return [t("飆車世界","Race World"),t("挑一場比賽","Choose a race"),world_lobby]
	if g.m.id=="m03"&&int(g.p.get("intro31",4))==3:return [t("裝上配件","Fit a part"),t("新手最後一場","Last rookie race"),intro_tune]
	if g.m.kind=="open":return []
	if g.m.kind in ["side","tech","event","car"]:
		for v in g.C.missions:
			if v.kind==g.m.kind&&g.ctx.allowed.has(v.id)&&!(g.p.weekly.done.has(v.id) if v.kind=="event" else g.p.wins.has(v.id))&&(v.kind!="car"||v.car==g.p.car):return [l(LISTS[v.kind]),l(v.title),details.bind(v) if v.kind=="event" else g.go_race.bind(v)]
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
	k.say(box,g.Words.TITLE[g.Words.current],16,k.AQUA)
	var locales=k.grid(box,3)
	for index in [-1,0,1,2,3,4]:
		var label=g.Words.NAMES[index] if index>=0 else g.Words.DEVICE[g.Words.current]
		k.key(locales,label,g.language.bind(index),"on" if g.Words.choice==index else "plain",15,48)
	k.volume_panel(box)
	var rows=k.grid(box,3 if k.body.size.x>820 else 2)
	k.key(rows,t("聲音：","Sound: ")+(t("開","On") if g.audio_on else t("關","Off")),func():g.toggle_audio();settings())
	k.key(rows,t("過彎自動減速：","Corner assist: ")+(t("開","On") if bool(g.preferences.get("corner_assist",true)) else t("關","Off")),func():
		g.preferences["corner_assist"]=!bool(g.preferences.get("corner_assist",true))
		g.drive_config.set_value("touch","corner_assist",g.preferences["corner_assist"])
		if !g.replaying:g.drive_config.save(g.DRIVE_PREFS)
		settings(),"on" if bool(g.preferences.get("corner_assist",true)) else "plain")
	k.key(rows,t("兌換碼","Redeem code"),redeem_page,"gold")
	k.key(rows,t("試聽配樂","Music tracks"),music_room)
	k.key(rows,t("觸控設定","Touch controls"),drive_settings)
	k.key(rows,t("備份碼，換手機用","Backup code"),backup)
	k.key(rows,t("車手紀錄與結局","Driver record"),journal)
	k.key(rows,t("隱私權與廣告","Privacy and ads"),privacy)
	k.key(rows,t("製作與授權","Credits & licenses"),about)
	var gap=Control.new();gap.custom_minimum_size=Vector2(0,16);box.add_child(gap)
	k.key(box,t("刪除玩家資料","Delete data"),delete_data,"danger")
func redeem_page():
	redeem_busy=false
	g.clear("redeem")
	k.frame(t("兌換碼","Redeem code"),settings)
	var box=k.scroll(null,10,k.body)
	k.say(box,t("輸入 16 碼兌換碼，不分大小寫，可省略空格和連字號。輸入內容會遮住，驗碼在這台裝置完成，不用連網。","Enter a 16-character gift code. Case, spaces and hyphens do not matter. The code is masked and checked offline on this device."),14,k.HINT)
	var edit_box=k.panel(box,6,k.DEEP,k.AQUA,10)
	redeem_edit=LineEdit.new()
	redeem_edit.secret=true
	redeem_edit.secret_character="•"
	redeem_edit.placeholder_text=t("請輸入兌換碼（自動遮蔽）","Enter code (masked)")
	redeem_edit.add_theme_font_override("font",g.UI)
	redeem_edit.add_theme_font_size_override("font_size",18)
	redeem_edit.add_theme_color_override("font_color",k.WHITE)
	redeem_edit.custom_minimum_size=Vector2(200,50)
	redeem_edit.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	edit_box.add_child(redeem_edit)
	var row=k.line(box)
	k.key(row,t("貼上","Paste"),func():
		var clip=str(g.get_meta("redeem_paste","") if g.has_meta("redeem_paste") else DisplayServer.clipboard_get())
		if is_instance_valid(redeem_edit):redeem_edit.text=clip,"plain",15,50)
	k.key(row,t("清除","Clear"),func():
		if is_instance_valid(redeem_edit):redeem_edit.text="","plain",15,50)
	k.key(row,t("確認兌換","Redeem"),submit_redeem,"main",17,50)
	if redeem_status!="":
		k.say(box,redeem_status,15,k.LIME if redeem_ok else k.CORAL)
	var ss_cnt=int(g.p.get("ssTickets",0))
	if ss_cnt>0:
		k.key(box,t("馬上使用 SS 級自選券（%d 張）","Use SS Car Voucher (%d)")%ss_cnt,g.yard.ss_selector,"gold",16,54)
	var used_cnt=g.p.get("redeemed",[]).size()
	if used_cnt>0:
		k.say(box,t("這個存檔已成功兌換 %d 組活動碼（換手機備份碼會一併保留已領紀錄）。","Redeemed %d code(s) on this save (carried in backup codes).")%used_cnt,13,k.HINT)
func submit_redeem():
	if g.busy||redeem_busy||!is_instance_valid(redeem_edit):return
	var raw=redeem_edit.text
	if raw.strip_edges().is_empty():
		redeem_ok=false
		redeem_status=t("請先輸入或貼上兌換碼。","Please enter or paste a code first.")
		redeem_page();return
	redeem_busy=true
	redeem_edit.text=""
	g.act({"op":"redeem","code":raw},func():
		redeem_busy=false
		var out=g.ctx.get("out",{})
		if out is Dictionary&&out.has("redeemError"):
			redeem_ok=false
			var err=str(out.redeemError)
			match err:
				"code_locked":redeem_status=t("輸入錯誤已達 5 次，請等 %d 秒後再試。","Too many wrong tries. Wait %d s and try again.")%int(out.get("waitSec",60))
				"code_expired":redeem_status=t("這組初代車手兌換碼已於 2027-03-31 過期，無法領取。","This Founder code expired on 2027-03-31.")
				"code_used":redeem_status=t("這組兌換碼已經領過了，每個存檔限領一次。","This code was already redeemed on this save.")
				_:redeem_status=t("兌換碼不正確（還可以試 %d 次）。","Invalid code (%d tries left before 1-minute lock).")%int(out.get("failsLeft",4))
		elif out is Dictionary&&out.has("redeemed"):
			redeem_ok=true
			g.sound.play("coin")
			match str(out.redeemed):
				"gm":redeem_status=t("GM 禮包已入帳：全車輛、全最高級配件、全圖鑑痛貼與資源已發放（劇情進度不變）。","GM pack redeemed: all cars, max parts, full index & resources granted (story progress unchanged).")
				"founder":redeem_status=t("初代車手禮包已入帳：SS 級自選券 1 張、金幣 30,000、材料 500、限定造型「初代車手」一套！","Founder pack redeemed: 1 SS Car Voucher, 30,000 credits, 500 materials & Founder Edition Look!")
				_:redeem_status=t("活動禮包已入帳：SS 級自選券 1 張！","Event pack redeemed: 1 SS Car Voucher!")
		redeem_page())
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
	k.key(two,t("完整隱私權政策","Full privacy policy"),func():if DisplayServer.get_name()!="headless":OS.shell_open(g.site+"/privacy"))
	k.key(two,t("廣告隱私選項","Ad privacy options"),func():g.native({"op":"privacy"}))
	k.key(two,t("回報不當廣告","Report an ad"),func():if DisplayServer.get_name()!="headless":OS.shell_open(g.site+"/support"))
func best_line(parent,v,track=-1):
	var archive=g.p.get("legacy31",{})
	var prev=g.p.get("legacy32",{})
	var older=archive.get("bests",{}).get(v.id,0)
	var before=prev.get("bests",{}).get(v.id,0)
	if track>=0:before=prev.get("trackBests",{}).get(v.id,{}).get(str(int(track)),0)
	var current=g.p.get("bests",{}).get(v.id,0)
	if track>=0:current=g.p.get("trackBests",{}).get(v.id,{}).get(str(int(track)),0)
	var times=[]
	if current:times.append(t("最佳 %.3f 秒","Best %.3f s")%current)
	if before:
		var tag=t("舊賽道 %.3f 秒","Old track %.3f s")
		times.append(tag%before)
	if older:times.append(t("舊賽道（30 版以前）%.3f 秒","Old track (pre-31) %.3f s")%older)
	if times:k.say(parent,"   ".join(times),14,k.AQUA)
func records(page=0):
	g.clear("records")
	k.frame(t("最佳成績","Best times"),journal)
	var archive=g.p.get("legacy31",{})
	var items=[]
	for v in g.C.missions:
		if g.p.bests.has(v.id)||g.p.get("legacy32",{}).get("bests",{}).has(v.id)||archive.get("bests",{}).has(v.id)||archive.get("tour",{}).has(v.id):items.append(v)
	var pages=maxi(1,ceili(items.size()/10.))
	var body=k.column(k.body)
	if pages>1:k.picker(body,"",t("第 %d / %d 頁","Page %d / %d")%[page+1,pages],func(d):records(posmod(page+d,pages)))
	var box=k.scroll(body,k.GAP)
	if page==0:
		if g.p.season.get("cup",0):k.say(box,t("本賽季盃賽 %.3f 秒","Season cup %.3f s")%g.p.season.cup,15,k.LIME)
		if g.p.get("legacy32",{}).get("cup",0):k.say(box,t("舊賽道盃賽 %.3f 秒","Old track cup %.3f s")%g.p.legacy32.cup,15,k.HINT)
		if archive.get("cup",0):k.say(box,t("舊賽道盃賽 %.3f 秒","Old track cup %.3f s")%archive.cup,15,k.HINT)
		if items.is_empty():k.say(box,t("跑完第一場就會記下時間。","Finish a race to set a time."),16,k.HINT)
	for v in items.slice(page*10,page*10+10):
		var row=k.panel(box,4,k.DEEP)
		k.say(row,l(v.title),16,k.WHITE)
		best_line(row,v)
		if v.kind=="tour":g.tour.best_scores(row,v.id)
func journal():
	g.clear("journal")
	k.frame(t("車手紀錄","Driver record"),settings)
	var box=k.scroll(null,k.GAP,k.body)
	if bool(g.p.get("gm",false)):
		k.say(box,t("GM 標記存檔：此存檔曾領取 GM 兌換碼，成就與成績不標示為一般手打紀錄。","GM save: GM code redeemed on this save; records are marked as GM rather than self-earned."),14,k.GOLD)
	k.say(box,t("信任度 %d     聯賽積分 %d     徽章 %d     等級 %d","Trust %d     Points %d     Badges %d     Level %d")%[g.p.trust,g.p.points,g.p.badges.size(),1+int(g.p.xp/500)],16,k.LIME)
	k.key(box,t("最佳成績","Best times"),records,"plain",16)
	k.say(box,t("每條路線有三個結局：一個要 180 分，一個要 15 點信任，最後一個隨時能選。","Each route has three endings. One needs 180 points, one needs 15 trust and one is always open."),14,k.HINT)
	var list=k.grid(box,3 if k.body.size.x>620 else 2)
	for i in 12:
		var ok=g.p.endings.has(float(i))||g.p.endings.has(i)
		var v=k.panel(list,0,k.PANEL)
		k.say(v,"%d   "%(i+1)+(l(g.C.endings[i]) if ok else t("還沒走到","Not reached")),15,k.GOLD if ok else k.HINT)
func music_room():
	g.clear("soundtrack")
	k.frame(t("試聽配樂","Music tracks"),settings)
	var uses=[t("選車與改裝","Garage"),t("山道與海崖","Mountain passes"),t("港區與市街","Port and city"),t("軒割與黑峰島","Xuan and Black Apex")]
	var box=k.scroll(null,k.GAP,k.body)
	k.volume_slider(k.panel(box,4,k.DEEP,Color("677c9850"),12),t("音樂","Music"),"music",g.music_vol,k.LIME,g.set_music_vol)
	k.say(box,t("點一下曲名就能試聽。","Tap a track to listen.") if g.audio_on else t("聲音關著，先到設定打開。","Sound is off. Turn it on in Settings."),14,k.HINT)
	var list=k.grid(box,2)
	for i in 4:k.card(list,l(g.loop.NAMES[i]),uses[i],func():g.loop.play_cue(i,false,true);music_room(),k.LIME if i==g.loop.selected else k.AQUA,t("播放中","Playing") if i==g.loop.selected&&g.audio_on&&g.music_vol>0.001 else "","on" if i==g.loop.selected else "plain")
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
		["haptics",t("甩尾震動","Haptics"),t("關|開","Off|On")],
		["corner_assist",t("過彎減速","Corner assist"),t("關|開","Off|On")]]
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
