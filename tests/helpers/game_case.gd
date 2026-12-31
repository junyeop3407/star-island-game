extends "res://tests/helpers/test_case.gd"
# 게임 상태·저장 테스트 공용. 오토로드를 이름으로 얻어, 아직 없으면 깔끔히 실패한다.

var db: Node
var game: Node
var saves: Node
var _originals: Array = []   # [정의, 필드, 원래 값]


func setup() -> bool:
	var root := (Engine.get_main_loop() as SceneTree).root
	db = root.get_node_or_null("ContentDB")
	game = root.get_node_or_null("GameState")
	saves = root.get_node_or_null("SaveService")
	if db == null or game == null or saves == null:
		check(false, "ContentDB·GameState·SaveService 오토로드가 있어야 함")
		return false
	saves.stop()   # 앞 테스트의 자동 저장이 끼어들지 않게
	saves.base_dir = "user://test/unit"   # 실제 저장(user://full)을 건드리지 않게
	check(db.initialize(), "게임 데이터를 읽음")
	return true


# 시험용 값으로 바꾸고 기억해 둔다. 테스트 끝에 restore()로 되돌린다.
func override(definition: Object, field: String, value: Variant) -> void:
	_originals.append([definition, field, definition.get(field)])
	definition.set(field, value)


func restore() -> void:
	_originals.reverse()
	for item: Array in _originals:
		item[0].set(item[1], item[2])
	_originals.clear()


func no_silver() -> void:
	override(db.get_rules(), "rare_probability", 0.0)


# 새 게임에서 몇 가지만 바꾼 상태로 시작한다.
func start(changes: Dictionary = {}, rng_seed := 1) -> void:
	game.initialize({}, rng_seed)
	if changes.is_empty():
		return
	var snapshot: Dictionary = game.make_snapshot()
	snapshot.merge(changes, true)
	game.initialize(snapshot, rng_seed)


func run_ms(total: int, step := 100) -> void:
	for i in total / step:
		game.advance(step)
