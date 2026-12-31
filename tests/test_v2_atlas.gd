extends "res://tests/helpers/v2_case.gd"
# F10 별자리 항해도

const WINDOW := {"mode": "window", "size": "small", "always_on_top": true, "screen": 0}


func test_f10_1_states() -> void:
	if ready_v2():
		await scene("test_f10_1", _states, {"island_states": lit([&"ursa_major"]), "settings": WINDOW})


func _states(fixture) -> void:
	if not fixture.press("AtlasButton"):
		return
	check(shown(fixture, "AtlasPanel"), "항해도가 열림")
	for item: Array in [[&"ursa_major", "UI_ATLAS_DONE"], [&"bootes", "UI_ATLAS_RESTORING"], [&"virgo", "UI_ATLAS_LOCKED"]]:
		equal(label_text(fixture, "AtlasStatus_" + item[0]), phrase(item[1]), "상태 " + item[0])
	for season: String in ["spring", "summer", "autumn", "winter"]:
		check(shown(fixture, "AtlasSeason_" + season), "계절 이름이 보임 " + season)
	for season: String in ["summer", "autumn", "winter"]:
		var node: Node = fixture.find("AtlasSeason_" + season)
		if node == null:
			continue
		var buttons: Array = node.find_children("*", "BaseButton", true, false)
		if node is BaseButton:
			buttons.append(node)
		for button: BaseButton in buttons:
			check(button.disabled, "고를 수 없음 " + season)


func test_f10_2_story_only_for_lit_islands() -> void:
	if not ready_v2():
		return
	for id: StringName in SPRING:
		if not has_all(db.get_island(id), ["story_key"], "섬 데이터"):
			return
	# 이야기 글은 준엽님이 나중에 쓰므로 있는 문구를 빌려 쓴다.
	override(db.get_island(&"ursa_major"), "story_key", "UI_SEASON_SPRING_NAME")
	override(db.get_island(&"bootes"), "story_key", "UI_SEASON_SPRING_NAME")
	await scene("test_f10_2", _story, {"island_states": lit([&"ursa_major"]), "settings": WINDOW})


func _story(fixture) -> void:
	if not fixture.press("AtlasButton") or not fixture.press("AtlasEntry_ursa_major"):
		return
	check(shown(fixture, "AtlasStoryLabel"), "밝힌 섬의 이야기 칸")
	equal(label_text(fixture, "AtlasStoryLabel"), phrase("UI_SEASON_SPRING_NAME"), "밝힌 섬의 이야기")
	if fixture.press("AtlasEntry_bootes"):
		equal(label_text(fixture, "AtlasStoryLabel"), phrase("UI_ATLAS_LOCKED"), "어두운 섬은 잠김")
	db.get_island(&"ursa_major").set("story_key", "")
	if fixture.press("AtlasEntry_ursa_major"):
		check(not shown(fixture, "AtlasStoryLabel"), "이야기 글이 없으면 칸을 숨김")
