# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted

# The career owns the schedule, classification, tie-break and rewards.
# A replay or a visit to last season's podium only reads the saved table.
const TRACKS=[0,13,14]
const TITLE=["山海錦標賽","Coast Cup"]
const STOPS=[["基隆港","Keelung"],["阿里山","Alishan"],["台北","Taipei"]]
const TIPS=[
	["先搶內線，港邊的直路再噴氮氣。","Take the inside line. Save nitro for the port straight."],
	["林道又濕又彎，煞車要比平常早。","Brake early on the wet forest bends."],
	["最後一站拚總分，同分就看這場誰先到。","A tie on points? The Taipei finish decides it."]
]
var g
var k

func init(game):
	g=game
	k=g.kit

func t(zh,en):return g.tr2(zh,en)
func saved():return g.p.get("cup37",{})
func count():return saved().get("heats",[]).size()
func active():return count() in [1,2]
func driver(seat):return t("你","You") if !seat else g.l(g.C.npc[int(g.missions.play0.rivals[seat-1])].name)
func stop_name(i):return g.l(STOPS[i])
func step_title(i):return t("第 %d 站","Round %d")%(i+1)+"   "+stop_name(i)
func teaser():
	if active():return step_title(count())+"\n"+t("接著跑，分數已存好","Continue your cup")
	return t("基隆、阿里山、台北\n連跑三站拚總分","Three races, one title\nKeelung to Taipei")

func hint():
	return step_title(int(g.m.cup37)-1)+"    "+t("前六名依序拿 10、7、5、3、2、1 分。","Points by place: 10, 7, 5, 3, 2, 1.")

func hud():
	var slot=int(g.snap.order.find(float(g.player)))
	var meters=maxi(0,int(g.packet.cfg.length-g.pos[g.player][0]))
	var pts=[10,7,5,3,2,1][clampi(slot,0,5)]
	var leg=int(g.m.cup37)
	var detail=t("第 %d 站   暫拿 %d 分   %d m","R%d/3    %d pts    %d m")%[leg,pts,meters]
	if g.meta.time.size.x<178.:detail="%d/3    +%d    %d m"%[leg,pts,meters]
	g.meta.time.text=detail

func image_at(tex,rect):
	var pic=TextureRect.new()
	pic.texture=tex
	pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.clip_contents=true
	pic.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pic.position=rect.position
	pic.size=rect.size
	g.ui.add_child(pic)
	return pic

func enter():
	if g.busy:return
	if active():
		standings({})
		return
	g.clear("cup37")
	g.menu.scene(TRACKS[0])
	k.frame(g.l(TITLE)+"    "+t("三站爭冠","Three rounds"),g.menu.world_lobby)
	var right=k.side(.5,276.)
	var left=k.rest(right)
	var h=(left.size.y-2.*k.GAP)/3.
	# The three panoramic route photos are the same views seen on the grid.
	for i in 3:
		var r=Rect2(left.position.x,left.position.y+(h+k.GAP)*i,left.size.x,h)
		image_at(g.menu.photo(TRACKS[i]),r)
		var band=Rect2(r.position.x,r.end.y-32.,r.size.x,32.)
		k.glass(band)
		g.txt(band.position.x+10,band.position.y,34,32,"%02d"%(i+1),18,k.GOLD,true)
		g.txt(band.position.x+44,band.position.y,band.size.x-123,32,stop_name(i),16,k.WHITE)
		g.txt(band.end.x-80,band.position.y,70,32,"%.2f km"%(g.C.roads.lengths[TRACKS[i]]*.001),14,k.AQUA,false,2)
	var box=k.panel(right,k.GAP,k.DEEP,Color.TRANSPARENT,10)
	var body=k.scroll(box,5)
	k.say(body,t("從基隆港出發","Start at Keelung"),21,k.LIME)
	k.say(body,t("六台車跑三站，約三分鐘。每站都會存進度，途中可以換車。","Six cars, three races, about three minutes. Switch cars between rounds. Each finish is saved."),15,k.WHITE)
	k.say(body,t("每站依名次拿 10、7、5、3、2、1 分。總分相同，看最後一站誰先到。","Points by place: 10, 7, 5, 3, 2, 1. The final race breaks ties."),14,k.AQUA)
	k.say(body,t("總冠軍加 3,000 金幣，第二、三名加 1,500，其餘加 600。","Cup bonus: 3,000 credits for first, 1,500 for second or third, 600 for the rest."),14,k.GOLD)
	var buttons=k.line(box)
	if count()==3:k.key(buttons,t("上屆頒獎台","Last podium"),podium.bind({}),"plain",14)
	k.key(buttons,t("第一站出發","Start round 1"),launch,"main",16,50)

func launch():
	if g.busy:return
	var i=count()%3
	g.track=TRACKS[i]
	g.m=g.missions.play0.duplicate(true)
	g.m.cup37=i+1
	g.m.length=g.C.roads.lengths[g.track]
	g.m.title=[TITLE[0]+"   "+STOPS[i][0],TITLE[1]+"   "+STOPS[i][1]]
	g.mode="open"
	g.training=0
	g.coach=-1
	g.start_race(false)

func results(z):
	g.menu.last_result=z.duplicate(true)
	if z.cup37.get("final",false):podium(z)
	else:standings(z)

func payout(z):
	var line=t("金幣 +%s","Credits +%s")%g.comma(z.gold)
	var material=int(g.gained.get("metal",0))
	if material:line+=t("    材料 +%d","    Materials +%d")%material
	return line

func score_rows(area):
	var table=g.ctx.get("cupTable37",[])
	var h=minf(44.,area.size.y/7.)
	var x=area.position.x
	var y=area.get_center().y-h*3.5
	var w=area.size.x
	var cell=clampf((w-136.)/4.,31.,52.)
	var start=area.end.x-cell*4.-8.
	var name_w=start-x-32.
	k.glass(Rect2(x,y,w,h*7.))
	g.txt(x+11,y,name_w+18,h,t("車手","Driver"),14,k.HINT)
	for n in 4:
		var text=t("總分","Total") if n==3 else "%02d"%(n+1)
		g.txt(start+cell*n,y,cell,h,text,13,k.GOLD if n==3 else k.HINT,false,1)
	for i in table.size():
		var row=table[i]
		var seat=int(row.seat)
		var tint=k.LIME if seat==0 else k.WHITE
		var yy=y+h*(i+1)
		g.txt(x+9,yy,20,h,str(i+1),15,k.GOLD if i<3 else k.HINT,true)
		g.txt(x+29,yy,name_w,h,driver(seat),14,tint)
		for j in 3:
			var v=str(int(row.scores[j])) if j<row.scores.size() else ""
			g.txt(start+cell*j,yy,cell,h,v,14,tint if j==row.scores.size()-1 else k.HINT,false,1)
		g.txt(start+cell*3,yy,cell,h,str(int(row.total)),17,k.LIME if seat==0 else k.GOLD,true,1)

# 使用職涯引擎已排好的表，不重新估名次或改動存檔。
func next_race_note(table):
	if table.size()<2:return ""
	var me=table.find_custom(func(r):return int(r.seat)==0)
	if me<0:return ""
	var gap=int(table[0].total)-int(table[me].total)
	if me==0:
		var margin=int(table[0].total)-int(table[1].total)
		if margin==0:return t("並列積分，下一站搶在對手前面","Level on points. Finish ahead next race.")
		return t("領先 %d 分，下一站守住第一","Leading by %d. Stay ahead next race.")%margin
	if gap==0:return t("和第一名同分，下一站拚名次","Tied for first on points. Race for the lead.")
	if gap>9:
		var ahead=int(table[me-1].total)-int(table[me].total)
		if ahead==0:return t("和前一名同分，下站拚名次","Tied with the driver ahead. Beat them next.")
		return t("第 %d 名，和前一名差 %d 分","Place %d. Gap to the next driver: %d pts.")%[me+1,ahead]
	return t("下站比第一名多拿 %d 分就追平","Gain %d points on the leader to draw level.")%gap

func standings(z):
	var viewing=!z.is_empty()
	var failed=viewing&&!z.cup37.counted
	var final=count()==3&&!failed
	var leg=count()%3
	var replay=viewing&&g.highlight.ready(g)
	g.clear("results" if viewing else "cup37")
	g.hold_taps()
	if replay:
		for node in g.ui.get_children():
			if node is TextureRect:node.visible=false
		g.highlight.settle(g,.235)
		g.shade(Color("0309191a"),Color("061222b0"))
	else:g.menu.scene(TRACKS[2 if final else leg])
	var heading=t("總積分","Final points") if final else step_title(leg)
	var back=podium.bind(z) if final else g.menu.world_lobby
	k.frame(g.l(TITLE)+"    "+heading,back)
	var board=k.side(.53,286.)
	board.size.y-=k.HIT+k.GAP
	var left=k.rest(board)
	left.size.y=board.size.y
	if active()||final:score_rows(board)
	else:
		var retry=k.panel(board)
		k.space(retry)
		k.say(retry,t("這一站還沒跑完","Round unfinished"),20,k.GOLD,1)
		k.say(retry,g.l(TIPS[leg]),15,k.WHITE,1)
		k.space(retry)
	var top=Rect2(left.position.x,left.position.y,left.size.x,59.)
	k.glass(top)
	var upper=t("積分已存好","Standings saved")
	var lower=g.l(g.C.places[TRACKS[2 if final else leg]])
	if failed:
		upper=t("時間到了","Time’s up")
		lower=t("這場不計分，上一站的分數保留。","No points lost. Retry this round.")
	elif viewing:
		upper=t("第 %d 站   %s    +%d 分","Round %d    %s    +%d pts")%[int(z.cup37.round),g.placing(z.place),int(z.cup37.points)]
		lower=payout(z)
	g.txt(top.position.x+8,top.position.y+2,top.size.x-16,29,upper,17,k.LIME,false,1)
	g.txt(top.position.x+8,top.position.y+30,top.size.x-16,25,lower,14,k.GOLD,false,1)
	var help=Rect2(left.position.x,left.end.y-56.,left.size.x,56.)
	var note=k.panel(help,0,Color("081326ec"),Color.TRANSPARENT,8)
	var tip=t("同分時，看最後一站的名次。","A tie goes to the higher finisher in Taipei.") if final else g.l(TIPS[leg])
	if active()&&!failed:
		var gap_text=next_race_note(g.ctx.get("cupTable37",[]))
		if gap_text!="":tip=gap_text
	k.say(note,tip,15,k.WHITE,1).size_flags_vertical=Control.SIZE_EXPAND_FILL
	var controls=k.line(k.column(Rect2(k.body.position.x,k.body.end.y-k.HIT,k.body.size.x,k.HIT)))
	k.key(controls,t("回首頁","Home"),g.home,"plain",15)
	if replay:k.key(controls,t("看重播","Replay"),g.highlight.play.bind(g),"on",15)
	if !final:k.key(controls,t("升級配件","Upgrade"),g.yard.tuning,"plain",15)
	if final:k.key(controls,t("頒獎台","Podium"),back,"main",16)
	elif failed:k.key(controls,t("重跑這站","Retry round"),launch,"main",16)
	else:k.key(controls,t("下一站","Next round")+"   "+stop_name(leg),launch,"main",15)

func podium(z):
	var viewing=!z.is_empty()
	var table=g.ctx.cupTable37
	g.clear("results" if viewing else "cup37")
	g.hold_taps()
	g.menu.scene(TRACKS[2])
	k.frame(g.l(TITLE)+"    "+t("頒獎台","Podium"),g.menu.world_lobby if viewing else enter)
	var area=k.body
	var bottom=area.end.y-k.HIT-k.GAP
	var awards=Rect2(area.position.x,bottom-40.,area.size.x,36.)
	var stage_h=awards.position.y-area.position.y-4.
	var w=(area.size.x-2.*k.GAP)/3.
	var beat=g.ui.create_tween().set_parallel()
	# Use the actual final grid's model IDs, even if the player has since
	# changed cars. The pictures are the garage catalogue's studio portraits.
	for i in 3:
		var rank=[1,0,2][i]
		var row=table[rank]
		var seat=int(row.seat)
		var tint=[k.GOLD,Color("d6e7ff"),Color("ffa578")][rank]
		var x=area.position.x+i*(w+k.GAP)
		var rise=clampf(stage_h*.105,12.,30.)
		var base_h=53.+rise*(2-rank)
		var pic_h=minf(w*.5,stage_h-53.-2.*rise)
		var base_y=awards.position.y-4.-base_h
		var rect=Rect2(x,base_y-pic_h,w,pic_h)
		var art=load("res://art/cars/%s.jpg"%saved().cars[seat])
		var portrait=image_at(art,rect)
		var plinth=k.plate(g.ui,"plate_on" if rank==0 else "plate",Vector2(w,base_h),32)
		plinth.position=Vector2(x,base_y)
		var title=g.txt(x+8,base_y+3,w-16,base_h-29.,g.placing(rank+1),21 if rank==0 else 17,tint,false,1)
		var label=driver(seat)+"   "+t("%d 分","%d pts")%int(row.total)
		g.txt(x+7,base_y+base_h-30,w-14,24,label,17,k.LIME if seat==0 else k.WHITE,false,1)
		var delay=(2-rank)*.09
		k.illuminate(beat,portrait,delay)
		k.illuminate(beat,title,delay+.03)
	k.glass(awards)
	var result_text=t("跑完 %d 屆，拿下 %d 次冠軍。","%d cups finished    %d titles")%[int(saved().finished),int(saved().wins)]
	if viewing:
		result_text=t("總排名第 %d    %s（含獎金 %s）","Overall %d    %s (includes %s cup bonus)")%[int(z.cup37.rank),payout(z),g.comma(z.cup37.bonus)]
	g.txt(awards.position.x+9,awards.position.y,awards.size.x-18,36,result_text,15,k.GOLD,false,1)
	var keys=k.line(k.column(Rect2(area.position.x,bottom+k.GAP,area.size.x,k.HIT)))
	k.key(keys,t("回首頁","Home"),g.home,"plain",15)
	if viewing&&g.highlight.ready(g):k.key(keys,t("看重播","Replay"),g.highlight.play.bind(g),"on",15)
	k.key(keys,t("總積分","Standings"),standings.bind(z),"gold",15)
	k.key(keys,t("再比一屆","New cup"),enter,"main",16)
