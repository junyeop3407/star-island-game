class_name IslandHud
extends Control
## 섬 위의 "120 / 300"과 오른쪽 [밝히기]. 별빛이 충분하면 버튼이 빛난다. 큰 자리의 어두운 섬에만 보인다.
## 섬 이름표는 마우스를 올린 동안만 보인다(main.hover_island).

signal mark_changed  # 표시 종류가 바뀜: main이 자리와 클릭 영역을 다시 잡는다

const NumberText = preload("res://scripts/ui/number_text.gd")
const MARK_PERIOD_MS: float = 3000.0

var geo: SceneGeometry
var island_id: StringName = &""

var _links: Links = Links.new()
var _built: bool = false
var _cost_panel: PanelContainer
var _label: Label
var _button: Button
var _glow_ms: int = 0
var _name_panel: PanelContainer
var _name_label: Label
var _mark: Label  # 안 본 의뢰 "의뢰"·"완료"(F22-9)
var _mark_kind: String = ""
var _mark_blocked: bool = false  # 점등 연출 중
var _mark_ms: int = 0


## 노드 이름 뒤에 붙는 말. 큰곰자리는 M1 이름 그대로.
static func suffix(id: StringName) -> String:
	return "" if id == &"ursa_major" else "_" + str(id)


func _init() -> void:
	name = "IslandHud"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_cost_panel = PanelContainer.new()
	_cost_panel.name = "IslandCostPanel" + suffix(island_id)
	_cost_panel.theme_type_variation = &"CostPanel"
	_cost_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cost_panel)
	_label = Label.new()
	_label.name = "IslandCostLabel" + suffix(island_id)
	_label.theme_type_variation = &"CostLabel"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cost_panel.add_child(_label)
	_button = Button.new()
	_button.name = "LightButton" + suffix(island_id)
	_button.focus_mode = Control.FOCUS_NONE
	_button.pressed.connect(func() -> void: GameState.light_island(island_id))
	add_child(_button)
	_mark = Label.new()
	_mark.name = "QuestMark" + suffix(island_id)
	_mark.theme_type_variation = &"CostLabel"
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.visible = false
	add_child(_mark)
	_name_panel = PanelContainer.new()
	_name_panel.theme_type_variation = &"CostPanel"
	_name_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_panel.visible = false
	add_child(_name_panel)
	_name_label = Label.new()
	_name_label.name = "IslandNameLabel" + suffix(island_id)
	_name_label.theme_type_variation = &"CostLabel"
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_panel.add_child(_name_label)
	_built = true
	_links.add(GameState.balance_changed, _on_changed)
	_links.add(GameState.island_changed, _on_island_changed)
	_links.add(GameState.quest_changed, _on_mark_source)
	_links.add(GameState.quest_seen, _on_mark_source)
	refresh()


func _exit_tree() -> void:
	_links.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _built:
		refresh()
		_refresh_mark()


func set_scale_factor(ui: float) -> void:
	_button.custom_minimum_size = Vector2(0, roundi(26.0 * ui))


func tick(elapsed_ms: int) -> void:
	if _mark.visible:  # 밝기만 천천히 숨 쉰다(다시 그리지 않는다)
		_mark_ms += elapsed_ms
		_mark.modulate.a = 0.78 + 0.22 * sin(TAU * float(_mark_ms) / MARK_PERIOD_MS)
	if _button.visible and not _button.disabled:
		_glow_ms += elapsed_ms
		var level: float = 1.0 + 0.12 * sin(float(_glow_ms) * 0.006)
		_button.modulate = Color(level, level, level, 1.0)


func refresh() -> void:
	var island: IslandDef = ContentDB.get_island(island_id)
	var lit: bool = GameState.is_lit(island_id)
	var wanted: bool = not lit and geo != null and geo.focus_id == island_id
	_cost_panel.visible = wanted
	_button.visible = wanted
	if island != null:
		_name_label.text = tr(island.name_key)
		_place_name()
	if not wanted or island == null:
		return
	_label.text = tr("UI_ISLAND_COST").format(
			{"have": NumberText.group(floori(GameState.starlight)), "need": NumberText.group(ceili(island.light_cost))})
	_button.text = tr("UI_LIGHT")
	var ready_to_light: bool = GameState.can_light(island_id)
	_button.disabled = not ready_to_light
	_button.theme_type_variation = &"GlowButton" if ready_to_light else &""
	if not ready_to_light:
		_button.modulate = Color.WHITE
	place()


func place() -> void:
	if geo == null or geo.slots.size() < 3 or not _built or not _cost_panel.visible:
		return
	_place_cost()
	_place_name()  # 이름표는 비용 줄의 자리에 따라 달라진다


func _place_cost() -> void:
	var d: float = float(geo.dot)
	_label.update_minimum_size()  # 배율이 막 바뀌었으면 옛 글자 크기로 잰 값이 남아 있다
	_button.update_minimum_size()
	_cost_panel.update_minimum_size()
	_cost_panel.size = _cost_panel.get_combined_minimum_size()
	_button.size = _button.get_combined_minimum_size()
	var row_height: float = float(geo.bar_top-geo.sea_top)
	var gap: float = 3.0 * geo.ui
	var stacked: bool = _button.size.y+_cost_panel.size.y+gap <= row_height
	var width_needed: float = maxf(_button.size.x,_cost_panel.size.x) if stacked else _button.size.x+_cost_panel.size.x+gap
	var island_rect: Rect2 = geo.place(island_id)
	if geo.window_mode:
		# 섬 그림 위 하늘에 한 줄로. 광선·렌즈는 바다 아래, 등대 꼭대기는 섬 그림 높이와 같다.
		var row_width: float = _cost_panel.size.x+gap+_button.size.x
		# 좁은 창에서는 작은 섬들 위(의뢰 표시 자리)를 비켜 오른쪽으로.
		var from: float = island_rect.get_center().x-row_width/2.0
		for id: StringName in geo.ids:
			if id != island_id:
				from = maxf(from,geo.place(id).end.x+4.0)
		var x: float = clampf(from,0.0,maxf(geo.width-row_width,0.0))
		var row_tall: float = maxf(_button.size.y,_cost_panel.size.y)
		var row_y: float = maxf(island_rect.position.y-gap-row_tall,0.0)
		_cost_panel.position = Vector2(x,row_y+(row_tall-_cost_panel.size.y)/2.0)
		_button.position = Vector2(x+_cost_panel.size.x+gap,row_y+(row_tall-_button.size.y)/2.0)
		return
	var right_start: float = island_rect.end.x+3.0*d
	var gap_start: float = geo.slots[2].end.x+3.0*d
	var left_limit: float = island_rect.position.x-3.0*d
	var start_x: float = right_start
	if start_x+width_needed > geo.width:
		# 둘째 섬부터는 비용이 길어 렌즈 쪽에 두면 광선을 가린다.
		if island_id == &"ursa_major" and left_limit-gap_start >= width_needed:
			start_x = left_limit-width_needed
		else:
			# Stay on the island side of the lens line on very narrow displays.
			start_x = maxf(float(geo.width)-width_needed-2.0*d,0.0)
	var y: float = geo.sea_top+maxf((row_height-_button.size.y)/2.0,0.0)
	var tallest: float = maxf(_button.size.y,_cost_panel.size.y)
	if not stacked and tallest > row_height:
		# Sea row too thin (short screen, high DPI): sit just above the bar.
		var bottom: float = float(geo.bar_top)-gap
		y = maxf(bottom-_button.size.y,0.0)
		_cost_panel.position = Vector2(start_x,maxf(bottom-_cost_panel.size.y,0.0))
		_button.position = Vector2(start_x+_cost_panel.size.x+gap,y)
		return
	if stacked:
		y = geo.sea_top+maxf((row_height-_button.size.y-_cost_panel.size.y-gap)/2.0,0.0)
		_button.position = Vector2(start_x+(width_needed-_button.size.x)/2.0,y)
		_cost_panel.position = Vector2(start_x+(width_needed-_cost_panel.size.x)/2.0,y+_button.size.y+gap)
	else:
		_cost_panel.position = Vector2(start_x,geo.sea_top+maxf((row_height-_cost_panel.size.y)/2.0,0.0))
		_button.position = Vector2(start_x+_cost_panel.size.x+gap,y)


func set_hovered(on: bool) -> void:
	_name_panel.visible = on
	if on:
		_place_name()
	_show_mark()  # 이름표와 겹치지 않게 그동안 숨긴다


## 수면 위로 올라온 비용 패널·[밝히기] 자리(배율이 클 때). 띠 모드 클릭 영역에 더한다.
func rects_above_sea() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for item: Control in [_cost_panel, _button]:
		if item.visible and item.position.y < geo.sea_top:
			result.append(Rect2(item.position, item.size))
	return result


## 띠 모드 클릭 영역에 더할 이름표 자리(Windows는 영역 밖을 그리지 않는다). 숨었으면 빈 칸.
func name_rect() -> Rect2:
	return Rect2(_name_panel.position, _name_panel.size) if _name_panel.visible else Rect2()


func set_mark_blocked(on: bool) -> void:
	_mark_blocked = on
	_show_mark()


## 섬 그림 바로 위(art는 수면 위 그림 영역). avoid(금빛 별)는 피한다. 위에 자리가 없으면 그림이 가장 낮은 곳.
func place_mark(art: Array[Rect2], avoid: Rect2) -> void:
	_refresh_mark()
	if _mark_kind == "":
		return
	_mark.update_minimum_size()
	_mark.size = _mark.get_combined_minimum_size()
	var spot: Rect2 = geo.place(island_id)
	var tall: Vector2 = _mark.size
	var from: float = clampf(spot.position.x, 0.0, maxf(geo.width - tall.x, 0.0))
	var to: float = clampf(spot.end.x - tall.x, from, maxf(geo.width - tall.x, 0.0))
	var best := Vector2(maxf(avoid.position.x - tall.x - 2.0, 0.0), maxf(spot.position.y - tall.y, 0.0))
	var best_score: float = INF
	var x: float = from
	while x <= to:
		var top: float = float(geo.sea_top)
		for region: Rect2 in art:
			if region.position.x < x + tall.x and region.end.x > x:
				top = minf(top, region.position.y)
		var at := Vector2(x, maxf(top - tall.y, 0.0))
		var score: float = maxf(tall.y - top, 0.0) * 1000.0 + absf(x + tall.x / 2.0 - spot.get_center().x)
		if score < best_score and not (avoid.has_area() and avoid.grow(2.0).intersects(Rect2(at, tall))):
			best = at
			best_score = score
		x += maxf(float(geo.dot), 1.0)
	_mark.position = best


## 옆 섬의 표시와 붙으면 그 위로 올리고, 위에 자리가 없으면(띠) 오른쪽으로 민다.
func lift_mark(other: Rect2) -> void:
	if not other.has_area() or not mark_rect().grow(4.0).intersects(other):
		return
	if other.position.y >= _mark.size.y:
		_mark.position.y = other.position.y - _mark.size.y
	else:
		_mark.position.x = other.end.x + 5.0


## 창: 막는 것(비용 줄, 옆 표시, 등대)이 있으면 섬에서 가장 가까운 빈 자리로 옮긴다. 섬과 같은 높이에서 옆으로,
## 안 되면 막는 것의 바로 위로.
func slide_mark(taken: Array[Rect2]) -> void:
	var from: Rect2 = mark_rect()
	if not from.has_area() or not _hits(from, taken):
		return
	var tops: Array[float] = [from.position.y]
	var lefts: Array[float] = [from.position.x]
	for other: Rect2 in taken:
		if not other.has_area():
			continue
		var top: float = other.position.y - 4.0 - from.size.y
		if top >= 0.0 and top < from.position.y:
			tops.append(top)
		lefts.append_array([other.position.x - 4.0 - from.size.x, other.end.x + 4.0])
	var best: Vector2 = from.position
	var best_distance: float = INF
	for top: float in tops:
		for x: float in lefts:
			if x < 0.0 or x > geo.width - from.size.x:
				continue
			var at := Vector2(x, top)
			var distance: float = at.distance_to(from.position)
			if distance < best_distance and not _hits(Rect2(at, from.size), taken):
				best = at
				best_distance = distance
	_mark.position = best


func _hits(rect: Rect2, taken: Array[Rect2]) -> bool:
	for other: Rect2 in taken:
		if other.has_area() and rect.grow_individual(3.9, 0.0, 3.9, 0.0).intersects(other):
			return true
	return false


## 표시 자리(클릭 영역에 넣고, 누르면 섬을 누른 것과 같다). 없으면 빈 칸.
func mark_rect() -> Rect2:
	return Rect2(_mark.position, _mark.size) if _mark_kind != "" and not _mark_blocked else Rect2()


func _refresh_mark() -> void:
	_mark_kind = GameState.quest_mark(island_id)
	if _mark_kind != "":
		var done: bool = _mark_kind == "done"
		var text: String = tr("UI_QUEST_MARK_DONE") if done else tr("UI_QUEST_MARK_NEW")
		if _mark.text != text:
			_mark.text = text
			_mark.add_theme_color_override("font_color", Palette.QUEST_DONE if done else Palette.SPICA)
	_show_mark()


func _show_mark() -> void:
	_mark.visible = _mark_kind != "" and not _mark_blocked and not _name_panel.visible


func _on_mark_source(id: StringName) -> void:
	if id == island_id and GameState.quest_mark(id) != _mark_kind:
		_refresh_mark()
		mark_changed.emit()


func _place_name() -> void:
	if geo == null or not _name_panel.visible:
		return
	var island_rect: Rect2 = geo.place(island_id)
	_name_panel.update_minimum_size()
	_name_panel.size = _name_panel.get_combined_minimum_size()
	var top: float = island_rect.position.y
	if _cost_panel.visible:
		top = minf(top, minf(_cost_panel.position.y, _button.position.y))  # 비용 줄이 섬 위에 있으면 그 위
	_name_panel.position = Vector2(
			clampf(island_rect.get_center().x - _name_panel.size.x / 2.0, 0.0, maxf(geo.width - _name_panel.size.x, 0.0)),
			clampf(top - _name_panel.size.y, 0.0, maxf(geo.height - _name_panel.size.y, 0.0)))


func _on_changed(_total: float) -> void:
	refresh()


func _on_island_changed(_id: StringName) -> void:
	refresh()
