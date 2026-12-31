class_name LensPanel
extends PanelContainer
## 렌즈 3칸 + 보유 렌즈. 끌어다 놓기(칸↔칸 맞바꿈, 목록→칸 끼우기, 칸→목록 빼기)와
## 누르기(렌즈를 눌러 고르고 칸을 누르면 끼움, 끼운 칸을 누르면 빠짐) 둘 다 된다.

const IslandPanel = preload("res://scripts/ui/island_panel.gd")

var _links: Links = Links.new()
var _built: bool = false
var _selected: StringName = &""
var _title: Label
var _hint: Label
var _owned: Label  # 커서를 렌즈에 올린 동안은 그 렌즈의 설명
var _hovered: LensDragButton
var _tip: Label
var _quest: Label  # 진행 중인 의뢰 한 줄(F22-10)
var _slots: Array[LensDragButton] = []
var _ui: float = 1.0
var _items: Dictionary = {}  # 렌즈 id → LensDragButton


func _init() -> void:
	name = "LensPanel"
	visible = false


func _ready() -> void:
	var box: VBoxContainer = VBoxContainer.new()
	add_child(box)
	_title = Label.new()
	box.add_child(_title)
	_hint = Label.new()
	_hint.theme_type_variation = &"DimLabel"
	box.add_child(_hint)
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	for index: int in range(3):
		var slot: LensDragButton = _drag_button("LensSlot%d" % index, index, row)
		slot.pressed.connect(_on_slot_pressed.bind(index))
		_slots.append(slot)
	_quest = Label.new()
	_quest.name = "LensQuestLabel"
	box.add_child(_quest)
	_owned = Label.new()
	box.add_child(_owned)
	var area: LensDropArea = LensDropArea.new()
	area.theme_type_variation = &"InnerPanel"
	area.on_drop = _on_drop
	box.add_child(area)
	var items: HBoxContainer = HBoxContainer.new()
	area.add_child(items)
	for lens: LensDef in ContentDB.get_catalog().lenses:
		var item: LensDragButton = _drag_button("LensItem_%s" % lens.id, -1, items)
		item.lens_id = lens.id
		item.pressed.connect(_on_item_pressed.bind(lens.id))
		_items[lens.id] = item
	_tip = Label.new()
	_tip.theme_type_variation = &"DimLabel"
	box.add_child(_tip)
	_built = true
	_links.add(GameState.loadout_changed, refresh)
	_links.add(GameState.upgrade_changed, _on_unlock_changed)
	_links.add(GameState.island_changed, _on_unlock_changed)
	_links.add(GameState.quest_changed, _on_quest_changed)
	visibility_changed.connect(_on_visibility_changed)
	refresh()


func _exit_tree() -> void:
	_links.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _built:
		refresh()


func set_scale_factor(ui: float) -> void:
	_ui = ui
	set_wrap(0.0)
	for item: LensDragButton in _items.values():
		item.custom_minimum_size = Vector2(0, roundi(26.0 * ui))


## inner가 0이면 한 줄 배치, 아니면 그 안쪽 폭을 렌즈 칸 3개가 나눠 갖고 글을 줄바꿈한다.
func set_wrap(inner: float) -> void:
	var wrap: bool = inner > 0.0
	var mode: TextServer.AutowrapMode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	var slot_width: float = 150.0 * _ui
	if wrap and not _slots.is_empty():
		var gap: float = _slots[0].get_parent().get_theme_constant("separation")
		slot_width = minf(slot_width, floorf((inner - 2.0 * gap) / 3.0))
	for slot: LensDragButton in _slots:
		slot.autowrap_mode = mode
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.custom_minimum_size = Vector2(roundi(slot_width), roundi(46.0 * _ui))
	for item: LensDragButton in _items.values():
		item.autowrap_mode = mode
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL if wrap else Control.SIZE_FILL
	var line: float = 560.0 * _ui  # 가장 긴 줄도 렌즈를 바꿀 때 폭을 흔들지 않게
	_quest.custom_minimum_size = Vector2(roundi(minf(line, inner) if wrap else line), 0)
	_reserve_help(inner)


# 가장 긴 설명의 자리를 미리 잡아, 커서를 올려도 패널 크기와 렌즈 자리가 흔들리지 않게 한다.
func _reserve_help(inner: float) -> void:
	var font: Font = _owned.get_theme_font("font")
	var font_size: int = _owned.get_theme_font_size("font_size")
	var room := Vector2.ZERO
	for lens: LensDef in ContentDB.get_catalog().lenses:
		room = room.max(font.get_multiline_string_size(tr(lens.help_key), HORIZONTAL_ALIGNMENT_LEFT,
				inner if inner > 0.0 else -1.0, font_size))
	var lines: int = roundi(room.y / font.get_height(font_size))
	room.y = lines * font.get_height(font_size) + (lines - 1) * _owned.get_theme_constant("line_spacing")
	_owned.custom_minimum_size = room.ceil()


## 창이 낮을 때: 안내 두 줄을 숨긴다.
func set_compact(on: bool) -> void:
	_hint.visible = not on
	_tip.visible = not on


func refresh() -> void:
	_title.text = tr("UI_LENS_TITLE")
	_hint.text = tr("UI_LENS_HINT")
	_tip.text = tr("UI_LENS_TIP")
	_refresh_quest()
	for index: int in range(_slots.size()):
		var id: StringName = GameState.equipped[index]
		var lens: LensDef = ContentDB.get_lens(id)
		_slots[index].lens_id = id
		if lens == null:
			_slots[index].text = tr("UI_LENS_EMPTY").format({"n": index + 1})
		else:
			_slots[index].text = tr("UI_LENS_SLOT").format({"n": index + 1, "name": tr(lens.name_key)}) \
					+ "\n" + tr(lens.description_key)
	for id: StringName in _items:
		var item: LensDragButton = _items[id]
		item.visible = GameState.unlocked.has(id)
		item.text = tr(ContentDB.get_lens(id).name_key)
		item.theme_type_variation = &"SelectedButton" if id == _selected else &""
	_refresh_help()


func _refresh_help() -> void:
	var lens: LensDef = ContentDB.get_lens(_hovered.lens_id) if _hovered != null else null
	_owned.text = tr(lens.help_key) if lens != null else tr("UI_LENS_OWNED")


func _on_hover(button: LensDragButton, on: bool) -> void:
	if on:
		_hovered = button
	elif _hovered == button:
		_hovered = null
	_refresh_help()


func _refresh_quest() -> void:
	var id: StringName = GameState.current_quest()
	_quest.visible = id != &""
	if id == &"":
		return
	var island: IslandDef = ContentDB.get_island(id)
	var quest: Dictionary = GameState.quest(id)
	var text: String = tr("UI_LENS_QUEST").format({"name": tr(island.name_key),
			"condition": tr(island.quest_condition_key),
			"state": IslandPanel.progress_text(island, quest) if quest.active else tr("UI_QUEST_INACTIVE")})
	if _quest.text != text:
		_quest.text = text


# 진행은 초당 여러 번 바뀐다: 보이는 동안 이 한 줄만.
func _on_quest_changed(_id: StringName) -> void:
	if visible:
		_refresh_quest()


func _drag_button(button_name: String, slot: int, parent: Control) -> LensDragButton:
	var button: LensDragButton = LensDragButton.new()
	button.name = button_name
	button.slot = slot
	button.focus_mode = Control.FOCUS_NONE
	button.on_drop = _on_drop
	button.mouse_entered.connect(_on_hover.bind(button, true))
	button.mouse_exited.connect(_on_hover.bind(button, false))
	parent.add_child(button)
	return button


func _on_visibility_changed() -> void:
	_hovered = null
	if visible and _built:
		refresh()


func _on_unlock_changed(_id: StringName) -> void:
	refresh()


func _on_item_pressed(id: StringName) -> void:
	_selected = &"" if _selected == id else id
	refresh()


func _on_slot_pressed(index: int) -> void:
	if _selected != &"":
		var id: StringName = _selected
		_selected = &""
		GameState.equip_lens(index, id)
	elif GameState.equipped[index] != &"":
		GameState.equip_lens(index, &"")
	refresh()


func _on_drop(target: int, data: Dictionary) -> void:
	if target >= 0:
		GameState.equip_lens(target, StringName(data.lens))
	elif int(data.from_slot) >= 0:
		GameState.equip_lens(int(data.from_slot), &"")
