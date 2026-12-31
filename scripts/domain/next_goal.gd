class_name NextGoal
extends RefCounted


static func pick(starlight: float, upgrades: Array[UpgradeDef], levels: Dictionary,
		next_island: IslandDef) -> Dictionary:
	var id: StringName = &""
	var kind: String = "island"
	var remaining: float = INF
	if next_island != null:
		id = next_island.id
		remaining = maxf(next_island.light_cost - starlight, 0.0)
	for upgrade: UpgradeDef in upgrades:
		var level: int = levels.get(upgrade.id, 0)
		if level >= upgrade.max_level:
			continue
		var needed: float = maxf(Progression.upgrade_cost(upgrade, level) - starlight, 0.0)
		if needed < remaining:
			id = upgrade.id
			kind = "upgrade"
			remaining = needed
	if id == &"":
		return {}
	return {"kind": kind, "id": id, "remaining": ceili(remaining)}
