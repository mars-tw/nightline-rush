# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
# The board, car preview and results always read the server/device career snapshot.
var g
var person=0
var step=0
const SHADE=Color("061121ed")
const INK=Color("091323")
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
	if !g.ctx.has("chronicle"):g.listing("side");return
	g.in_sprint=false
	g.clear("book")
	var complete=total()
	g.status(t("車手列傳     看完 %d / 16 位","Driver stories     %d / 16")%complete,2)
	for j in 4:
		var x=52+337*j
		g.txt(x,98,315,51,"%d     %s"%[j+1,label(g.C.stories.acts[j])],24,ACT[j])
		for i in 4:
			var index=j*4+i
			var r=g.C.stories.roster[index]
			var d=g.C.npc[index]
			var y=157+i*113
			var n=laps(r)
			var ready=g.ctx.allowed.has(r.ids[0])
			g.btn(x,y,319,100,"",select.bind(index),Color("10243a") if ready else Color("0e1624"))
			g.block(x,y,5,100,ACT[j] if ready else STEEL)
			g.txt(x+18,y+4,59,54,r.code,30,ACT[j] if ready else g.HINT,true)
			g.txt(x+86,y+4,223,54,label(d.name),24,g.WHITE if ready else g.HINT)
			g.txt(x+18,y+48,218,35,label(r.title),18,g.HINT)
			g.txt(x+230,y+46,72,38,("4 / 4" if n==4 else "%d / 4"%n) if ready else t("鎖定","Locked"),17,g.LIME if n==4 else g.HINT,false,2)
			for s in 4:g.block(x+18+72*s,y+86,65,4,ACT[j] if n>s else STEEL)
	g.btn(53,622,263,69,t("原有支線","Side races"),func():g.listing("side"),g.PANEL,22)
	if complete==16:g.btn(333,622,1047,69,t("終章：十六份證詞","Epilogue: sixteen signatures"),epilogue,g.GOLD,25)
	else:
		var next=0
		for r in g.C.stories.roster:
			if g.ctx.allowed.has(r.ids[0])&&laps(r)<4:
				next=int(r.person);break
		g.txt(340,624,660,65,t("每位車手四章。第四章跑贏，就能開走他最終版的車。","Win chapter four to collect each driver’s final build."),22,g.HINT)
		g.btn(1006,622,375,69,t("接續  ","Next   ")+label(g.C.npc[next].name),select.bind(next),g.LIME,23)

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
	var car=g.C.cars[r.key]
	g.world.garage(car,{},true,form.kit)
	g.world.garage_angle=-.35
	g.shade(Color("02081818"),Color("030916ce"))
	g.txt(59,113,730,48,"#"+r.code+"     "+label(g.C.npc[r.person].name)+t("     第 %d 階改裝","     Build %d")%(step+1),30,ACT[int(r.act)],true)
	g.txt(54,152,753,77,car.name,48,g.WHITE,true)
	var tune=g.C.npc[r.person].career.tactic
	var stat=t("極速|起步|轉向|抓地|甩尾|氮氣","Speed|Launch|Steering|Grip|Drift|Nitro").split("|")[tune.favored]
	var delta=int(form.pi-g.C.npc[r.person].career.forms[0].pi)
	var kit=form.kit
	var rims=t("原廠圈|鍛造五爪|白金雙肋|燻黑渦扇","Stock rims|Bronze 5|Twin 8|Turbofan").split("|")[kit[1]]
	var wing=t("原廠翼|鴨尾翼|單層翼|雙層翼","Stock wing|Ducktail|Club wing|Double wing").split("|")[kit[2]]
	var floor_kit=t("原廠底盤|競技前鏟|風刀與擴散器","Stock floor|Front lip|Diffuser").split("|")[kit[3]]
	g.txt(60,217,728,43,rims+"     "+wing+"     "+floor_kit,21,g.AQUA)
	g.block(57,516,726,58,SHADE)
	g.txt(75,521,292,46,g.rating(form.pi)+("     +%d"%delta if delta else ""),28,g.LIME,true)
	g.txt(363,521,395,46,stat+"   "+str(int(form.stats[tune.favored]))+"     "+t("最拿手的一項","Strongest stat"),21,g.AQUA,false,2)

func open_stage(which):
	if g.busy:return
	step=clampi(which,0,3)
	var r=g.C.stories.roster[person]
	var driver=g.C.npc[person]
	var m=g.missions[r.ids[step]]
	var ok=g.ctx.allowed.has(m.id)
	g.clear("chapter",person==15)
	show_build(r,driver.career.forms[step])
	g.status(label(driver.name)+"     "+label(r.title),2)
	for j in 4:
		var x=57+j*183
		var tag=t("第 %d 章","Part %d")%(j+1)+("   ✓" if won(r.ids[j]) else "   ·" if !g.ctx.allowed.has(r.ids[j]) else "")
		g.btn(x,590,174,72,tag,open_stage.bind(j),ACT[int(r.act)] if step==j else g.PANEL,23,INK if step==j else g.WHITE)
	g.txt(60,664,716,42,t("點選階段比較改裝，拖動車身可旋轉視角。","Select a build to compare parts. Drag to rotate."),19,g.HINT)
	g.block(813,108,574,582,SHADE)
	g.block(813,108,574,5,ACT[int(r.act)])
	g.txt(840,127,524,47,label(r.style)+"     "+label(g.C.places[m.ch]),22,g.AQUA)
	g.txt(839,175,520,58,"%d    "%[step+1]+(label(m.title) if ok else t("尚未解鎖","Locked")),30)
	g.para(841,241,518,122,label(m.story) if ok else gate_reason(r),23,g.WHITE)
	g.para(841,367,515,79,label(r.tip),21,g.GOLD)
	var task=g.objective(m) if m.has("challenge") else g.goal(m.goal)
	g.txt(841,450,521,47,task+t("     %d 公尺","     %d m")%int(m.length),22,g.LIME)
	var prize=t("首勝獲得限定車","Win the final car") if step==3 else t("下一階改裝","Next evolution")
	var loot=t("已通過，可重跑","Complete. Replay anytime.") if won(m.id) else prize+t("     +%d 金幣","     +%d credits")%int(m.bonus)
	g.txt(841,500,519,42,loot,20,g.HINT)
	g.btn(840,568,176,85,t("名冊","Drivers"),board,g.PANEL,23)
	g.btn(1033,568,322,85,t("出賽","Race")+"   "+g.rating(form_pi()) if ok else t("未開放","Locked"),race if ok else null,g.LIME if ok else STEEL,24)

func form_pi():return g.C.npc[person].career.forms[step].pi
func race():
	if g.busy:return
	var id=g.C.stories.roster[person].ids[step]
	if !g.ctx.allowed.has(id):return
	g.m=g.missions[id]
	g.in_sprint=false;g.room_code="";g.track=int(g.m.ch)
	g.start_race(false)

func results():
	var z=g.ctx.out
	person=int(g.m.person);step=int(g.m.stage)
	var r=g.C.stories.roster[person]
	var forms=g.C.npc[person].career.forms
	var again=step
	var upgraded=z.ok&&step<3
	if upgraded:step+=1
	g.clear("chapter_end",person==15)
	show_build(r,forms[step])
	g.status(label(g.C.npc[person].name)+"     "+label(g.m.title),2)
	var state=t("再挑戰一次","Try again")
	if upgraded:state=t("改裝完成","Next build") if z.first else t("下一階段","Next stage")
	if upgraded:state=state+t("     性能 %d → %d","     Rating %d → %d")%[int(forms[again].pi),int(forms[step].pi)]
	elif z.ok:state=t("限定車已入庫","Car collected") if z.unlock==r.key else t("已收藏這台車","Already collected")
	g.txt(58,591,738,64,state,30,g.LIME if z.ok else g.GOLD)
	g.block(815,117,565,560,SHADE)
	g.txt(844,140,508,78,g.placing(z.place)+t("     %.3f 秒","     %.3f s")%z.time,45,g.LIME if z.ok else g.CORAL,true)
	g.para(844,241,508,128,label(g.m.radio) if z.ok else label(r.tip),25,g.WHITE)
	var summary=t("+%d 金幣     甩尾 %d 公尺     碰撞 %d 次","+%d credits     Drift %d m     Hits %d")%[int(z.gold),int(z.drift),int(z.hits)]
	g.txt(844,372,514,48,summary,24,g.AQUA,true)
	if g.m.has("challenge"):
		g.txt(844,425,492,44,g.mode_title(g.m.goal)+"   %d / %d"%[int(z.score),int(g.m.challenge.target)],22,g.GOLD)
	elif !z.ok:g.txt(844,425,492,44,g.goal(g.m.goal),22,g.GOLD)
	if upgraded:g.btn(842,495,507,73,t("下一章","Next chapter"),open_stage.bind(step),g.LIME)
	elif !z.ok:g.btn(842,495,507,73,t("再跑一次","Try again"),race,g.LIME)
	else:g.btn(842,495,507,73,t("換上限定車","Drive this car"),drive.bind(r.key),g.LIME)
	g.btn(841,583,508,65,t("回車手名冊","Driver roster"),board)

func drive(key):g.act({"op":"drive","id":key},g.garage)

func epilogue():
	if total()!=16:return
	g.clear("book",true)
	g.status(t("終章：十六份證詞","Epilogue: sixteen signatures"),2)
	g.txt(85,150,1240,91,t("16 位車手，全部到齊","All sixteen drivers"),64,g.LIME,true)
	g.para(87,279,1222,198,t("清晨，基隆港。許岑翻開第二本維修簿，裡面多了十五個簽名。林曜的簽得最大，Zero 只畫了一個圈。軒割把金色頭盔壓在最後一頁，替她擋海風。\n「今天還要比嗎？」林曜問。許岑把筆遞給你。「等我把十六台車都檢查完。」","Dawn at Keelung. Fifteen names have joined Cen’s in the second log. Zero just drew a circle. Xuan sets his gold helmet on the page to keep the wind off.\n“Are we racing today?” Yao asks. Cen hands you the pen. “After I’ve checked all sixteen cars.”"),30,g.WHITE)
	g.btn(87,550,405,80,t("回車庫","Garage"),g.garage,g.LIME)
	g.btn(518,550,405,80,t("再看一次列傳","Driver roster"),board)

