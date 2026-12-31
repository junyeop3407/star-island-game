extends Node
## 시험용 실행(개발 PC 전용): 10초 뒤 별똥별, 그 뒤로 30초마다. 집중 항해는 45초면 끝난다.
## godot --path apps/star-island res://tools/try.tscn (일반 창은 뒤에 -- --windowed)
## 저장은 user://try에만 하고 켤 때마다 처음부터 시작한다. 게임 코드에는 이 파일을 아는 곳이 없다.
## 빌드 설정(13번)에서 tools/*를 뺀다. 들어가더라도 출시판에서는 바로 끝난다.

const DIR := "user://try"
const SAVE := {
	"schema_version": 1, "starlight": 5000.0,
	"unlocked_lens_ids": ["gather", "split", "amplify"], "equipped_lens_ids": ["split", "gather", "amplify"],
	"upgrade_levels": {"rotation": 6, "density": 6, "polish": 2},
	"island_states": {"ursa_major": {"lit": true}, "bootes": {"lit": true}},
	"settings": {"mode": "strip", "size": "small", "always_on_top": true, "screen": -1},
}


func _ready() -> void:
	if not OS.has_feature("editor"):
		get_tree().quit()
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))
	FileAccess.open(DIR.path_join("save.json"), FileAccess.WRITE).store_string(JSON.stringify(SAVE))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set("save_dir", DIR)
	add_child(main)
	var rules: GameRules = ContentDB.get_rules()  # 메모리에서만 바꾼다
	rules.meteor_min_ms = 30000
	rules.meteor_max_ms = 30000
	GameState._meteor.schedule(10000, 10000, GameState.TICK_MS)


# 어느 시간을 골라도 45초쯤에 끝나게 남은 시간을 빨리 돌린다. 배도 끝까지 다녀온다.
func _process(delta: float) -> void:
	var voyage: Dictionary = GameState.voyage
	if voyage.status == "sailing":
		voyage.remaining_ms = maxi(GameState.TICK_MS, int(voyage.remaining_ms - voyage.duration_ms * delta / 45.0))
