extends "res://tests/helpers/v2_case.gd"
# F7-6 둘째·셋째 섬까지 걸리는 시간. 실제 게임 데이터의 비용을 쓴다. 클릭·의뢰는 없고, 별똥별은 모두 놓친다(1분치만 받음).

const ORDER: Array[StringName] = [&"rotation", &"density", &"polish", &"net"]   # 값이 같을 때 먼저 사는 순서
const LIMIT_MS := 6000000


func test_f7_6_second_and_third_island_times() -> void:
	if not ready_v2():
		return
	if db.get_upgrade(&"net") == null:
		check(false, "수확 그물 데이터가 아직 없음")
		return
	# 별똥별은 실제 간격대로 나오고 누르지 않는다. 의뢰 수입은 뺀다.
	for id: StringName in SPRING:
		if "quest_reward" in db.get_island(id):
			override(db.get_island(id), "quest_reward", 0.0)
	for rng_seed in [1, 2, 3, 4, 5]:
		var times := _play(rng_seed)
		check(times[1] >= 900 and times[1] <= 1500, "시드 %d 둘째 섬 %.0f초 (목표 900~1500)" % [rng_seed, times[1]])
		check(times[2] >= 3600 and times[2] <= 5400, "시드 %d 셋째 섬 %.0f초 (목표 3600~5400)" % [rng_seed, times[2]])
		check(times[3] <= 600, "시드 %d 사거나 밝히지 못한 가장 긴 시간 %.0f초 (600 이하)" % [rng_seed, times[3]])
	restore()


# [첫 섬, 둘째 섬, 셋째 섬까지 걸린 초, 사거나 밝힌 때 사이의 가장 긴 초]
func _play(rng_seed: int) -> Array[float]:
	start({}, rng_seed)
	var times: Array[float] = []
	var last := 0.0
	var wait := 0.0
	for elapsed in range(100, LIMIT_MS + 1, 100):
		game.advance(100)
		var seconds := elapsed / 1000.0
		if game.light_island(SPRING[times.size()]):
			wait = maxf(wait, seconds - last)
			last = seconds
			times.append(seconds)
			if times.size() == 3:
				times.append(wait)
				return times
			_wear_best()
		if _buy_cheapest():
			wait = maxf(wait, seconds - last)
			last = seconds
	while times.size() < 3:
		times.append(LIMIT_MS / 1000.0)
	times.append(maxf(wait, LIMIT_MS / 1000.0 - last))
	return times


func _buy_cheapest() -> bool:
	var bought := false
	while true:
		var best := &""
		for id in ORDER:
			if game.upgrade_level(id) < db.get_upgrade(id).max_level \
					and (best == &"" or game.upgrade_cost(id) < game.upgrade_cost(best)):
				best = id
		if best == &"" or not game.buy_upgrade(best):
			return bought
		bought = true
		_wear_best()
	return bought


# 예상 수확이 가장 큰 배치로 바꾼다.
func _wear_best() -> void:
	var rules: GameRules = db.get_rules()
	var base: float = ProductionModel.base_light_value(rules, db.get_upgrade(&"density"), game.upgrade_level(&"density"))
	var options: Array = game.unlocked.duplicate()
	options.append(&"")
	var best: Array = []
	var best_rate := -1.0
	for a: StringName in options:
		for b: StringName in options:
			for c: StringName in options:
				if (a != &"" and (a == b or a == c)) or (b != &"" and b == c):
					continue
				var defs: Array = [db.get_lens(a), db.get_lens(b), db.get_lens(c)]
				var rate: float = ProductionModel.rate_per_min(rules, 1000.0, base, defs)
				if rate > best_rate + 0.000001:
					best_rate = rate
					best = [a, b, c]
	if best != Array(game.equipped):
		for slot in 3:
			game.equip_lens(slot, &"")
		for slot in 3:
			game.equip_lens(slot, best[slot])
