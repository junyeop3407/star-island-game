class_name IslandView
extends Control
## 섬. 꼭대기만 바다 위로 솟고 아랫부분은 물속에 있어 광선 끝이 섬에 닿는다. 별자리 하늘보다 앞에 그린다.

const Light = preload("res://scripts/world/world_light.gd")
var _sprites: Array[ImageTexture]
var _halo: ImageTexture

var geo: SceneGeometry
var island_id: StringName = &""

var _links: Links = Links.new()


func _init() -> void:
	name = "IslandView"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_sprites = IslandArt.sprites(island_id)
	_halo = Light.halo()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_links.add(GameState.island_changed, _on_island_changed)
	_links.add(GameState.stage_changed, _on_stage_changed)


func _exit_tree() -> void:
	_links.clear()


func _on_island_changed(_id: StringName) -> void:
	queue_redraw()


func _on_stage_changed(id: StringName) -> void:
	if id == island_id:
		queue_redraw()


## 그 단계에서 켜는 창문 수: 1/3, 2/3, 전부(올림이라 1단계에도 적어도 1개).
static func lit_window_count(stage: int, total: int) -> int:
	return ceili(total * stage / 3.0)


func _draw() -> void:
	if geo == null or _sprites.is_empty():
		return
	var lit: bool = GameState.is_lit(island_id)
	var place: Rect2 = geo.place(island_id)
	draw_texture_rect(_sprites[1 if lit else 0], place, false)
	var windows: Array[Vector3] = IslandArt.windows(island_id)
	var count: int = windows.size() if lit else lit_window_count(GameState.island_stage(island_id), windows.size())
	var d: float = float(geo.dot) * geo.island_scale(island_id)
	for i: int in range(count):
		var pos: Vector3 = windows[i]
		var center: Vector2 = place.position + place.size * Vector2(pos.x,pos.y)/Vector2(444,120)
		var size: Vector2 = Vector2.ONE*pos.z*d*0.72
		draw_texture_rect(_halo,Rect2(center-size/2.0,size),false,Color(1.0,0.63,0.26,0.65))
		if not lit:
			# 어두운 그림에는 창빛이 없어 금빛 점을 더한다. 0.30배 섬에서도 2px은 남긴다.
			var core: Vector2 = Vector2.ONE*maxf(place.size.x/444.0*5.0,2.0)
			draw_rect(Rect2(center-core/2.0,core),Palette.GOLD)
