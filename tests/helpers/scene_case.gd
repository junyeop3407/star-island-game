extends RefCounted
# 테스트마다 독립된 씬과 저장 폴더를 사용한다.

var tree: SceneTree
var main: Node
var state: Node
var database: Node
var save: Node
var window_manager: Node
var save_dir: String
var quit_count: int = 0
var quit_snapshot: Dictionary = {}

var _case: WeakRef
var _costs: Array[Dictionary] = []
var _locale: String


func _init(test: RefCounted) -> void:
	_case = weakref(test)


func check(condition: bool, message: String) -> bool:
	_case.get_ref().check(condition, message)
	return condition


func snapshot(overrides: Dictionary = {}) -> Dictionary:
	var data: Dictionary = {
		"schema_version": 1,
		"starlight": 0.0,
		"unlocked_lens_ids": ["gather"],
		"equipped_lens_ids": ["gather", "", ""],
		"upgrade_levels": {"rotation": 0, "density": 0, "polish": 0},
		"island_states": {"ursa_major": {"lit": false}},
		"settings": {"mode": "strip", "size": "small", "always_on_top": true, "screen": 0},
	}
	data.merge(overrides, true)
	return data


func run(test_name: String, action: Callable, initial: Dictionary = {},
		costs: Dictionary = {}, corrupt: bool = false) -> void:
	tree = Engine.get_main_loop() as SceneTree
	if not check(tree != null, "씬 트리가 없음"):
		return
	# 실행기의 ready가 끝난 다음 루트에 씬을 넣는다.
	await tree.process_frame
	save_dir = "user://test/" + test_name
	_locale = TranslationServer.get_locale()
	if _prepare(initial, costs, corrupt):
		TranslationServer.set_locale("ko")
		if start_main():
			await tree.process_frame
			@warning_ignore("redundant_await")
			await action.call()
	_cleanup()


func _prepare(initial: Dictionary, costs: Dictionary, corrupt: bool) -> bool:
	state = tree.root.get_node_or_null("GameState")
	database = tree.root.get_node_or_null("ContentDB")
	save = tree.root.get_node_or_null("SaveService")
	window_manager = tree.root.get_node_or_null("WindowManager")
	if not check(state != null and database != null and save != null
			and window_manager != null, "M1 오토로드가 없음"):
		return false
	if not check(ResourceLoader.exists("res://scenes/main.tscn"), "main.tscn이 없음"):
		return false
	# 기존 저장 감시가 있어도 시험 폴더만 사용한다.
	save.set("base_dir", save_dir)
	_remove_directory(save_dir)
	if not check(DirAccess.make_dir_recursive_absolute(save_dir) == OK, "시험 폴더 생성 실패"):
		return false
	if not costs.is_empty():
		if not check(database.call("initialize") == true, "ContentDB 초기화 실패"):
			return false
		for id: String in costs:
			var field: String = "light_cost" if id == "ursa_major" else "base_cost"
			var definition: Resource
			if id == "ursa_major":
				definition = database.call("get_island", &"ursa_major")
			else:
				definition = database.call("get_upgrade", StringName(id))
			if not check(definition != null, "정의 없음: " + id):
				return false
			override_definition(definition, field, costs[id])
	if corrupt:
		return write_file("save.json", "") and write_file("save.bak", "")
	if not initial.is_empty():
		return write_file("save.json", JSON.stringify(snapshot(initial)))
	return true


func start_main() -> bool:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if not check(packed != null, "main.tscn을 불러올 수 없음"):
		return false
	main = packed.instantiate()
	if not check(main != null, "main 씬 생성 실패"):
		return false
	main.set("save_dir", save_dir)
	main.set("rng_seed", 1)
	main.set("run_clock", false)
	main.set("quit_action", Callable(self, "_fake_quit"))
	tree.root.add_child(main)
	return true


func stop_main() -> void:
	if is_instance_valid(main):
		if main.get_parent() != null:
			main.get_parent().remove_child(main)
		main.free()
	main = null


func reload_main() -> bool:
	stop_main()
	if not start_main():
		return false
	await tree.process_frame
	return true


func find(node_name: String) -> Node:
	var node: Node = main.find_child(node_name, true, false)
	check(node != null, "화면 노드 없음: " + node_name)
	return node


func press(node_name: String) -> bool:
	var button: BaseButton = find(node_name) as BaseButton
	if not check(button != null, "버튼이 아님: " + node_name):
		return false
	if not check(button.is_visible_in_tree() and not button.disabled,
			"버튼을 누를 수 없음: " + node_name):
		return false
	if button.toggle_mode:
		button.button_pressed = not button.button_pressed
	button.pressed.emit()
	return true


func text_of(node: Node) -> String:
	if node == null:
		return ""
	var value: String = str(node.get("text"))
	# Godot의 자동 번역을 사용하는 Label/Button도 허용한다.
	if node.can_auto_translate():
		return str(node.tr(value))
	return value


func step(ms: int) -> void:
	main.call("step", ms)


func override_definition(definition: Resource, field: String, value: Variant) -> void:
	_costs.append({"resource": definition, "field": field, "value": definition.get(field)})
	definition.set(field, value)


func write_file(filename: String, value: String) -> bool:
	var file: FileAccess = FileAccess.open(save_dir.path_join(filename), FileAccess.WRITE)
	if not check(file != null, "시험 파일 쓰기 실패: " + filename):
		return false
	file.store_string(value)
	file.close()
	return true


func read_snapshot() -> Dictionary:
	var path: String = save_dir.path_join("save.json")
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _fake_quit() -> void:
	quit_count += 1
	quit_snapshot = read_snapshot()


func _cleanup() -> void:
	stop_main()
	if save != null:
		save.call("stop")
	_costs.reverse()
	for entry: Dictionary in _costs:
		entry.resource.set(entry.field, entry.value)
	_costs.clear()
	TranslationServer.set_locale(_locale)
	_remove_directory(save_dir)


func _remove_directory(path: String) -> void:
	if not path.begins_with("user://test/") or not DirAccess.dir_exists_absolute(path):
		return
	for filename: String in DirAccess.get_files_at(path):
		check(DirAccess.remove_absolute(path.path_join(filename)) == OK, "파일 삭제 실패: " + filename)
	for subdir: String in DirAccess.get_directories_at(path):
		_remove_directory(path.path_join(subdir))
	check(DirAccess.remove_absolute(path) == OK, "시험 폴더 삭제 실패: " + path)
