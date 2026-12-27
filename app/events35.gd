# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted

# Indexes match C.npc, never a translated name. Each group picks a pair of
# one-minute routes. The device career verifies the route at launch.
const ROADS={"chase":[14,0,11,17],"drift":[1,13,4,9]}
const TITLES={"chase":["警匪追逐","Police chase"],"drift":["甩尾評分賽","Drift battle"]}
# Driving cue, catchphrase, response to losing, response to winning.
const LINES=[
	[["貼內線出彎","Inside exits"],["留一個車身就夠了。","One car width. Plenty."],["上回你從內線鑽過去。今天換我。","You slipped inside last time. My turn."],["上回那個彎，你留太多空間啦。","You left me too much room last time."]],
	[["外拋甩尾","Wide drifts"],["車尾借過一下喔！","Mind the tail!"],["上回輸你，我多練了三桶油。","You beat me. Three tanks of practice later…"],["上回你只拍到我的車尾吧？","Did you only catch my tail last time?"]],
	[["晚煞超車","Late braking"],["我數到三才煞。","I brake on three."],["上回我數太慢了。這回盯緊你。","I counted too slowly last time. Eyes on you."],["上回我還沒數完你就煞了。","Last time you braked before I got to three."]],
	[["預判連彎","Reads ahead"],["我看的是下一個彎。","I watch the next bend."],["上回漏看了你。這次不會。","I lost sight of you last time. Never again."],["上回那串彎，你看懂了嗎？","Did you figure out those bends last time?"]],
	[["起跑搶位","Launch specialist"],["燈一滅，我就不等人了。","Lights out, I’m gone."],["上回你贏了，紅燈我可沒闖喔。","You won last time. I still wait for green."],["上回起跑就分出高下了。","We settled that one at the start."]],
	[["直路續航","Long straights"],["油門踩穩，咖啡才不會灑。","Steady throttle. No spilled coffee."],["輸你那天，咖啡放到涼了。","My coffee went cold the night you beat me."],["上回我還有空喝兩口。","I had time for two sips last race."]],
	[["分段加速","Split boosts"],["氮氣分兩段用。","Two bursts. Always."],["上回第二段開晚了，算你厲害。","My second burst came late. You earned it."],["上回你只防了第一段。","You only saw the first burst coming."]],
	[["提早轉向","Early turn-in"],["彎還沒到，手先動。","Turn before you see it."],["上次輸給你，我連夜改了走線。","I redrew my line overnight after that loss."],["上回你慢了半拍，還記得嗎？","Half a beat late last time. Remember?"]],
	[["尾流反超","Slipstream passes"],["前面風大，你先請。","Windy up front. After you."],["上回跟丟了，這次貼緊一點。","You shook me last time. I’ll stick closer."],["上回謝謝你幫我擋風。","Thanks for the tow last time."]],
	[["末段衝刺","Late sprint"],["終點前再叫我。","Wake me at the last bend."],["上次醒太晚，獎盃都被你捧走了。","I woke up too late. You took the trophy."],["上回我最愛的就是最後那一秒。","That last second was my favourite."]],
	[["長直線全開","Full throttle"],["直線留給我。","Leave me the straight."],["直線也輸你？我還想再比一次。","You took my straight. I want another shot."],["上回你在直線盡頭才追上來。","You caught up too late last time."]],
	[["短甩回正","Quick slides"],["甩一下就好，多了傷胎。","Short slides. Save the tyres."],["上回輸了，我換了新胎再來。","Lost that one. Fresh tyres today."],["我上回贏你的胎還沒換。","Same tyres I beat you on last time."]],
	[["換檔接氮氣","Boost on shift"],["聽引擎，別看錶。","Listen to the engine."],["上次換檔慢了，讓你搶走一場。","A late shift cost me our last race."],["上回你聽到我升檔了嗎？","Did you hear me shift up last time?"]],
	[["出彎換線","Exit switch"],["猜我從哪邊過？","Which side will I take?"],["上回被你猜中。再猜。","You guessed right last time. Try again."],["上回你猜左邊，對吧？","You picked left last time, right?"]],
	[["封住內線","Defends the apex"],["內線有人了。","That line’s taken."],["上回被你鑽過去。我記得。","I remember the gap you found."],["上回卡在我後面，很悶吧？","Long ride behind me last time, wasn’t it?"]],
	[["出彎連衝","Linked sprints"],["最後一個彎，別眨眼。","Don’t blink on the last bend."],["上次輸給你，這次換我寫結局。","You won last time. I’ll write this ending."],["上回你眨眼了。","You blinked last time."]]
]
var g
var k
var person=-1

func init(game):
	g=game
	k=g.kit

func t(zh,en):return g.tr2(zh,en)
func history():return g.p.get("rivals35",{}).get("people",{}).get(str(person),{})
func heading():return g.l(g.C.npc[person].name)+"   /   "+g.l(LINES[person][0])
func response_to(last):
	if last==1:return g.l(LINES[person][2])
	if last==-1:return g.l(LINES[person][3])
	return t("上回平手。這場分個高下。","We tied last time. Let’s settle it.")
func track_for(kind):return ROADS[kind][person>>2]

func enter():
	if person<0:person=int(g.p.get("rivals35",{}).get("lead",0))
	choose(person)

func choose(which):
	if g.busy:return
	person=posmod(int(which),LINES.size())
	var stats=history()
	var last=int(stats.get("last",0))
	var n=g.C.npc[person]
	var form=n.career.forms[3 if last==1 else 2]
	g.clear("events35",person==15)
	g.book.show_build(n.career,form)
	k.frame(t("挑戰宿敵","Rivals")+"   %02d / 16"%(person+1),g.menu.world_lobby)
	var r=k.side(.52,320.)
	var left=k.rest(r)
	k.aim(left,.31)
	var caption=k.column(Rect2(left.position,Vector2(left.size.x,80)),3)
	k.say(caption,heading(),18,k.AQUA)
	var record=t("第一次交手","First meeting")
	if stats:
		record=t("%d 勝  %d 敗  %d 平","%d W  %d L  %d D")%[int(stats.wins),int(stats.losses),int(stats.ties)]
		record+="    "+t("上次","Last  ")+g.l(TITLES[stats.mode])
	k.say(caption,record,15,k.WHITE)
	var switcher=k.grid(k.column(Rect2(left.position.x,left.end.y-k.HIT,left.size.x,k.HIT)),2)
	k.key(switcher,t("上一位","Previous"),choose.bind(person-1),"plain",16)
	k.key(switcher,t("下一位","Next"),choose.bind(person+1),"plain",16)
	var host=k.panel(r,k.GAP,k.DEEP,Color.TRANSPARENT,10)
	var detail=k.scroll(host,5)
	k.say(detail,g.l(LINES[person][1]),18,k.WHITE)
	if stats:k.say(detail,response_to(last),15,k.AQUA)
	else:k.say(detail,t("選一場就出發，每場約一分鐘。","Choose a race. Each takes about a minute."),15,k.AQUA)
	k.say(detail,t("達標拿 1,500 金幣、5 份材料。再贏宿敵多拿 600 金幣。","Clear for 1,500 credits and 5 materials. Beat your rival too for 600 extra credits."),15,k.GOLD)
	for kind in ["chase","drift"]:
		var title=g.l(TITLES[kind])+"    "+g.l(g.C.places[track_for(kind)])
		var how=t("第三次鎖定前衝線。噴氮氣或走密道甩開警車。","Finish before lock 3. Use nitro or a shortcut.") if kind=="chase" else t("甩到 3,000 分再衝線。連續過彎最高 3 倍。","Finish with 3,000 points. Link turns for up to 3x.")
		k.card(host,title,how,launch.bind(kind),null,"","main" if kind=="chase" else "on",16,67)

func launch(kind):
	if g.busy||person<0||!ROADS.has(kind):return
	g.track=track_for(kind)
	g.m=g.missions.play0.duplicate(true)
	g.m.event35=kind
	g.m.opponent35=person
	g.m.length=g.C.roads.lengths[g.track]
	g.m.title=TITLES[kind]
	g.mode="open"
	g.training=0
	g.coach=-1
	g.start_race(false)

func hint():
	if g.m.event35=="chase":
		return t("警車貼近會累積鎖定值。第三次鎖定前衝線，噴氮氣、換線或走密道都能脫身。搶在宿敵前面有加碼。","Finish before the third lock. Use nitro, change lanes or take a shortcut. Beat your rival to the line for a bonus.")
	return t("轉向帶煞車。甩得越快、角度越大，分數越高。回正半秒收分，碰撞會斷連段。滿 3,000 分衝線，分數贏過宿敵有加碼。","Brake while turning. Speed and angle add points. Straighten for 0.5 s to bank. Hits break the chain. Finish with 3,000 points. Outscore your rival for a bonus.")

# The clock strip is already clear of the navigator and touch controls.
func hud():
	var a=g.snap.event35
	var label=g.meta.time
	var tone=k.WHITE
	var msg=""
	if g.m.event35=="chase":
		var locks=t("鎖定 %d/3","Locks %d/3")%int(a.locks)
		if a.cool>40:
			msg=locks+"   "+t("快換線！","Switch lanes!")
			tone=k.CORAL
		elif a.heat>0:
			msg=locks+"   %d%%   "%int(a.heat)+t("噴氮氣","Nitro!")
			tone=k.CORAL if a.heat>=60 else k.GOLD
		elif int(g.snap.tick)%100<60:
			msg=locks+"   "+(t("警車 %d 公尺","Patrol %d m")%int(a.distance) if a.distance!=null else t("脫離追蹤","Clear"))
			tone=k.AQUA
		else:
			var delta=roundi(g.pos[0][0]-g.pos[1][0])
			msg=locks+"   "+t("宿敵 %+d 公尺","Rival %+d m")%delta
	else:
		var score="%d / %d"%[int(a.points),int(a.target)]
		if a.pending>0:
			msg=t("%d 分   +%d   %d 倍","%d pts   +%d   %dx")%[int(a.points),int(a.pending),int(a.chain)]
			tone=k.GOLD
		elif a.points>=a.target:
			msg=t("你 %d   宿敵 %d","You %d   Rival %d")%[int(a.points),int(a.opponent)]
			tone=k.LIME if a.points>a.opponent else k.AQUA
		else:msg=t("甩尾  ","Drift  ")+score
	label.text=msg
	if label.get_theme_color("font_color")!=tone:label.add_theme_color_override("font_color",tone)

func results(z):
	var a=z.event35
	person=int(a.person)
	g.menu.last_result=z.duplicate(true)
	g.clear("results")
	var replay=g.highlight.ready(g)
	if replay:
		for n in g.ui.get_children():
			if n is TextureRect:n.visible=false
		g.highlight.settle(g,.265)
		g.shade(Color("040c1b19"),Color("081020ab"))
	else:g.menu.scene(g.track)
	k.frame(g.l(TITLES[a.mode])+"    "+g.l(g.C.places[g.track]),enter)
	var r=k.side(.5,312.)
	var left=k.rest(r)
	var actions=k.grid(k.column(Rect2(left.position.x,left.end.y-k.HIT,left.size.x,k.HIT)),2)
	if replay:k.key(actions,t("看重播","Replay"),g.highlight.play.bind(g),"on",16)
	else:k.key(actions,t("換宿敵","Change rival"),enter,"plain",16)
	k.key(actions,t("回首頁","Home"),g.home,"plain",16)
	var host=k.panel(r,k.GAP,k.DEEP,Color.TRANSPARENT,10)
	var info=k.scroll(host,6)
	var outcome=t("超時了","Time’s up")
	if !z.get("dnf",false):
		if a.mode=="chase":outcome=t("甩開警車","Escaped") if z.ok else t("被警車攔下了","Intercepted")
		else:outcome=t("甩尾達標","Drift target met") if z.ok else t("還差 %d 分","%d points short")%(int(a.target)-int(a.points))
	k.say(info,outcome+"    %.2f s"%z.time,21,k.LIME if z.ok else k.GOLD)
	if a.mode=="chase":
		k.say(info,t("被鎖定 %d 次","Locks  %d")%int(a.locks),15,k.WHITE)
		if z.ok:k.say(info,t("你第 %d 名，%s 第 %d 名。","You placed %d. %s placed %d.")%[int(z.place),g.l(g.C.npc[person].name),int(a.rival)],15,k.AQUA)
	else:
		k.say(info,t("你 %d 分，%s %d 分","You %d   %s %d")%[int(a.points),g.l(g.C.npc[person].name),int(a.opponent)],16,k.AQUA)
		k.say(info,t("最高連段 %d 倍","Best chain  %dx")%int(a.best),15,k.WHITE)
	if !z.get("dnf",false):
		var stats=history()
		k.say(info,g.l(g.C.npc[person].name)+"   "+t("%d 勝  %d 敗  %d 平","%d W  %d L  %d D")%[int(stats.wins),int(stats.losses),int(stats.ties)],15,k.HINT)
	if z.ok:
		k.say(info,t("金幣 +%s    材料 +%d","Credits +%s    Materials +%d")%[g.comma(z.gold),int(g.gained.get("metal",z.metal))],17,k.GOLD)
		if a.outcome==1:k.say(info,t("含贏過宿敵的 600 金幣","Includes 600 for beating your rival"),14,k.HINT)
		if z.boosted:k.say(info,t("本場金幣已加倍","Race credits doubled"),14,k.HINT)
		if z.autoClaims:k.say(info,t("已含任務獎勵","Task rewards included"),14,k.HINT)
	else:k.say(info,hint(),15,k.HINT)
	var buttons=k.grid(host,2)
	k.key(buttons,t("再跑一次","Race again"),launch.bind(a.mode),"main",16,52)
	if !z.ok:k.key(buttons,t("升級配件","Upgrade"),g.yard.tuning,"plain",16,52)
	else:k.key(buttons,t("換場比","More races"),enter,"plain",16,52)
