extends "res://tests/helpers/v2_case.gd"
# F20 다음 목표 1개


func _ready_goal(island_cost: float) -> bool:
	if not ready_v2(["next_goal"]):
		return false
	override(db.get_upgrade(&"rotation"), "base_cost", 134.0)
	override(db.get_upgrade(&"density"), "base_cost", 5000.0)
	override(db.get_upgrade(&"polish"), "base_cost", 5000.0)
	override(db.get_island(&"ursa_major"), "light_cost", island_cost)
	return true


func _check_goal(light: float, id: String, remaining: int) -> void:
	start({"starlight": light})
	var goal: Dictionary = game.next_goal()
	equal(str(goal.get("id", "")), id, "별빛 %s의 목표" % light)
	equal(int(goal.get("remaining", -1)), remaining, "별빛 %s의 남은 양" % light)


func test_f20_1_nearest_goal() -> void:
	if not _ready_goal(875.0):
		return
	_check_goal(100.0, "rotation", 34)
	_check_goal(100.5, "rotation", 34)   # 33.5는 올려서 34
	_check_goal(134.0, "rotation", 0)
	restore()


func test_f20_1_island_first_when_equal() -> void:
	if not _ready_goal(134.0):
		return
	_check_goal(100.0, "ursa_major", 34)
	restore()


func test_f20_1_f20_2_on_screen() -> void:
	if _ready_goal(875.0):
		await scene("test_f20_1", _on_screen, {"starlight": 100.0})


func _on_screen(fixture) -> void:
	var goal_name: String = phrase(db.get_upgrade(&"rotation").name_key)
	var text: String = label_text(fixture, "GoalLabel")
	check(text.contains("34") and text.contains(goal_name), "회전 속도까지 34: '%s'" % text)
	fixture.stop_main()
	fixture.write_file("save.json", JSON.stringify(fixture.snapshot({"starlight": 140.0})))
	if fixture.start_main():
		text = label_text(fixture, "GoalLabel")
		check(text.contains(phrase("UI_GOAL_NOW")) and text.contains(goal_name), "지금 할 수 있음: '%s'" % text)


func test_f20_3_nothing_left() -> void:
	if ready_v2(["next_goal"]):
		await scene("test_f20_3", _nothing_left, {"starlight": 10.0, "island_states": lit(SPRING),
				"upgrade_levels": {"rotation": 20, "density": 20, "polish": 2, "net": 5}})


func _nothing_left(fixture) -> void:
	check(game.next_goal().is_empty(), "목표 없음")
	var label: Node = fixture.find("GoalLabel")
	if label != null:
		check(not label.is_visible_in_tree() or fixture.text_of(label) == "", "자리를 비움")
