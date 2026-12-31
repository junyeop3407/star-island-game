extends RefCounted

static var _sprite: ImageTexture


## 한 픽셀이 한 도트다. 맨 아래 선을 수면에 맞춘다.
static func sprite() -> ImageTexture:
	if _sprite != null:
		return _sprite
	var rows: Array[String] = [
		"........m.........",
		".......sm.........",
		"......scm.........",
		".....sccm.s.......",
		".....sccm.cs......",
		"....scccm.ccs.....",
		"...sccccm.sccs....",
		"..ssssssm.sssss...",
		"........m........h",
		".h......m......hhw",
		".hhhhhhhhhhhhhhww.",
		"..wbbbbbbbbbbbbw..",
		"...wwwwwwwwwww....",
	]
	var colors: Dictionary = {
		"m": Color("83674E"),
		"s": Color("AFA18A"),
		"c": Palette.CREAM.darkened(0.15),
		"h": Color("997858"),
		"w": Color("675047"),
		"b": Color("594133"),
	}
	var canvas: Image = Image.create_empty(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y: int in range(rows.size()):
		for x: int in range(rows[y].length()):
			var dot: String = rows[y][x]
			if colors.has(dot):
				canvas.set_pixel(x, y, colors[dot])
	_sprite = ImageTexture.create_from_image(canvas)
	return _sprite
