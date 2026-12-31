extends PanelContainer
## 별자리 항해도(창 모드). 왼쪽은 사계절, 오른쪽은 고른 별자리의 큰 그림·상태·의뢰·이야기.
## 봄 3개만 고를 수 있다. 닫혀 있는 동안에는 아무것도 갱신하지 않는다. 포커스는 가져오지 않는다.

signal closed

const IslandPanel = preload("res://scripts/ui/island_panel.gd")
const Light = preload("res://scripts/world/world_light.gd")
const RESTORING := Color("D6E8FF")  # 복원 중: 청백색
const LOCKED := Color("7A86B8")  # 잠김: 흐린 남색


## star_points를 가로:세로 2.2:1 그대로 가운데에 그린다(RestoredSky처럼 광륜 + 얇은 선).
class Chart extends Control:
	var def: IslandDef
	var color: Color = LOCKED:
		set(value):
			if value != color:
				color = value
				queue_redraw()
	var _glow: ImageTexture

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_island(island: IslandDef) -> void:
		if island != def:
			def = island
			queue_redraw()

	func _draw() -> void:
		if def == null:
			return
		if _glow == null:
			_glow = Light.halo()
		var wide: float = minf(size.x * 0.9, size.y * 0.85 * SceneGeometry.CHART_RATIO)
		var area := Vector2(wide, wide / SceneGeometry.CHART_RATIO)
		var origin: Vector2 = (size - area) / 2.0
		var points := PackedVector2Array()
		for point: Vector2 in def.star_points:
			points.append(origin + area * point)
		var k: float = clampf(area.y / 80.0, 0.4, 1.6)
		for edge: Vector2i in def.star_edges + def.star_finale_edges:
			draw_line(points[edge.x], points[edge.y], Color(color, 0.14), maxf(3.0 * k, 1.0), true)
			draw_line(points[edge.x], points[edge.y], Color(color, 0.85), maxf(0.9 * k, 0.7), true)
		for point: Vector2 in points:
			var halo: Vector2 = Vector2.ONE * 22.0 * k
			draw_texture_rect(_glow, Rect2(point - halo / 2.0, halo), false, Color(color, 0.8))
			draw_circle(point, maxf(1.5 * k, 1.0), color.lerp(Color.WHITE, 0.6), true, -1.0, true)


var _links: Links = Links.new()
var _built: bool = false
var _selected: StringName = &""
var _title: Label
var _close: Button
var _season_labels: Dictionary = {}  # 키 → Label
var _locked_labels: Array[Label] = []
var _entries: Dictionary = {}  # id → {button, chart, name, status}
var _chart: Chart
var _name: Label
var _status: Label
var _quest: Label
var _progress: Label
var _story: Label
var _body: BoxContainer  # 왼쪽(봄·잠긴 계절)과 오른쪽. 좁으면 위아래
var _left: VBoxContainer
var _ui: float = 1.0
var _detail: BoxContainer  # 그림과 글. 좁으면 나란히


func _init() -> void:
	name = "AtlasPanel"
	visible = false


func _ready() -> void:
	var sky := StyleBoxFlat.new()
	sky.bg_color = Color("080f23")
	sky.set_content_margin_all(8.0)
	add_theme_stylebox_override("panel", sky)
	var page := VBoxContainer.new()
	add_child(page)
	var header := HBoxContainer.new()
	page.add_child(header)
	_title = _label(header, "", &"GoldLabel")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close = Button.new()
	_close.name = "AtlasCloseButton"
	_close.focus_mode = Control.FOCUS_NONE
	_close.pressed.connect(func() -> void: closed.emit())
	header.add_child(_close)
	var scroll := ScrollContainer.new()  # 가로는 넘치지 않고 높이가 모자라면 세로로 넘긴다
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.focus_mode = Control.FOCUS_NONE
	page.add_child(scroll)
	_body = BoxContainer.new()
	_fill(_body)
	scroll.add_child(_body)
	_left = VBoxContainer.new()
	_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left.size_flags_stretch_ratio = 1.3
	_body.add_child(_left)
	var spring: BoxContainer = _season(_left, "spring", "UI_SEASON_SPRING_NAME", VBoxContainer.new())
	_fill(spring.get_parent())
	var row := HBoxContainer.new()
	_fill(row)
	spring.add_child(row)
	for id: StringName in ContentDB.season_islands():
		_entry(row, id)
	var locked := HFlowContainer.new()
	_left.add_child(locked)
	for item: Array in [["summer", "UI_SEASON_SUMMER_NAME"], ["autumn", "UI_SEASON_AUTUMN_NAME"],
			["winter", "UI_SEASON_WINTER_NAME"]]:
		var line: BoxContainer = _season(locked, item[0], item[1], HBoxContainer.new())
		_locked_labels.append(_label(line, ""))
		var cell: Control = line.get_parent()
		cell.modulate = Color(1, 1, 1, 0.55)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail = BoxContainer.new()
	_fill(_detail)
	_body.add_child(_detail)
	_chart = Chart.new()
	_chart.name = "AtlasChart"
	_fill(_chart)  # 남는 자리는 그림이
	_detail.add_child(_chart)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_child(words)
	_name = _label(words, "AtlasNameLabel", &"GoldLabel")
	_status = _label(words, "AtlasDetailStatus")
	_quest = _wrapped(words, "AtlasQuestLabel")
	_progress = _wrapped(words, "AtlasProgressLabel")
	_story = _wrapped(words, "AtlasStoryLabel")
	_story.theme_type_variation = &"DimLabel"
	set_narrow(false)
	_built = true
	_links.add(GameState.island_changed, _on_changed)
	_links.add(GameState.quest_changed, _on_changed)


func _exit_tree() -> void:
	_links.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _built:
		refresh()


func set_scale_factor(ui: float) -> void:
	_ui = ui
	set_narrow(_body.vertical)
	_chart.custom_minimum_size = Vector2(0, roundi(80.0 * ui))
	_close.custom_minimum_size = Vector2(0, roundi(26.0 * ui))


## 좁은 창: 위에 봄과 잠긴 계절, 아래에 그림과 글을 나란히(노드는 그대로).
func set_narrow(on: bool) -> void:
	_body.vertical = on
	_detail.vertical = not on
	for id: StringName in _entries:  # 좁으면 낮게: 고른 별자리의 글까지 한 화면에
		_entries[id].button.custom_minimum_size = Vector2(roundi(82.0 * _ui), roundi((56.0 if on else 72.0) * _ui))


## 열 때마다 복원 중인 섬(다 밝혔으면 마지막 섬)을 고른다.
func open() -> void:
	var next: StringName = GameState.next_island()
	_selected = ContentDB.season_islands()[-1] if next == &"" else next
	visible = true
	refresh()


func refresh() -> void:
	if not _built or not visible:
		return
	_put(_title, tr("UI_ATLAS_TITLE"))
	_close.text = tr("UI_ATLAS_CLOSE")
	for key: String in _season_labels:
		_put(_season_labels[key], tr(key))
	for label: Label in _locked_labels:
		_put(label, tr("UI_ATLAS_LOCKED"))
	for id: StringName in _entries:
		var entry: Dictionary = _entries[id]
		_put(entry.name, tr(ContentDB.get_island(id).name_key))
		_put_status(entry.status, id)
		entry.chart.color = _color(id)
		entry.button.theme_type_variation = &"SelectedButton" if id == _selected else &""
	var island: IslandDef = ContentDB.get_island(_selected)
	var lit: bool = GameState.is_lit(_selected)
	_chart.show_island(island)
	_chart.color = _color(_selected)
	_put(_name, tr(island.name_key))
	_put_status(_status, _selected)
	var quest: Dictionary = GameState.quest(_selected)
	_quest.visible = not quest.is_empty()
	_progress.visible = not quest.is_empty()
	if not quest.is_empty():
		_put(_quest, tr("UI_ATLAS_QUEST").format({"condition": tr(island.quest_condition_key)}))
		if quest.done:
			_put(_progress, tr("UI_QUEST_DONE"))
		elif not lit:
			_put(_progress, tr("UI_QUEST_LOCKED"))
		else:
			_put(_progress, IslandPanel.progress_text(island, quest))
	_story.visible = island.story_key != ""
	if _story.visible:
		_put(_story, tr(island.story_key) if lit else tr("UI_ATLAS_LOCKED"))


func _color(id: StringName) -> Color:
	if GameState.is_lit(id):
		return Palette.GOLD
	return RESTORING if id == GameState.next_island() else LOCKED


func _put_status(label: Label, id: StringName) -> void:
	var key: String = "UI_ATLAS_LOCKED"
	if GameState.is_lit(id):
		key = "UI_ATLAS_DONE"
	elif id == GameState.next_island():
		key = "UI_ATLAS_RESTORING"
	_put(label, tr(key))
	label.add_theme_color_override("font_color", _color(id))


func _put(label: Label, text: String) -> void:
	if label.text != text:
		label.text = text


func _fill(control: Control) -> void:
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.size_flags_vertical = Control.SIZE_EXPAND_FILL


func _season(parent: Control, season: String, key: String, box: BoxContainer) -> BoxContainer:
	var cell := PanelContainer.new()
	cell.name = "AtlasSeason_" + season
	cell.theme_type_variation = &"InnerPanel"
	parent.add_child(cell)
	cell.add_child(box)
	_season_labels[key] = _label(box, "")
	return box


func _entry(row: Control, id: StringName) -> void:
	var box := VBoxContainer.new()
	_fill(box)
	row.add_child(box)
	var button := Button.new()
	button.name = "AtlasEntry_" + str(id)
	_fill(button)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void:
		_selected = id
		refresh())
	box.add_child(button)
	var chart := Chart.new()
	button.add_child(chart)
	chart.set_anchors_preset(Control.PRESET_FULL_RECT)
	chart.anchor_bottom = 0.75
	chart.show_island(ContentDB.get_island(id))
	var title := _label(button, "")
	title.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	title.grow_vertical = Control.GROW_DIRECTION_BEGIN
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var status := _label(box, "AtlasStatus_" + str(id))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_entries[id] = {"button": button, "chart": chart, "name": title, "status": status}


func _label(parent: Control, label_name: String, variation: StringName = &"") -> Label:
	var label := Label.new()
	if label_name != "":
		label.name = label_name
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _wrapped(parent: Control, label_name: String) -> Label:
	var label: Label = _label(parent, label_name)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _on_changed(_id: StringName) -> void:
	refresh()
