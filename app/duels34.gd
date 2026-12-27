# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
# The invitation page previews the exact rival build used by the simulation.
var g
var k
var hud_tick=-1
var hud_message=""
var hud_tone=Color.WHITE

func init(game):
	g=game
	k=g.kit

func t(zh,en):return g.tr2(zh,en)
func l(pair):return g.l(pair)
func card(id):return g.C.duels34[int(id)-1]
func saved(id):return g.p.get("duels34",{}).get(str(int(id)),{})
func earned(id):return int(saved(id).get("stars",0))
func count(bits):return (bits&1)+((bits>>1)&1)+((bits>>2)&1)
func total():
	var n=0
	for d in g.C.duels34:n+=count(earned(d.id))
	return n
func unlocked():
	for d in g.C.duels34:
		if !earned(d.id):return int(d.id)
	return g.C.duels34.size()
func enter():
	brief(unlocked())

func stage(d,back):
	var n=g.C.npc[int(d.person)]
	g.clear("duel34",d.person==15)
	g.book.show_build(n.career,n.career.forms[int(d.form)])
	k.frame(t("夜線戰帖","Night letters")+"  %02d / %02d    "%[int(d.id),g.C.duels34.size()]+l(d.title),back)
	var r=k.side(.51,312.)
	var left=k.rest(r)
	k.aim(left,.31)
	var name=k.column(Rect2(left.position,Vector2(left.size.x,64)),2)
	k.say(name,l(n.name)+"   /   "+l(g.C.places[int(d.track)]),17,k.WHITE)
	k.say(name,g.C.cars[n.career.key].name,14,k.AQUA)
	var buttons=k.grid(k.column(Rect2(left.position.x,left.end.y-k.HIT,left.size.x,k.HIT),0),2)
	return [buttons,k.panel(r,7,k.DEEP,Color.TRANSPARENT,10)]

func brief(index):
	if g.busy:return
	var id=clampi(int(index),1,unlocked())
	var d=card(id)
	var row=stage(d,g.menu.world_lobby)
	var prev=k.key(row[0],t("‹ 上一封","‹ Previous"),brief.bind(id-1),"plain",15)
	var next=k.key(row[0],t("下一封 ›","Next ›"),brief.bind(id+1),"plain",15)
	prev.disabled=id==1
	next.disabled=id>=unlocked()
	for b in [prev,next]:
		if b.disabled:b.modulate.a=.46
	var host=row[1]
	var v=k.scroll(host,6)
	var bits=earned(id)
	var mode=t("道具賽","Items") if d.get("items",false) else t("同級賽","Equal cars")
	var best=("   %.2f s"%saved(id).best) if bits else ""
	k.say(v,mode+"   PI 600   ·   "+t("約 1 分鐘","1 min")+best,15,k.LIME)
	k.say(v,l(d.line),16)
	k.say(v,l(d.hint),15,k.AQUA)
	k.say(v,t("完賽開下一封。跟車 0.6 秒後，3 秒內乾淨反超，最多補 25 點氮氣。","Finish to advance. Draft for 0.6 s, then pass cleanly within 3 s for up to 25 nitro.") if id==1 else t("每項首達得一星，可分次補齊。","Earn each star once, across any number of runs."),14,k.HINT)
	var conditions=[t("完賽  +1,200 金幣","Finish  +1,200 credits"),t("贏過對手  +800 金幣","Beat rival  +800 credits"),t("技術  +4 材料","Skill  +4 materials")]
	for i in 3:
		var won=bool(bits&(1<<i))
		k.say(v,conditions[i]+(t("　已領","  Claimed") if won else ""),14,k.GOLD if won else k.WHITE)
	k.key(host,t("接下戰帖","Race")+"    %d / 3"%count(bits),launch.bind(id),"main",18,52)

func launch(id):
	if g.busy||id<1||id>unlocked():return
	var d=card(id)
	g.track=int(d.track)
	g.m=g.missions[d.mode].duplicate(true)
	g.m.duel34=id
	g.m.title=d.title
	g.m.length=g.C.roads.lengths[g.track]
	g.mode="open"
	g.training=0
	g.coach=-1
	g.start_race(false)

func compact(d,a):
	if int(a.value)>=int(d.target):return l(d.tag)+t(" 達標"," OK")
	if d.task=="speed":return t("高速 %.1f/2 秒","Speed %.1f/2 s")%(a.value*.05)
	if d.task=="final":
		var bits=int(a.bits)
		if !(bits&1)&&g.snap.tick>8:return t("起步錯過","Launch missed")
		if !(bits&2):return t("甩尾 %d/80","Drift %d/80")%mini(80,int(g.snap.cars[0][10]))
		if !(bits&4):return t("密道 0/1","Cut 0/1")
	return l(d.tag)+" %d/%d"%[int(a.value),int(d.target)]

# Reuse the clock strip. Never put an extra control or overlay on the road.
func hud():
	var label=g.meta.time
	if hud_tick==int(g.snap.tick):
		label.text=hud_message
		return
	hud_tick=int(g.snap.tick)
	var a=g.snap.duel34
	var d=card(g.packet.cfg.duel34)
	var alias=str(g.packet.grid[1].alias)
	var diff=g.pos[0][0]-g.pos[1][0]
	var gap=t("並排","Even") if absf(diff)<1. else (t("領先","Ahead ") if diff>0 else t("落後","Back "))+"%dm"%roundi(absf(diff))
	var msg=compact(d,a)
	var tone=k.LIME if a.value>=d.target else k.WHITE
	if a.flash:
		msg=t("乾淨反超　氮氣 +%d","Clean pass   +%d nitro")%int(a.refill)
		tone=k.LIME
	elif a.left>0:
		msg=t("超過 %s　%.1f 秒","Pass %s   %.1f s")%[g.packet.grid[int(a.target)].alias,ceilf(a.left*.5)*.1]
		tone=k.GOLD
	elif a.charge>0:
		msg=t("跟車 %d%%","Draft %d%%")%floori(a.charge*100./12.)+"   "+g.packet.grid[int(a.target)].alias
		tone=k.AQUA
	elif int(g.snap.tick)%120<85:
		var full=msg+"  ·  "+alias+" "+gap
		if g.UI.get_string_size(full,0,-1,14).x<=label.size.x-2.:
			msg=full
		else:
			msg+="  ·  "+gap
	else:
		msg=label.text
	hud_message=msg
	label.text=msg
	if hud_tone!=tone:
		hud_tone=tone
		label.add_theme_color_override("font_color",tone)

func results(z):
	var id=int(g.m.duel34)
	var d=card(id)
	var row=stage(d,brief.bind(id))
	k.key(row[0],t("回戰帖","Letters"),brief.bind(id),"plain",16)
	k.key(row[0],t("回首頁","Home"),g.home,"plain",16)
	var host=row[1]
	var v=k.scroll(host,5)
	if z.get("dnf",false)||!z.has("duel34"):
		k.say(v,t("超時了，這場沒算。","Time’s up. No stars awarded."),19,k.CORAL)
		k.say(v,l(d.hint),15)
		k.key(host,t("再試一次","Try again"),launch.bind(id),"main",17)
		return
	var a=z.duel34
	var stars=int(a.stars)
	var gain=int(a.gain)
	k.say(v,g.placing(z.place)+"   %.2f s   ·   "%z.time+t("累計 %d / 3 星","%d / 3 stars")%count(int(a.all)),19,k.LIME)
	k.say(v,l(d.reply),16)
	var feats=[t("完賽","Finished"),l(g.C.npc[int(d.person)].name)+"  "+g.placing(a.rival),compact(d,a)]
	for i in 3:
		var bit=1<<i
		var tag=t("新星","New") if gain&bit else (t("已取得","Earned") if int(a.all)&bit else t("待挑戰","Try again"))
		k.say(v,feats[i]+"    "+tag,14,k.GOLD if stars&bit else k.HINT)
	k.say(v,t("本場金幣 +%s　技術材料 +%d","Credits +%s   Skill materials +%d")%[g.comma(z.gold),int(a.metal)],15,k.AQUA)
	k.say(v,t("個人最快 %.2f 秒　反超 %d 次","Best %.2f s   Clean passes %d")%[a.best,int(a.passes)],14,k.HINT)
	if !(stars&4):k.say(v,l(d.hint),14,k.HINT)
	if total()==g.C.duels34.size()*3:
		k.say(v,t("許岑傳來一張照片。八封信排成一圈，中間空了一格。第九封，留給你寫。","Cen sends a photo. Eight letters in a circle, a blank space in the middle. You get to write the ninth."),16,k.GOLD)
	var actions=k.grid(host,2)
	k.key(actions,t("重跑","Retry"),launch.bind(id),"plain",16,52)
	if id<g.C.duels34.size():k.key(actions,t("拆下一封","Next letter"),brief.bind(id+1),"main",16,52)
	else:k.key(actions,t("回飆車世界","Race World"),g.menu.world_lobby,"main",16,52)
