extends "res://tests/helpers/v2_case.gd"
# F7-5 M1 저장 파일이 그대로 열린다. 견본은 M1 게임이 실제로 저장한 파일이다.
# 새 항목의 처음 값은 그 기능의 파일에서 본다: 단계 wake, 의뢰·등불 quest, 언어 language, 음소거 sound.

const DIR := "user://test/v2_save"


func test_f7_5_m1_save_opens() -> void:
	_open_as("save.json", "ok")


func test_f7_5_m1_backup_opens() -> void:
	_open_as("save.bak", "backup")


func _open_as(filename: String, status: String) -> void:
	if not ready_v2():
		return
	saves.base_dir = DIR
	_clean()
	DirAccess.make_dir_recursive_absolute(DIR)
	var file := FileAccess.open(DIR.path_join(filename), FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string(M1_FILE))
	file.close()
	var loaded: Dictionary = saves.load_snapshot()
	equal(loaded.status, status, "M1 저장 상태")
	game.initialize(loaded.snapshot, 1)
	_check_m1_state()
	var first: Dictionary = game.make_snapshot()
	check(saves.commit(first), "새 방식으로 다시 저장")
	loaded = saves.load_snapshot()
	equal(loaded.status, "ok", "다시 저장한 파일 상태")
	game.initialize(loaded.snapshot, 1)
	_check_m1_state()
	equal(JSON.stringify(game.make_snapshot(), "", true), JSON.stringify(first, "", true), "다시 열어도 같음")
	_clean()


func _check_m1_state() -> void:
	near(game.starlight, 120.0, 0.0001, "별빛")
	var worn: Array[StringName] = [&"split", &"gather", &"amplify"]
	equal(game.equipped, worn, "렌즈 배치")
	for item: Array in [[&"rotation", 2], [&"density", 1], [&"polish", 1]]:
		equal(game.upgrade_level(item[0]), item[1], "업그레이드 " + item[0])
	check(game.is_lit(&"ursa_major"), "큰곰자리 점등")
	check(not game.is_lit(&"bootes") and not game.is_lit(&"virgo"), "새 섬은 어두움")
	for item: Array in [["mode", "window"], ["size", "large"], ["always_on_top", false], ["screen", 0]]:
		equal(game.settings.get(item[0]), item[1], "설정 " + item[0])


func _clean() -> void:
	if DirAccess.dir_exists_absolute(DIR):
		for name: String in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(name))
		DirAccess.remove_absolute(DIR)
