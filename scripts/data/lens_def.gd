class_name LensDef
extends Resource

enum EffectKind { ADD_VALUE, MULTIPLY_VALUE, SPLIT_COLORS, FILTER_COLOR }
enum UnlockKind { INITIAL, UPGRADE, ISLAND }
enum LightColor { BLUE, GOLD, RED, SILVER }

@export var id: StringName
@export var name_key: String
@export var description_key: String
@export var help_key: String  # 커서를 올리면 보이는 한 줄 설명
@export var effect_kind: EffectKind
@export var value: float
@export var secondary_value: float
@export var target_color: LightColor
@export var split_colors: Array[int] = []
@export var unlock_kind: UnlockKind
@export var unlock_id: StringName
@export var unlock_level: int
