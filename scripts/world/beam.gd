class_name Beam
extends Control
## 등대에서 섬까지 가는 광선과 렌즈 3칸. 렌즈를 바꾸면 한 번 번쩍인다.

const FLASH_MS: int = 400
const SPREAD_DOTS: float = 5.0
const BASE_WIDTH: float = 2.0

var geo: SceneGeometry

var _links: Links = Links.new()
var _spica: bool = false
var _flash_ms: int = 0
var _cone: ImageTexture


func _init() -> void:
	name = "Beam"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	# A tapered optical cone with a smooth centre and soft edges.
	var image := Image.create(128, 96, false, Image.FORMAT_RGBA8)
	for y: int in range(96):
		for x: int in range(128):
			var u: float = (x+0.5)/128.0
			var v: float = absf((y+0.5)/48.0-1.0)
			var limit: float = 0.11+0.84*u
			var edge: float = 1.0-smoothstep(limit*0.6,limit,v)
			var strength: float = (0.52-0.35*u)*edge+0.24*exp(-v*v*95.0)
			image.set_pixel(x,y,Color(1,1,1,strength*(1.0-smoothstep(0.9,1.0,u))))
	_cone = ImageTexture.create_from_image(image)
	_links.add(GameState.loadout_changed, _on_loadout_changed)
	_links.add(GameState.settings_changed, _on_spica_source)
	_spica = GameState.spica_on()
	_links.add(GameState.quest_changed, _on_quest_changed)


func _exit_tree() -> void:
	_links.clear()


## stage 0은 첫 칸 앞, 1~3은 그 칸을 지난 뒤. 갈래마다 {color, width}(색을 나누기 전은 -1, 폭은 도트).
func paths(stage: int) -> Array:
	var result: Array = [{"color": -1, "width": BASE_WIDTH}]
	for index: int in range(clampi(stage, 0, 3)):
		var lens: LensDef = ContentDB.get_lens(GameState.equipped[index])
		if lens == null:
			continue
		var next: Array = []
		for path: Dictionary in result:
			match lens.effect_kind:
				LensDef.EffectKind.MULTIPLY_VALUE:
					next.append({"color": path.color, "width": float(path.width) * 2.0})
				LensDef.EffectKind.SPLIT_COLORS:
					for color: int in lens.split_colors:
						next.append({"color": color, "width": path.width})
				LensDef.EffectKind.FILTER_COLOR:
					if int(path.color) < 0:
						next.append(path)
					elif int(path.color) == int(lens.target_color):
						next.append({"color": path.color, "width": float(path.width) + 2.0})
					else:
						next.append({"color": path.color, "width": 1.0})
				_:
					next.append(path)
		result = next
	return result


func tick(elapsed_ms: int) -> void:
	if _flash_ms > 0:
		_flash_ms = maxi(_flash_ms - elapsed_ms, 0)
		queue_redraw()


func _on_loadout_changed() -> void:
	_flash_ms = FLASH_MS
	queue_redraw()


func _on_quest_changed(_id: StringName) -> void:
	_on_spica_source()


# 의뢰 진행은 초당 여러 번 바뀌므로 등불이 실제로 켜지거나 꺼질 때만 다시 그린다.
func _on_spica_source() -> void:
	if GameState.spica_on() != _spica:
		_spica = not _spica
		queue_redraw()


func _draw() -> void:
	var d: float = float(geo.dot)
	var flash: float = float(_flash_ms) / float(FLASH_MS)
	var start_x: float = geo.lighthouse.end.x - 3.0 * d
	var ends: Array[float] = [geo.slots[0].position.x]
	var starts: Array[float] = [start_x]
	for i: int in range(3):
		starts.append(geo.slots[i].end.x)
		ends.append(geo.slots[i + 1].position.x if i < 2 else geo.place(geo.focus_id).position.x + 6.0 * d)
	for stage: int in range(1,4):
		_draw_stage(stage, starts[stage], ends[stage], d, flash)
	_draw_lantern_cone(d,flash)
	for i: int in range(3):
		_draw_plate(geo.slots[i], GameState.equipped[i], d)


func _draw_lantern_cone(d: float, flash: float) -> void:
	if _cone == null:
		return
	var origin: Vector2 = geo.lighthouse_beacon()
	var target: Vector2 = geo.slots[0].get_center()
	var direction: Vector2 = target-origin
	var width: float = 13.0*d
	var spica: bool = GameState.spica_on()
	draw_set_transform(origin,direction.angle())
	draw_texture_rect(_cone,Rect2(0,-width/2.0,direction.length(),width),false,Color(Palette.SPICA if spica else Color(1.0,0.71,0.32),0.86+0.14*flash))
	draw_set_transform(Vector2.ZERO)
	draw_line(origin,target,Color(Palette.SPICA.lightened(0.5) if spica else Color(1.0,0.86,0.51),0.34),maxf(0.75*d,1.0),true)

func _draw_stage(stage: int, x0: float, x1: float, d: float, flash: float) -> void:
	var list: Array = paths(stage)
	for index: int in range(list.size()):
		var path: Dictionary = list[index]
		var offset: float = 0.0 if list.size() == 1 else float(index - 1) * SPREAD_DOTS
		var thick: float = float(path.width) * d
		var y: float = roundf(geo.beam_y + offset * d - thick / 2.0)
		var color: Color = Palette.LIGHT if int(path.color) < 0 else Palette.LIGHT_COLORS[int(path.color)]
		if flash > 0.0:
			var glow: Color = Color(1.0, 1.0, 1.0, 0.55 * flash)
			draw_rect(Rect2(x0, y - d, x1 - x0, thick + 2.0 * d), glow)
		draw_rect(Rect2(x0, y - d, x1 - x0, thick + 2.0 * d), Color(color, 0.12))
		draw_rect(Rect2(x0, y, x1 - x0, thick), Color(color, 0.48))
		draw_rect(Rect2(x0, y + thick / 2.0 - d * 0.35, x1 - x0, d * 0.7), Color(color.lerp(Color.WHITE, 0.58), 0.92))


func _draw_plate(rect: Rect2, lens_id: StringName, d: float) -> void:
	var cx: float = rect.get_center().x
	var cy: float = rect.get_center().y
	draw_rect(Rect2(cx - 5.0 * d, rect.end.y + d, 10.0 * d, 2.0 * d), Color("3c4a52"))
	draw_rect(Rect2(cx - 3.0 * d, rect.end.y, 6.0 * d, 2.0 * d), Color("7e705e"))
	draw_rect(Rect2(cx - d, cy, 2.0 * d, rect.size.y / 2.0 + d), Color("9d8263"))
	var color: Color = Color("38556c") if lens_id == &"" else Palette.LENS_COLORS.get(lens_id, Palette.CREAM)
	for row: int in range(12):
		var half: float = 2.0 if row < 2 or row > 9 else 4.0
		draw_rect(Rect2(cx - (half + 1.0) * d, rect.position.y + row * d, (half * 2.0 + 2.0) * d, d), Color("52483f"))
		draw_rect(Rect2(cx - half * d, rect.position.y + row * d, half * 2.0 * d, d), Color("b59a70"))
		if row > 0 and row < 11:
			draw_rect(Rect2(cx - (half - 1.0) * d, rect.position.y + row * d, (half - 1.0) * 2.0 * d, d), color.darkened(0.35))
	draw_rect(Rect2(cx - 2.0 * d, cy - 3.0 * d, d, 5.0 * d), Color(color.lerp(Color.WHITE, 0.7), 0.9))
	draw_rect(Rect2(cx - d, cy, 2.0 * d, d), Color(color.lerp(Color.WHITE, 0.5), 0.95))
