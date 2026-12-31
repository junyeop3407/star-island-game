class_name PlayerState
extends RefCounted

const FocusSession = preload("res://scripts/domain/focus_session.gd")
const DEFAULT_SETTINGS: Dictionary = {
	"mode": "strip", "size": "small", "always_on_top": true, "screen": -1,
	"spica_light": true, "language": "",
	"muted": false,
}


static func normalize(snapshot: Dictionary, catalog: GameCatalog) -> Dictionary:
	var levels: Dictionary = {}
	var saved_levels: Dictionary = _dictionary(snapshot.get("upgrade_levels"))
	for upgrade: UpgradeDef in catalog.upgrades:
		var level: float = _number(saved_levels.get(str(upgrade.id)))
		levels[upgrade.id] = int(clampf(level, 0.0, upgrade.max_level))

	var islands: Dictionary = {}
	var quests: Dictionary = {}
	var lit_ids: Array = []
	var saved_islands: Dictionary = _dictionary(snapshot.get("island_states"))
	var saved_quests: Dictionary = _dictionary(snapshot.get("quests"))
	for island: IslandDef in catalog.islands:
		var entry: Dictionary = _dictionary(saved_islands.get(str(island.id)))
		var lit: bool = entry.get("lit") == true and entry.get("lit") is bool
		islands[island.id] = {"lit": lit}
		if lit:
			lit_ids.append(island.id)
		else:
			var stage: int = int(clampf(_number(entry.get("stage")), 0.0, 2.0))
			if stage > 0:
				islands[island.id]["stage"] = stage
		var quest_entry: Dictionary = _dictionary(saved_quests.get(str(island.id)))
		var done: bool = lit and quest_entry.get("done") is bool and quest_entry.done
		var progress: float = 0.0
		if lit:
			progress = island.quest_target if done else clampf(
					_number(quest_entry.get("progress")), 0.0, island.quest_target)
		quests[island.id] = {"progress": progress, "done": done}
		var seen: float = _number(quest_entry.get("seen"))
		if lit and (seen == 1.0 or seen == 2.0):
			quests[island.id]["seen"] = int(seen) if done else 1

	var earned: Array[StringName] = []
	for lens: LensDef in catalog.lenses:
		if Progression.is_lens_unlocked(lens, levels, lit_ids):
			earned.append(lens.id)
	var unlocked: Array[StringName] = []
	for id: Variant in _array(snapshot.get("unlocked_lens_ids")):
		if (id is String or id is StringName) and earned.has(StringName(id)) and not unlocked.has(StringName(id)):
			unlocked.append(StringName(id))
	for id: StringName in earned:
		if not unlocked.has(id):
			unlocked.append(id)

	var equipped: Array[StringName] = [&"", &"", &""]
	var saved_equipped: Array = _array(snapshot.get("equipped_lens_ids", catalog.rules.initial_lens_ids))
	for slot: int in range(mini(equipped.size(), saved_equipped.size())):
		var id: Variant = saved_equipped[slot]
		if (id is String or id is StringName) and unlocked.has(StringName(id)) and not equipped.has(StringName(id)):
			equipped[slot] = StringName(id)

	var settings: Dictionary = DEFAULT_SETTINGS.duplicate()
	var saved_settings: Dictionary = _dictionary(snapshot.get("settings"))
	for key: String in settings:
		var value: Variant = saved_settings.get(key)
		if valid_setting(key, value):
			settings[key] = int(value) if key == "screen" else value
	return {
		"schema_version": 1,
		"starlight": maxf(0.0, _number(snapshot.get("starlight"))),
		"unlocked_lens_ids": unlocked,
		"equipped_lens_ids": equipped,
		"upgrade_levels": levels,
		"island_states": islands,
		"quests": quests,
		"voyage": FocusSession.normalize(snapshot.get("voyage")),
		"settings": settings,
	}


static func valid_setting(key: String, value: Variant) -> bool:
	match key:
		"mode":
			return value is String and value in ["strip", "window"]
		"size":
			return value is String and value in ["small", "medium", "large"]
		"language":
			return value is String and value in ["", "ko", "en"]
		"always_on_top", "spica_light", "muted":
			return value is bool
		"screen":
			return (value is int or value is float) and is_finite(float(value)) \
					and value >= -1 and value <= 2147483647 and floorf(value) == value
	return false


static func _dictionary(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


static func _array(value: Variant) -> Array:
	return value if value is Array else []


static func _number(value: Variant) -> float:
	if (value is int or value is float) and is_finite(float(value)):
		return float(value)
	return 0.0
