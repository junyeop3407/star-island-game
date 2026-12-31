extends "res://tests/helpers/v2_case.gd"
# F23 소리와 음소거. 테스트 환경에는 소리 장치가 없다.


func test_f23_1_sounds_and_mute() -> void:
	if not ready_v2():
		return
	var before: bool = AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, false)
	await scene("test_f23_1", _mute, {"starlight": 99999.0})
	AudioServer.set_bus_mute(0, before)


func _mute(fixture) -> void:
	var players: Dictionary = {}
	for item: String in ["WaveSound", "LensSound", "LightSound"]:
		players[item] = fixture.find(item) as AudioStreamPlayer
		if players[item] == null or not fixture.check(players[item].stream != null, item + "에 소리 파일이 있음"):
			return
	check(not AudioServer.is_bus_mute(0) and game.settings.get("muted") == false, "처음에는 켜져 있음")
	check(players.WaveSound.playing, "파도 소리")
	check(not players.LensSound.playing and not players.LightSound.playing, "아직 다른 소리는 없음")
	# 실제 효과음이 아주 짧아도 재생을 확인할 수 있게 긴 빈 소리로 바꾼다.
	var silence := AudioStreamWAV.new()
	var bytes := PackedByteArray()
	bytes.resize(441000)
	silence.data = bytes
	players.LensSound.stream = silence
	players.LightSound.stream = silence
	set_lenses([])
	check(players.LensSound.playing, "렌즈 교체 소리")
	check(game.light_island(&"ursa_major") and players.LightSound.playing, "점등 소리")
	if not fixture.press("MuteButton"):
		return
	check(AudioServer.is_bus_mute(0) and game.settings.get("muted") == true, "음소거")
	AudioServer.set_bus_mute(0, false)
	if not await fixture.reload_main():
		return
	check(AudioServer.is_bus_mute(0), "다시 켜도 음소거")
	if fixture.press("MuteButton"):
		check(not AudioServer.is_bus_mute(0), "다시 누르면 켜짐")
	var light: float = game.starlight
	for i in 60:
		fixture.step(100)
	check(game.starlight > light, "소리 장치가 없어도 게임이 계속됨")


func test_f7_5_m1_save_not_muted() -> void:
	if ready_v2():
		start_m1()
		equal(game.settings.get("muted"), false, "M1 저장을 열면 소리가 켜져 있음")


func test_f23_2_only_approved_sound_files() -> void:
	var files := find_files("res://", ["wav", "ogg", "mp3"])
	check(files.size() >= 3, "소리 파일이 아직 %d개" % files.size())
	for path: String in files:
		check(approved(path), "legal.md 에셋 표에 승인 날짜가 없음: " + path)
