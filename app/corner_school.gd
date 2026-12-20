extends RefCounted
# Personal challenges only. The race server still awards the regular spec result.
var mode=0
var bends=[]
var index=0
var score=0
var result=0
var mark=0.
var apex=false
var boost=false
var dirty=false
var last_tick=-1
var last_hits=0
var last_drift=0.
var inside=false
var exit_ready=false

func start(which,cfg):
	mode=which
	for b in cfg.bends:
		if absf(b[3])>=.5&&b[0]+b[1]+12.<cfg.length:bends.append(b)
	return self

func update(tick,k):
	if tick<=last_tick||index>=bends.size():return
	last_tick=tick
	var b=bends[index]
	var d=k[0]
	var t=(d-b[0])/b[1]
	if t>=0.&&!inside:
		inside=true
		mark=last_drift
		apex=false;boost=false;dirty=false;exit_ready=false
	if inside:
		if absf(k[17])>.76||(k[11]>last_hits&&absf(k[1])>=6.08):dirty=true
		if t>=.34&&t<=.67&&k[1]*signf(b[3])>=1.&&absf(k[1])<5.7&&k[2]*3.6>=137.:apex=true
		if t>=.50&&k[10]-mark>=24.&&k[21]>0.:exit_ready=true
		if exit_ready&&k[16]>.87:boost=true
		if d>=b[0]+b[1]+12.:
			result=1 if !dirty&&(boost if mode==1 else apex) else -1
			if result==1:score+=1
			index+=1
			inside=false
	last_hits=k[11]
	last_drift=k[10]

func prompt(k,en):
	var b=bends[index] if index<bends.size() else []
	if b.is_empty():return "FINISH" if en else "衝向終點"
	var side=("R" if en else "右") if b[3]>0 else ("L" if en else "左")
	if !inside:
		var lead=("NEXT" if en else "下個彎") if !result else (("CLEAN" if en else "成功") if result>0 else ("RETRY" if en else "再接再厲"))
		return "%s   /   %s   %d m"%[lead,side,maxi(0,int(b[0]-k[0]))]
	if dirty:return "WALL  /  RESET" if en else "碰牆了，準備下一彎"
	if mode==1:
		if boost:return "HOLD YOUR LINE" if en else "穩住路線"
		if k[10]-mark>=24.&&k[0]>b[0]+.48*b[1]:return "BOOST NOW" if en else "鬆煞車，接氮氣"
		return ("%s   /   DRIFT   %d / 24 m" if en else "%s彎甩尾   %d / 24 m")%[side,mini(24,int(k[10]-mark))]
	if apex:return "CLEAR THE EXIT" if en else "保持路線，別碰牆"
	return ("%s   /   INSIDE   137+" if en else "靠%s走內線   137 km/h")%side
