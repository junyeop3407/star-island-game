extends Control
## Completed stars use the saved island states. In window mode they occupy
## the perimeter of the sky, leaving the middle open for observation.
## In strip mode only one small star twinkles above the lit island.
const GOLD := Color("ffda94")
const NIGHT := Color("060B20")
const MARKER_SIZE := 40.0
const MARKER_PERIOD_MS := 7500.0
const MARKER_FLASH_MS := 1000.0
# Upper corners first, followed by the two remaining top slots and paired sides.
const WINDOW_SLOTS: Array[Vector2i] = [
	Vector2i(0,0), Vector2i(3,0), Vector2i(1,0), Vector2i(2,0),
	Vector2i(0,1), Vector2i(3,1), Vector2i(0,2), Vector2i(3,2),
	Vector2i(0,3), Vector2i(3,3), Vector2i(0,4), Vector2i(3,4),
]
var geo: SceneGeometry
var active_id: StringName = &""
var active_opacity: float = 0.0
var _glow: ImageTexture
var _marker_ms: int = 0
var _drawn_level: float = -1.0

func _init() -> void:
	name = "RestoredSky"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


func _ready() -> void:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y: int in range(64):
		for x: int in range(64):
			var v := (Vector2(x,y)-Vector2(31.5,31.5))/32.0
			img.set_pixel(x,y,Color(1,1,1,exp(-v.length_squared()*8.0)*(1.0-smoothstep(0.7,1.0,v.length()))))
	_glow = ImageTexture.create_from_image(img)

func completed_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in ContentDB.season_islands():
		if GameState.is_lit(id) and (id != active_id or (geo.window_mode and active_opacity > 0.0)):
			result.append(id)
	return result

## Assign fixed season-order slots. Restoring a later island cannot move one already drawn.
func window_region(id: StringName) -> Rect2:
	var index: int = maxi(ContentDB.season_islands().find(id), 0)
	var slot: Vector2i = WINDOW_SLOTS[mini(index,WINDOW_SLOTS.size()-1)]
	var area: Rect2 = geo.window_cell(slot)
	return area.grow(-minf(6.0,area.size.y*0.08))


## 창 모드에 남은 봄의 대곡선. 연출 중(active_id)에는 Constellation이 그린다.
func finale_visible() -> bool:
	if geo == null or not geo.window_mode or active_id != &"":
		return false
	for id: StringName in ContentDB.season_islands():
		if not GameState.is_lit(id):
			return false
	return not geo.finale_chart().is_empty()


## 옅은 세 별자리와 금빛 곡선. 연출의 마지막 모습과 남는 모습이 같도록 둘이 함께 쓴다.
## curve는 지금까지 이어진 부분, reached는 빛이 닿은 곡선 위 별의 수.
static func draw_chart(on: CanvasItem, chart: Dictionary, glow: Texture2D, alpha: float,
		curve: PackedVector2Array, reached: int) -> void:
	var scale: float = clampf(chart.area.size.y/220.0,0.5,1.4)
	for figure: Dictionary in chart.figures:
		var points: PackedVector2Array = figure.points
		for edge: Vector2i in figure.edges:
			on.draw_line(points[edge.x],points[edge.y],Color(GOLD,0.2*alpha),1.0,true)
		for point: Vector2 in points:
			var size: Vector2 = Vector2.ONE*12.0*scale
			on.draw_texture_rect(glow,Rect2(point-size/2.0,size),false,Color(GOLD,0.4*alpha))
			on.draw_circle(point,maxf(1.1*scale,0.8),Color(Color("fff1d8"),0.55*alpha),true,-1.0,true)
	if curve.size() >= 2:
		on.draw_polyline(curve,Color(GOLD,0.14*alpha),maxf(5.0*scale,2.0),true)
		on.draw_polyline(curve,Color(GOLD,0.88*alpha),maxf(1.3*scale,0.8),true)
	for i: int in range(reached):
		var point: Vector2 = chart.marks[i]
		var size: Vector2 = Vector2.ONE*28.0*scale
		on.draw_texture_rect(glow,Rect2(point-size/2.0,size),false,Color(GOLD,0.82*alpha))
		on.draw_circle(point,maxf(1.9*scale,1.2),Color(Color("fff1d8"),alpha),true,-1.0,true)


## Strip mode: box of the single small star, just above the latest lit island.
func marker_rect() -> Rect2:
	var ids: Array[StringName] = completed_ids()
	var island: Rect2 = geo.island if ids.is_empty() else geo.place(ids[-1])
	var half: float = MARKER_SIZE/2.0
	var cy: float = clampf(island.position.y+island.size.y*0.07,half,maxf(float(geo.sea_top)-half,half))
	var cx: float = island.get_center().x+island.size.x*0.17
	return Rect2(Vector2(cx,cy)-Vector2.ONE*half,Vector2.ONE*MARKER_SIZE)


## Brightness 0..1: dim most of the time, one bright second every 7.5s.
func marker_level() -> float:
	var t: float = fmod(float(_marker_ms),MARKER_PERIOD_MS)
	if t < MARKER_FLASH_MS:
		return 0.3+0.7*sin(PI*t/MARKER_FLASH_MS)
	return 0.25


func tick(elapsed_ms: int) -> void:
	if geo == null or geo.window_mode:
		return
	_marker_ms += elapsed_ms
	var level: float = snappedf(marker_level(),0.02)
	if level != _drawn_level:
		_drawn_level = level
		queue_redraw()


## Native Windows mask: everything drawn must be inside these regions.
func sky_regions() -> Array[Rect2]:
	var result: Array[Rect2] = []
	if geo == null:
		return result
	var ids: Array[StringName] = completed_ids()
	if not geo.window_mode:
		if not ids.is_empty():
			result.append(marker_rect().intersection(Rect2(0,0,geo.width,geo.sea_top)))
		return result
	for id: StringName in ids:
		var rect: Rect2 = window_region(id)
		if rect.has_area():
			result.append(rect)
	if finale_visible():
		result.append(geo.finale_area())
	return result


func points_for(id: StringName, rect: Rect2) -> PackedVector2Array:
	var island: IslandDef = ContentDB.get_island(id)
	var result := PackedVector2Array()
	for point: Vector2 in island.star_points:
		result.append(rect.position+rect.size*(Vector2(0.08,0.08)+Vector2(0.84,0.84)*point))
	if geo.window_mode and id == active_id:
		var original: PackedVector2Array = geo.constellation_points(geo.sky,island.star_points)
		var progress: float = smoothstep(0.0,1.0,active_opacity)
		for i: int in range(result.size()):
			result[i] = original[i].lerp(result[i],progress)
	return result

func _draw() -> void:
	if _glow == null or geo == null:
		return
	var ids: Array[StringName] = completed_ids()
	if not geo.window_mode:
		if not ids.is_empty():
			_draw_marker()
		return
	if finale_visible():
		var chart: Dictionary = geo.finale_chart()
		draw_chart(self,chart,_glow,1.0,chart.curve,chart.marks.size())
	for id: StringName in ids:
		var island: IslandDef = ContentDB.get_island(id)
		var rect: Rect2 = window_region(id)
		if not rect.has_area():
			continue
		var points: PackedVector2Array = points_for(id,rect)
		var edges: Array[Vector2i] = []
		edges.append_array(island.star_edges)
		edges.append_array(island.star_finale_edges)
		var scale: float = clampf(rect.size.y/80.0,0.4,1.2)
		for edge: Vector2i in edges:
			draw_line(points[edge.x],points[edge.y],Color(GOLD,0.12),maxf(3.0*scale,1),true)
			draw_line(points[edge.x],points[edge.y],Color(GOLD,0.88),maxf(0.9*scale,0.7),true)
		for point: Vector2 in points:
			var size: Vector2 = Vector2.ONE*26.0*scale
			draw_texture_rect(_glow,Rect2(point-size/2.0,size),false,Color(GOLD,0.82))
			draw_line(point-Vector2(3*scale,0),point+Vector2(3*scale,0),Color(GOLD,0.8),1.0,true)
			draw_line(point-Vector2(0,3*scale),point+Vector2(0,3*scale),Color(GOLD,0.8),1.0,true)
			draw_circle(point,maxf(1.35*scale,1.0),Color("fff1d8"),true,-1.0,true)


func _draw_marker() -> void:
	var rect: Rect2 = marker_rect()
	var c: Vector2 = rect.get_center()
	var level: float = marker_level()
	var k: float = clampf(geo.dot/3.0,0.7,1.4)
	draw_arc(c,9.0*k,0.0,TAU,24,Color("1a2a5c",0.25),1.5,true)
	draw_texture_rect(_glow,rect,false,Color(GOLD,0.4+0.6*level))
	var arm: float = (6.0+4.0*level)*k
	var col := Color(GOLD,0.5+0.5*level)
	draw_line(c-Vector2(arm,0),c+Vector2(arm,0),col,2.0,true)
	draw_line(c-Vector2(0,arm),c+Vector2(0,arm),col,2.0,true)
	draw_circle(c,2.4*k,Color(Color("fff1d8"),0.6+0.4*level),true,-1.0,true)
