# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
# 巡迴（三段錄音）和車手挑戰賽。
var g
var k
var region=0
var focus=""
var contract_index=0
func init(game):
	g=game;k=g.kit
	return self
func t(zh,en):return g.tr2(zh,en)
func l(v):return g.l(v)
func tour_map():
	g.clear("tour")
	k.frame(t("巡迴   %d / 36 顆星","Tour   %d of 36 stars")%g.tour_stars(),g.menu.route)
	var a=g.C.tour[region]
	var ink=Color(a.color)
	var row=k.tabs(k.column(Rect2(k.body.position,Vector2(k.body.size.x,k.HIT))),g.C.tour.map(func(v):return l(v.place)),region,func(i):region=i;focus="";tour_map())
	var area=Rect2(k.body.position.x,k.body.position.y+k.HIT+8,k.body.size.x,k.body.size.y-k.HIT-8)
	if !a.ids.has(focus):
		focus=a.ids[0]
		for id in a.ids:
			if g.ctx.allowed.has(id)&&!g.p.wins.has(id):focus=id;break
	var half=area.size.x*.52
	var list=k.scroll(null,k.GAP,Rect2(area.position,Vector2(half,area.size.y)))
	for j in 4:
		var id=a.ids[j]
		var v=g.missions[id]
		var ok=g.ctx.allowed.has(id)
		k.card(list,["1","2A","2B","3"][j]+"   "+l(v.title),g.goal(v.goal)+"   "+(k.stars(g.score_info(id).stars) if g.p.wins.has(id) else (t("可以挑戰","Ready") if ok else t("還沒開","Locked"))),func():focus=id;tour_map(),ink if ok else k.HINT,"","on" if id==focus else "plain",16,56)
	k.card(list,t("決賽獎勵","Final prize"),g.namecar(a.car),tour_car,k.GOLD,t("有了","Owned") if g.p.cars.has(a.car) else "","plain",15,54)
	var v=g.missions[focus]
	var can=g.ctx.allowed.has(focus)
	var box=k.panel(Rect2(area.position.x+half+k.GAP,area.position.y,area.size.x-half-k.GAP,area.size.y),8)
	var top=k.scroll(box,8)
	k.road(top,v,int(a.ch),84.)
	k.say(top,g.objective(v),15,ink)
	if can:best_scores(top,focus)
	else:k.say(top,g.requirements(v),14,k.GOLD)
	if can:k.key(box,t("看這一場","Open this race"),tour_brief.bind(v),"main",18,54)
func best_scores(parent,id):
	var old=g.p.get("legacy31",{}).get("tour",{}).get(id,{})
	var previous31=g.p.get("legacy32",{}).get("tour",{}).get(id,{})
	for rec in [g.score_info(id),previous31,old]:
		if rec.is_empty():continue
		var previous=is_same(rec,old)||is_same(rec,previous31)
		var label=t("舊賽道　","Old track · ") if previous else t("新賽道　","New track · ")
		label+=t("跑過 %d 次，最佳 %d","%d runs, best %d")%[rec.tries,rec.score] if rec.tries else t("還沒跑過","No attempts yet")
		if rec.fastest:label+=t("　最快過關 %.3f 秒"," · Best clear %.3f s")%rec.fastest
		k.say(parent,label,14,k.HINT if previous else k.AQUA)
func tour_brief(v):
	if !g.ctx.allowed.has(v.id):return
	g.m=v;g.mode="tour";region=int(v.district);focus=v.id
	g.clear("tour_brief")
	var a=g.C.tour[region]
	g.menu.scene(int(a.ch))
	k.frame(l(v.title),tour_map)
	var r=k.side(.46)
	var left=k.scroll(null,9,k.rest(r))
	k.say(left,(l(a.intro)+" " if v.stage==0 else "")+l(v.story),16)
	k.say(left,t("目標：","Goal: ")+g.objective(v),16,k.GOLD)
	var reward=g.namecar(v.prize) if v.prize else l(g.C.slots[v.slot])+" "+g.C.tiers[2+region]+t(" 級"," class")
	k.say(left,t("第一次過關送 %s 和至少 %s 金幣","First clear: %s and at least %s credits")%[reward,g.comma(ceili(v.bonus*120.*130./v.oldLength))] if !g.p.wins.has(v.id) else t("獎勵領過了，可以重跑刷新紀錄","Prize claimed. Replay for a better record."),14,k.AQUA)
	var expert=ceili(v.challenge.target*1.4) if v.goal=="zone" else mini(v.challenge.marks.size(),int(v.challenge.target)+1)
	k.say(left,t("過關一顆星，碰撞 %d 次以內再一顆，達到 %d %s再一顆。新拿到的星星會加送材料。","One star for a clear, one for %d hits or fewer, one for reaching %d %s. New stars earn extra materials.")%[int(v.get("cleanMax",ceili(2.*v.length/v.oldLength))),expert,t("公尺","m") if v.goal=="zone" else t("道門","gates")],14,k.HINT)
	var box=k.panel(r,8)
	k.road(box,v,int(a.ch),64.)
	var weak=g.better_loan(v)
	k.space(box)
	k.card(box,t("開自己的車","Drive your car"),"%s   "%g.namecar(g.p.car)+g.rating(g.ctx.setup.pi),g.start_race.bind(false),null if !weak else k.AQUA,"","main" if !weak else "plain",17,58)
	k.card(box,t("借一台車","Borrow a car"),t("性能 %d，和對手一樣，免費","Rated %d, same as your rivals. Free")%mini(1000,int(v.pi)),g.start_race.bind(true),null if weak else k.AQUA,"","main" if weak else "plain",17,58)
func tour_car():
	g.clear("tour_car")
	var a=g.C.tour[region]
	var car=g.C.cars[a.car]
	var mine=g.p.cars.has(a.car)
	g.world.garage(car,g.active_paint(a.car),true,g.saved_kit(a.car),g.saved_film(a.car))
	k.frame(t("巡迴獎勵車","Tour prize car"),tour_map)
	var at=k.side(.44)
	k.aim(k.rest(at),.31)
	var box=k.panel(at,8)
	var v=k.scroll(box,8)
	k.say(v,g.namecar(a.car),20)
	k.say(v,g.grade(car.tier)+"   "+g.rating(car.pi),15,Color(a.color))
	k.say(v,[t("短尾翼斜背跑車。加速靈敏，適合切換車道。","Fastback with a ducktail. Quick acceleration for lane changes."),t("高尾翼和車頂進氣口。抓地力和甩尾適合連續彎。","High wing and roof scoop. Extra grip and drift control for hairpins."),t("雙導流鰭的 GT 廠車。直線極速和氮氣最強。","Twin-fin GT. The fastest of these three on boost.")][region],15,k.HINT)
	k.say(v,t("已經在你的車庫","In your garage") if mine else t("跑贏「%s」就是你的，不用抽。","Win “%s” to unlock. No draw needed.")%l(g.missions[a.ids[3]].title),14,k.GOLD)
	if mine:
		k.key(box,t("聽這段錄音","Read the tape"),transcript)
		k.key(box,t("開這台","Drive this car"),func():g.act({"op":"drive","id":a.car},g.garage),"main",18,54)
func transcript():
	var a=g.C.tour[region]
	if !g.p.wins.has(a.ids[3]):return
	g.clear("archive")
	k.frame(t("第 %d 段錄音   ","Tape %d   ")%(region+1)+l(a.place),tour_car)
	var box=k.scroll(null,14,k.body)
	k.say(box,l(a.intro),17)
	k.say(box,l(a.payoff),17,Color(a.color))
func tour_results(z):
	var prize=z.unlock!=""
	g.clear("prize" if prize else "results")
	var a=g.C.tour[int(g.m.district)]
	if prize:g.world.garage(g.C.cars[z.unlock],{},true)
	else:g.menu.scene(int(a.ch))
	k.frame(l(g.m.title),null,-1)
	var r=k.side(.46)
	if prize:k.aim(k.rest(r),.31)
	if !prize:
		var left=k.scroll(null,6,k.rest(r))
		k.say(left,g.placing(z.place),42,k.LIME if z.ok else k.CORAL,0,true)
		k.say(left,t("過關了","Cleared") if z.ok else t("這次沒過","Not this time"),20)
		if z.ok:k.star_row(left,z.earned)
		if z.get("dnf",false):k.say(left,g.menu.why(z),15,k.GOLD)
		elif !z.ok:k.say(left,t("目標是%s，這次 %d。","The goal was to %s. You got %d.")%[g.objective(g.m) if !g.lang else g.objective(g.m).to_lower(),int(z.score)],15,k.GOLD)
		else:k.say(left,(t("甩尾 %d 公尺","Drift %d m")%int(z.score) if g.m.goal=="zone" else t("過了 %d 道門","%d gates")%int(z.score))+("   "+t("新紀錄 %.2f 秒","New record %.2f s")%z.fastest if z.record else ""),15)
		k.say(left,t("%.2f 秒   碰撞 %d 次","%.2f s   Hits %d")%[z.time,z.hits],15,k.HINT)
		k.say(left,t("+%s 金幣","+%s credits")%g.comma(z.gold)+("   "+t("+%d 份材料","+%d materials")%int(g.gained.metal) if g.gained.get("metal",0)>0 else "")+("   "+t("拿到一件配件","New part") if z.ok&&z.first else ""),16,k.GOLD)
	var box=k.panel(r,8)
	if prize:
		var v=k.scroll(box,8)
		k.say(v,t("%s 開回車庫了！","The %s is yours!")%g.namecar(z.unlock),20,k.LIME)
		k.say(v,l(a.payoff),15)
	else:k.space(box)
	var next=g.next_up() if z.ok else []
	var tour_race=g.tour_next()
	if z.ok&&tour_race:next=[t("巡迴","Tour"),l(tour_race.title),g.go_race.bind(tour_race)]
	if prize:k.key(box,t("開這台","Drive this car"),func():g.act({"op":"drive","id":z.unlock},g.garage),"plain",17,52)
	if next:k.card(box,t("下一場","Next race"),next[0]+"   "+next[1],next[2],null,"","main",21,66)
	else:k.card(box,t("再跑一次","Race again"),t("馬上重新起跑","Straight back to the grid"),g.again,null,"","main",21,66)
	var low=k.line(box)
	if z.ok:k.key(low,t("再跑一次","Again"),g.again)
	k.key(low,t("回地圖","Map"),tour_map)
	k.key(low,t("回首頁","Home"),g.home)

# ---- 車手挑戰賽 ----
func contracts():
	g.clear("contracts")
	var a=g.C.league.classes[contract_index]
	var car=g.C.cars[a.car]
	var heat=g.p.wins.get(a.ids[0],0)>0
	var won=g.p.cars.has(a.car)
	g.world.garage(car,{},true)
	g.world.garage_angle=-.59
	g.shade(Color("030d1700"),Color("060d19d0"))
	k.frame(t("車手挑戰賽","Rival keys"),g.menu.route)
	var r=k.side(.52,310.)
	var free=k.rest(r)
	k.aim(free,.31)
	k.say(k.column(Rect2(free.position.x,free.end.y-60,free.size.x,58),0),car.name+"\n"+(t("已經是你的","Already yours") if won else t("跑贏決賽就是你的","Win the final to take it")),15,k.GOLD)
	var box=k.panel(r,8)
	k.tabs(box,g.C.league.classes.map(func(v):return l(g.C.npc[v.person].name)),contract_index,func(i):contract_index=i;contracts(),14)
	var v=k.scroll(box,8)
	k.say(v,l(a.place)+t("   六台車性能都是 600","   All six cars are rated 600"),14,k.AQUA)
	k.say(v,l(a.final if heat else a.qualifier),15)
	k.road(v,g.missions[a.ids[1]],int(a.ch),70.)
	var low=k.line(box)
	var first=k.key(low,t("資格賽\n跑進前三名","Qualifier\nTop three"),enter.bind(0),"plain" if heat else "main",15,56)
	var last=k.key(low,(t("決賽\n拿第一名","Final\nWin it") if heat else t("決賽\n先過資格賽","Final\nQualify first")),enter.bind(1) if heat else null,"main" if heat else "plain",15,56)
	if heat:k.done(first)
	if won:k.done(last)
func enter(stage):
	if g.busy:return
	var a=g.C.league.classes[contract_index]
	if !g.ctx.allowed.has(a.ids[stage]):return
	g.track=int(a.ch)
	g.m=g.missions[a.ids[stage]];g.mode="contract"
	g.start_race(false)
func contract_result():
	var z=g.ctx.out
	contract_index=int(g.m.ch)-12
	var a=g.C.league.classes[contract_index]
	g.clear("trophy")
	g.world.garage(g.C.cars[a.car],{},true)
	g.world.garage_angle=-.62
	k.frame(l(g.m.title),null,-1)
	var at=k.side(.48)
	k.aim(k.rest(at),.31)
	var box=k.panel(at,8)
	var v=k.scroll(box,8)
	k.say(v,g.placing(z.place)+"   "+t("%.2f 秒","%.2f s")%z.time,30,k.LIME if z.ok else k.CORAL,0,true)
	if z.get("dnf",false):k.say(v,g.menu.why(z),15,k.CORAL)
	var earned=z.get("unlock","")==a.car
	k.say(v,t("換一條進彎的線，再跑一次。","Try a different line into the bends.") if !z.ok else (t("資格賽過了，決賽在等你。","Qualified. The final is waiting.") if g.m.stage==0 else (t("%s 開回車庫了！","The %s is yours!")%g.C.cars[a.car].name if earned else t("又贏一次。這台車你早就有了。","Won again. You already own this one."))),16,k.GOLD)
	k.say(v,t("+%s 金幣   甩尾 %d 公尺","+%s credits   Drift %d m")%[g.comma(z.gold),z.drift],15)
	if earned:k.key(box,t("開這台","Drive this car"),func():g.act({"op":"drive","id":a.car},g.garage),"plain",17,52)
	if z.ok&&g.m.stage==0:k.card(box,t("下一場","Next race"),t("決賽，拿第一名","The final. Win it."),enter.bind(1),null,"","main",21,66)
	elif z.ok:
		var next=g.next_up()
		k.card(box,t("下一場","Next race"),next[0]+"   "+next[1],next[2],null,"","main",21,66)
	else:k.card(box,t("再跑一次","Race again"),t("馬上重新起跑","Straight back to the grid"),g.again,null,"","main",21,66)
	var low=k.line(box)
	if z.ok:k.key(low,t("再跑一次","Again"),g.again)
	k.key(low,t("其他車手","Other rivals"),contracts)
	k.key(low,t("回首頁","Home"),g.home)
