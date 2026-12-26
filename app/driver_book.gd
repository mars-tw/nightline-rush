# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
# The board, car preview and results always read the server/device career snapshot.
var g
var person=0
var step=0
const STEEL=Color("34475c")
const ACT=[Color("67eef5"),Color("e6f465"),Color("ffb559"),Color("ff8399")]

func init(game):
	g=game
	return self

func t(a,b):return g.tr2(a,b)
func label(pair):return g.l(pair)
func won(id):return g.p.wins.get(id,0)>0
func laps(r):
	var count=0
	for id in r.ids:
		if !won(id):break
		count+=1
	return count
func total():
	var n=0
	for r in g.C.stories.roster:
		if laps(r)==4:n+=1
	return n

func board():
	g.clear("book")
	var k=g.kit
	var done=total()
	k.frame(t("車手列傳   看完 %d / 16 位","Driver stories   %d / 16")%done,g.menu.route)
	var box=k.scroll(null,k.GAP,k.body)
	if done==16:k.key(box,t("終章：十六份證詞","Epilogue: sixteen signatures"),epilogue,"gold",18,54)
	else:k.say(box,t("每位車手四章。第四章跑贏，就能開走他最終版的車。","Four chapters each. Win chapter four to collect the driver’s final build."),14,g.HINT)
	for j in 4:
		k.say(box,label(g.C.stories.acts[j]),16,ACT[j])
		var row=k.grid(box,4 if k.body.size.x>640 else 2)
		for i in 4:
			var r=g.C.stories.roster[j*4+i]
			var n=laps(r)
			var ready=g.ctx.allowed.has(r.ids[0])
			k.card(row,label(g.C.npc[j*4+i].name),label(r.title),select.bind(j*4+i),ACT[j] if ready else STEEL,"%d / 4"%n if ready else t("還沒開","Locked"),"plain",16,56)

func select(index):
	person=index
	step=mini(laps(g.C.stories.roster[person]),3)
	open_stage(step)

func gate_reason(r):
	if person==15&&!g.ctx.allowed.has(r.ids[0]):
		return t("跑完 8 條列傳，其中要有許岑、Zero 和 Selena。或是把黑峰島跑到第 10 關。","Finish 8 stories including Cen, Zero and Selena, or reach stage 10 on Black Apex.")
	if !g.ctx.allowed.has(r.ids[0]):
		var alt=["",t("主線第 20 關","story race 20"),t("主線第 50 關","story race 50"),t("黑峰島第 1 關","Black Apex stage 1")][r.act]
		return t("跑完 %d 條列傳，或是過了%s，這組車手就會開放。你現在跑完 %d 條。","Finish %d driver stories or clear %s to meet these drivers. You have finished %d.")%[int(r.need),alt,total()]
	return t("先過上一章，故事才接得下去。","Clear the previous chapter to continue the story.")

func show_build(r,form):
	g.world.garage(g.C.cars[r.key],{},true,form.kit)
	g.world.garage_angle=-.35
	g.shade(Color("02081800"),Color("030916c8"))
# 這一階改裝改了什麼
func build_words(r,form):
	var tune=g.C.npc[r.person].career.tactic
	var stat=t("極速|起步|轉向|抓地|甩尾|氮氣","speed|launch|steering|grip|drift|nitro").split("|")[tune.favored]
	return g.C.cars[r.key].name+"   "+g.rating(form.pi)+"\n"+t("第 %d 階改裝，最拿手的是%s","Build %d, strongest in %s")%[step+1,stat]

func open_stage(which):
	if g.busy:return
	step=clampi(which,0,3)
	var k=g.kit
	var r=g.C.stories.roster[person]
	var driver=g.C.npc[person]
	var m=g.missions[r.ids[step]]
	var ok=g.ctx.allowed.has(m.id)
	g.clear("chapter",person==15)
	show_build(r,driver.career.forms[step])
	k.frame(label(driver.name)+"   "+label(r.title),board)
	var side=k.side(.52,310.)
	var free=k.rest(side)
	k.aim(free,.31)
	k.say(k.column(Rect2(free.position.x,free.end.y-54,free.size.x,52),0),build_words(r,driver.career.forms[step]),14,ACT[int(r.act)])
	var box=k.panel(side,8)
	var row=k.line(box)
	for j in 4:
		var tab=k.key(row,str(j+1),open_stage.bind(j),"on" if step==j else "plain",15)
		if won(r.ids[j]):k.done(tab)
	var v=k.scroll(box,8)
	k.say(v,t("第 %d 章   ","Part %d   ")%(step+1)+(label(m.title) if ok else t("還沒開","Locked")),18)
	k.say(v,label(m.story) if ok else gate_reason(r),15)
	k.say(v,t("目標：","Goal: ")+(g.objective(m) if m.has("challenge") else g.goal(m.goal,m)),15,g.LIME)
	k.say(v,label(r.tip),14,g.GOLD)
	k.say(v,t("過關了，可以重跑","Cleared. Replay any time.") if won(m.id) else (t("第一次跑贏就拿走這台車","Win it to take this car") if step==3 else t("過關看下一階改裝","Clear it to see the next build"))+t("，+%s 金幣",", +%s credits")%g.comma(m.bonus),14,g.HINT)
	k.key(box,t("出賽，開他的車   ","Race in their car   ")+g.rating(form_pi()),race if ok else null,"main",17,54)

func form_pi():return g.C.npc[person].career.forms[step].pi
func race():
	if g.busy:return
	var id=g.C.stories.roster[person].ids[step]
	if !g.ctx.allowed.has(id):return
	g.m=g.missions[id];g.mode="chronicle"
	g.track=int(g.m.ch)
	g.start_race(false)

func results():
	var z=g.ctx.out
	var k=g.kit
	person=int(g.m.person);step=int(g.m.stage)
	var r=g.C.stories.roster[person]
	var forms=g.C.npc[person].career.forms
	var before=step
	var up=z.ok&&step<3
	if up:step+=1
	g.clear("chapter_end",person==15)
	show_build(r,forms[step])
	if z.ok&&!g.replaying&&z.get("unlock","")==r.key:g.roster.arrive(r.key)
	k.frame(label(g.m.title),null,-1)
	var at=k.side(.52,310.)
	k.aim(k.rest(at),.31)
	var box=k.panel(at,8)
	var v=k.scroll(box,8)
	k.say(v,g.placing(z.place)+"   "+t("%.2f 秒","%.2f s")%z.time,30,g.LIME if z.ok else g.CORAL,0,true)
	k.say(v,label(g.m.radio) if z.ok else label(r.tip),15)
	if up:k.say(v,t("改裝完成，性能 %d → %d","New build, rating %d → %d")%[int(forms[before].pi),int(forms[step].pi)],15,g.LIME)
	elif z.ok:k.say(v,t("%s 開回車庫了！","The %s is yours!")%g.C.cars[r.key].name if z.unlock==r.key else t("這台車你早就有了。","You already own this car."),15,g.LIME)
	elif g.m.has("challenge"):k.say(v,g.goal(g.m.goal)+"   %d / %d"%[int(z.score),int(g.m.challenge.target)],15,g.GOLD)
	else:k.say(v,t("目標：","Goal: ")+g.goal(g.m.goal,g.m),15,g.GOLD)
	k.say(v,t("+%s 金幣   甩尾 %d 公尺   碰撞 %d 次","+%s credits   Drift %d m   Hits %d")%[g.comma(z.gold),int(z.drift),int(z.hits)],14,g.HINT)
	if up:k.card(box,t("下一場","Next race"),t("第 %d 章   ","Part %d   ")%(step+1)+label(g.missions[r.ids[step]].title),race,null,"","main",20,64)
	elif !z.ok:k.card(box,t("再跑一次","Race again"),t("馬上重新起跑","Straight back to the grid"),g.again,null,"","main",20,64)
	else:
		var next=g.next_up()
		k.card(box,t("下一場","Next race"),next[0]+"   "+next[1],next[2],null,"","main",20,64)
	var low=k.line(box)
	if up:k.key(low,t("看故事","Story"),open_stage.bind(step),"plain",15)
	elif z.ok:k.key(low,t("開這台","Drive it"),drive.bind(r.key),"plain",15)
	k.key(low,t("名冊","Drivers"),board,"plain",15)
	k.key(low,t("首頁","Home"),g.home,"plain",15)

func drive(key):g.act({"op":"drive","id":key},g.garage)

func epilogue():
	if total()!=16:return
	g.clear("book",true)
	var k=g.kit
	k.frame(t("終章：十六份證詞","Epilogue: sixteen signatures"),board)
	var box=k.scroll(null,14,k.body)
	k.say(box,t("16 位車手，全部到齊","All sixteen drivers"),26,g.LIME)
	k.say(box,t("清晨，基隆港。許岑翻開第二本維修簿，裡面多了十五個簽名。林曜的簽得最大，Zero 只畫了一個圈。軒割把金色頭盔壓在最後一頁，替她擋海風。\n「今天還要比嗎？」林曜問。許岑把筆遞給你。「等我把十六台車都檢查完。」","Dawn at Keelung. Fifteen names have joined Cen’s in the second log. Zero just drew a circle. Xuan sets his gold helmet on the page to keep the wind off.\n“Are we racing today?” Yao asks. Cen hands you the pen. “After I’ve checked all sixteen cars.”"),17)
