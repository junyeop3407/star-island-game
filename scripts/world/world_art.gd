extends RefCounted
## Original miniature dioramas, authored at three subpixels per layout dot.
const Canvas = preload("res://scripts/world/pixel_canvas.gd")
static var _lighthouse: ImageTexture
static var _island: Array[ImageTexture]
static var _lighthouse_profile: PackedInt32Array
static var _island_profile: PackedInt32Array

static func lighthouse() -> ImageTexture:
	if _lighthouse != null:
		return _lighthouse
	var p = Canvas.new(174, 120)
	reef(p, 5, 76, 164, 37)
	# Terrace with an ornate stone retaining wall and golden railing.
	p.poly([33,79,50,66,113,65,140,79,131,89,43,91], "282d3e")
	p.poly([37,76,53,67,112,67,132,77,113,83,52,85], "57694f")
	p.poly([56,72,113,72,120,80,50,80], "ac9c78")
	for x: int in range(42, 135, 8):
		p.box(x, 67, 2, 9, "594133")
		p.box(x, 67, 1, 6, "d3b779")
	p.line(42,68,133,68,"b09463",2)
	poly_tower(p, 87, 4, 72)
	# Curved stairs from the tower's door to the landing.
	for i: int in range(9):
		var x: int = 95 + i * 4
		var y: int = 78 + i * 2
		p.poly([x-5,y,x+9,y,x+12,y+3,x-2,y+3],"9a8a73",0.15,0.04)
		p.line(x-2,y+3,x+12,y+3,"3b424b",1)
	tree(p, 25, 82, 14, false)
	tree(p, 143, 88, 12, false)
	flower_patch(p, 45, 83, 19)
	flower_patch(p, 121, 92, 16)
	lantern(p, 50, 82)
	lantern(p, 132, 98)
	_lighthouse_profile = p.alpha_profile()
	_lighthouse = p.texture(false, [Vector3(87,24,28),Vector3(50,71,19),Vector3(132,87,18)])
	return _lighthouse

static func island() -> Array[ImageTexture]:
	if not _island.is_empty():
		return _island
	var p = Canvas.new(444, 120, 6517)
	# Upper wooded ridge, thick basalt cliffs and three sloping terraces.
	p.poly([4,89,18,71,49,66,72,50,103,54,129,35,162,42,188,25,224,29,253,41,277,37,315,51,345,56,370,68,409,75,438,88,429,106,392,116,343,115,310,119,267,115,223,119,185,115,144,118,98,115,52,110,17,106],"202538",0.26,0.06)
	reef(p, 9, 79, 427, 38)
	p.poly([15,83,37,68,72,58,102,61,135,40,162,46,192,31,225,34,252,45,278,42,310,55,350,60,380,72,426,82,431,92,403,96,362,93,320,100,280,92,244,101,206,92,160,100,112,93,68,99,33,91],"31483d")
	p.poly([18,80,44,69,74,61,102,64,134,44,163,49,194,35,225,37,250,48,277,45,309,58,348,64,380,75,423,84,395,89,353,86,319,95,277,87,242,96,203,87,159,94,113,87,70,94,34,87],"66834d",0.35,0.11)
	p.poly([110,70,131,48,173,50,193,36,224,38,251,49,268,50,277,61,251,74,205,78,165,72,140,79],"384d42")
	p.poly([117,65,136,49,173,53,194,39,224,41,249,51,266,53,268,59,243,70,203,73,166,67,139,73],"789458",0.32,0.10)
	# Background spruce and rounded foliage before buildings.
	for pos: Vector3i in [Vector3i(50,74,16),Vector3i(70,67,19),Vector3i(91,65,15),Vector3i(115,55,16),Vector3i(142,50,18),Vector3i(181,48,15),Vector3i(249,56,17),Vector3i(274,61,15),Vector3i(315,69,16),Vector3i(340,75,15),Vector3i(395,87,14)]:
		tree(p, pos.x, pos.y, pos.z, false)
	# Main settlement rises toward the signal tower.
	cottage(p, 97, 83, 51, "9f6755")
	cottage(p, 154, 66, 47, "a47b59")
	cottage(p, 294, 83, 54, "527f87")
	cottage(p, 359, 94, 46, "9a6259")
	poly_tower(p, 224, 3, 48)
	# Stone paths on terraces, and a staircase down to the wooden jetty.
	p.poly([197,66,210,61,224,61,230,67,211,72,185,77,170,86,153,88,144,86,165,78],"a38f64",0.15,0.07)
	p.poly([224,66,237,62,261,69,282,77,315,79,344,86,364,94,357,97,328,88,301,85,272,82,244,74],"a58e66",0.12,0.07)
	for i: int in range(12):
		var x: int = 267 + i * 4
		var y: int = 76 + i * 3
		p.poly([x-6,y,x+21,y,x+23,y+3,x-4,y+3],"b9a17d",0.19,0.05)
		p.line(x-4,y+3,x+23,y+3,"44454a",1)
	# Cherry tree silhouette, blossom clusters and fallen petals.
	tree(p, 269, 65, 26, true)
	for pos: Vector2i in [Vector2i(47,86),Vector2i(76,92),Vector2i(132,90),Vector2i(181,84),Vector2i(210,84),Vector2i(249,83),Vector2i(332,99),Vector2i(379,101)]:
		flower_patch(p, pos.x, pos.y, 15)
	for x: int in range(180, 208, 7):
		p.box(x, 58, 2, 8, "7a5a42")
		p.box(x, 58, 1, 6, "d0ab69")
	p.line(180,59,207,59,"d2b477",2)
	p.line(180,63,207,63,"74583f",1)
	# Small landing, posts, and mooring ropes.
	p.poly([372,99,435,99,443,103,379,107],"997858",0.3,0.08)
	for x: int in range(378, 440, 6):
		p.line(x,100,x+6,105,"554c49")
	for x: int in [382,400,421,439]:
		p.box(x, 97, 3, 17, "484049")
		p.box(x, 97, 2, 12, "a78a60")
		p.box(x-1,96,5,2,"c9aa79")
	p.line(383,98,421,100,"b7a07a")
	for pos: Vector2i in [Vector2i(70,87),Vector2i(184,83),Vector2i(251,72),Vector2i(321,106),Vector2i(413,103)]:
		lantern(p, pos.x, pos.y)
	var lights: Array[Vector3] = [Vector3(224,18,25),Vector3(108,72,27),Vector3(166,55,25),Vector3(304,71,26),Vector3(368,84,23),Vector3(70,76,17),Vector3(184,72,17),Vector3(251,61,17),Vector3(321,95,17),Vector3(413,92,17)]
	_island_profile = p.alpha_profile()
	_island = [p.texture(true), p.texture(false, lights)]
	return _island

static func reef(p, x: int, y: int, w: int, h: int) -> void:
	p.poly([x,y+7,x+w/12,y,x+w*3/12,y+3,x+w*5/12,y-4,x+w*8/12,y+1,x+w*11/12,y-2,x+w,y+8,x+w-8,y+h-5,x+w*9/12,y+h,x+w*5/12,y+h-2,x+w/4,y+h,x+8,y+h-7],"292c40")
	# Large rock blocks have irregular bevels and individual faces.
	var cursor: int = x + 1
	while cursor < x+w-8:
		var span: int = mini(p.rng.randi_range(16, 31), x+w-cursor)
		var top: int = y + p.rng.randi_range(-1, 9)
		var bottom: int = y+h-p.rng.randi_range(1, 7)
		var middle: int = top+(bottom-top)/2
		p.poly([cursor,top+6,cursor+5,top,cursor+span-6,top+1,cursor+span,top+9,cursor+span-3,bottom-3,cursor+span/2,bottom,cursor+2,bottom-6],"4c5264",0.34,0.10)
		p.poly([cursor+4,top+3,cursor+span-6,top+2,cursor+span-1,top+10,cursor+span/2,middle,cursor+3,middle-5],"747b82",0.28,0.07)
		p.poly([cursor+span/2,middle,cursor+span-1,top+10,cursor+span-3,bottom-3,cursor+span/2,bottom],"353c52",0.23,0.08)
		p.line(cursor+5,top+2,cursor+span-8,top+3,"a6a6a0")
		p.line(cursor+3,middle-2,cursor+span/2,middle,"343a4c")
		p.line(cursor+span/2,middle,cursor+span-5,middle-4,"30354a")
		p.line(cursor+span/2,middle+2,cursor+span/2-3,bottom-2,"292e43")
		p.line(cursor+2,bottom-5,cursor+span/2,bottom,"5e6a76")
		cursor += span - 1
	# A second row of small irregular foreground boulders breaks up the cliff rhythm.
	for i: int in range(w/22):
		var rx: int = x+8+i*22+p.rng.randi_range(-3,5)
		var ry: int = y+h-p.rng.randi_range(6,11)
		var rw: int = p.rng.randi_range(8,16)
		var rh: int = p.rng.randi_range(4,8)
		p.poly([rx-rw/2,ry,rx-2,ry-rh,rx+rw/2,ry-rh+2,rx+rw,ry,rx+rw/2,ry+4,rx-rw/2,ry+3],"3b4659",0.32,0.09)
		p.line(rx-2,ry-rh+1,rx+rw/2,ry-rh+3,"879091")
	for i: int in range(w/5):
		var rx: int = p.rng.randi_range(x+3,x+w-3)
		var ry: int = y+h-p.rng.randi_range(2, 5)
		p.box(rx,ry, p.rng.randi_range(1,5),1,"6c9194")

static func poly_tower(p, cx: int, top: int, foot: int) -> void:
	# Library of stonework, roof shingles, tapered tower and oil lantern.
	var ht: int = foot-top
	var roof: int = top+ht/8
	var glass: int = top+ht/4
	var gallery: int = top+ht/2
	var half: int = maxi(8, ht/6)
	p.poly([cx-half+3,gallery,cx+half-3,gallery,cx+half+3,foot,cx-half-3,foot],"34323c")
	p.poly([cx-half+5,gallery,cx+half-4,gallery,cx+half+1,foot-2,cx-half-1,foot-2],"c9b99a",0.23,0.06)
	p.poly([cx+2,gallery,cx+half-4,gallery,cx+half+1,foot-2,cx+5,foot-2],"92877d",0.20,0.07)
	for y: int in range(gallery+3, foot-4, 4):
		var inset: int = maxi(2,(foot-y)/9)
		p.line(cx-half+inset,y,cx+half-inset,y,"a49786")
		p.box(cx-4 if y%8 == 0 else cx+3,y-2,1,2,"8f877b")
	p.box(cx-3, gallery+3, 6, 9,"3e3b44")
	p.box(cx-2, gallery+4, 4, 7,"e3a65f")
	p.box(cx-1, gallery+5, 2, 5,"ffe2a1")
	p.poly([cx-6,foot-2,cx-6,foot-11,cx-4,foot-14,cx+4,foot-14,cx+6,foot-11,cx+6,foot-2],"59403b",0.3,0.04)
	p.box(cx-4,foot-10,8,1,"a57e55")
	p.box(cx+3,foot-6,1,1,"edc884")
	p.box(cx-half-4,foot-2,2*half+8,3,"77716b")
	p.box(cx-half-2,foot-3,2*half+4,1,"cfbaa0")
	p.box(cx-half-5,gallery-3,2*half+10,4,"5a4a42")
	p.box(cx-half-4,gallery-3,2*half+8,1,"e0ad6c")
	p.box(cx-half+1,glass,2*half-2,gallery-glass-3,"523c36")
	p.box(cx-half+3,glass+2,2*half-6,gallery-glass-5,"e19545")
	p.oval(cx, (gallery+glass)/2-1, maxi(3,half-5), maxi(3,(gallery-glass)/2-3),"ffe8a0",0.025)
	for x: int in [cx-half+2,cx,cx+half-3]:
		p.box(x,glass,2,gallery-glass-3,"ad8050")
		p.box(x,glass,1,gallery-glass-3,"f2c182")
	for x: int in range(cx-half-5,cx+half+6,4):
		p.box(x,gallery-5,1,4,"c79f72")
	p.line(cx-half-5,gallery-5,cx+half+5,gallery-5,"dbb27c")
	p.poly([cx-half-6,glass+1,cx-half-4,glass-3,cx-4,roof,cx-1,top,cx+2,top,cx+5,roof,cx+half+5,glass-3,cx+half+6,glass+1],"4b343d")
	p.poly([cx-half-4,glass-1,cx-3,roof,cx,top+2,cx+half+4,glass-1],"aa624e",0.35,0.06)
	for y: int in range(roof,glass-1,3):
		var w: int = maxi(1,roundi(float(y-top)/maxf(glass-top,1)*(half+3)))
		p.line(cx-w,y,cx+w,y,"77483f")
		p.box(cx-w+1,y-1,maxi(1,w/2),1,"ca9370")
	p.box(cx-half-6,glass-1,2*half+12,2,"5e4141")
	p.box(cx-1,top,3,3,"e0ac78")

static func cottage(p, x: int, foot: int, w: int, roof_color: String) -> void:
	var y: int = foot-22
	p.poly([x-w/2,y,x+w/2-8,y,x+w/2,foot-3,x+w/2-5,foot,x-w/2,foot],"46444d")
	p.poly([x-w/2+2,y+2,x+w/2-10,y+2,x+w/2-10,foot-2,x-w/2+2,foot-2],"b9a080",0.22,0.07)
	p.poly([x+w/2-10,y+2,x+w/2-1,y+7,x+w/2-1,foot-4,x+w/2-10,foot-2],"726c68")
	for row: int in range(y+5,foot-3,4):
		p.line(x-w/2+3,row,x+w/2-11,row,"9a8c78")
	p.poly([x-w/2-4,y+3,x-7,y-22,x+8,y-22,x+w/2+4,y+3,x+w/2-2,y+7,x-w/2-2,y+7],roof_color,0.34,0.07)
	for row: int in range(y-16,y+4,3):
		var half: int = roundi(lerpf(8,w/2.0+2,float(row-y+22)/25.0))
		p.line(x-half,row,x+half,row,"604b4b")
		for col: int in range(x-half+3,x+half,6):
			p.box(col,row-1,2,1,"b48770")
	p.line(x-w/2-4,y+4,x+w/2+3,y+4,"483c43",2)
	p.box(x+9,y-24,5,11,"7e7770")
	p.box(x+8,y-25,7,2,"b19a82")
	for wx: int in [x-w/2+6,x+w/2-20]:
		p.box(wx,y+9,8,10,"5a453e")
		p.box(wx+1,y+10,6,8,"ffcd78")
		p.box(wx+2,y+11,3,4,"fff1b0")
		p.box(wx+4,y+10,1,8,"98643b")
		p.box(wx-1,y+19,10,2,"c8aa80")
	p.box(x-4,foot-13,8,11,"65493f")
	p.box(x-3,foot-12,6,9,"997652")
	p.box(x+1,foot-7,1,1,"f9d283")
	p.box(x-6,foot-2,12,2,"b9a084")
	p.oval(x+w/2-7,foot-3,4,2,"425537")

static func tree(p, x: int, foot: int, radius: int, pink: bool) -> void:
	var cy: int = foot-radius-4
	p.line(x,foot,x-2,cy,"57463e",4)
	p.line(x-1,cy+radius/3,x-radius/2,cy,"806351",2)
	p.line(x,cy+radius/3,x+radius/2,cy-3,"806351",2)
	p.oval(x,cy,radius,radius*3/4,"594453" if pink else "223c3d")
	var colors: Array = ["a06d84","c88293","dda1ac","f1bbb6"] if pink else ["304d42","476a4a","5b7e51","87965a"]
	for i: int in range(20):
		var angle: float = p.rng.randf_range(0,TAU)
		var distance: float = p.rng.randf_range(0,radius*0.76)
		var cx: int = x+roundi(cos(angle)*distance)
		var yy: int = cy+roundi(sin(angle)*distance*0.65)
		var r: int = p.rng.randi_range(maxi(3,radius/5),maxi(4,radius/2))
		p.oval(cx,yy,r,maxi(2,r*2/3),colors[clampi((cy-yy+radius)/maxi(1,radius/2)-1,0,3)],0.07)
	for i: int in range(radius*2):
		var xx: int = x+p.rng.randi_range(-radius+2,radius-2)
		var yy: int = cy+p.rng.randi_range(-radius*2/3,radius/2)
		if Vector2(xx-x,(yy-cy)*1.4).length() < radius*0.82:
			p.box(xx,yy,p.rng.randi_range(1,3),1,colors[3] if i%4==0 else colors[2])

static func flower_patch(p, x: int, y: int, width: int) -> void:
	for i: int in range(width):
		var xx: int = x+p.rng.randi_range(-width/2,width/2)
		var yy: int = y+p.rng.randi_range(-3,2)
		p.box(xx,yy,1,2,"8eaa64")
		if i%3==0:
			p.box(xx,yy-1,2,1,"eac290" if i%2==0 else "d49c9f")

static func lantern(p, x: int, y: int) -> void:
	p.box(x,y-10,2,10,"574c43")
	p.box(x,y-10,1,9,"b18b55")
	p.box(x-2,y-14,6,5,"8a6348")
	p.box(x-1,y-13,4,3,"ffe4a0")
	p.box(x-3,y-15,8,2,"624c42")
	p.box(x-1,y-16,4,1,"d1ac71")

static func lighthouse_regions(rect: Rect2, sea_top: float) -> Array[Rect2]:
	return _profile_regions(_lighthouse_profile,rect,sea_top)


static func island_regions(rect: Rect2, sea_top: float) -> Array[Rect2]:
	return _profile_regions(_island_profile,rect,sea_top)


static func _profile_regions(profile: PackedInt32Array,rect: Rect2,sea_top: float) -> Array[Rect2]:
	var regions: Array[Rect2] = []
	if profile.is_empty():
		return regions
	var column: float = rect.size.x/profile.size()
	var top: float = sea_top
	var start: int = 0
	for i: int in range(profile.size()+1):
		var next: float = sea_top
		if i<profile.size():
			next = clampf(rect.position.y+rect.size.y*float(profile[i])/120.0,0.0,sea_top)
		if is_equal_approx(next,top):
			continue
		if top<sea_top:
			regions.append(Rect2(rect.position.x+start*column,top,(i-start)*column,sea_top-top))
		start=i
		top=next
	return regions


static func sprites(_id: StringName) -> Array[ImageTexture]:
	return island()


static func windows(_id: StringName) -> Array[Vector3]:
	return [
		Vector3(224,19,24), Vector3(87,70,12), Vector3(113,70,12), Vector3(145,53,12),
		Vector3(169,53,12), Vector3(283,70,12), Vector3(310,70,12), Vector3(348,81,12),
		Vector3(373,81,12), Vector3(70,75,10), Vector3(184,71,10), Vector3(251,60,10),
		Vector3(321,94,10), Vector3(413,91,10)]


static func beacon(_id: StringName) -> Vector2:
	return Vector2(224, 19)


static func regions(_id: StringName, rect: Rect2, sea_top: float) -> Array[Rect2]:
	island()  # Generate the alpha profile even if sprites() has not been called yet.
	return island_regions(rect, sea_top)
