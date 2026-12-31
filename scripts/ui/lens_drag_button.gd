class_name LensDragButton
extends Button
## 렌즈 칸(slot 0~2) 또는 보유 렌즈 목록의 한 개(slot -1). 끌어서 옮길 수 있고, 누르기만으로도 쓸 수 있다.

var lens_id: StringName = &""
var slot: int = -1
var on_drop: Callable  # (target_slot: int, data: Dictionary) -> void, 목록은 -1


func _get_drag_data(_at_position: Vector2) -> Variant:
	var lens: LensDef = ContentDB.get_lens(lens_id)
	if lens == null:
		return null
	var preview: Label = Label.new()
	preview.text = tr(lens.name_key)
	set_drag_preview(preview)
	return {"lens": lens_id, "from_slot": slot}


## Shared validation prevents malformed or stale drag data from changing another slot.
static func valid_drag_data(data: Variant) -> bool:
	if not data is Dictionary or not data.has("lens") or not data.has("from_slot"):
		return false
	var source: Variant = data.from_slot
	var lens: Variant = data.lens
	if not source is int or source < -1 or source >= GameState.equipped.size():
		return false
	if not (lens is String or lens is StringName) or not GameState.unlocked.has(StringName(lens)):
		return false
	return source == -1 or GameState.equipped[source] == StringName(lens)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return valid_drag_data(data) and (slot >= 0 or int(data.from_slot) >= 0)


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if on_drop.is_valid() and _can_drop_data(at_position,data):
		on_drop.call(slot,data)
