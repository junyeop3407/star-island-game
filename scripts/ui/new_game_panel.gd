class_name NewGamePanel
extends PanelContainer
## 저장 파일 둘이 다 깨졌거나(새로 시작) 다른 프로그램이 잡고 있을 때(종료)만 뜨는 안내. 답하기 전에는 저장하지 않는다.

signal confirmed

var locked: bool = false:  # 깨진 것이 아니라 잠김: 새로 시작하지 않고 끄게 한다
	set(value):
		locked = value
		if _built:
			_refresh()

var _built: bool = false
var _title: Label
var _body: Label
var _button: Button


func _init() -> void:
	name = "NewGamePanel"
	visible = false


func _ready() -> void:
	var box: VBoxContainer = VBoxContainer.new()
	add_child(box)
	_title = Label.new()
	_title.theme_type_variation = &"GoldLabel"
	box.add_child(_title)
	_body = Label.new()
	box.add_child(_body)
	_button = Button.new()
	_button.name = "NewGameButton"
	_button.focus_mode = Control.FOCUS_NONE
	_button.pressed.connect(func() -> void: confirmed.emit())
	box.add_child(_button)
	_built = true
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _built:
		_refresh()


func _refresh() -> void:
	_title.text = tr("UI_NEWGAME_TITLE")
	_body.text = tr("UI_LOCKED_BODY" if locked else "UI_NEWGAME_BODY")
	_button.text = tr("UI_QUIT" if locked else "UI_NEWGAME_BUTTON")
