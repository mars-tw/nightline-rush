extends SceneTree

const Wheel=preload("res://touch_drive.gd")

func _initialize():
	for wide in [0.,73.]:
		var pad=Wheel.new()
		root.add_child(pad)
		pad.stick.x-=wide
		pad.nitro.x+=wide
		pad.brake.x+=wide
		pad.contact(12,pad.stick,true)
		assert(pad.sample(.05,48,100,0,-1)==0)
		for j in 4:
			pad.contact(12,pad.stick+Vector2(21+18*j,0),true,true)
			assert(pad.sample(.05,48,100,0,-1)==2+((3-j)<<6))
		pad.contact(7,pad.brake,true)
		assert(pad.sample(.05,48,100,0,-1)==6)
		assert(pad.sample(.05,48,100,0,-1)==10)
		pad.contact(12,pad.stick+Vector2(-400,0),true,true)
		assert(pad.sample(.05,48,100,0,-1)==9)
		pad.contact(7,pad.nitro,true,true)
		assert(pad.sample(.05,48,100,0,-1)==17)
		pad.contact(12,pad.stick,false)
		assert(pad.sample(.05,48,100,0,-1)==16)
		assert(pad.sample(.05,48,0,0,-1)==0)
		pad.reset()
		pad.contact(22,pad.brake,true)
		assert(pad.sample(.3,48,100,0,-1)==4)
		pad.contact(8,pad.stick,true)
		pad.contact(8,pad.stick+Vector2.RIGHT*88,true,true)
		assert(pad.sample(.3,10,100,0,-1)==6)
		pad.reset()
		assert(pad.sample(.1,45,99,0,-1)==0)
		pad.pickup=true
		pad.contact(5,pad.item,true)
		assert(pad.sample(.1,45,99,1,-1)==32)
		pad.free()
	print("TOUCH_OK phone / tablet: dead zone, 4 strengths, brake, drift, countersteer, slide into nitro, depletion, item, reset")
	quit()

