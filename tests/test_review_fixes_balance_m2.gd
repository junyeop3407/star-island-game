extends "res://tests/helpers/v2_case.gd"
# 데모 길이 회귀 테스트(2026-12-27 준엽님 요청, 잠그지 않음). F7-6은 별똥별을 모두 놓칠 때만 본다.
# 여기서는 많이 받는 세 가지 플레이도 셋째 섬 60~90분, 가장 긴 기다림 10분 안인지 실제 게임 코드로 잰다.
# F7-6처럼 날아오는 별빛은 누르지 않는다. 별빛까지 누르는 사람은 더 빠르다(docs/review.md 2번 표).
# 항해를 이어서 하면 별똥별은 늘 항해 중에 와서 저절로 1분치만 들어온다(F19-3). 쉬지 않는 항해(+50%)가 더 커서 이쪽이 가장 빠르다.
# 의뢰를 노리지 않는 두 가지도 배치가 맞으면 의뢰가 저절로 끝나 보상이 들어온다(실제 플레이와 같다).

const ORDER: Array[StringName] = [&"rotation", &"density", &"polish", &"net"]
const LIMIT_MS := 6000000

var _quests := false
var _dressed := &""   # 지금 배치가 맞춘 의뢰의 섬
var _caught := 0   # 누른 별똥별
var _boxes := 0   # 받은 상자


func test_review_length_catch_all_meteors() -> void:
	_measure("별똥별을 모두 누름", false, false)


func test_review_length_with_voyages() -> void:
	_measure("항해 25분을 계속(별똥별은 저절로 1분치)", true, false)


func test_review_length_with_quests() -> void:
	_measure("항해를 계속하며 의뢰까지", true, true)


func _measure(label: String, voyages: bool, quests: bool) -> void:
	if not ready_v2(["catch_meteor", "start_voyage", "claim_box", "current_quest"]):
		return
	for rng_seed in [1, 2, 3, 4, 5]:
		var times := _play(rng_seed, voyages, quests)
		check(times[0] >= 3600 and times[0] <= 5400, "%s, 시드 %d 셋째 섬 %.1f분 (60~90)" % [label, rng_seed, times[0] / 60.0])
		check(_boxes >= 2 if voyages else _caught >= 5, "%s, 시드 %d 정말 그렇게 플레이함: 별똥별 %d, 상자 %d" % [label, rng_seed, _caught, _boxes])
		check(not quests or game.quest(&"bootes").done, "%s, 시드 %d 목동자리 의뢰를 끝냄" % [label, rng_seed])
		check(times[1] <= 600, "%s, 시드 %d 가장 긴 기다림 %.1f분 (10 이하)" % [label, rng_seed, times[1] / 60.0])


# [셋째 섬까지 걸린 초, 사거나 밝힌 때 사이의 가장 긴 초]
func _play(rng_seed: int, voyages: bool, quests: bool) -> Array[float]:
	start({}, rng_seed)
	_quests = quests
	_dressed = &""
	_caught = 0
	_boxes = 0
	var lit_count := 0
	var last := 0.0
	var wait := 0.0
	for elapsed in range(100, LIMIT_MS + 1, 100):
		if voyages:
			if game.claim_box() > 0.0:
				_boxes += 1
			if game.voyage.status == "idle":
				game.start_voyage(25)
		game.advance(100)
		if game.meteor_ms > 0:
			_caught += 1 if game.catch_meteor() > 0.0 else 0
		var seconds := elapsed / 1000.0
		var acted: bool = game.light_island(SPRING[lit_count])
		if acted:
			lit_count += 1
		if acted or (quests and _dressed != game.current_quest()):
			_wear_best()
		if lit_count < 3 and _buy_cheapest():
			acted = true
		if acted:
			wait = maxf(wait, seconds - last)
			last = seconds
		if lit_count == 3:
			return [seconds, wait]
	return [LIMIT_MS / 1000.0, maxf(wait, LIMIT_MS / 1000.0 - last)]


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


# 예상 수확이 가장 큰 배치. 의뢰까지 하는 플레이는 의뢰 조건에 맞는 배치 가운데 가장 빨리 모이는 것을 고른다.
func _wear_best() -> void:
	var rules: GameRules = db.get_rules()
	var base: float = ProductionModel.base_light_value(rules, db.get_upgrade(&"density"), game.upgrade_level(&"density"))
	_dressed = game.current_quest()
	var quest: StringName = _dressed if _quests else &""
	var options: Array = game.unlocked.duplicate()
	options.append(&"")
	var best: Array = []
	var best_rate := -1.0
	for a: StringName in options:
		for b: StringName in options:
			for c: StringName in options:
				var ids: Array = [a, b, c]
				if (a != &"" and (a == b or a == c)) or (b != &"" and b == c) \
						or (quest == &"ursa_major" and not ids.has(&"split")) or (quest == &"bootes" and ids.count(&"") != 1):
					continue
				var defs: Array[LensDef] = [db.get_lens(a), db.get_lens(b), db.get_lens(c)]
				var rate: float = _blue_rate(rules, base, defs) if quest == &"ursa_major" \
						else ProductionModel.rate_per_min(rules, 1000.0, base, defs)
				if rate > best_rate + 0.000001:
					best_rate = rate
					best = ids
	if best != Array(game.equipped):
		for slot in 3:
			game.equip_lens(slot, &"")
		for slot in 3:
			game.equip_lens(slot, best[slot])


# 큰곰자리 의뢰는 청색 별빛만 센다.
func _blue_rate(rules: GameRules, base: float, defs: Array[LensDef]) -> float:
	var total := 0.0
	for color in 3:
		for part: Dictionary in ProductionModel.packet_parts(rules, base, color, defs):
			if part.color == LensDef.LightColor.BLUE:
				total += float(part.value) * rules.regular_color_weights[color]
	return total
