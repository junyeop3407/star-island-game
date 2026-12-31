extends "res://tests/helpers/v2_case.gd"
# F8 꺼둔 동안의 보상, F25 절전 보상. 자동 수입은 정확히 초당 2.
# 양을 재는 테스트는 세 섬을 모두 밝힌 뒤(한도 없음)로 시작한다. 다음 섬 비용 한도는 아래 F8-7·F25-5.


func _saved(light: float, saved_at: Variant, lit_ids: Array = SPRING) -> Dictionary:
	var data := {"starlight": light, "equipped_lens_ids": NO_LENS, "island_states": lit(lit_ids)}
	if saved_at != null:
		data["saved_at_utc"] = saved_at
	return data


func _ready_offline() -> bool:
	if not ready_v2(["grant_offline"]) or not has_all(saves, ["now_utc"], "SaveService"):
		return false
	two_per_second()
	return true


func test_f8_1_f8_2_amounts() -> void:
	if not _ready_offline():
		return
	for item: Array in [[HOUR, 3600.0], [8 * HOUR, 28800.0], [10 * HOUR, 28800.0], [0, 0.0], [-HOUR, 0.0]]:
		start({"starlight": 100.0, "equipped_lens_ids": NO_LENS, "island_states": lit(SPRING)})
		near(game.rate_per_min(), 120.0, 0.0001, "초당 2")
		near(game.grant_offline(item[0]), item[1], 0.001, "%d초 보상" % item[0])
		near(game.starlight, 100.0 + item[1], 0.001, "%d초 뒤 별빛" % item[0])
	restore()


func test_f8_1_reward_when_opened() -> void:
	if _ready_offline():
		await scene("test_f8_1", func(_fixture) -> void: near(game.starlight, 3700.0, 0.001, "1시간 뒤 켬"),
				_saved(100.0, now - HOUR))


func test_f8_2_eight_hours_at_most() -> void:
	if _ready_offline():
		await scene("test_f8_2", func(_fixture) -> void: near(game.starlight, 28900.0, 0.001, "10시간 뒤 켬"),
				_saved(100.0, now - 10 * HOUR))


func test_f8_1_quick_restart_has_no_reward() -> void:
	if _ready_offline():
		await scene("test_f8_1_quick", _quick_restart, _saved(100.0, now - 29))


func _quick_restart(fixture) -> void:
	near(game.starlight, 100.0, 0.001, "29초는 보상 없음")
	fixture.stop_main()
	fixture.write_file("save.json", JSON.stringify(fixture.snapshot(_saved(100.0, now - 30))))
	if fixture.start_main():
		near(game.starlight, 130.0, 0.001, "30초부터 보상")


func test_f8_3_clock_back_or_no_time() -> void:
	if _ready_offline():
		await scene("test_f8_3", _clock_back, _saved(100.0, now + HOUR))


func _clock_back(fixture) -> void:
	near(game.starlight, 100.0, 0.001, "저장 시각이 1시간 뒤")
	check(not shown(fixture, "ReturnCard"), "안내 없음")
	fixture.stop_main()
	fixture.write_file("save.json", JSON.stringify(fixture.snapshot(_saved(100.0, null))))
	if fixture.start_main():
		near(game.starlight, 100.0, 0.001, "M1 저장처럼 시각이 없음")


func test_f8_4_never_twice() -> void:
	if _ready_offline():
		await scene("test_f8_4", _never_twice, _saved(100.0, now - HOUR))


# reload_main은 종료 처리 없이 끊는 것과 같다.
func _never_twice(fixture) -> void:
	near(game.starlight, 3700.0, 0.001, "처음 켤 때 +3,600")
	if await fixture.reload_main():
		near(game.starlight, 3700.0, 0.001, "바로 다시 켜면 +0")
		check(not shown(fixture, "ReturnCard"), "안내도 다시 안 나옴")


func test_f8_4_save_failure_pays_once_later() -> void:
	if _ready_offline():
		await scene("test_f8_4_fail", _save_failure, _saved(100.0, now))


func _save_failure(fixture) -> void:
	var blocker: String = fixture.save_dir.path_join("save.tmp")   # 같은 이름의 폴더가 있어 쓰지 못함
	fixture.stop_main()
	now += HOUR
	DirAccess.make_dir_absolute(blocker)
	if not fixture.start_main():
		return
	check(not shown(fixture, "ReturnCard"), "저장이 실패하면 안내하지 않음")
	fixture.stop_main()
	DirAccess.remove_absolute(blocker)
	if not fixture.start_main():
		return
	near(game.starlight, 3700.0, 0.001, "다음에 켤 때 받음")
	if await fixture.reload_main():
		near(game.starlight, 3700.0, 0.001, "한 번만 받음")


func test_f8_6_card_once() -> void:
	if _ready_offline():
		await scene("test_f8_6", _card_once, _saved(100.0, now - HOUR))


func _card_once(fixture) -> void:
	check(shown(fixture, "ReturnCard"), "1시간이면 '모인 별빛'이 나옴")
	if fixture.press("ReturnCardButton"):
		check(not shown(fixture, "ReturnCard"), "누르면 닫힘")


func test_f8_6_no_card_for_two_minutes() -> void:
	if _ready_offline():
		await scene("test_f8_6_short", _no_card, _saved(100.0, now - 120))


func _no_card(fixture) -> void:
	near(game.starlight, 220.0, 0.001, "2분 보상은 받음")
	check(not shown(fixture, "ReturnCard"), "2분이면 안 나옴")


func _sleep(test_name: String, action: Callable, lit_ids: Array = SPRING) -> void:
	if _ready_offline():
		await scene(test_name, func(fixture) -> void:
			if has_all(fixture.main, ["wake"], "main"):
				@warning_ignore("redundant_await")
				await action.call(fixture), _saved(50.0, now, lit_ids))


func _wake_after(fixture, seconds: int) -> void:
	now += seconds
	fixture.main.call("wake", seconds * 1000)


func test_f25_1_sleep_reward_is_separate() -> void:
	await _sleep("test_f25_1", func(fixture) -> void:
		fixture.step(2 * HOUR * 1000)
		near(game.starlight, 50.0, 0.001, "수집 계산은 50 그대로")
		_wake_after(fixture, 2 * HOUR)
		near(game.starlight, 7250.0, 0.001, "절전 보상 +7,200"))


func test_f25_1_short_pause_has_no_reward() -> void:
	await _sleep("test_f25_1_short", func(fixture) -> void:
		fixture.main.call("wake", 29999)
		near(game.starlight, 50.0, 0.001, "29.999초는 절전 보상 없음")
		fixture.main.call("wake", 30000)
		near(game.starlight, 80.0, 0.001, "30초부터 절전 보상"))


func test_f25_2_eight_hours_at_most() -> void:
	await _sleep("test_f25_2", func(fixture) -> void:
		_wake_after(fixture, 10 * HOUR)
		near(game.starlight, 28850.0, 0.001, "10시간도 8시간까지"))


func test_f25_3_not_paid_again_after_restart() -> void:
	await _sleep("test_f25_3", func(fixture) -> void:
		_wake_after(fixture, 2 * HOUR)
		if await fixture.reload_main():
			near(game.starlight, 7250.0, 0.001, "깨어나 받고 바로 다시 켜면 +0"))


func test_f25_3_power_lost_while_asleep() -> void:
	await _sleep("test_f25_3_off", func(fixture) -> void:
		now += 2 * HOUR   # 깨어나지 못하고 꺼짐
		if await fixture.reload_main():
			near(game.starlight, 7250.0, 0.001, "켤 때 꺼둔 보상으로 받음")
		if await fixture.reload_main():
			near(game.starlight, 7250.0, 0.001, "한 번만 받음"))


func test_f25_4_card_after_long_sleep() -> void:
	await _sleep("test_f25_4", func(fixture) -> void:
		_wake_after(fixture, 60)
		near(game.starlight, 110.0, 0.001, "1분은 별빛만")
		check(not shown(fixture, "ReturnCard"), "1분이면 안 나옴")
		_wake_after(fixture, 2 * HOUR)
		check(shown(fixture, "ReturnCard"), "2시간이면 '모인 별빛'이 나옴")
		if fixture.press("ReturnCardButton"):
			fixture.step(1000)
			check(not shown(fixture, "ReturnCard"), "닫으면 다시 안 나옴"))


# 다음 섬(목동자리) 비용을 1,000으로 두고 큰곰자리만 밝힌 상태에서 본다.
func _ready_cap() -> bool:
	if not _ready_offline() or not has_all(game, ["offline_capped"], "GameState"):
		restore()
		return false
	override(db.get_island(&"bootes"), "light_cost", 1000.0)
	return true


func test_f8_7_only_up_to_next_island() -> void:
	if not _ready_cap():
		return
	# [밝힌 섬, 별빛, 꺼둔 초, 보상, 한도 때문에 덜 받음]
	for item: Array in [
			[[&"ursa_major"], 100.0, 60, 60.0, false],
			[[&"ursa_major"], 100.0, 900, 900.0, false],
			[[&"ursa_major"], 100.0, HOUR, 900.0, true],
			[[&"ursa_major"], 1000.0, HOUR, 0.0, true],
			[[&"ursa_major"], 1500.0, HOUR, 0.0, true],
			[[], 100.0, HOUR, 775.0, true],
			[SPRING, 1500.0, 8 * HOUR, 28800.0, false]]:
		start({"starlight": item[1], "equipped_lens_ids": NO_LENS, "island_states": lit(item[0])})
		var label := "섬 %d개, 별빛 %.0f, %d초" % [item[0].size(), item[1], item[2]]
		near(game.grant_offline(item[2]), item[3], 0.001, label + " 보상")
		near(game.starlight, item[1] + item[3], 0.001, label + " 뒤 별빛")
		equal(game.offline_capped(), item[4], label + " 덜 받음")
	restore()


# 껐다 켜지 않고 이어서: 한도가 풀리면 "덜 받음"도 풀리고, 섬마다 그 섬의 비용까지만 찬다.
func test_f8_7_limit_follows_the_next_island() -> void:
	if not _ready_cap():
		return
	override(db.get_island(&"virgo"), "light_cost", 5000.0)
	start({"starlight": 100.0, "equipped_lens_ids": NO_LENS, "island_states": lit([&"ursa_major"])})
	near(game.grant_offline(HOUR), 900.0, 0.001, "목동자리 비용까지")
	equal(game.offline_capped(), true, "덜 받음")
	check(game.light_island(&"bootes"), "목동자리 점등")
	near(game.grant_offline(60), 60.0, 0.001, "1분은 모두")
	equal(game.offline_capped(), false, "모두 받음")
	near(game.grant_offline(8 * HOUR), 4940.0, 0.001, "처녀자리 비용까지")
	equal(game.offline_capped(), true, "다시 덜 받음")
	check(game.light_island(&"virgo"), "처녀자리 점등")
	near(game.grant_offline(8 * HOUR), 28800.0, 0.001, "세 섬 뒤에는 8시간 모두")
	equal(game.offline_capped(), false, "한도 없음")
	restore()


func _check_note(fixture, expected: bool, label: String) -> void:
	check(shown(fixture, "ReturnCard"), label + ": '모인 별빛'이 나옴")
	equal(shown(fixture, "ReturnCardNote"), expected, label + ": 한도 안내")
	if expected and shown(fixture, "ReturnCardNote"):
		equal(label_text(fixture, "ReturnCardNote"), phrase("UI_RETURN_CAPPED"), label + ": 안내 글")


func test_f8_7_note_on_card() -> void:
	if _ready_cap():
		await scene("test_f8_7_note", _capped_card, _saved(100.0, now - HOUR, [&"ursa_major"]))


func _capped_card(fixture) -> void:
	near(game.starlight, 1000.0, 0.001, "다음 섬 비용까지만")
	_check_note(fixture, true, "한도에 걸림")
	for item: Array in [[1500.0, [&"ursa_major"], 1500.0, true, "이미 많음"], [100.0, SPRING, 3700.0, false, "세 섬 뒤"]]:
		fixture.stop_main()
		fixture.write_file("save.json", JSON.stringify(fixture.snapshot(_saved(item[0], now - HOUR, item[1]))))
		if fixture.start_main():
			near(game.starlight, item[2], 0.001, item[4] + " 별빛")
			_check_note(fixture, item[3], item[4])


func test_f25_5_sleep_uses_the_same_limit() -> void:
	if not _ready_cap():
		return
	await _sleep("test_f25_5", func(fixture) -> void:
		_wake_after(fixture, 2 * HOUR)
		near(game.starlight, 1000.0, 0.001, "절전 보상도 다음 섬 비용까지만")
		_check_note(fixture, true, "절전")
		if await fixture.reload_main():   # 깨어나 받자마자 저장했으면 꺼둔 보상이 또 나오지 않는다
			near(game.starlight, 1000.0, 0.001, "다시 켜도 그대로")
			check(not shown(fixture, "ReturnCard"), "두 번 안내하지 않음"), [&"ursa_major"])
