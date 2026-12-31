class_name Lighthouse
extends Control
## 등대. 별빛이 도착하면 불이 한 번 밝아지고, 새 렌즈를 얻으면 1초 간격으로 반짝인다.

const PULSE_MS: int = 300
const BLINK_MS: int = 1000
const PULSE_GAP_MS: int = 1000  # 도착 반짝임은 1초에 한 번까지
const IDLE_LEVEL: float = 0.58
const GLOW_LEVEL: float = 0.66  # 자주 도착하는 동안 반짝임 사이의 은은한 밝기
const PULSE_LEVEL: float = 0.75  # 도착 반짝임은 약하게: 새 렌즈 깜빡임(1.0)과 헷갈리지 않게
const Art = preload("res://scripts/world/world_art.gd")
const Light = preload("res://scripts/world/world_light.gd")
var _sprite: ImageTexture
var _halo: ImageTexture

var geo: SceneGeometry
var blinking: bool = false:
	set(value):
		blinking = value
		_blink_ms = 0
		_blink_on = value
		queue_redraw()

var _links: Links = Links.new()
var _spica: bool = false
var _pulse_ms: int = 0
var _since_pulse_ms: int = PULSE_GAP_MS
var _pulse_started: bool = false  # 이번 화면에서 막 시작함: 이번 화면의 지난 시간은 세지 않는다
var _since_arrival_ms: int = PULSE_GAP_MS
var _glow: bool = false
var _blink_ms: int = 0
var _blink_on: bool = false


func _init() -> void:
	name = "Lighthouse"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_sprite = Art.lighthouse()
	_halo = Light.halo()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_links.add(GameState.packet_collected, _on_collected)
	_links.add(GameState.island_changed, _on_island_changed)
	_links.add(GameState.settings_changed, _on_spica_source)
	_spica = GameState.spica_on()
	_links.add(GameState.quest_changed, _on_quest_changed)


func _exit_tree() -> void:
	_links.clear()


func tick(elapsed_ms: int) -> void:
	var before: float = light_level()
	if _pulse_started:
		_pulse_started = false
	else:
		_pulse_ms = maxi(_pulse_ms - elapsed_ms, 0)
		_since_pulse_ms = mini(_since_pulse_ms + elapsed_ms, PULSE_GAP_MS)
	_since_arrival_ms = mini(_since_arrival_ms + elapsed_ms, PULSE_GAP_MS)
	if blinking:
		_blink_ms += elapsed_ms
		_blink_on = _blink_ms % BLINK_MS < BLINK_MS / 2
	if light_level() != before:
		queue_redraw()


func _on_collected(_id: int, _amount: float, manual: bool) -> void:
	if manual:
		return
	var before: float = light_level()
	_glow = _since_arrival_ms < PULSE_GAP_MS
	_since_arrival_ms = 0
	if _since_pulse_ms >= PULSE_GAP_MS:
		_start_pulse(PULSE_MS)
	if light_level() != before:
		queue_redraw()


func _on_island_changed(id: StringName) -> void:
	if GameState.is_lit(id):
		_start_pulse(620)
		queue_redraw()


func _on_quest_changed(_id: StringName) -> void:
	_on_spica_source()


# 의뢰 진행은 초당 여러 번 바뀌므로 등불이 실제로 켜지거나 꺼질 때만 다시 그린다.
func _on_spica_source() -> void:
	if GameState.spica_on() != _spica:
		_spica = not _spica
		queue_redraw()


func _start_pulse(length_ms: int) -> void:
	_pulse_ms = length_ms
	_since_pulse_ms = 0
	_pulse_started = true


## 깜빡이는 동안에는 깜빡임이 도착 반짝임보다 우선한다(꺼짐 0.2, 켜짐 1.0).
## 별빛이 1초 안에 거듭 도착하면 반짝임 사이에 은은하게 켜 둔다.
func light_level() -> float:
	if blinking:
		return 1.0 if _blink_on else 0.2
	if _pulse_ms > 0:
		return PULSE_LEVEL
	return GLOW_LEVEL if _glow and _since_arrival_ms < PULSE_GAP_MS else IDLE_LEVEL


func _draw() -> void:
	if geo == null or _sprite == null:
		return
	var d: float = float(geo.dot)
	var center: Vector2 = geo.lighthouse_beacon()
	var intensity: float = light_level()
	draw_texture_rect(_sprite, geo.lighthouse, false)
	var spica: bool = GameState.spica_on()
	if spica:  # 구워 둔 노란 등롱 유리(그림 174×120에서 기둥 사이 두 칸)만 덮는다
		var unit: Vector2 = geo.lighthouse.size/Vector2(174,120)
		for pane: Rect2 in [Rect2(80,23,7,12), Rect2(89,23,6,12)]:
			draw_rect(Rect2(geo.lighthouse.position+pane.position*unit,pane.size*unit), Color(Palette.SPICA,0.88))
	# The warm light has a soft, local bloom with a bright optical core.
	var broad: Vector2 = Vector2.ONE * (24.0*d)
	draw_texture_rect(_halo,Rect2(center-broad/2.0,broad),false,Color(Palette.SPICA if spica else Color(1.0,0.57,0.18),0.64*intensity))
	var core: Vector2 = Vector2.ONE * (8.0*d)
	draw_texture_rect(_halo,Rect2(center-core/2.0,core),false,Color(Palette.SPICA.lightened(0.5) if spica else Color(1.0,0.84,0.44),0.90*intensity))
	for pos: Vector2 in [Vector2(50,69),Vector2(132,85)]:
		var point: Vector2 = geo.lighthouse.position+geo.lighthouse.size*pos/Vector2(174,120)
		var size: Vector2 = Vector2.ONE*11.0*d
		draw_texture_rect(_halo,Rect2(point-size/2.0,size),false,Color(1.0,0.64,0.24,0.56))
