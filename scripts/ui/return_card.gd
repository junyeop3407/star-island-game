class_name ReturnCard
extends PanelContainer
## "모인 별빛" 한 장. 꺼두었거나 잠든 동안 받은 별빛을 알린다. 누르면 닫힌다. 포커스는 가져오지 않는다.

signal closed

const NumberText = preload("res://scripts/ui/number_text.gd")

var _built: bool = false
var _amount: float = 0.0
var _capped: bool = false
var _title: Label
var _body: Label
var _note: Label
var _button: Button


func _init() -> void:
	name = "ReturnCard"
	visible = false


func _ready() -> void:
	var box: VBoxContainer = VBoxContainer.new()
	add_child(box)
	_title = Label.new()
	_title.theme_type_variation = &"GoldLabel"
	box.add_child(_title)
	_body = Label.new()
	box.add_child(_body)
	_note = Label.new()
	_note.name = "ReturnCardNote"
	box.add_child(_note)
	_button = Button.new()
	_button.name = "ReturnCardButton"
	_button.focus_mode = Control.FOCUS_NONE
	_button.pressed.connect(func() -> void: closed.emit())
	box.add_child(_button)
	_built = true
	_refresh()


func show_reward(amount: float, capped: bool) -> void:
	_amount = amount
	_capped = capped
	_refresh()
	visible = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _built:
		_refresh()


func _refresh() -> void:
	_title.text = tr("UI_RETURN_TITLE")
	_body.text = tr("UI_RETURN_BODY").format({"n": NumberText.group(floori(_amount))})
	_body.visible = _amount >= 1.0
	_note.text = tr("UI_RETURN_CAPPED")
	_note.visible = _capped
	_button.text = tr("UI_RETURN_BUTTON")
