class_name GameRules
extends Resource

@export var base_spawn_interval_ms: int = 2000
@export var packet_travel_ms: int = 800
@export var min_spawn_interval_ms: int = 100
@export var base_light_value: float = 1.0
@export var regular_color_weights: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0])
@export var rare_probability: float = 0.01
@export var rare_multiplier: float = 10.0
@export var manual_multiplier: float = 2.0
@export var meteor_min_ms: int = 180000
@export var meteor_max_ms: int = 300000
@export var initial_lens_ids: Array[StringName] = []
