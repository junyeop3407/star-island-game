class_name UpgradePanel
extends PanelContainer
## 업그레이드 목록. 별빛이 모자라거나 최고 단계면 구매 버튼이 눌리지 않는다.

const NumberText = preload("res://scripts/ui/number_text.gd")

var _links: Links = Links.new()
var _built: bool = false
var _title: Label
var _rows: Dictionary = {}  # 업그레이드 id → {name, desc, buy}
var _buy_buttons: Array[Button] = []


func _init() -> void:
	name = "UpgradePanel"
	visible = false


func _ready() -> void:
	var box: VBoxContainer = VBoxContainer.new()
	add_child(box)
	_title = Label.new()
	box.add_child(_title)
	for upgrade: UpgradeDef in ContentDB.get_catalog().upgrades:
		var row: HBoxContainer = HBoxContainer.new()
		box.add_child(row)
		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var title: Label = Label.new()
		info.add_child(title)
		var desc: Label = Label.new()
		desc.theme_type_variation = &"DimLabel"
		info.add_child(desc)
		var buy: Button = Button.new()
		buy.name = "Buy" + String(upgrade.id).capitalize()
		buy.focus_mode = Control.FOCUS_NONE
		buy.pressed.connect(_on_buy.bind(upgrade.id))
		row.add_child(buy)
		_buy_buttons.append(buy)
		_rows[upgrade.id] = {"name": title, "desc": desc, "buy": buy}
	_built = true
	_links.add(GameState.balance_changed, _on_balance)
	_links.add(GameState.upgrade_changed, _on_upgrade)
	visibility_changed.connect(_on_visibility_changed)
	refresh()


func _exit_tree() -> void:
	_links.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _built:
		refresh()


func set_scale_factor(ui: float) -> void:
	for buy: Button in _buy_buttons:
		buy.custom_minimum_size = Vector2(roundi(110.0 * ui), roundi(30.0 * ui))


func refresh() -> void:
	_title.text = tr("UI_UPGRADE")
	for id: StringName in _rows:
		var upgrade: UpgradeDef = ContentDB.get_upgrade(id)
		var row: Dictionary = _rows[id]
		var level: int = GameState.upgrade_level(id)
		row.name.text = tr(upgrade.name_key) + "  " \
				+ tr("UI_LEVEL").format({"n": level, "max": upgrade.max_level})
		row.desc.text = tr(upgrade.description_key)
		var buy: Button = row.buy
		if level >= upgrade.max_level:
			buy.text = tr("UI_MAX_LEVEL")
			buy.disabled = true
		else:
			var cost: float = GameState.upgrade_cost(id)
			buy.text = tr("UI_BUY").format({"cost": NumberText.group(ceili(cost))})
			buy.disabled = not Progression.can_buy_upgrade(upgrade, level, GameState.starlight)


func _on_buy(id: StringName) -> void:
	GameState.buy_upgrade(id)


func _on_balance(_total: float) -> void:
	if is_visible_in_tree():
		refresh()


func _on_upgrade(_id: StringName) -> void:
	refresh()


func _on_visibility_changed() -> void:
	if visible and _built:
		refresh()
