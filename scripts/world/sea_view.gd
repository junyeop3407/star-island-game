class_name SeaView
extends Control
## A layered night horizon and perspective water with optical reflection shader.
const REFLECT_ANCHOR := Vector2(224.0,19.0) / Vector2(444.0,120.0)  # 큰곰자리 등불 자리의 비율
var geo: SceneGeometry
var _clock_ms: int = 0
var _water: ColorRect
var _material: ShaderMaterial
var _spica: bool = false

func _init() -> void:
	name = "SeaView"
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	_water = ColorRect.new()
	_water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = preload("res://scripts/world/water.gdshader")
	_water.material = _material
	add_child(_water)
	GameState.island_changed.connect(_on_island_changed)
	GameState.quest_changed.connect(_on_quest_changed)
	GameState.settings_changed.connect(_on_spica_source)

func _on_island_changed(_id: StringName) -> void:
	_update_water()

func _on_quest_changed(_id: StringName) -> void:
	_on_spica_source()

# 의뢰 진행은 초당 여러 번 바뀌므로 등불이 실제로 켜지거나 꺼질 때만 다시 넘긴다.
func _on_spica_source() -> void:
	if GameState.spica_on() != _spica:
		_update_water()

func tick(elapsed_ms: int) -> void:
	_clock_ms += maxi(elapsed_ms,0)
	if _material != null:
		_material.set_shader_parameter("clock",_clock_ms*0.001)

func _update_water() -> void:
	if geo == null or _water == null:
		return
	var unit: float = maxf(float(geo.dot)/3.0,1.0)
	_water.position = Vector2(0,geo.sea_top)
	_water.size = Vector2(geo.width,geo.sea_height)
	_material.set_shader_parameter("pixel_width",geo.width/unit)
	_material.set_shader_parameter("pixel_height",geo.sea_height/unit)
	_material.set_shader_parameter("lighthouse_x",geo.lighthouse_beacon().x/unit)
	_spica = GameState.spica_on()
	_material.set_shader_parameter("spica",_spica)
	_material.set_shader_parameter("spica_color",Vector3(Palette.SPICA.r,Palette.SPICA.g,Palette.SPICA.b))
	var xs := PackedFloat32Array([0.0,0.0,0.0])
	var widths := xs.duplicate()
	var lits := xs.duplicate()
	var scales := xs.duplicate()
	var count: int = mini(geo.ids.size(),3)
	for i: int in range(count):
		var id: StringName = geo.ids[i]
		var rect: Rect2 = geo.place(id)
		# 셰이더는 이 x를 기준으로 빛 다섯 갈래를 펼친다. 섬마다 등불 자리가 아니라 같은 비율의 자리를 넘긴다.
		xs[i] = (rect.position + rect.size * REFLECT_ANCHOR).x/unit
		widths[i] = rect.size.x/unit
		lits[i] = 1.0 if GameState.is_lit(id) else 0.0
		scales[i] = geo.island_scale(id)
	_material.set_shader_parameter("island_count",count)
	_material.set_shader_parameter("island_x",xs)
	_material.set_shader_parameter("island_width",widths)
	_material.set_shader_parameter("island_lit",lits)
	_material.set_shader_parameter("island_scale",scales)

func _draw() -> void:
	if geo == null:
		return
	_update_water()
	if geo.window_mode:
		_draw_night(float(geo.width),float(geo.sea_top),float(geo.dot))

func _draw_night(w: float, top: float, d: float) -> void:
	for i: int in range(100):
		var t: float = float(i) / 100.0
		var color: Color = Color("080f23").lerp(Color("283e56"), pow(t, 2.3))
		draw_rect(Rect2(0, floorf(t * top), w, ceilf(top / 100.0) + 1.0), color)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8815
	for i: int in range(170):
		var x: float = rng.randf_range(0, w)
		var y: float = rng.randf_range(0, top * 0.92)
		var size: float = 0.65 if i % 13 != 0 else 1.2
		draw_circle(Vector2(x, y), size, Color(0.71, 0.83, 0.94, rng.randf_range(0.13, 0.42)), true, -1.0, true)
	for layer: int in range(3):
		var points := PackedVector2Array([Vector2(0, top)])
		for x: int in range(0, int(w) + 24, 8):
			var h: float = maxf(0.0, sin(x * 0.017 + layer * 1.7) * 0.5 + sin(x * 0.008 + 0.3) * 0.5)
			points.append(Vector2(x, top - roundf((1.0 + h * (5.0 + layer * 4.0))) * d))
		points.append(Vector2(w + 24, top))
		draw_colored_polygon(points, [Color("24394e"),Color("1b2f44"),Color("14283a")][layer])
