extends PanelContainer
## 집중 항해 칸(F9). 쉬는 중 = 시간 고르기, 항해 중 = 남은 시간과 그만두기, 상자 = 받기. 포커스는 가져오지 않는다.

const NumberText = preload("res://scripts/ui/number_text.gd")
const MINUTES: Array[int] = [15, 25, 50]
const CONFIRM_MS: int = 5000  # 두 번째 누름을 기다리는 시간

var _links: Links = Links.new()
var _built: bool = false
var _confirm_ms: int = 0
var _status: String = ""
var _title: Label
var _idle: VBoxContainer
var _desc: Label
var _starts: Array[Button] = []
var _today: Label
var _sailing: VBoxContainer
var _time: Label
var _cancel: Button
var _hint: Label
var _box: VBoxContainer
var _reward: Label
var _claim: Button


func _init() -> void:
	name = "VoyagePanel"
	visible = false


## 남은 시간 "24:59".
static func clock(ms: int) -> String:
	return "%d:%02d" % [ms / 60000, ms / 1000 % 60]


func _ready() -> void:
	var root := VBoxContainer.new()
	add_child(root)
	_title = _label(root, "VoyageTitleLabel", &"GoldLabel")
	_idle = _group(root)
	_desc = _label(_idle, "VoyageDescLabel", &"")
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_idle.add_child(row)
	for minutes: int in MINUTES:
		var start: Button = _button(row, "VoyageStart%d" % minutes, GameState.start_voyage.bind(minutes))
		start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_starts.append(start)
	_today = _label(_idle, "VoyageTodayLabel", &"DimLabel")
	_sailing = _group(root)
	_time = _label(_sailing, "VoyageTimeLabel", &"TimeLabel")
	_cancel = _button(_sailing, "VoyageCancelButton", _on_cancel)
	_hint = _label(_sailing, "VoyageCancelHint", &"DimLabel")
	_box = _group(root)
	_reward = _label(_box, "VoyageBoxLabel", &"")
	_claim = _button(_box, "VoyageClaimButton", GameState.claim_box)
	_built = true
	_links.add(GameState.voyage_changed, _on_voyage_changed)
	visibility_changed.connect(_on_visibility_changed)
	refresh()


func _exit_tree() -> void:
	_links.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _built:
		refresh()


func set_scale_factor(ui: float) -> void:
	for button: Button in _starts + ([_cancel, _claim] as Array[Button]):
		button.custom_minimum_size = Vector2(roundi(90.0 * ui), roundi(30.0 * ui))


func tick(elapsed_ms: int) -> void:
	if not visible:
		return
	if _confirm_ms > 0:
		_confirm_ms -= elapsed_ms
		if _confirm_ms <= 0:
			refresh()
	if _status == "idle" and GameState.refresh_today():  # 열어 둔 채 자정이 지남
		refresh()
	if _status == "sailing":
		var text: String = clock(int(GameState.voyage.remaining_ms))
		if _time.text != text:
			_time.text = text


## 절전에서 깨어나면 "그만둘까요?"를 처음으로 되돌린다.
func forget_cancel() -> void:
	_confirm_ms = 0
	refresh()


func refresh() -> void:
	var voyage: Dictionary = GameState.voyage
	if _status != voyage.status:
		_status = voyage.status
		_confirm_ms = 0
		remove_meta("fit_key")  # 내용이 바뀌면 main이 폭을 다시 맞춘다
	_title.text = tr("UI_VOYAGE_TITLE")
	_idle.visible = _status == "idle"
	_sailing.visible = _status == "sailing"
	_box.visible = _status == "box"
	_desc.text = tr("UI_VOYAGE_DESC")
	for i: int in range(MINUTES.size()):
		_starts[i].text = tr("UI_VOYAGE_MINUTES").format({"n": MINUTES[i]})
	_today.text = tr("UI_VOYAGE_TODAY").format(
			{"today": _duration(voyage.today_seconds), "total": _duration(voyage.total_seconds)})
	_time.text = clock(int(voyage.remaining_ms))
	var asking: bool = _confirm_ms > 0
	_cancel.text = tr("UI_VOYAGE_CONFIRM" if asking else "UI_VOYAGE_CANCEL")
	_hint.text = tr("UI_VOYAGE_CONFIRM_HINT")
	_hint.visible = asking
	_reward.text = tr("UI_VOYAGE_BOX_BODY").format({"n": NumberText.group(floori(voyage.box))})
	_claim.text = tr("UI_VOYAGE_CLAIM")


func _duration(seconds: float) -> String:
	var minutes: int = int(seconds) / 60
	if minutes < 60:
		return tr("UI_VOYAGE_MINUTES").format({"n": minutes})
	return tr("UI_VOYAGE_HOURS").format({"h": NumberText.group(minutes / 60), "m": minutes % 60})


func _on_cancel() -> void:
	if _confirm_ms > 0:
		GameState.cancel_voyage()
		return
	_confirm_ms = CONFIRM_MS
	refresh()


func _on_voyage_changed() -> void:
	refresh()


func _on_visibility_changed() -> void:
	_confirm_ms = 0
	if visible:
		GameState.refresh_today()
		refresh()


func _group(parent: Control) -> VBoxContainer:
	var group := VBoxContainer.new()
	parent.add_child(group)
	return group


func _label(parent: Control, label_name: String, variation: StringName) -> Label:
	var label := Label.new()
	label.name = label_name
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _button(parent: Control, button_name: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = button_name
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void: action.call())
	parent.add_child(button)
	return button
