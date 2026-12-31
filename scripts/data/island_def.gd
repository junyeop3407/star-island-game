class_name IslandDef
extends Resource

enum QuestKind { BLUE_SUM, PAIR_SUM, STRONGEST }

@export var id: StringName
@export var season_id: StringName
@export var name_key: String
@export var story_key: String = ""
@export var light_cost: float
@export var quest_kind: QuestKind
@export var quest_target: float
@export var quest_reward: float
@export var quest_condition_key: String
@export var unlock_lens_ids: Array[StringName] = []
@export var star_points: PackedVector2Array
@export var chart_points: PackedVector2Array
@export var star_edges: Array[Vector2i] = []
@export var star_finale_edges: Array[Vector2i] = []  # 마지막에 윤곽을 닫는 연출용 선
