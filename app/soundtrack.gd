# SPDX-License-Identifier: AGPL-3.0-only
extends Node

# Keep the compressed masters outside the launch scene. At most two are playing.
const NAMES=[["藍調時刻，準備上工","Blue Hour Shift"],["最後一圈，全下","Last Lap Surge"],["追進彎心","Apex Pursuit"],["算準那個彎","Calculating The Apex"]]
const FILES=["blue_hour_shift","last_lap_surge","apex_pursuit","calculating_the_apex"]
const GARAGE=0
const PASS=1
const PORT=2
const XUAN=3
const FADE_SECONDS=.68
const MENU_DB=-10.
const RACE_DB=-12.5
const DUCK_DB=12.
# The three-second countdown leads into the first full groove.
const CUE_IN=[0.,3.,22.,10.]
const LEVELS=[0.,.25,.50,.75,1.]
var level=3
var selected=-1
var racing=false
var duck=0.
var gain_db=MENU_DB
var garage_resume=0.
var engines=[]
var mixes=[0.,0.]
var cues=[-1,-1]
var foreground=0
var ad_visible=false
var suspended=false

func _ready():
	for i in 2:
		var deck=AudioStreamPlayer.new()
		deck.name="Music%d"%i
		deck.volume_db=-80.
		add_child(deck)
		engines.append(deck)
	set_process(false)

static func race_cue(track:int,mission:Dictionary)->int:
	if track==8||mission.get("kind","")=="apex"||mission.get("id","")=="m80":return XUAN
	return PASS if track in [1,4,7,9,10,13] else PORT

func play_cue(id:int,competition=false,preview=false):
	if id<0||id>=FILES.size():return
	racing=competition
	if !competition:duck=0.
	if selected==id:
		if preview:engines[foreground].seek(0.)
		return
	if selected==GARAGE:garage_resume=engines[foreground].get_playback_position()
	var slot=cues.find(id)
	if slot<0:
		var song=load("res://music/"+FILES[id]+".mp3") as AudioStreamMP3
		if !song:
			push_error("Missing music "+FILES[id])
			return
		song.loop=true
		slot=0 if mixes[0]<=mixes[1] else 1
		var player=engines[slot]
		player.stop()
		player.stream=song
		player.volume_db=-80.
		mixes[slot]=0.
		cues[slot]=id
		var start=CUE_IN[id] if competition else (garage_resume if id==GARAGE&&!preview else 0.)
		player.play(start)
	elif preview:engines[slot].seek(0.)
	foreground=slot
	selected=id
	apply_pause()
	set_process(true)

func apply_pause():
	for player in engines:
		player.stream_paused=ad_visible||suspended||level==0

func set_level(value:int):
	level=clampi(value,0,LEVELS.size()-1)
	for i in 2:volume(i)
	apply_pause()

func ad_pause(value:bool):
	ad_visible=value
	apply_pause()

func app_pause(value:bool):
	suspended=value
	apply_pause()

# Respond to the actual tire noise and RPM, not a particular input method.
func driving(skid:float,braking:bool,rev:float,impact:float,dt:float):
	var demand=clampf(maxf(skid*1.8,absf(impact)),0.,1.)
	if braking:demand=1.
	demand=maxf(demand,.14*clampf(rev,0.,1.))
	duck=lerpf(duck,demand,1.-exp(-dt*(42. if demand>duck else 2.9)))

func volume(i:int):
	engines[i].volume_db=gain_db+linear_to_db(maxf(.0001,mixes[i]*LEVELS[level]))

func _process(dt):
	if suspended||ad_visible||level==0:return
	var wanted=RACE_DB-DUCK_DB*duck if racing else MENU_DB
	gain_db=lerpf(gain_db,wanted,1.-exp(-dt*(32. if wanted<gain_db else 4.)))
	for i in 2:
		if cues[i]<0:continue
		mixes[i]=move_toward(mixes[i],1. if i==foreground else 0.,dt/FADE_SECONDS)
		volume(i)
		if mixes[i]<=0.&&i!=foreground:
			engines[i].stop()
			engines[i].stream=null
			cues[i]=-1

func stop():
	for i in engines.size():
		engines[i].stop()
		engines[i].stream=null
		cues[i]=-1
		mixes[i]=0.
	selected=-1
	racing=false
	duck=0.
	gain_db=MENU_DB
	garage_resume=0.
	set_process(false)
