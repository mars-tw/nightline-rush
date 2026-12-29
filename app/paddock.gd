# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted

static func sheet(index):
	return load("res://art/paddock/driver%d.png"%index)

static func tile(index,cell):
	var cut=AtlasTexture.new()
	cut.atlas=sheet(index)
	var span=cut.atlas.get_size()/Vector2(3.,2.)
	cut.region=Rect2(Vector2(cell%3,int(cell/3))*span+Vector2.ONE*5.,span-Vector2.ONE*10.)
	cut.filter_clip=true
	return cut

static func encounter(g,parent,mission,result={}):
	var k=g.kit
	var rival=g.C.guests[int(mission.guest)]
	var finished=!result.is_empty()
	var ahead=int(result.get("guestPlace",6))<int(result.get("place",1))
	var pose=(1 if ahead else 2) if finished else 0
	var color=Color(rival.color)
	var event=k.panel(parent,2,Color("0b1527ec"),color,7)
	var row=k.line(event,10)
	var side=clampf(k.body.size.y*.40,76.,148.) if !finished else 62.
	k.picture(row,tile(int(rival.sheet),pose),side)
	var bio=k.stack(row,3)
	bio.alignment=BoxContainer.ALIGNMENT_CENTER
	var tag=g.l(rival.sign) if !finished else g.placing(result.get("guestPlace",1))
	k.say(bio,g.l(rival.name)+"    /    "+tag,15,color.lightened(.26))
	if !finished:k.say(bio,g.namecar(rival.car),13,k.HINT)
	k.say(bio,g.l(rival[["before","ahead","beaten"][pose]]),14,k.WHITE)
