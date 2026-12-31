class_name LensDropArea
extends PanelContainer
## 보유 렌즈 목록 바탕. 칸에서 끌어다 놓으면 렌즈가 빠진다.

var on_drop: Callable  # (target_slot: int, data: Dictionary) -> void


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return LensDragButton.valid_drag_data(data) and int(data.from_slot) >= 0


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if on_drop.is_valid() and _can_drop_data(at_position,data):
		on_drop.call(-1,data)
