extends PanelContainer
## 섬 칸: 섬 이름과 렌즈 의뢰(조건·진행·보상), 처녀자리는 스피카 등불 버튼. main.show_island만 연다.
## 닫혀 있는 동안에는 아무것도 갱신하지 않는다. 포커스는 가져오지 않는다.

const NumberText = preload("res://scripts/ui/number_text.gd")
const BASE_WIDTH: float = 300.0  # 배율 전. 숫자 자릿수가 늘어도 폭이 그대로

var island_id: StringName = &""

var _links: Links = Links.new()
var _built: bool = false
var _title: Label
var _condition: Label
var _progress: Label
var _reward: Label
var _hint: Label
var _spica: Button


func _init() -> void:
	name = "IslandPanel"
	visible = false


func _ready() -> void:
	var box: VBoxContainer = VBoxContainer.new()
	add_child(box)
	_title = Label.new()
	_title.theme_type_variation = &"GoldLabel"
	box.add_child(_title)
	_condition = _label(box, "QuestConditionLabel")
	_progress = _label(box, "QuestProgressLabel")
	_reward = _label(box, "QuestRewardLabel")
	_hint = _label(box, "QuestHintLabel")
	_hint.theme_type_variation = &"DimLabel"
	_spica = Button.new()
	_spica.name = "SpicaButton"
	_spica.focus_mode = Control.FOCUS_NONE
	_spica.pressed.connect(func() -> void:
		GameState.update_setting("spica_light", not bool(GameState.settings.spica_light)))
	box.add_child(_spica)
	_built = true
	_links.add(GameState.quest_changed, _on_quest_changed)
	_links.add(GameState.loadout_changed, refresh)
	_links.add(GameState.settings_changed, refresh)
	_links.add(GameState.island_changed, _on_quest_changed)


func _exit_tree() -> void:
	_links.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _built:
		refresh()


func set_scale_factor(ui: float) -> void:
	custom_minimum_size = Vector2(roundi(BASE_WIDTH * ui), 0)
	_spica.custom_minimum_size = Vector2(0, roundi(26.0 * ui))


## &""나 모르는 섬이면 닫는다.
func open_island(id: StringName) -> void:
	island_id = id if id != &"" and ContentDB.get_island(id) != null else &""
	visible = island_id != &""
	refresh()


func refresh() -> void:
	if not _built or not visible:
		return
	var island: IslandDef = ContentDB.get_island(island_id)
	var quest: Dictionary = GameState.quest(island_id)
	if quest.is_empty():
		visible = false
		return
	var lit: bool = GameState.is_lit(island_id)
	if lit and GameState.quest_mark(island_id) != "":
		GameState.see_quest(island_id)  # 밝은 섬의 칸이 열려 있으면 본 것(F22-9)
	var done: bool = quest.done
	var strongest: bool = island.quest_kind == IslandDef.QuestKind.STRONGEST
	_put(_title, tr(island.name_key))
	_put(_condition, tr(island.quest_condition_key))
	if done:
		_put(_progress, tr("UI_QUEST_DONE"))
	elif not lit:
		_put(_progress, tr("UI_QUEST_LOCKED"))
	else:
		_put(_progress, progress_text(island, quest))
	_reward.visible = not done
	_put(_reward, tr("UI_QUEST_REWARD_SPICA") if strongest
			else tr("UI_QUEST_REWARD").format({"n": NumberText.group(floori(island.quest_reward))}))
	_hint.visible = lit and not done and not quest.active
	_put(_hint, tr("UI_QUEST_INACTIVE"))
	_spica.visible = strongest and done
	var spica_text: String = tr("UI_SPICA_ON" if GameState.spica_on() else "UI_SPICA_OFF")
	if _spica.text != spica_text:
		_spica.text = spica_text


## 진행 글(렌즈 패널·항해도도 같이 쓴다). 내림: 목표에 닿기 전에 꽉 찬 것처럼 보이지 않게.
static func progress_text(island: IslandDef, quest: Dictionary) -> String:
	var key: String = "UI_QUEST_STRONGEST" if island.quest_kind == IslandDef.QuestKind.STRONGEST \
			else "UI_QUEST_PROGRESS"
	return String(TranslationServer.translate(key)).format({"have": NumberText.group(floori(quest.progress)),
			"need": NumberText.group(ceili(quest.target))})


func _label(box: Control, label_name: String) -> Label:
	var label: Label = Label.new()
	label.name = label_name
	box.add_child(label)
	return label


func _put(label: Label, text: String) -> void:
	if label.text != text:
		label.text = text


func _on_quest_changed(id: StringName) -> void:
	if id == island_id:
		refresh()
