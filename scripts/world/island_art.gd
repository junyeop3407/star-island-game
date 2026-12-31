class_name IslandArt
extends RefCounted
## 섬 그림 네 가지를 부르는 한 곳. 큰곰자리는 world_art.gd, 나머지는 spring_island_art.gd.
## 그림·창문·등불은 섬마다 한 번만 만들어 기억한다.

const WorldArt = preload("res://scripts/world/world_art.gd")
const SpringArt = preload("res://scripts/world/spring_island_art.gd")

static var _sprites: Dictionary = {}
static var _windows: Dictionary = {}
static var _beacons: Dictionary = {}


static func sprites(id: StringName) -> Array[ImageTexture]:
	if not _sprites.has(id):
		_sprites[id] = WorldArt.sprites(id) if id == &"ursa_major" else SpringArt.sprites(id)
	return _sprites[id]


## 창문 불빛 (x, y, 크기), 444×120 그림 기준. 앞에서부터 켜지는 순서.
static func windows(id: StringName) -> Array[Vector3]:
	if not _windows.has(id):
		_windows[id] = WorldArt.windows(id) if id == &"ursa_major" else SpringArt.windows(id)
	return _windows[id]


static func beacon(id: StringName) -> Vector2:
	if not _beacons.has(id):
		_beacons[id] = WorldArt.beacon(id) if id == &"ursa_major" else SpringArt.beacon(id)
	return _beacons[id]


static func regions(id: StringName, rect: Rect2, sea_top: float) -> Array[Rect2]:
	if id == &"ursa_major":
		return WorldArt.regions(id, rect, sea_top)
	return SpringArt.regions(id, rect, sea_top)
