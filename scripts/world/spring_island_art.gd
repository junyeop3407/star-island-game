extends RefCounted

const WorldArt = preload("res://scripts/world/world_art.gd")
const Canvas = preload("res://scripts/world/pixel_canvas.gd")
const BOOTES_BEACON := Vector2(299, 53)
const VIRGO_BEACON := Vector2(92, 46)
const PASTURE_LAMPS: Array[Vector3] = [
	Vector3(50, 67, 13), Vector3(127, 51, 13), Vector3(205, 54, 13),
	Vector3(251, 72, 13), Vector3(394, 77, 13)]
const COTTAGE_WINDOWS: Array[Vector2i] = [Vector2i(276, 57), Vector2i(313, 57), Vector2i(332, 58)]
const FIELD_LAMPS: Array[Vector3] = [Vector3(192, 55, 13), Vector3(350, 76, 13)]
const MILL_WINDOW := Vector2i(79, 37)
const FARM_WINDOW := Vector2i(390, 84)
const FARM_LAMP := Vector2i(411, 84)

static var _bootes: Array[ImageTexture]
static var _bootes_profile: PackedInt32Array
static var _virgo: Array[ImageTexture]
static var _virgo_profile: PackedInt32Array


static func sprites(id: StringName) -> Array[ImageTexture]:
	if id == &"virgo":
		if _virgo.is_empty():
			_draw_virgo()
		return _virgo
	if id != &"bootes":
		return WorldArt.sprites(id)
	if _bootes.is_empty():
		_draw_bootes()
	return _bootes


static func windows(id: StringName) -> Array[Vector3]:
	if id == &"virgo":
		return [
			Vector3(VIRGO_BEACON.x, VIRGO_BEACON.y, 18), FIELD_LAMPS[1],
			Vector3(MILL_WINDOW.x, MILL_WINDOW.y, 14), Vector3(FARM_WINDOW.x, FARM_WINDOW.y, 14),
			FIELD_LAMPS[0], Vector3(FARM_LAMP.x, FARM_LAMP.y, 14)]
	if id != &"bootes":
		return WorldArt.windows(id)
	# Each third reaches across the pasture as well as the cottage.
	return [
		Vector3(BOOTES_BEACON.x, BOOTES_BEACON.y, 20), PASTURE_LAMPS[0], PASTURE_LAMPS[4],
		Vector3(276, 57, 16), PASTURE_LAMPS[2], Vector3(332, 58, 13),
		Vector3(313, 57, 16), PASTURE_LAMPS[1], PASTURE_LAMPS[3]]


static func beacon(id: StringName) -> Vector2:
	if id == &"virgo":
		return VIRGO_BEACON
	return BOOTES_BEACON if id == &"bootes" else WorldArt.beacon(id)


static func regions(id: StringName, rect: Rect2, sea_top: float) -> Array[Rect2]:
	if id == &"virgo":
		sprites(id)
		return WorldArt._profile_regions(_virgo_profile, rect, sea_top)
	if id != &"bootes":
		return WorldArt.regions(id, rect, sea_top)
	sprites(id)
	return WorldArt._profile_regions(_bootes_profile, rect, sea_top)


static func _draw_bootes() -> void:
	var p := Canvas.new(444, 120, 6517)
	# A long, rounded grazing ridge over the same basalt reef as Ursa Major.
	p.poly([4,89,18,72,31,65,48,55,69,46,91,40,115,36,139,33,165,33,
		194,35,222,39,249,45,278,51,309,57,337,62,365,69,393,76,418,82,
		438,88,429,106,392,116,343,115,310,119,267,115,223,119,185,115,
		144,118,98,115,52,110,17,106], "202538", 0.26, 0.06)
	WorldArt.reef(p, 9, 79, 427, 38)
	p.poly([15,84,32,69,50,58,72,49,93,43,116,39,140,36,165,36,193,38,
		220,42,249,48,278,54,309,60,337,65,365,72,393,79,423,86,431,92,
		403,96,362,93,320,100,280,92,244,101,206,92,160,100,112,93,68,99,33,91], "31483d")
	p.poly([19,81,35,69,53,59,74,51,96,44,118,41,143,38,165,38,193,40,
		221,44,247,50,276,56,307,62,337,67,363,74,390,80,420,87,395,89,
		353,86,319,95,277,87,242,96,203,87,159,94,113,87,70,94,34,87], "66834d", 0.35, 0.09)
	# Broad, overlapping grassy slopes flow downhill to the shore.
	p.poly([37,75,64,58,96,46,130,40,164,39,200,43,229,50,252,58,
		220,59,181,65,143,65,104,73,69,81], "789458", 0.26, 0.08)
	p.poly([58,87,100,76,145,70,193,68,232,63,269,65,316,73,358,82,
		316,86,277,83,242,91,203,83,159,91,113,84,70,91], "476a4a", 0.23, 0.06)
	# A curving footpath from the cottage towards the lower pasture.
	p.poly([295,69,309,69,288,77,260,81,237,86,201,90,177,90,193,85,
		232,81,255,76,281,73], "a58e66", 0.12, 0.06)
	for pos: Vector2i in [Vector2i(55,82), Vector2i(95,78), Vector2i(143,85),
		Vector2i(181,74), Vector2i(231,71), Vector2i(266,88), Vector2i(341,83),
		Vector2i(378,89)]:
		WorldArt.flower_patch(p, pos.x, pos.y, 13)

	# Low dry-stone walls follow the crest, with gaps for the flock.
	_stone_wall(p, 33, 65, 66, 48)
	_stone_wall(p, 99, 43, 126, 38)
	_stone_wall(p, 213, 42, 254, 51)
	_stone_wall(p, 345, 66, 393, 80)
	_sheep(p, 82, 48, 1)
	_sheep(p, 143, 39, -1)
	_sheep(p, 189, 41, 1)
	_sheep(p, 110, 83, -1)
	_sheep(p, 182, 70, 1)
	_sheep(p, 236, 77, -1)
	_sheep(p, 365, 89, 1)
	_cottage(p)
	# The lamps use their glass centres, so the same positions drive the halos.
	for light: Vector3 in PASTURE_LAMPS:
		_pasture_lamp(p, int(light.x), int(light.y))

	_bootes_profile = p.alpha_profile()
	var lit: ImageTexture = p.texture(false, windows(&"bootes"))
	for center: Vector2i in COTTAGE_WINDOWS:
		_window_glass(p, center, false)
	_dark_lamp(p, Vector2i(BOOTES_BEACON))
	for light: Vector3 in PASTURE_LAMPS:
		_dark_lamp(p, Vector2i(int(light.x), int(light.y)))
	_bootes = [p.texture(true), lit]


static func _stone_wall(p: Canvas, x0: int, y0: int, x1: int, y1: int) -> void:
	p.poly([x0,y0-9,x1,y1-9,x1+2,y1+1,x0-2,y0+1], "343a4c", 0.12, 0.03)
	# Irregular caps and staggered masonry, large enough to survive reduction.
	var count: int = ceili(float(x1-x0)/8.0)
	for i: int in range(count):
		var x: int = roundi(lerpf(x0, x1, float(i)/count))
		var w: int = roundi(lerpf(x0, x1, float(i+1)/count))-x
		var y: int = roundi(lerpf(y0, y1, float(x-x0)/float(x1-x0)))
		var end_y: int = roundi(lerpf(y0, y1, float(x+w-x0)/float(x1-x0)))
		p.poly([x,y-7,x+2,y-11,x+w-2,end_y-11,x+w,end_y-8,
			x+w,end_y-4,x,y-4], "747b82", 0.22, 0.05)
		p.line(x+2,y-10,x+w-2,end_y-10,"a6a6a0")
		p.poly([x,y-3,x+w-1,end_y-3,x+w,end_y+1,x,y+1], "4c5264", 0.2, 0.05)


static func _sheep(p: Canvas, x: int, foot: int, facing: int) -> void:
	p.oval(x, foot, 11, 3, "425537")
	# Dark legs, a rounded woolly back and a separate head with an ear.
	for leg: int in [-6, 5]:
		p.box(x+leg, foot-8, 3, 8, "343a4c")
	p.oval(x, foot-11, 11, 7, "343a4c")
	p.oval(x-3, foot-12, 8, 7, "b9a080")
	p.oval(x+4, foot-12, 7, 7, "c9b99a")
	p.oval(x-3, foot-14, 6, 4, "f2ead8", 0.04)
	p.oval(x+3, foot-15, 5, 4, "f2ead8", 0.04)
	var head: int = x+11*facing
	p.oval(head, foot-11, 5, 5, "343a4c")
	p.oval(head+facing*2, foot-9, 3, 3, "747b82")
	p.oval(head-facing*2, foot-15, 4, 2, "4c5264")
	p.box(head+facing, foot-12, 2, 2, "f2ead8")


static func _cottage(p: Canvas) -> void:
	# A single wide shepherd's cottage, set on the right shoulder of the hill.
	p.oval(304, 71, 42, 5, "425537")
	p.poly([263,47,321,47,344,42,344,68,322,73,263,72], "34323c")
	p.poly([265,48,320,48,320,70,265,70], "b9a080", 0.22, 0.07)
	p.poly([322,48,342,41,342,66,322,71], "92877d", 0.18, 0.06)
	for row: int in range(51, 70, 5):
		p.line(266,row,319,row,"9a8c78")
		p.line(322,row,341,row-5,"726c68")
	# Low, deep roof with an exposed gable on its right end.
	p.poly([257,48,275,23,327,23,349,42,322,51,257,51], "483c43")
	p.poly([260,47,277,25,326,25,319,47], "9f6755", 0.34, 0.07)
	p.poly([326,25,346,42,322,49], "a47b59", 0.20, 0.05)
	p.line(327,26,346,42,"604b4b",2)
	for row: int in range(29, 47, 4):
		var left: int = 277-roundi(float(row-25)*0.77)
		var right: int = 326-roundi(float(row-25)*0.32)
		p.line(left,row,right,row,"604b4b")
		for col: int in range(left+3,right-2,9):
			p.box(col,row-1,3,1,"b48770")
	p.line(258,48,320,48,"483c43",2)
	# Front windows, the side window and a lamp under the eaves above the door.
	for center: Vector2i in COTTAGE_WINDOWS:
		p.box(center.x-5,center.y-5,10,11,"5a453e")
		_window_glass(p, center, true)
		p.box(center.x-6,center.y+6,12,2,"c8aa80")
	p.box(290,58,13,13,"65493f")
	p.box(292,59,9,11,"997652")
	p.box(299,65,2,2,"e0ad6c")
	p.box(287,71,19,2,"b9a084")
	_lamp_glass(p, int(BOOTES_BEACON.x), int(BOOTES_BEACON.y))


static func _pasture_lamp(p: Canvas, x: int, y: int) -> void:
	p.box(x-1,y+3,3,14,"574c43")
	p.box(x-1,y+3,1,13,"b18b55")
	_lamp_glass(p, x, y)


static func _lamp_glass(p: Canvas, x: int, y: int) -> void:
	p.box(x-4,y-4,9,9,"624c42")
	p.box(x-3,y-3,7,7,"e3a65f")
	p.box(x-2,y-2,5,5,"ffe4a0")
	p.box(x-5,y-5,11,2,"483c43")
	p.box(x-3,y-6,7,1,"d1ac71")


static func _dark_lamp(p: Canvas, center: Vector2i) -> void:
	# Repaint only the already opaque glass, preserving the cap and frame.
	p.box(center.x-3,center.y-3,7,7,"2b3350")
	p.box(center.x-2,center.y-2,5,5,"3a4468")


static func _window_glass(p: Canvas, center: Vector2i, lit: bool) -> void:
	p.box(center.x-4,center.y-4,8,9,"ffcd78" if lit else "4c5264")
	p.box(center.x-3,center.y-3,3,6,"fff1b0" if lit else "747b82")
	p.box(center.x,center.y-4,1,9,"98643b" if lit else "3a4468")


static func _draw_virgo() -> void:
	var p := Canvas.new(444, 120, 6517)
	# The shared shore and basalt reef support four flat, descending terraces.
	p.poly([4,89,22,78,38,78,38,42,174,42,174,54,260,54,260,66,
		346,66,346,78,425,78,438,88,429,106,392,116,343,115,310,119,
		267,115,223,119,185,115,144,118,98,115,52,110,17,106], "202538", 0.26, 0.06)
	WorldArt.reef(p, 9, 79, 427, 38)
	_terrace(p, 322, 425, 78)
	_terrace(p, 236, 346, 66)
	_terrace(p, 150, 260, 54)
	_terrace(p, 36, 174, 42)
	# Golden crop strips, staggered furrows and open paths to the doors.
	_wheat_rows(p, 122, 169, 42)
	_wheat_rows(p, 201, 255, 54)
	_wheat_rows(p, 268, 341, 66)
	_wheat_rows(p, 357, 376, 78)
	_wheat_rows(p, 416, 423, 78)
	# The crops continue down the grassy faces of the terraces.
	_wheat_rows(p, 112, 167, 53)
	_wheat_rows(p, 120, 163, 64)
	_wheat_rows(p, 47, 86, 67)
	_wheat_rows(p, 206, 252, 65)
	_wheat_rows(p, 276, 337, 74)
	_wheat_rows(p, 356, 375, 86)
	# A narrow farm track curls downhill from the mill door.
	p.poly([78,52,86,52,103,59,114,69,143,74,180,73,210,76,
		250,77,281,82,316,84,349,86,374,90,403,91,403,95,
		374,94,348,90,316,88,280,86,250,81,210,80,180,77,
		143,78,110,73,99,63], "a58e66", 0.12, 0.06)
	for pos: Vector2i in [Vector2i(52,57), Vector2i(60,79), Vector2i(99,76),
		Vector2i(188,69), Vector2i(231,81), Vector2i(267,79),
		Vector2i(327,81), Vector2i(365,95)]:
		WorldArt.flower_patch(p, pos.x, pos.y, 9)
	_windmill(p)
	_farmhouse(p)
	for light: Vector3 in FIELD_LAMPS:
		_pasture_lamp(p, int(light.x), int(light.y))

	_virgo_profile = p.alpha_profile()
	var lit: ImageTexture = p.texture(false, windows(&"virgo"))
	_window_glass(p, MILL_WINDOW, false)
	_window_glass(p, FARM_WINDOW, false)
	_dark_lamp(p, Vector2i(VIRGO_BEACON))
	_dark_lamp(p, FARM_LAMP)
	for light: Vector3 in FIELD_LAMPS:
		_dark_lamp(p, Vector2i(int(light.x), int(light.y)))
	_virgo = [p.texture(true), lit]


static func _terrace(p: Canvas, left: int, right: int, top: int) -> void:
	var front: int = top+10
	var bottom: int = maxi(top+22, 87)
	# Grass-covered slopes, with only a low dry-stone retaining wall at the foot.
	p.poly([left,top,left+10,front,right+5,front,right+5,bottom,
		left+10,bottom,left,bottom-6], "476a4a", 0.23, 0.06)
	p.poly([left+10,front,right+5,front,right+5,bottom-6,
		right-18,bottom-9,right-40,bottom-6,left+34,bottom-9,
		left+11,bottom-6], "66834d", 0.35, 0.09)
	p.poly([left+10,front,right+5,front,right-6,front+4,
		right-27,front+2,left+35,front+5,left+10,front+3],
		"789458", 0.26, 0.08)
	p.poly([left+10,bottom-5,right+5,bottom-5,right+5,bottom,
		left+10,bottom], "4c5264", 0.18, 0.06)
	for x: int in range(left+11, right+3, 12):
		var width: int = mini(10, right+4-x)
		p.box(x,bottom-4,width,3,"747b82" if x%3 == 0 else "5e6a76")
		p.box(x,bottom-5,width,1,"879091")
	p.poly([left,top,right,top,right+5,front,left+10,front], "66834d", 0.22, 0.06)
	p.line(left+10,front,right+4,front,"789458",2)


static func _wheat_rows(p: Canvas, left: int, right: int, top: int) -> void:
	# Two staggered rows of straw, with broad heads above the shaded stems.
	p.poly([left,top-3,right,top-3,right+2,top+7,left+5,top+7], "a38f64", 0.18, 0.04)
	for x: int in range(left, right-3, 7):
		var height: int = 7 if (x-left)%2 == 0 else 5
		var end: int = mini(x+5,right)
		p.poly([x,top+3,x,top-height+2,x+2,top-height,end,top-height,
			end+1,top-height+3,end,top+3], "d0ab69", 0.20, 0.05)
		p.line(x+2,top-height+1,end,top-height+1,"e8c987",2)
		p.line(x+3,top-1,x+3,top+3,"a57e55",2)
	for x: int in range(left+3, right-2, 8):
		var end: int = mini(x+5,right)
		p.poly([x,top+7,x,top+1,x+2,top-1,end,top-1,end+1,top+2,end,top+7], "b7a07a", 0.16, 0.04)
		p.line(x+1,top,end,top,"e0ad6c",2)
		p.line(x+3,top+3,x+3,top+6,"a57e55",2)
	p.line(left+4,top+8,right+2,top+8,"74583f",2)


static func _windmill(p: Canvas) -> void:
	# Narrow tapered stone mill, with the foot resting on the upper terrace.
	p.poly([72,21,86,21,93,52,65,52], "34323c")
	p.poly([74,22,84,22,90,50,68,50], "c9b99a", 0.23, 0.06)
	p.poly([81,22,84,22,90,50,83,50], "92877d", 0.20, 0.05)
	for y: int in range(30, 49, 5):
		var half: int = 5+roundi(float(y-22)*0.16)
		p.line(79-half,y,79+half,y,"a49786")
	p.poly([70,23,73,16,79,11,85,16,88,23], "483c43")
	p.poly([73,21,79,14,85,21], "9f6755", 0.25, 0.04)
	p.box(74,32,10,11,"5a453e")
	_window_glass(p, MILL_WINDOW, true)
	p.box(74,43,10,8,"65493f")
	p.box(76,44,6,7,"997652")
	p.box(80,47,2,2,"e0ad6c")
	p.box(71,51,16,2,"b9a084")
	# Long diagonal sails leave open sky between the blades and the narrow tower.
	var hub := Vector2i(79, 20)
	var directions: Array[Vector2i] = [Vector2i(4,-2), Vector2i(4,2),
		Vector2i(-4,2), Vector2i(-4,-2)]
	for i: int in range(4):
		var direction: Vector2i = directions[i]
		var side: Vector2i = directions[(i+1)%4]
		var root: Vector2i = hub+direction*2
		var tip: Vector2i = hub+direction*7
		var a: Vector2i = root-side
		var b: Vector2i = tip-side
		var c: Vector2i = tip+side*2
		var d: Vector2i = root+side
		p.poly([a.x,a.y,b.x,b.y,c.x,c.y,d.x,d.y], "483c43")
		var inset := Vector2i(signi(side.x),signi(side.y))
		var back := Vector2i(signi(direction.x),signi(direction.y))
		p.poly([a.x+inset.x,a.y+inset.y,b.x+inset.x-back.x,b.y+inset.y-back.y,
			c.x-inset.x-back.x,c.y-inset.y-back.y,d.x-inset.x,d.y-inset.y], "c9b99a", 0.20, 0.035)
		p.line(hub.x,hub.y,tip.x,tip.y,"74583f",2)
		for distance: int in [3, 5]:
			var rib: Vector2i = hub+direction*distance
			var outer: Vector2i = rib+side
			p.line(rib.x,rib.y,outer.x,outer.y,"997858")
	p.oval(hub.x,hub.y,5,5,"483c43")
	p.oval(hub.x,hub.y,3,3,"b9a084",0.03)
	_lamp_glass(p, int(VIRGO_BEACON.x), int(VIRGO_BEACON.y))


static func _farmhouse(p: Canvas) -> void:
	# Small gabled farmstead, tucked into the lowest terrace.
	p.box(381,76,33,17,"34323c")
	p.box(383,77,29,15,"b9a080")
	p.poly([378,77,389,65,405,65,417,77,415,80,380,80], "483c43")
	p.poly([381,76,390,67,405,67,414,76], "527f87", 0.23, 0.05)
	p.line(386,71,409,71,"353c52")
	p.line(383,75,413,75,"353c52")
	p.box(385,79,10,11,"5a453e")
	_window_glass(p, FARM_WINDOW, true)
	p.box(399,81,9,12,"65493f")
	p.box(401,82,5,10,"997652")
	p.box(398,92,12,2,"b9a084")
	_lamp_glass(p, FARM_LAMP.x, FARM_LAMP.y)
