extends Node
## 플레이테스트용 실행(개발 PC 전용): 처음부터 시작하되 준엽님의 실제 저장(user://full)은 건드리지 않는다.
## godot --path apps/star-island res://tools/playtest.tscn (일반 창은 뒤에 -- --windowed)
## 저장 폴더만 다르고 시간·비용은 게임과 똑같다. 껐다 켜면 이어진다. 다시 처음부터: user://playtest 폴더 이름을 바꾼다.
## 빌드 설정(13번)에서 tools/*를 뺀다. 들어가더라도 출시판에서는 바로 끝난다.


func _ready() -> void:
	if not OS.has_feature("editor"):
		get_tree().quit()
		return
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set("save_dir", "user://playtest")
	add_child(main)
