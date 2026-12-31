class_name Progression
extends RefCounted


static func upgrade_cost(upgrade: UpgradeDef, level: int) -> float:
	return upgrade.base_cost * pow(upgrade.cost_growth, level)


static func can_buy_upgrade(upgrade: UpgradeDef, level: int, starlight: float) -> bool:
	return upgrade != null and level >= 0 and level < upgrade.max_level \
			and starlight >= upgrade_cost(upgrade, level)


static func can_light_island(island: IslandDef, lit: bool, starlight: float) -> bool:
	return island != null and not lit and starlight >= island.light_cost


static func next_island(island_ids: Array[StringName], island_states: Dictionary) -> StringName:
	for id: StringName in island_ids:
		if not island_states.has(id) or not island_states[id].lit:
			return id
	return &""


static func is_lens_unlocked(lens: LensDef, upgrade_levels: Dictionary, lit_island_ids: Array) -> bool:
	if lens == null:
		return false
	match lens.unlock_kind:
		LensDef.UnlockKind.INITIAL:
			return true
		LensDef.UnlockKind.UPGRADE:
			return int(upgrade_levels.get(lens.unlock_id, 0)) >= lens.unlock_level
		LensDef.UnlockKind.ISLAND:
			return lit_island_ids.has(lens.unlock_id)
	return false
