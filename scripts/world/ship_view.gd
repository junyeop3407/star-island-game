extends Control
## 항해 중인 배(F9-1). 바다 안(sea_top ~ bar_top)에만 그려 띠의 클릭 다각형을 바꾸지 않는다. 클릭은 먹지 않는다.

const ShipArt = preload("res://scripts/world/ship_art.gd")
const TRAVEL_DOTS: float = 120.0  # 가장 멀리 나가는 거리
const NEAR_DOTS: float = 40.0  # 이보다 짧게밖에 못 움직이면 좁은 바다로 본다
const BOB_MS: int = 1500

var geo: SceneGeometry

var _links: Links = Links.new()
var _rect: Rect2 = Rect2()  # 빈 칸이면 안 보임
var _flip: bool = false
var _ms: int = 0


func _init() -> void:
	name = "ShipView"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	_links.add(GameState.voyage_changed, refresh)


func _exit_tree() -> void:
	_links.clear()


func tick(elapsed_ms: int) -> void:
	_ms = (_ms + elapsed_ms) % (BOB_MS * 2)
	refresh()


## 지금 자리를 다시 잡고, 1px이라도 바뀌었을 때만 다시 그린다.
func refresh() -> void:
	var before: Rect2 = _rect
	var flipped: bool = _flip
	_place()
	if _rect != before or _flip != flipped:
		queue_redraw()


func _place() -> void:
	_rect = Rect2()
	_flip = false
	var voyage: Dictionary = GameState.voyage
	if geo == null or voyage.status == "idle":
		return
	# 등대 왼쪽 바다. 좁으면 큰 섬 오른쪽과 견주어 넓은 쪽.
	var art: Vector2 = ShipArt.sprite().get_size()
	var left_room: float = geo.lighthouse.position.x
	var right_start: float = geo.place(geo.focus_id).end.x
	var on_left: bool = left_room >= 2.0 * art.x * geo.dot or left_room >= geo.width - right_start
	# 창은 섬 아래에도 물이 있다: 왼쪽이 좁으면 등대 섬 앞을 지나간다.
	if geo.window_mode and left_room < (art.x + NEAR_DOTS) * geo.dot:
		left_room = geo.lighthouse.end.x
		on_left = true
	var room: float = left_room if on_left else geo.width - right_start
	var band: int = geo.bar_top - geo.sea_top
	var dot: int = mini(mini(geo.dot, int(band / art.y)), int(room / art.x))
	if dot < 1:
		return
	var size_now: Vector2 = art * dot
	var travel: float = clampf(room - size_now.x - 2.0 * dot, 0.0, TRAVEL_DOTS * dot)
	var out: float = 0.0  # 0 = 곁, 1 = 가장 멀리
	if voyage.status == "sailing":
		var done: float = 1.0 - float(voyage.remaining_ms) / float(voyage.duration_ms)
		out = 1.0 - absf(2.0 * done - 1.0)
		# 그림은 오른쪽을 본다. 왼쪽으로 가는 동안에만 뒤집는다.
		_flip = (done < 0.5) == on_left
	var x: float = left_room - size_now.x - dot - travel * out if on_left else right_start + dot + travel * out
	var spare: float = band - size_now.y
	var y: float = geo.bar_top - size_now.y - minf(dot, spare)
	if voyage.status == "sailing" and spare >= 2.0 * dot and _ms >= BOB_MS:
		y -= dot
	_rect = Rect2(Vector2(clampf(x, 0.0, geo.width - size_now.x), y).round(), size_now)


func _draw() -> void:
	if not _rect.has_area():
		return
	draw_set_transform(_rect.position + Vector2(_rect.size.x if _flip else 0.0, 0.0), 0.0,
			Vector2(-1.0 if _flip else 1.0, 1.0))
	draw_texture_rect(ShipArt.sprite(), Rect2(Vector2.ZERO, _rect.size), false)
	draw_set_transform(Vector2.ZERO)
