extends "res://tests/helpers/game_case.gd"
# F6 저장과 복구. user://test/ 아래만 쓴다.

var dir := ""


func _begin(folder: String) -> bool:
	if not setup():
		return false
	dir = "user://test/save_" + folder
	_clean()
	saves.base_dir = dir
	return true


func _clean() -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		DirAccess.remove_absolute(dir.path_join(sub))
	DirAccess.remove_absolute(dir)


func _path(file: String) -> String:
	return dir.path_join(file)


func _write(file: String, text: String) -> void:
	var out := FileAccess.open(_path(file), FileAccess.WRITE)
	out.store_string(text)
	out.close()


func _saved_light(file := "save.json") -> float:
	if not FileAccess.file_exists(_path(file)):
		return -1.0
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(_path(file))) != OK:
		return -2.0
	return float(json.data.get("starlight", -3.0))


# 별빛만 다른 저장을 차례로 남긴다. 마지막이 save.json, 그 앞이 save.bak.
func _commit_lights(lights: Array) -> void:
	for light: float in lights:
		start({"starlight": light})
		check(saves.commit(game.make_snapshot()), "별빛 %s 저장" % light)


func test_f6_1_round_trip() -> void:
	if not _begin("round"):
		return
	no_silver()
	start({"starlight": 120.0, "unlocked_lens_ids": ["gather", "amplify", "split"],
			"upgrade_levels": {"rotation": 2, "density": 0, "polish": 1}, "island_states": {"ursa_major": {"lit": true}}})
	game.equip_lens(1, &"amplify")
	for pair: Array in [["always_on_top", false], ["mode", "window"], ["size", "large"], ["screen", 1]]:
		check(game.update_setting(pair[0], pair[1]), "설정 %s" % pair[0])
	run_ms(1700)   # 별빛 1개가 날아가는 중(회전 2단계 간격 1620ms)
	equal(game.packets.size(), 1, "저장 때 날아가던 별빛")
	check(saves.commit(game.make_snapshot()), "저장")
	game.initialize({}, 1)
	near(game.starlight, 0.0, 0.0001, "새 게임으로 지워짐")
	var loaded: Dictionary = saves.load_snapshot()
	equal(loaded.status, "ok", "상태")
	game.initialize(loaded.snapshot, 1)
	near(game.starlight, 120.0, 0.0001, "별빛")
	equal(Array(game.equipped).map(func(id: Variant) -> String: return str(id)),
			["gather", "amplify", ""], "렌즈 배치")
	equal(game.upgrade_level(&"rotation"), 2, "회전 단계")
	check(game.is_lit(&"ursa_major"), "점등")
	equal(game.settings.always_on_top, false, "항상 위")
	equal(game.settings.mode, "window", "창 모드")
	equal(game.settings.size, "large", "크기")
	equal(game.settings.screen, 1, "모니터")
	equal(game.packets.size(), 0, "날아가던 별빛은 버림")
	run_ms(1500)
	near(game.starlight, 120.0, 0.0001, "버린 별빛은 더하지 않음")
	_clean()
	restore()


func test_f6_2_broken_file_uses_backup() -> void:
	if not _begin("backup"):
		return
	for kind: String in ["반만 남음", "별빛 -5", "없는 렌즈"]:
		_clean()
		_commit_lights([110.0, 120.0])
		var bad: Dictionary = game.make_snapshot()
		match kind:
			"반만 남음":
				var text := FileAccess.get_file_as_string(_path("save.json"))
				_write("save.json", text.left(text.length() / 2))
			"별빛 -5":
				bad["starlight"] = -5.0
				_write("save.json", JSON.stringify(bad))
			"없는 렌즈":
				bad["equipped_lens_ids"] = ["no_such_lens", "", ""]
				_write("save.json", JSON.stringify(bad))
		var loaded: Dictionary = saves.load_snapshot()
		equal(loaded.status, "backup", kind)
		near(float(loaded.snapshot.get("starlight", -1.0)), 110.0, 0.0001, kind + " → 백업 별빛")
	_clean()


func test_f6_3_both_broken_keeps_files_and_waits() -> void:
	if not _begin("corrupt"):
		return
	_commit_lights([110.0, 120.0])
	_write("save.json", "")
	_write("save.bak", "")
	var loaded: Dictionary = saves.load_snapshot()
	equal(loaded.status, "corrupt", "상태")
	equal(loaded.snapshot, {}, "이어 할 저장 없음")
	var kept := DirAccess.get_files_at(dir)
	equal(kept.size(), 2, "깨진 파일 2개 보관")
	check(not FileAccess.file_exists(_path("save.json")), "다른 이름으로 옮김")
	start()
	saves.watch()
	saves.tick(30000)
	equal(_saved_light(), -1.0, "답하기 전에는 저장하지 않음")
	saves.confirm_new_game()
	saves.tick(30000)
	equal(_saved_light(), 0.0, "새로 시작 뒤 별빛 0")
	for file in kept:
		check(FileAccess.file_exists(_path(file)), "보관한 파일은 그대로: " + file)
	_clean()


func test_f6_4_saves_on_time_and_events() -> void:
	if not _begin("events"):
		return
	no_silver()
	override(db.get_island(&"ursa_major"), "light_cost", 300.0)
	override(db.get_upgrade(&"rotation"), "base_cost", 10.0)
	start({"starlight": 1000.0, "unlocked_lens_ids": ["gather", "amplify"],
			"upgrade_levels": {"rotation": 0, "density": 0, "polish": 1}})
	equal(saves.load_snapshot().status, "new", "저장이 없으면 새 게임")
	saves.watch()
	saves.watch()   # 두 번 불러도 괜찮음
	saves.tick(29900)
	equal(_saved_light(), -1.0, "30초 전")
	saves.tick(100)
	equal(_saved_light(), 1000.0, "30초")
	# 할 일, 저장 파일에 그 변경이 들어갔는지 보는 검사
	var actions := {
		"렌즈 변경": [func() -> bool: return game.equip_lens(1, &"amplify"),
				func(s: Dictionary) -> bool: return s.equipped_lens_ids[1] == "amplify"],
		"구매": [func() -> bool: return game.buy_upgrade(&"rotation"),
				func(s: Dictionary) -> bool: return int(s.upgrade_levels.rotation) == 1],
		"점등": [func() -> bool: return game.light_island(&"ursa_major"),
				func(s: Dictionary) -> bool: return s.island_states.ursa_major.lit == true],
	}
	for label: String in actions:
		DirAccess.remove_absolute(_path("save.json"))
		check(actions[label][0].call(), label)
		near(_saved_light(), game.starlight, 0.0001, label + " 뒤 바로 저장")
		var loaded: Dictionary = saves.load_snapshot()
		check(loaded.status == "ok" and actions[label][1].call(loaded.snapshot), label + " 내용이 저장됨")
	# 종료 처리 없이 끊긴 것처럼, 파일만으로 다시 시작
	game.initialize({}, 1)
	game.initialize(saves.load_snapshot().snapshot, 1)
	check(game.is_lit(&"ursa_major"), "강제 종료 뒤에도 점등")
	near(game.starlight, 690.0, 0.0001, "강제 종료 뒤 별빛")
	_clean()
	restore()


func test_f6_5_write_failure_keeps_everything() -> void:
	if not _begin("fail"):
		return
	_commit_lights([100.0, 110.0])
	DirAccess.make_dir_absolute(_path("save.tmp"))   # 같은 이름의 폴더가 있어 쓰지 못함
	start({"starlight": 120.0})
	var failed: Array = []
	var listen := func() -> void: failed.append(true)
	saves.save_failed.connect(listen)
	check(not saves.commit(game.make_snapshot()), "실패를 알려 줌")
	saves.save_failed.disconnect(listen)
	equal(failed.size(), 1, "실패 시그널")
	equal(_saved_light("save.json"), 110.0, "저장 파일 그대로")
	equal(_saved_light("save.bak"), 100.0, "백업 그대로")
	near(game.starlight, 120.0, 0.0001, "게임은 계속")
	DirAccess.remove_absolute(_path("save.tmp"))
	check(saves.commit(game.make_snapshot()), "다음 저장은 됨")
	_clean()
