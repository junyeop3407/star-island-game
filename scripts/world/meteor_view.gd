extends Control
## 별똥별(F19). 수평선 가까이 낮게 비스듬히 지나가는 번지는 빛과 그라데이션 꼬리. 누르면 받는다.
## 별빛 알갱이(●▲◆★)·금빛 별과 헷갈리지 않게 별 모양을 쓰지 않는다(2026-12-30 준엽님 플레이테스트).
## 그리는 것은 모두 region() 안(Windows는 클릭 다각형 밖을 그리지 않는다).

signal region_changed

const LIFE_MS: int = 10000
const MOVE_MS: int = 100  # 클릭 다각형은 많아야 이 간격으로 바뀐다
const MIN_SIDE: float = 24.0
const HEAD_SCALE: float = 1.5  # 별빛 알갱이 한 칸 대비. 머리 자리의 크기
const HALO: float = 1.8  # 아래 셋은 머리 자리(_side) 대비
const TAIL: float = 4.2  # 꼬리 길이. 하늘이 좁으면 TAIL_MIN까지 줄인다
const TAIL_MIN: float = 2.0
const DEEP := Color("2A5BC4")  # 밝은 바탕에서 빛의 가장자리를 보여 주는 짙은 푸른빛
const FLASH_MS: int = 500  # 나타날 때 한 번 반짝임
const CLEAR_DOTS: float = 6.0  # 금빛 별·등대·섬·표시와 띄우는 간격

var geo: SceneGeometry
var blocked: Array[Rect2] = []  # 금빛 별·비용 줄·[밝히기]·의뢰 표시처럼 가리면 안 되는 자리

var _links: Links = Links.new()
var _trail: ImageTexture = _make_trail()
var _light: ImageTexture = Constellation.make_lights()[0]
var _halo: float = 0.0  # 머리 둘레 빛의 지름
var _glow: float = 0.0  # 그 빛이 쓰는 높이(하늘이 낮으면 옅은 위아래 끝을 자른다)
var _age_ms: int = 0
var _rect: Rect2 = Rect2()
var _head: Vector2 = Vector2.ZERO
var _tail: Vector2 = Vector2.ZERO
var _since_ms: int = 0
var _count: int = 0  # 나온 횟수: 자리를 조금씩 바꾼다(게임 난수를 쓰지 않는다)
var _was_active: bool = false
var _pop_ms: int = -1  # 0 이상이면 톡 터지는 중
var _pop_at: Vector2 = Vector2.ZERO


func _init() -> void:
	name = "MeteorView"
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _ready() -> void:
	_links.add(GameState.meteor_changed, _on_changed)


func _exit_tree() -> void:
	_links.clear()


## 지금 보이는 머리와 꼬리(또는 터지는 빛)에 맞는 사각형. 없으면 빈 칸.
func region() -> Rect2:
	return _rect


func tick(elapsed_ms: int) -> void:
	if _pop_ms >= 0:
		_pop_ms += elapsed_ms
		if _pop_ms >= PacketLayer.POP_MS:
			_pop_ms = -1
			refresh()
		queue_redraw()
		return
	if GameState.meteor_ms <= 0:
		return
	_since_ms += elapsed_ms
	if _since_ms >= MOVE_MS:
		refresh()


## 지금 시각의 자리를 다시 잡는다.
func refresh() -> void:
	_since_ms = 0
	var before: Rect2 = _rect
	_rect = Rect2()
	if geo != null and _pop_ms >= 0:
		_rect = _square(_pop_at, _side() * _pop_growth())
	elif geo != null and GameState.meteor_ms > 0:
		_place()
	if _rect != before:
		region_changed.emit()
	if _rect != before or (GameState.meteor_ms > 0 and _age_ms <= FLASH_MS + MOVE_MS):
		queue_redraw()


# 머리 자리 한 칸의 크기. 하늘이 낮으면 하늘에 들어가는 최대.
func _cell() -> float:
	return minf(HEAD_SCALE * geo.dot, float(geo.sea_top) / PacketLayer.GRID)


func _side() -> float:
	return PacketLayer.GRID * _cell()


func _pop_growth() -> float:
	return clampf(geo.sea_top / _side(), 1.0, 1.8)


func _place() -> void:
	var d: float = float(geo.dot)
	var side: float = _side()
	var drop: float = minf(10.0 * d, maxf(geo.sea_top - side, 0.0) * 0.3)  # 비스듬히 내려가는 높이
	_halo = HALO * side
	_glow = clampf(geo.sea_top - drop, side, _halo)
	var wide: float = 0.3 * side
	var lane: Vector2 = _lane(geo.sea_top - drop - _glow, _halo + (TAIL + 1.6) * side)
	# 좁은 구간은 꼬리와 이동 거리를 줄인다.
	var long: float = clampf(lane.y - lane.x - _halo - 2.0 * side, TAIL_MIN * side, TAIL * side)
	var first: float = lane.x + maxf(long + wide / 2.0, _halo / 2.0)  # 머리가 시작할 수 있는 가장 왼쪽
	var last: float = maxf(lane.y - _halo / 2.0, first)
	var span: float = minf(last - first, 100.0 * d)
	var start: float = first + (last - first - span) * fposmod(_count * 0.618, 1.0)
	var bottom: float = geo.sea_top - _glow / 2.0
	var from := Vector2(start, maxf(bottom - drop, _glow / 2.0))
	var to := Vector2(start + span, bottom)
	var left: float = maxf(float(GameState.meteor_ms - GameState.visual_pending_ms()), 0.0)
	_age_ms = LIFE_MS - int(left)
	_head = from.lerp(to, clampf(1.0 - left / LIFE_MS, 0.0, 1.0)).round()
	var way: Vector2 = (to - from).normalized() if span > 0.0 else Vector2.RIGHT
	# 가로가 좁아 가파르게 내려오면 꼬리는 위로 더 길어질 수 있다(위에 있는 별자리에 닿기 전까지).
	var ceiling: float = 0.0
	for rect: Rect2 in blocked:
		if rect.end.y < _head.y - _glow / 2.0 and rect.end.x > _head.x - _halo - long and rect.position.x < _head.x + _halo:
			ceiling = maxf(ceiling, rect.end.y)
	var above: float = (_head.y - wide / 2.0 - ceiling) / way.y - 1.0 if way.y > 0.0 else INF
	long = minf(minf(long / maxf(way.x, 0.01), TAIL * side), maxf(above, side))
	_tail = (_head - way * long).round()
	var box: Rect2 = Rect2(_head - Vector2(_halo, _glow) / 2.0, Vector2(_halo, _glow)).merge(Rect2(_tail - Vector2.ONE * wide / 2.0, Vector2.ONE * wide))
	_rect = Rect2(box.position.floor(), box.end.ceil() - box.position.floor()) \
			.intersection(Rect2(0, 0, geo.width, geo.sea_top))


# 별똥별이 쓸 빈 가로 구간(x = 왼쪽, y = 오른쪽). 등대와 큰 섬 사이가 enough 이상이면 거기, 아니면 가장 넓은 곳.
func _lane(band_top: float, enough: float) -> Vector2:
	var margin: float = CLEAR_DOTS * geo.dot
	var big: Rect2 = geo.place(geo.focus_id)
	# 등대와 첫 렌즈까지의 빛줄기 머리.
	var solid: Array[Rect2] = [big, Rect2(geo.lighthouse.position.x, 0,
			geo.slots[0].end.x - geo.lighthouse.position.x, geo.sea_top)]
	solid.append_array(blocked)
	var cuts: Array[Vector2] = []
	for rect: Rect2 in solid:
		if rect.end.y > band_top - margin and rect.position.y < geo.sea_top:
			cuts.append(Vector2(rect.position.x - margin, rect.end.x + margin))
	cuts.sort()
	cuts.append(Vector2(geo.width, geo.width))
	var widest := Vector2.ZERO
	var middle := Vector2.ZERO
	var from: float = 0.0
	for cut: Vector2 in cuts:
		var gap := Vector2(from, minf(cut.x, geo.width))
		if gap.y - gap.x > widest.y - widest.x:
			widest = gap
		if gap.x >= geo.lighthouse.end.x and gap.y <= big.position.x and gap.y - gap.x > middle.y - middle.x:
			middle = gap
		from = maxf(from, cut.y)
	if middle.y - middle.x >= enough:
		return middle
	return widest if widest.y > widest.x else Vector2(0, geo.width)


func _square(center: Vector2, side: float) -> Rect2:
	var size_now := Vector2.ONE * maxf(side, MIN_SIDE)
	return Rect2((center - size_now / 2.0).floor(), size_now.ceil())


func _has_point(point: Vector2) -> bool:
	return GameState.meteor_ms > 0 and _rect.has_point(point)


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	var half: Vector2 = Vector2.ONE * _side() * _pop_growth() / 2.0
	_pop_at = _head.clamp(half, Vector2(geo.width, geo.sea_top) - half)
	_pop_ms = 0
	if GameState.catch_meteor() <= 0.0:
		_pop_ms = -1
	refresh()


func _on_changed() -> void:
	var active: bool = GameState.meteor_ms > 0
	if active and not _was_active:
		_count += 1
		_pop_ms = -1
	_was_active = active
	refresh()


func _draw() -> void:
	if not _rect.has_area():
		return
	var side: float = _side()
	if _pop_ms >= 0:  # 빛이 한 번 크게 번지며 사라진다
		var t: float = float(_pop_ms) / float(PacketLayer.POP_MS)
		_draw_glow(_pop_at, side * lerpf(1.0, _pop_growth(), t), 1.0 - t)
		return
	# 밝은 바탕화면에서도 읽히게 짙은 푸른빛을 먼저 깔고 그 위에 빛을 얹는다. 딱딱한 테두리는 쓰지 않는다.
	var way: Vector2 = _head - _tail
	draw_set_transform(_tail, way.angle())
	_draw_trail(way.length(), 0.95 * side, Color(DEEP, 0.8))
	_draw_trail(way.length(), 0.8 * side, Constellation.STAR_BLUE)
	_draw_trail(way.length(), 0.4 * side, Constellation.STAR_WHITE)
	draw_set_transform(Vector2.ZERO)
	_draw_glow(_head, _halo, 1.0)
	if _age_ms < FLASH_MS:  # 나타날 때 번쩍. 밝은 바탕에서는 푸른 빛이, 어두운 바탕에서는 흰 빛이 보인다
		var fade: float = 1.0 - float(_age_ms) / FLASH_MS
		_draw_light(_head, _halo, Color(Constellation.STAR_BLUE, fade))
		_draw_light(_head, _halo, Color(Constellation.STAR_WHITE, fade))


# 가운데는 희고 밖으로 갈수록 푸르게 번지는 빛.
func _draw_glow(center: Vector2, width: float, alpha: float) -> void:
	_draw_light(center, width, Color(DEEP, 0.9 * alpha))
	_draw_light(center, width, Color(Constellation.STAR_BLUE, alpha))
	_draw_light(center, 0.75 * width, Color(Constellation.STAR_BLUE, alpha))
	_draw_light(center, 0.5 * width, Color(Constellation.STAR_WHITE, alpha))
	_draw_light(center, 0.35 * width, Color(Constellation.STAR_WHITE, alpha))


# region() 안만 그린다.
func _draw_light(center: Vector2, width: float, tint: Color) -> void:
	var area := Rect2(center - Vector2.ONE * width / 2.0, Vector2.ONE * width)
	var part: Rect2 = area.intersection(_rect)
	var ratio: float = _light.get_width() / width
	draw_texture_rect_region(_light, part, Rect2((part.position - area.position) * ratio, part.size * ratio), tint)


func _draw_trail(length: float, thick: float, tint: Color) -> void:
	draw_texture_rect(_trail, Rect2(0.0, -thick / 2.0, length, thick), false, tint)


# 끝(왼쪽)은 가늘고 투명하게, 머리(오른쪽) 쪽은 굵고 밝게 번지는 꼬리.
static func _make_trail() -> ImageTexture:
	var image: Image = Image.create(128, 32, false, Image.FORMAT_RGBA8)
	for x: int in range(128):
		var along: float = float(x) / 127.0
		var half: float = lerpf(0.18, 1.0, along)
		for y: int in range(32):
			var across: float = absf((float(y) + 0.5) / 16.0 - 1.0) / half
			var soft: float = exp(-across * across * 4.0) * (1.0 - smoothstep(0.8, 1.0, across))
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, soft * pow(along, 1.3)))
	return ImageTexture.create_from_image(image)
