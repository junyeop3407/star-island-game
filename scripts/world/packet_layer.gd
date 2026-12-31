class_name PacketLayer
extends Control
## 날아가는 별빛. 위치는 남은 시간으로 계산하고, 누르면 가장 가까운 하나를 모은다.
## 별빛은 바다 띠 안에서만 움직인다(Windows는 클릭 영역 밖을 그리지 않는다).

signal missed(point: Vector2)  # 왼쪽 클릭이 별빛을 못 잡음(main이 섬 칸을 연다)

const POP_MS: int = 200
const MASKS: Array = [
	["..###..", ".#####.", "#######", "#######", "#######", ".#####.", "..###.."],
	["...#...", "...#...", "..###..", "..###..", ".#####.", ".#####.", "#######"],
	["...#...", "..###..", ".#####.", "#######", ".#####.", "..###..", "...#..."],
	["...#...", "...#...", "#######", ".#####.", "..###..", ".##.##.", ".#...#."],
]
const GRID: int = 9  # 7×7 모양 + 테두리 1도트

static var _shapes: Array[Dictionary] = []

var geo: SceneGeometry

var _links: Links = Links.new()
var _pops: Array[Dictionary] = []
var _click_spots: Dictionary = {}
var _drawn_positions: Dictionary = {}


func _init() -> void:
	name = "PacketLayer"
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	_build_shapes()
	_links.add(GameState.packet_spawned, _on_changed)
	_links.add(GameState.packet_collected, _on_collected)


func _exit_tree() -> void:
	_links.clear()


## 창 픽셀 좌표. 시작 자리는 번호에서 정해지고, 남은 시간만큼 등대 불빛 쪽에 가까워진다.
func packet_position(id: int) -> Vector2:
	var packets: Dictionary = GameState.packets
	if not packets.has(id):
		return Vector2(-1.0, -1.0)
	var travel: float = maxf(float(ContentDB.get_rules().packet_travel_ms), 1.0)
	var remaining: float = maxf(float(packets[id].remaining_ms - GameState.visual_pending_ms()), 0.0)
	var left_over: float = clampf(remaining / travel, 0.0, 1.0)
	return geo.lamp_center().lerp(_start_of(id), left_over)


func tick(elapsed_ms: int) -> void:
	var redraw: bool = not _pops.is_empty() or not GameState.packets.is_empty()
	for index: int in range(_pops.size() - 1, -1, -1):
		_pops[index].ms += elapsed_ms
		if _pops[index].ms >= POP_MS:
			_pops.remove_at(index)
	if redraw:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var radius: float = maxf(12.0, 6.0 * geo.dot)  # 지름 24px 이상
	var best: int = -1
	var best_distance: float = radius
	var best_position: Vector2 = Vector2.ZERO
	for id: int in GameState.packets:
		var position_now: Vector2 = packet_position(id)
		var displayed: Vector2 = _drawn_positions.get(id, position_now)
		var hit_position: Vector2 = position_now
		if click.position.distance_squared_to(displayed) < click.position.distance_squared_to(position_now):
			hit_position = displayed
		var distance: float = click.position.distance_to(hit_position)
		if distance <= radius and (best < 0 or distance < best_distance):
			best = id
			best_distance = distance
			best_position = hit_position
	if best >= 0:
		_click_spots[best] = {"pos": best_position, "color": int(GameState.packets[best].color)}
		accept_event()
		GameState.collect_packet(best)
	else:
		missed.emit(click.position)


func _on_changed(_id: int) -> void:
	queue_redraw()


func _on_collected(id: int, _amount: float, manual: bool) -> void:
	if manual and _click_spots.has(id):
		var spot: Dictionary = _click_spots[id]
		_pops.append({"pos": spot.pos, "color": spot.color, "ms": 0})
	_click_spots.erase(id)
	_drawn_positions.erase(id)
	queue_redraw()


func _start_of(id: int) -> Vector2:
	var d: float = float(geo.dot)
	var h: int = hash(id)
	var fx: float = float(h & 1023) / 1023.0
	var fy: float = float((h >> 10) & 1023) / 1023.0
	var x_min: float = maxf(geo.left - 40.0 * d, 4.0 * d)
	var x_max: float = minf(geo.left + 300.0 * d, float(geo.width) - 4.0 * d)
	var y_min: float = geo.sea_top + 6.0 * d
	var y_max: float = maxf(float(geo.bar_top) - 5.0 * d, y_min)
	return Vector2(lerpf(x_min, maxf(x_max, x_min), fx), lerpf(y_min, y_max, fy))


func _draw() -> void:
	var d: float = float(geo.dot)
	_drawn_positions.clear()
	for id: int in GameState.packets:
		var displayed: Vector2 = packet_position(id)
		_drawn_positions[id] = displayed
		draw_shape(self, int(GameState.packets[id].color), displayed, d, 1.0)
	for pop: Dictionary in _pops:
		var t: float = float(pop.ms) / float(POP_MS)
		draw_shape(self, int(pop.color), pop.pos, d * (1.0 + 0.8 * t), 1.0 - t)


static func draw_shape(canvas: CanvasItem, color_index: int, center: Vector2, d: float, alpha: float) -> void:
	_build_shapes()
	var shape: Dictionary = _shapes[clampi(color_index, 0, 3)]
	var origin: Vector2 = (center - Vector2(GRID, GRID) * d / 2.0).round()
	var edge: Color = Palette.EDGE
	edge.a = alpha
	var fill: Color = Palette.LIGHT_COLORS[clampi(color_index, 0, 3)]
	fill.a = alpha
	for rect: Rect2 in shape.edge:
		canvas.draw_rect(Rect2(origin + rect.position * d, rect.size * d), edge)
	for rect: Rect2 in shape.fill:
		canvas.draw_rect(Rect2(origin + rect.position * d, rect.size * d), fill)


## 7×7 모양에서 줄마다 이어진 칸 묶음(채움)과 바깥 한 칸 테두리를 한 번만 만들어 둔다.
static func _build_shapes() -> void:
	if not _shapes.is_empty():
		return
	for mask: Array in MASKS:
		var filled: Dictionary = {}
		for y: int in range(7):
			for x: int in range(7):
				if mask[y][x] == "#":
					filled[Vector2i(x + 1, y + 1)] = true
		var border: Dictionary = {}
		for cell: Vector2i in filled:
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var near: Vector2i = cell + Vector2i(dx, dy)
					if not filled.has(near):
						border[near] = true
		_shapes.append({"fill": _runs(filled), "edge": _runs(border)})


static func _runs(cells: Dictionary) -> Array[Rect2]:
	var runs: Array[Rect2] = []
	for y: int in range(GRID):
		var x: int = 0
		while x < GRID:
			if cells.has(Vector2i(x, y)):
				var start: int = x
				while x < GRID and cells.has(Vector2i(x, y)):
					x += 1
				runs.append(Rect2(start, y, x - start, 1))
			else:
				x += 1
	return runs
