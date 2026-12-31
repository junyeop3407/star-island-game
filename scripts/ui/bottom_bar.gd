class_name BottomBar
extends PanelContainer
## 아래쪽 바. 창이 좁으면 숫자와 안내는 윗줄, 버튼은 아랫줄에 놓는다.

signal lens_pressed
signal upgrade_pressed
signal atlas_pressed
signal voyage_pressed

const NumberText = preload("res://scripts/ui/number_text.gd")
const VoyagePanel = preload("res://scripts/ui/voyage_panel.gd")
const SIZE_KEYS: Dictionary = {
	"small": "UI_SIZE_SMALL", "medium": "UI_SIZE_MEDIUM", "large": "UI_SIZE_LARGE",
}

var _links: Links = Links.new()
var _built: bool = false
var _row: HBoxContainer
var _button_row: HBoxContainer
var _status_width: float = 0.0
var _ui: float = 1.0
var _starlight: Label
var _rate: Label
var _save_error: Label
var _goal: Label
var _spacer: Control
var _lens: Button
var _upgrade: Button
var _atlas: Button
var _voyage: Button
var _voyage_open: bool = false
var _tight: bool = false
var _short: bool = false  # 목표 글이 들어가게 버튼·예상 수확의 글을 줄였는지
var _tight_theme: Theme
var _size: Button
var _mode: Button
var _on_top: Button
var _mute: Button
var _language: Button
var _quit: Button
var _buttons: Array[Button] = []


func _init() -> void:
	name = "Bar"
	theme_type_variation = &"BarPanel"


func _ready() -> void:
	var rows := VBoxContainer.new()
	add_child(rows)
	_row = HBoxContainer.new()
	rows.add_child(_row)
	_button_row = HBoxContainer.new()
	_button_row.hide()
	rows.add_child(_button_row)
	_starlight = _label(_row, "StarlightLabel", &"GoldLabel")
	_rate = _label(_row, "RateLabel", &"")
	_lens = _button(_row, "LensButton", func() -> void: lens_pressed.emit())
	_upgrade = _button(_row, "UpgradeButton", func() -> void: upgrade_pressed.emit())
	_voyage = _button(_row, "VoyageButton", func() -> void: voyage_pressed.emit())
	_save_error = _label(_row, "SaveErrorLabel", &"WarnLabel")
	_save_error.visible = false
	# 남는 자리를 모두 쓰고, 좁으면 이 글만 말줄임으로 줄어든다. 목표가 없으면 _spacer가 그 자리를 맡는다.
	_goal = _label(_row, "GoalLabel", &"")
	_goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goal.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_spacer = Control.new()
	_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(_spacer)
	_atlas = _button(_row, "AtlasButton", func() -> void: atlas_pressed.emit())
	_size = _button(_row, "SizeButton", func() -> void:
		var sizes: Array[String] = WindowManager.SIZES
		WindowManager.set_strip_size(sizes[(sizes.find(WindowManager.strip_size) + 1) % sizes.size()]))
	_mode = _button(_row, "ModeButton", func() -> void:
		WindowManager.set_mode("window" if WindowManager.mode == "strip" else "strip"))
	_on_top = _button(_row, "OnTopButton", func() -> void:
		WindowManager.set_always_on_top(not WindowManager.always_on_top))
	_mute = _button(_row, "MuteButton", func() -> void:
		GameState.update_setting("muted", not GameState.settings.muted))
	_language = _button(_row, "LanguageButton", _switch_language)
	_quit = _button(_row, "QuitButton", func() -> void: WindowManager.request_quit())
	_built = true
	_links.add(GameState.balance_changed, _on_balance)
	_links.add(GameState.production_rate_changed, _on_rate)
	_links.add(WindowManager.layout_changed, _refresh_window)
	_links.add(SaveService.save_failed, _on_save_failed)
	_links.add(SaveService.save_succeeded, _on_save_succeeded)
	_links.add(GameState.settings_changed, _refresh_mute)
	_links.add(GameState.voyage_changed, _refresh_voyage)
	_refresh_all()


func _exit_tree() -> void:
	_links.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _built:
		_refresh_all()


func set_scale_factor(ui: float) -> void:
	_ui = ui
	_tight_theme = UiTheme.tight_buttons(ui)
	_set_tight(false)
	_button_row.get_parent().add_theme_constant_override("separation", roundi(2.0 * ui))
	for button: Button in _buttons:
		button.custom_minimum_size = Vector2(0, floori(26.0 * ui))


func _set_tight(on: bool) -> void:
	_tight = on
	for button: Button in _buttons:
		button.theme = _tight_theme if on else null
	for row: HBoxContainer in [_row, _button_row]:
		if on:
			row.add_theme_constant_override("separation", roundi(UiTheme.TIGHT_GAP_PX * _ui))
		else:
			row.remove_theme_constant_override("separation")
	_reserve_voyage_width()


# 세 글 가운데 가장 넓은 폭을 잡아 둔다: 남은 시간이 줄어도 바가 흔들리지 않는다.
func _reserve_voyage_width() -> void:
	var font: Font = _voyage.get_theme_font("font")
	var font_size: int = _voyage.get_theme_font_size("font_size")
	var widest: float = 0.0
	for text: String in [tr("UI_VOYAGE"), "00:00", tr("UI_VOYAGE_BOX")]:
		widest = maxf(widest, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var pad: float = UiTheme.TIGHT_PX if _tight else UiTheme.PAD_PX
	_voyage.custom_minimum_size.x = ceilf(widest + 2.0 * pad * _ui)


func tick() -> void:
	_refresh_voyage()


func _refresh_voyage() -> void:
	var voyage: Dictionary = GameState.voyage
	var text: String = tr("UI_VOYAGE")
	if voyage.status == "sailing":
		text = VoyagePanel.clock(int(voyage.remaining_ms))
	elif voyage.status == "box":
		text = tr("UI_VOYAGE_BOX")
	if _voyage.text != text:
		_voyage.text = text
	var variation: StringName = &"ToggleOn" if _voyage_open else (&"GlowButton" if voyage.status == "box" else &"")
	if _voyage.theme_type_variation != variation:
		_voyage.theme_type_variation = variation


func fit(width: int) -> int:
	_reserve_voyage_width()
	_reserve_number_width(_starlight, "UI_STARLIGHT", 9999999)
	_reserve_number_width(_rate, "UI_RATE", 99999)
	var available: float = width - get_theme_stylebox("panel").get_minimum_size().x
	var gap: int = get_theme_constant("separation", "HBoxContainer")
	var tight_gap: int = roundi(UiTheme.TIGHT_GAP_PX * _ui)
	var button_width: float = 0.0
	var button_count: int = 0
	for button: Button in _buttons:
		if button.visible:
			button_width += button.get_combined_minimum_size().x
			button_count += 1
	var button_span: float = button_width + (button_count - 1) * (tight_gap if _tight else gap)
	# 좁힌 상태에서 재면 좁히기 전 폭으로 되돌려 판단한다.
	var saving: float = 2.0 * (UiTheme.PAD_PX - UiTheme.TIGHT_PX) * _ui * button_count \
			+ (gap - tight_gap) * (button_count - 1)
	if _tight:
		button_span += saving
	var button_cut: float = _short_button_saving()
	if _short:
		button_span += button_cut
	# 숫자와 저장 오류가 바뀌어도 줄 수는 유지한다.
	var status_span: float = _starlight.custom_minimum_size.x + gap + maxf(
			_rate.custom_minimum_size.x, _save_error.get_combined_minimum_size().x)
	# 목표 글에 남는 폭. 모자라면 글을 짧게 하고, 그래도 모자라면 창은 두 줄로, 띠는 버튼 여백을 좁힌다.
	var rate_cut: float = _rate.custom_minimum_size.x - _number_width(_rate, "UI_RATE_SHORT", 99999)
	var goal_space: float = available - button_span - status_span - 2.0 * gap
	var two_rows: bool = WindowManager.mode == "window" \
			and (button_span + gap + status_span > available or goal_space + button_cut + rate_cut < _goal_width(false))
	if two_rows:  # 목표 글은 윗줄에서 별빛 숫자 옆에
		goal_space += button_span + gap
	var short: bool = goal_space < _goal_width(true)
	if short:
		button_span -= button_cut
		status_span -= rate_cut
		_rate.custom_minimum_size.x -= rate_cut
	if short != _short:
		_short = short
		_refresh_window()
		_on_rate(GameState.rate_per_min())
	if _button_row.visible != two_rows:
		_button_row.visible = two_rows
		var target: HBoxContainer = _button_row if two_rows else _row
		for button: Button in _buttons:
			button.reparent(target, false)
		if not two_rows:
			_row.move_child(_lens, _rate.get_index() + 1)
			_row.move_child(_upgrade, _lens.get_index() + 1)
			_row.move_child(_voyage, _upgrade.get_index() + 1)
	# 한 줄(띠)은 별빛 숫자와 예상 수확, 목표 글까지 넘칠 때만 버튼 여백을 좁힌다.
	var tight: bool = button_span + (0.0 if two_rows else 2.0 * gap + status_span + _goal_width(true)) > available
	if tight != _tight:
		_set_tight(tight)
	_status_width = available if two_rows else available - button_span + (saving if tight else 0.0) - gap
	_fit_labels()
	return 2 if two_rows else 1


func _reserve_number_width(label: Label, key: String, sample: int) -> void:
	label.custom_minimum_size.x = _number_width(label, key, sample)


func _number_width(label: Label, key: String, sample: int) -> float:
	return _text_width(label, tr(key).format({"n": NumberText.group(sample)}))


func _text_width(from: Control, text: String) -> float:
	return ceilf(from.get_theme_font("font").get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, from.get_theme_font_size("font_size")).x)


# 어느 목표가 와도 들어갈 폭. 목표가 바뀔 때마다 바가 흔들리지 않게 가장 긴 글로 잰다.
func _goal_width(with_ready: bool) -> float:
	var widest: float = 0.0
	var catalog: GameCatalog = ContentDB.get_catalog()
	for def: Resource in (catalog.upgrades as Array) + (catalog.islands as Array):
		var values: Dictionary = {"name": tr(def.name_key), "n": NumberText.group(880000), "now": tr("UI_GOAL_NOW")}
		widest = maxf(widest, _text_width(_goal, tr("UI_GOAL_LEFT").format(values)))
		if with_ready:
			widest = maxf(widest, _text_width(_goal, tr("UI_GOAL_READY").format(values)))
	return widest


func _short_button_saving() -> float:
	var saving: float = 0.0
	if _size.visible:
		var key: String = SIZE_KEYS[WindowManager.strip_size]
		saving += _text_width(_size, tr(key)) - _text_width(_size, tr(key + "_SHORT"))
	if _on_top.visible:
		saving += _text_width(_on_top, tr("UI_ON_TOP_ON" if WindowManager.always_on_top else "UI_ON_TOP_OFF")) \
				- _text_width(_on_top, tr("UI_ON_TOP_SHORT"))
	return saving


func _fit_labels() -> void:
	var gap: int = _row.get_theme_constant("separation")
	var remaining: float = _status_width - _starlight.get_combined_minimum_size().x
	if _save_error.visible:
		remaining -= gap + _save_error.get_combined_minimum_size().x
	var rate_width: float = gap + _rate.get_combined_minimum_size().x
	_rate.visible = remaining >= rate_width
	if _rate.visible:
		remaining -= rate_width
	var goal_width: float = gap + 4.0 * _goal.get_theme_font_size("font_size")
	_goal.visible = _rate.visible and not _save_error.visible and not _goal.text.is_empty() and remaining >= goal_width
	_spacer.visible = not _button_row.visible and not _goal.visible and remaining >= gap


func _label(row: Control, label_name: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.name = label_name
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	return label


func _button(row: Control, button_name: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.name = button_name
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	row.add_child(button)
	_buttons.append(button)
	return button


func _refresh_all() -> void:
	_on_balance(GameState.starlight)
	_on_rate(GameState.rate_per_min())
	_lens.text = tr("UI_LENS")
	_upgrade.text = tr("UI_UPGRADE")
	_atlas.text = tr("UI_ATLAS")
	_language.text = tr("UI_LANGUAGE")
	_quit.text = tr("UI_QUIT")
	_save_error.text = tr("UI_SAVE_FAILED")
	_mute.text = tr("UI_MUTE")
	_refresh_voyage()
	_refresh_mute()
	_refresh_window()


func _refresh_mute() -> void:
	_mute.theme_type_variation = &"ToggleOn" if GameState.settings.muted else &""


func _on_balance(total: float) -> void:
	_starlight.text = tr("UI_STARLIGHT").format({"n": NumberText.group(floori(total))})
	_refresh_goal()


func _refresh_goal() -> void:
	var goal: Dictionary = GameState.next_goal()
	var was_empty: bool = _goal.text.is_empty()
	if goal.is_empty():
		if not was_empty:
			_goal.text = ""
			_fit_labels()
		return
	var name_key: String = ContentDB.get_upgrade(goal.id).name_key if goal.kind == "upgrade" \
			else ContentDB.get_island(goal.id).name_key
	var values: Dictionary = {"name": tr(name_key), "n": NumberText.group(goal.remaining), "now": tr("UI_GOAL_NOW")}
	var text: String = tr("UI_GOAL_LEFT" if goal.remaining > 0 else "UI_GOAL_READY").format(values)
	if _goal.text != text:
		_goal.text = text
	if was_empty:
		_fit_labels()


func _on_rate(rate: float) -> void:
	_rate.text = tr("UI_RATE_SHORT" if _short else "UI_RATE").format({"n": NumberText.group(roundi(rate))})


func _refresh_window() -> void:
	var strip: bool = WindowManager.mode == "strip"
	var on: bool = strip and WindowManager.always_on_top
	_on_top.text = tr("UI_ON_TOP_SHORT") if _short else tr("UI_ON_TOP_ON" if on else "UI_ON_TOP_OFF")
	_on_top.visible = strip  # 일반 창은 항상 위가 꺼지므로 숨긴다(저장된 설정은 그대로)
	_on_top.theme_type_variation = &"ToggleOn" if on and strip else &""
	_size.text = tr(SIZE_KEYS[WindowManager.strip_size] + ("_SHORT" if _short else ""))
	_size.visible = strip  # 크기는 띠에만 있다
	_atlas.visible = not strip  # 항해도는 창에만 있다
	_mode.text = tr("UI_MODE_WINDOW" if strip else "UI_MODE_STRIP")


func _switch_language() -> void:
	var locale: String = "en" if TranslationServer.get_locale().begins_with("ko") else "ko"
	TranslationServer.set_locale(locale)
	GameState.update_setting("language", locale)


## Panel buttons reflect actual visibility, including mutual exclusion.
func set_panel_state(lens_open: bool, upgrade_open: bool, atlas_open: bool, voyage_open: bool) -> void:
	_voyage_open = voyage_open
	_refresh_voyage()
	_atlas.theme_type_variation = &"ToggleOn" if atlas_open else &""
	_lens.theme_type_variation = &"ToggleOn" if lens_open else &""
	_upgrade.theme_type_variation = &"ToggleOn" if upgrade_open else &""


func _on_save_failed() -> void:
	_save_error.visible = true
	_fit_labels()


func _on_save_succeeded() -> void:
	_save_error.visible = false
	_fit_labels()
