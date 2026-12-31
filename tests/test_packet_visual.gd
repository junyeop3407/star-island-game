extends "res://tests/helpers/test_case.gd"

const SceneCase = preload("res://tests/helpers/scene_case.gd")


func test_packet_moves_between_model_ticks() -> void:
	var fixture = SceneCase.new(self)
	await fixture.run("packet_visual_interpolation", _check_motion.bind(fixture))


func _check_motion(fixture) -> void:
	var layer: PacketLayer = fixture.find("PacketLayer") as PacketLayer
	if not fixture.check(layer != null, "별빛 화면 레이어 있음"):
		return
	fixture.step(2000)
	var packets: Dictionary = fixture.state.packets
	if not fixture.check(packets.size() == 1, "첫 별빛이 이동 중"):
		return
	var id: int = packets.keys()[0]
	var start: Vector2 = layer.packet_position(id)
	var end: Vector2 = layer.geo.lamp_center()
	fixture.step(33)
	near(layer.packet_position(id).distance_to(start), start.distance_to(end) * 33.0 / 800.0)
	equal(packets[id].remaining_ms, 800, "모델 시간은 아직 첫 틱 전")
	fixture.step(66)
	var before_tick: Vector2 = layer.packet_position(id)
	fixture.step(1)
	near(layer.packet_position(id).distance_to(before_tick), start.distance_to(end) / 800.0)
	var before_gap: Vector2 = layer.packet_position(id)
	fixture.step(30000)
	equal(layer.packet_position(id), before_gap, "긴 절전 간격은 화면 이동에도 영향을 주지 않음")
	fixture.step(100)
	layer._drawn_positions[id] = before_gap
	check(layer.packet_position(id).distance_to(before_gap) > maxf(12.0, 6.0 * layer.geo.dot),
			"이전 화면과 현재 모델 위치의 차이가 클릭 반경보다 큼")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = before_gap
	var value: float = packets[id].value
	layer._gui_input(click)
	check(not packets.has(id), "마지막으로 그려진 별빛 위치를 눌러도 수집됨")
	near(fixture.state.starlight, value * 2.0, 0.0001, "수동 수집 보상 유지")
