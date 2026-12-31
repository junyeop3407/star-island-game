class_name UpgradeDef
extends Resource

enum EffectKind { ROTATION, DENSITY, POLISH, NET }

@export var id: StringName
@export var name_key: String
@export var description_key: String
@export var effect_kind: EffectKind
@export var base_cost: float
@export var cost_growth: float = 1.6
@export var max_level: int
@export var value_per_level: float
@export var unlocks_by_level: Array[StringName] = []
