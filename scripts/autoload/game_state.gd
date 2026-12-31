extends Node

signal balance_changed(total: float)
signal loadout_changed
signal production_rate_changed(rate: float)
signal packet_spawned(id: int)
signal packet_collected(id: int, amount: float, manual: bool)
signal upgrade_changed(id: StringName)
signal island_changed(id: StringName)
signal stage_changed(id: StringName)
signal quest_changed(id: StringName)
signal quest_completed
signal quest_seen(id: StringName)
signal settings_changed
signal meteor_changed
signal voyage_changed

const FocusSession = preload("res://scripts/domain/focus_session.gd")
const Meteor = preload("res://scripts/domain/meteor.gd")
const Quest = preload("res://scripts/domain/quest.gd")
const TICK_MS: int = 100
const GAP_MS: int = 30000

var starlight: float = 0.0
var equipped: Array[StringName] = [&"", &"", &""]
var unlocked: Array[StringName] = []
var packets: Dictionary = {}
var settings: Dictionary = PlayerState.DEFAULT_SETTINGS.duplicate()
var voyage: Dictionary = FocusSession.normalize(null)
var today: Callable = func() -> String: return Time.get_date_string_from_system()
var meteor_ms: int:
	get:
		return _meteor.remaining_ms

var _levels: Dictionary = {}
var _islands: Dictionary = {}
var _quests: Dictionary = {}
var completing_quest: bool = false  # quest_completed를 곧 보냄: 그 저장 하나에 "본 것"도 담는다
var completing_voyage: bool = false  # 마지막 틱에 끝낸 의뢰도 항해와 함께 저장한다
var _rules: GameRules
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _meteor := Meteor.new()
# Keep IDs unique even if an old view survives initialization.
var _next_packet_id: int = 0
var _pending_ms: int = 0
var _spawn_elapsed_ms: float = 0.0
var _interval_ms: float = 0.0
var _rate: float = 0.0
var _offline_capped: bool = false
var _net_multiplier: float = 1.0
var _packet_values: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _packet_parts: Array[Array] = [[], [], [], []]
var _quest_conditions: Dictionary = {}
var _arrivals: Array[int] = []


func initialize(snapshot: Dictionary = {}, seed: int = -1) -> void:
	_rules = ContentDB.get_rules()
	_pending_ms = 0
	_spawn_elapsed_ms = 0.0
	_offline_capped = false
	packets.clear()
	_arrivals.clear()
	if seed == -1:
		_rng.randomize()
	else:
		_rng.seed = seed
	var meteor_was_visible: bool = meteor_ms > 0
	_meteor.reset(seed)
	var state: Dictionary = PlayerState.normalize(snapshot, ContentDB.get_catalog())
	starlight = state.starlight
	equipped = state.equipped_lens_ids
	unlocked = state.unlocked_lens_ids
	_levels = state.upgrade_levels
	_islands = state.island_states
	_quests = state.quests
	settings = state.settings
	var previous_voyage_status: String = voyage.status
	voyage = state.voyage
	refresh_today()
	_update_next_island_stage(false)
	_refresh_production()
	if is_lit(&"ursa_major"):
		_meteor.schedule(_rules.meteor_min_ms, _rules.meteor_max_ms, TICK_MS)
	if meteor_was_visible:
		meteor_changed.emit()
	if voyage.status != previous_voyage_status:
		voyage_changed.emit()


func advance(elapsed_ms: int) -> void:
	if _rules == null or elapsed_ms <= 0 or elapsed_ms >= GAP_MS:
		return
	_pending_ms += elapsed_ms
	while _pending_ms >= TICK_MS:
		_pending_ms -= TICK_MS
		_tick()


func grant_offline(seconds: int) -> float:
	var reward: float = OfflineReward.amount(seconds, rate_per_min() / 60.0)
	var granted: float = reward
	var island: IslandDef = ContentDB.get_island(next_island())
	if island != null:
		granted = minf(reward, maxf(island.light_cost - starlight, 0.0))
	_offline_capped = granted < reward
	if granted > 0.0:
		starlight += granted
		_update_next_island_stage()
		balance_changed.emit(starlight)
	return granted


func offline_capped() -> bool:
	return _offline_capped


## Time that has already elapsed visually but has not reached the next model tick.
func visual_pending_ms() -> int:
	return _pending_ms


func _tick() -> void:
	var sailing: bool = voyage.status == "sailing"
	completing_voyage = sailing and voyage.remaining_ms <= TICK_MS
	for id: int in packets:
		var packet: Dictionary = packets[id]
		packet.remaining_ms -= TICK_MS
		if packet.remaining_ms <= 0:
			_arrivals.append(id)
	for id: int in _arrivals:
		_collect(id, false)
	_arrivals.clear()
	_spawn_elapsed_ms += TICK_MS
	while _spawn_elapsed_ms >= _interval_ms:
		_spawn_elapsed_ms -= _interval_ms
		_spawn_packet()
	var meteor_was_visible: bool = meteor_ms > 0
	var reward: float = _meteor.advance(TICK_MS, _rules.meteor_min_ms, _rules.meteor_max_ms, rate_per_min())
	if voyage.status == "sailing" and meteor_ms > 0:
		_grant_meteor_reward(_meteor.take_reward(1.0))
	elif meteor_was_visible != (meteor_ms > 0):
		_grant_meteor_reward(reward)
		meteor_changed.emit()
	completing_voyage = false
	if sailing and voyage.status == "sailing" and FocusSession.elapse(voyage, TICK_MS):
		FocusSession.finish(voyage, today.call())
		_save_voyage_change()


## 출항 화면에서 날짜를 다시 확인한다. 바뀌면 true.
func refresh_today() -> bool:
	return FocusSession.refresh_today(voyage, today.call())


func start_voyage(minutes: Variant) -> bool:
	if _rules == null or not FocusSession.start(voyage, minutes):
		return false
	refresh_today()
	if meteor_ms > 0:
		_grant_meteor_reward(_meteor.take_reward(1.0))
		meteor_changed.emit()
	_save_voyage_change()
	return true


func cancel_voyage() -> bool:
	if voyage.status != "sailing":
		return false
	FocusSession.reset(voyage)
	_save_voyage_change()
	return true


func claim_box() -> float:
	if voyage.status != "box":
		return 0.0
	var reward: float = voyage.box
	FocusSession.reset(voyage)
	starlight += reward
	_update_next_island_stage()
	balance_changed.emit(starlight)
	_save_voyage_change()
	return reward


func _save_voyage_change() -> void:
	SaveService.checkpoint_voyage()
	voyage_changed.emit()


func catch_meteor() -> float:
	if meteor_ms == 0:
		return 0.0
	var reward: float = _meteor.take_reward(2.0)
	_grant_meteor_reward(reward)
	meteor_changed.emit()
	return reward


func _grant_meteor_reward(reward: float) -> void:
	if reward > 0.0:
		starlight += reward
		_update_next_island_stage()
		balance_changed.emit(starlight)


func _spawn_packet() -> void:
	var color: int = LensDef.LightColor.SILVER
	if _rng.randf() >= _rules.rare_probability:
		var total: float = 0.0
		for weight: float in _rules.regular_color_weights:
			total += weight
		var draw: float = _rng.randf() * total
		color = _rules.regular_color_weights.size() - 1
		for index: int in range(_rules.regular_color_weights.size()):
			draw -= _rules.regular_color_weights[index]
			if draw < 0.0:
				color = index
				break
	_next_packet_id += 1
	packets[_next_packet_id] = {
		"value": _packet_values[color], "color": color, "remaining_ms": _rules.packet_travel_ms,
		"parts": _packet_parts[color], "quest_conditions": _quest_conditions,
	}
	packet_spawned.emit(_next_packet_id)


func collect_packet(id: int) -> bool:
	return _collect(id, true)


func _collect(id: int, manual: bool) -> bool:
	if not packets.has(id):
		return false
	var packet: Dictionary = packets[id]
	var multiplier: float = _rules.manual_multiplier if manual else 1.0
	var amount: float = packet.value * _net_multiplier * multiplier
	packets.erase(id)
	starlight += amount
	if not manual and voyage.status == "sailing":
		voyage.earned += amount
	var changed: Array[StringName] = []
	var completed: bool = false
	for island_id: StringName in _quests:
		var state: Dictionary = _quests[island_id]
		if state.done or not is_lit(island_id):
			continue
		var island: IslandDef = ContentDB.get_island(island_id)
		if not packet.quest_conditions[island.quest_kind] \
				or not Quest.counts_color(island.quest_kind, packet.color):
			continue
		var progress: float = Quest.next_progress(island.quest_kind, state.progress,
				packet.parts, packet.value, multiplier)
		if progress >= island.quest_target:
			state.progress = island.quest_target
			state.done = true
			starlight += island.quest_reward
			completed = true
		elif progress > state.progress:
			state.progress = progress
		else:
			continue
		changed.append(island_id)
	if amount > 0.0 or completed:
		_update_next_island_stage()
	balance_changed.emit(starlight)
	packet_collected.emit(id, amount, manual)
	completing_quest = completed
	for island_id: StringName in changed:
		quest_changed.emit(island_id)
	completing_quest = false
	if completed:
		quest_completed.emit()
	return true


func equip_lens(slot: int, id: StringName) -> bool:
	if slot < 0 or slot >= equipped.size() or (id != &"" and not unlocked.has(id)):
		return false
	if equipped[slot] == id:
		return true
	var previous: int = equipped.find(id) if id != &"" else -1
	if previous >= 0:
		equipped[previous] = equipped[slot]
	equipped[slot] = id
	_refresh_production()
	loadout_changed.emit()
	production_rate_changed.emit(_rate)
	return true


func upgrade_level(id: StringName) -> int:
	return _levels.get(id, 0)


func upgrade_cost(id: StringName) -> float:
	var upgrade: UpgradeDef = ContentDB.get_upgrade(id)
	return Progression.upgrade_cost(upgrade, upgrade_level(id)) if upgrade != null else 0.0


func buy_upgrade(id: StringName) -> bool:
	var upgrade: UpgradeDef = ContentDB.get_upgrade(id)
	var level: int = upgrade_level(id)
	if not Progression.can_buy_upgrade(upgrade, level, starlight):
		return false
	starlight -= Progression.upgrade_cost(upgrade, level)
	_levels[id] = level + 1
	if level < upgrade.unlocks_by_level.size():
		var lens_id: StringName = upgrade.unlocks_by_level[level]
		if not unlocked.has(lens_id):
			unlocked.append(lens_id)
	_refresh_production()
	balance_changed.emit(starlight)
	upgrade_changed.emit(id)
	production_rate_changed.emit(_rate)
	return true


func is_lit(id: StringName) -> bool:
	return _islands.has(id) and _islands[id].lit


func quest(id: StringName) -> Dictionary:
	if not _quests.has(id):
		return {}
	var state: Dictionary = _quests[id]
	var island: IslandDef = ContentDB.get_island(id)
	return {"progress": state.progress, "target": island.quest_target, "done": state.done,
			"active": _quest_conditions[island.quest_kind]}


func quest_mark(id: StringName) -> String:
	if not is_lit(id):
		return ""
	var state: Dictionary = _quests[id]
	var seen: int = state.get("seen", 0)
	if state.done:
		return "done" if seen < 2 else ""
	return "new" if seen == 0 else ""


func see_quest(id: StringName) -> void:
	if not is_lit(id):
		return
	var state: Dictionary = _quests[id]
	var seen: int = 2 if state.done else 1
	if state.get("seen", 0) < seen:
		state["seen"] = seen
		quest_seen.emit(id)


func current_quest() -> StringName:
	var current: StringName = &""
	# PlayerState creates the quest entries in catalog order.
	for id: StringName in _quests:
		if is_lit(id) and not _quests[id].done:
			current = id
	return current


func spica_on() -> bool:
	return _quests.has(&"virgo") and _quests[&"virgo"].done and settings.spica_light


func next_island() -> StringName:
	return Progression.next_island(ContentDB.season_islands(), _islands)


func island_stage(id: StringName) -> int:
	if not _islands.has(id):
		return 0
	return 3 if is_lit(id) else _islands[id].get("stage", 0)


func next_goal() -> Dictionary:
	var catalog: GameCatalog = ContentDB.get_catalog()
	if catalog == null:
		return {}
	return NextGoal.pick(starlight, catalog.upgrades, _levels, ContentDB.get_island(next_island()))


func _update_next_island_stage(emit_signal: bool = true) -> void:
	var id: StringName = next_island()
	if id == &"":
		return
	var island: IslandDef = ContentDB.get_island(id)
	var stage: int = int(minf(floorf(3.0 * starlight / island.light_cost), 2.0))
	if stage > island_stage(id):
		_islands[id]["stage"] = stage
		if emit_signal:
			stage_changed.emit(id)


func can_light(id: StringName) -> bool:
	return _islands.has(id) and id == next_island() \
			and Progression.can_light_island(ContentDB.get_island(id), is_lit(id), starlight)


func light_island(id: StringName) -> bool:
	if not can_light(id):
		return false
	var island: IslandDef = ContentDB.get_island(id)
	starlight -= island.light_cost
	_islands[id].lit = true
	_islands[id].erase("stage")
	if id == &"ursa_major":
		_meteor.schedule(_rules.meteor_min_ms, _rules.meteor_max_ms, TICK_MS)
	for lens_id: StringName in island.unlock_lens_ids:
		if not unlocked.has(lens_id):
			unlocked.append(lens_id)
	_update_next_island_stage()
	stage_changed.emit(id)
	balance_changed.emit(starlight)
	island_changed.emit(id)
	return true


func spawn_interval_ms() -> float:
	return _interval_ms


func rate_per_min() -> float:
	return _rate


func _refresh_production() -> void:
	var lenses: Array[LensDef] = []
	for id: StringName in equipped:
		lenses.append(ContentDB.get_lens(id))
	_interval_ms = ProductionModel.spawn_interval_ms(
			_rules, ContentDB.get_upgrade(&"rotation"), upgrade_level(&"rotation"))
	var base: float = ProductionModel.base_light_value(
			_rules, ContentDB.get_upgrade(&"density"), upgrade_level(&"density"))
	# In-flight packets keep references to the parts and conditions at spawn.
	for color: int in range(_packet_values.size()):
		_packet_parts[color] = ProductionModel.packet_parts(_rules, base, color, lenses)
		_packet_values[color] = ProductionModel.parts_value(_packet_parts[color])
	_quest_conditions = {
		IslandDef.QuestKind.BLUE_SUM: Quest.active(IslandDef.QuestKind.BLUE_SUM, equipped),
		IslandDef.QuestKind.PAIR_SUM: Quest.active(IslandDef.QuestKind.PAIR_SUM, equipped),
		IslandDef.QuestKind.STRONGEST: true,
	}
	_net_multiplier = ProductionModel.net_multiplier(ContentDB.get_upgrade(&"net"), upgrade_level(&"net"))
	_rate = ProductionModel.rate_from_values(_rules, _interval_ms, _packet_values) * _net_multiplier


func update_setting(key: String, value: Variant) -> bool:
	if not PlayerState.valid_setting(key, value):
		return false
	if settings.get(key) != value:
		settings[key] = int(value) if key == "screen" else value
		settings_changed.emit()
	return true


func make_snapshot() -> Dictionary:
	return {
		"schema_version": 1,
		"starlight": starlight,
		"unlocked_lens_ids": unlocked.duplicate(),
		"equipped_lens_ids": equipped.duplicate(),
		"upgrade_levels": _levels.duplicate(),
		"island_states": _islands.duplicate(true),
		"quests": _quests.duplicate(true),
		"voyage": voyage.duplicate(),
		"settings": settings.duplicate(),
	}
