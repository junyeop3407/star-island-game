extends "res://tests/helpers/v2_case.gd"
# F9 집중 항해 (일정이 밀리면 첫 번째로 뺌). 별똥별을 뺐으면 별똥별 부분만 건너뛴다.

const NAMES := ["start_voyage", "cancel_voyage", "claim_box", "voyage", "today", "grant_offline"]
const DAY := "2027-01-05"

var _day := DAY
var _old_today: Variant


func _ready_voyage() -> bool:
	if not ready_v2(NAMES):
		return false
	_old_today = game.get("today")
	game.set("today", func() -> String: return _day)
	return true


func _done() -> void:
	game.set("today", _old_today)
	restore()


func _has_meteor() -> bool:
	return "meteor_min_ms" in db.get_rules()


func _voyage(status: String, minutes: int, remaining_ms: int, earned := 0.0, box := 0.0) -> Dictionary:
	return {"status": status, "duration_ms": minutes * 60000, "remaining_ms": remaining_ms, "earned": earned,
			"box": box, "today": DAY, "today_seconds": 0, "total_seconds": 0}


func test_f9_1_choose_time() -> void:
	if not _ready_voyage():
		return
	for minutes in [0, 1, 20, 60, -15]:
		start()
		check(not game.start_voyage(minutes), "%d분은 거절" % minutes)
		equal(game.voyage.status, "idle", "그대로")
	for minutes in [15, 25, 50]:
		start()
		check(game.start_voyage(minutes), "%d분 출항" % minutes)
		equal(game.voyage.status, "sailing", "항해 중")
		equal(int(game.voyage.remaining_ms), minutes * 60000, "남은 시간")
		game.advance(1000)
		equal(int(game.voyage.remaining_ms), minutes * 60000 - 1000, "1초 줄어듦")
		check(not game.start_voyage(15), "항해 중에는 새 항해 거절")
	_done()


func test_f9_1_time_on_screen() -> void:
	if not _ready_voyage():
		return
	await scene("test_f9_1", func(fixture) -> void:
		if fixture.press("VoyageButton") and fixture.press("VoyageStart25"):
			check(label_text(fixture, "VoyageTimeLabel").contains("25:00"), "25:00부터")
			fixture.step(1000)
			check(label_text(fixture, "VoyageTimeLabel").contains("24:59"), "1초 뒤 24:59"))
	_done()


func test_f9_2_box_is_half_of_automatic() -> void:
	if not _ready_voyage():
		return
	no_silver()
	# 이미 1,000이 모였고 21초 남음. 렌즈가 없어 별빛은 1씩.
	start({"equipped_lens_ids": NO_LENS, "voyage": _voyage("sailing", 25, 21000, 1000.0)})
	var sums := tally(21000, 2)
	check(sums[0] > 0.0 and sums[1] > 0.0, "자동과 클릭이 모두 있음")
	equal(game.voyage.status, "box", "시간이 다 차면 상자")
	near(game.voyage.box, (1000.0 + sums[0]) * 0.5, 0.001, "자동만의 50%")
	_done()


func test_f9_2_other_income_not_counted() -> void:
	if not _ready_voyage():
		return
	var island: Resource = db.get_island(&"ursa_major")
	var rules: Resource = db.get_rules()
	if not has_all(island, ["quest_target", "quest_reward"], "섬 데이터"):
		return _done()
	no_silver()
	override(island, "quest_target", 1.0)
	override(island, "quest_reward", 5000.0)
	if _has_meteor():
		override(rules, "meteor_min_ms", 2000)
		override(rules, "meteor_max_ms", 2000)
	var data := lenses(["split"], [&"ursa_major"])
	data["voyage"] = _voyage("sailing", 25, 21000)
	start(data)
	game.grant_offline(HOUR)
	var sums := tally(21000)
	check(game.quest(&"ursa_major").done, "항해 중 의뢰를 끝냄")
	near(game.voyage.box, sums[0] * 0.5, 0.001, "꺼둔 보상·의뢰 보상·별똥별은 안 셈")
	_done()


func test_f9_3_cancel_needs_two_presses() -> void:
	if not _ready_voyage():
		return
	await scene("test_f9_3", _cancel_twice, {"starlight": 700.0, "voyage": _voyage("sailing", 25, 600000, 300.0)})
	_done()


func _cancel_twice(fixture) -> void:
	if not shown(fixture, "VoyagePanel") and not fixture.press("VoyageButton"):
		return
	if not fixture.press("VoyageCancelButton"):
		return
	equal(game.voyage.status, "sailing", "한 번 누르면 항해 계속")
	if fixture.press("VoyageCancelButton"):
		equal(game.voyage.status, "idle", "두 번 누르면 그만둠")
		near(game.voyage.box, 0.0, 0.001, "상자 없음")
		near(game.starlight, 700.0, 0.001, "별빛 그대로")


func test_f9_4_continues_after_restart_and_sleep() -> void:
	if not _ready_voyage():
		return
	await scene("test_f9_4", _continue, {"voyage": _voyage("sailing", 25, 600000), "saved_at_utc": now - HOUR})
	_done()


func _continue(fixture) -> void:
	equal(game.voyage.status, "sailing", "1시간 뒤 켜도 항해 중")
	equal(int(game.voyage.remaining_ms), 600000, "10:00부터")
	fixture.step(HOUR * 1000)
	if has_all(fixture.main, ["wake"], "main"):
		now += HOUR
		fixture.main.call("wake", HOUR * 1000)
	equal(int(game.voyage.remaining_ms), 600000, "절전 뒤에도 10:00")
	near(game.voyage.earned, 0.0, 0.001, "꺼둔 보상과 절전 보상은 상자에 안 셈")


func test_f9_5_box_once() -> void:
	if not _ready_voyage():
		return
	await scene("test_f9_5", _box_once, {"starlight": 100.0, "voyage": _voyage("box", 25, 0, 1000.0, 500.0)})
	_done()


func _box_once(fixture) -> void:
	if not await fixture.reload_main():
		return
	near(game.voyage.box, 500.0, 0.001, "안 받고 꺼도 남음")
	check(not game.start_voyage(15), "상자가 있으면 새 항해 거절")
	if not shown(fixture, "VoyagePanel") and not fixture.press("VoyageButton"):
		return
	if not fixture.press("VoyageClaimButton"):
		return
	near(game.starlight, 600.0, 0.001, "+500")
	near(game.claim_box(), 0.0, 0.001, "두 번째는 0")
	near(game.starlight, 600.0, 0.001, "한 번만")
	if await fixture.reload_main():
		near(game.starlight, 600.0, 0.001, "다시 켜도 +0")
		near(game.voyage.box, 0.0, 0.001, "상자가 비어 있음")


func test_f9_6_focus_time_today_and_total() -> void:
	if not _ready_voyage():
		return
	start({"voyage": _voyage("sailing", 25, 100)})
	game.advance(100)
	equal(game.voyage.status, "box", "25분 완료")
	game.claim_box()
	check(game.start_voyage(15), "15분 출항")
	run_ms(5000)
	check(game.cancel_voyage(), "15분 취소")
	equal(int(game.voyage.today_seconds), 1500, "오늘 25분")
	equal(int(game.voyage.total_seconds), 1500, "누적 25분")
	_day = "2027-01-06"
	game.initialize(game.make_snapshot(), 1)
	equal(int(game.voyage.today_seconds), 0, "날짜가 바뀌면 오늘은 0")
	equal(int(game.voyage.total_seconds), 1500, "누적은 그대로")
	_done()


# 상자로 받은 별빛은 의뢰에 세지 않는다.
func test_f22_1_box_not_counted() -> void:
	if not _ready_voyage():
		return
	if not has_all(game, ["quest"], "GameState"):
		return _done()
	for id: StringName in SPRING:
		override(db.get_island(id), "quest_target", 1000000.0)
	var data := lenses(["split", "gather"])
	data["voyage"] = _voyage("box", 15, 0, 1000.0, 500.0)
	start(data)
	near(game.claim_box(), 500.0, 0.001, "상자")
	for id: StringName in SPRING:
		near(game.quest(id).progress, 0.0, 0.0001, "상자는 안 셈 " + id)
	_done()


func test_f19_3_hidden_during_voyage() -> void:
	if not _ready_voyage():
		return
	if not _has_meteor():
		return _done()
	no_silver()
	override(db.get_rules(), "meteor_min_ms", 20000)
	override(db.get_rules(), "meteor_max_ms", 20000)
	await scene("test_f19_3", _hidden, lenses(["gather"], [&"ursa_major"]))
	_done()


func _hidden(fixture) -> void:
	var view: Node = fixture.find("MeteorView")
	if not has_all(view, ["region"], "MeteorView") or not game.start_voyage(25):
		return check(false, "출항해야 함")
	var rate: float = game.rate_per_min()
	var got: Array = [0.0]
	var listen := func(_id: int, amount: float, _manual: bool) -> void: got[0] += amount
	game.packet_collected.connect(listen)
	var before: float = game.starlight
	var seen := false
	for i in 310:
		fixture.step(100)
		seen = seen or view.call("region").has_area()
	game.packet_collected.disconnect(listen)
	check(not seen, "항해 중에는 안 보임")
	near(game.starlight - before - got[0], rate, 0.001, "1분치만 들어옴")
