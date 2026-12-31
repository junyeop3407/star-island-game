class_name SceneGeometry
extends RefCounted
## 화면 배치 계산 한 곳. 도트 배율·바다 높이·400도트 묶음은 창 실험 때 값 그대로.

const SEA_DOTS: int = 36
const GROUP_DOTS: int = 400
const SKY_W_DOTS: int = 176
const SKY_H_DOTS: int = 80
const BAR_PX: float = 32.0
const SLOT_X_DOTS: Array[int] = [90, 140, 190]
const SMALL_X_DOTS: Array[int] = [119, 169]  # 작은 섬 가운데: 렌즈 사이의 가운데
const SMALL_SCALE: float = 0.30
const CHART_RATIO: float = 2.2  # 봄 하늘 지도의 가로:세로
const CURVE_STEPS: int = 24  # 대곡선에서 별과 별 사이를 나누는 수

var _chart_area: Rect2 = Rect2()
var _chart: Dictionary = {}

var dot: int = 2
var width: int = 0
var height: int = 0
var ui: float = 1.0
var window_mode: bool = false
var bar_rows: int = 1
var sea_height: int = 0
var sea_top: int = 0
var free_top: int = 0  # 띠 모드에서 바다 위로 이미 있는 빈 높이
var bar_h: int = 32
var bar_top: int = 0
var left: int = 0
var beam_y: float = 0.0
var lighthouse: Rect2 = Rect2()
var slots: Array[Rect2] = []
var island: Rect2 = Rect2()  # 큰곰자리의 지금 자리
var ids: Array[StringName] = [&"ursa_major", &"bootes", &"virgo"]  # 섬 순서
var focus_id: StringName = &"ursa_major"  # 큰 자리의 섬
var islands: Dictionary = {}  # id → Rect2
var sky: Rect2 = Rect2()
var peak: Rect2 = Rect2()  # 섬에서 바다 위로 솟은 부분(클릭 영역)


func compute(content: Vector2i, in_window: bool, extra: int, scale: float) -> void:
	width = content.x
	height = content.y
	ui = scale
	window_mode = in_window
	var base: int = height - (0 if in_window else extra)
	if in_window:
		dot = WindowLayout.window_dot(content)
		sea_height = SEA_DOTS * dot
	else:
		dot = WindowLayout.strip_dot(base, width)
		sea_height = WindowLayout.sea_height(base, dot)
	bar_h = roundi((BAR_PX + 28.0 if in_window and bar_rows == 2 else BAR_PX) * ui)
	if in_window:  # 낮은 창이나 큰 배율에서 바가 광선·별빛·배를 가리지 않게
		sea_height = bar_h + 25 * dot if bar_rows == 2 else maxi(sea_height, bar_h + 20 * dot)
	var d: float = float(dot)
	free_top = maxi(base - sea_height, 0)
	sea_top = height - sea_height
	bar_top = height - bar_h
	left = maxi((width - GROUP_DOTS * dot) / 2, 0)
	beam_y = sea_top + 9.0 * d
	# Uniformly scale the original sprites, keeping their pixel aspect and waterline.
	var art_scale: float = minf(1.1,float(free_top)/maxf(24.0*d,1.0))
	var art_dot: float = d*maxf(art_scale,0.1)
	var art_above: float = 24.0*art_dot
	lighthouse = Rect2(left+6.0*d,sea_top-art_above,58.0*art_dot,40.0*art_dot)
	slots.clear()
	for x: int in SLOT_X_DOTS:
		slots.append(Rect2(left + x * d, beam_y - 6.0 * d, 8.0 * d, 12.0 * d))
	var big := Rect2(left+398.0*d-148.0*art_dot,sea_top-art_above,148.0*art_dot,40.0*art_dot)
	var small: Vector2 = big.size * SMALL_SCALE
	islands.clear()
	var next_small: int = 0
	for id: StringName in ids:
		if id == focus_id:
			islands[id] = big
		else:
			# 큰 섬과 같이 그림 높이의 60%가 바다 위.
			islands[id] = Rect2(Vector2(left + SMALL_X_DOTS[next_small] * d - small.x / 2.0,
					sea_top - small.y * 0.6), small)
			next_small += 1
	island = islands.get(&"ursa_major", big)
	peak = Rect2(island.position.x, island.position.y, island.size.x, art_above)
	var sky_w: float = minf(SKY_W_DOTS * d, float(width))
	var sky_h: float = minf(SKY_H_DOTS * d, float(maxi(sea_top, 0)))
	var sky_x: float = clampf(big.get_center().x - sky_w / 2.0, 0.0, float(width) - sky_w)
	sky = Rect2(sky_x, sea_top - sky_h, sky_w, sky_h)


func lamp_center() -> Vector2:
	return Vector2(lighthouse.get_center().x, beam_y)


func sky_wanted() -> int:
	return SKY_H_DOTS * dot

func lighthouse_beacon() -> Vector2:
	return lighthouse.position + lighthouse.size * Vector2(0.5,0.25)


func place(id: StringName) -> Rect2:
	return islands.get(id, island)


## 큰 자리 대비 그 섬의 크기 비율.
func island_scale(id: StringName) -> float:
	return 1.0 if id == focus_id else SMALL_SCALE


## 빈 값이면 큰 자리의 섬.
func island_beacon(id: StringName = &"") -> Vector2:
	var which: StringName = focus_id if id == &"" else id
	var rect: Rect2 = place(which)
	return rect.position + rect.size * (IslandArt.beacon(which) / Vector2(444.0,120.0))

## 창 모드 별자리 12칸 격자의 한 칸(가로 4, 세로 5).
func window_cell(slot: Vector2i) -> Rect2:
	var margin: float = clampf(width*0.025,12.0,36.0)
	var bottom: float = maxf(sea_top-48.0*dot,margin+50.0)
	var cell := Vector2((width-2.0*margin)/4.0,(bottom-margin)/5.0)
	return Rect2(Vector2.ONE*margin+Vector2(slot)*cell,cell)


## 봄 하늘 지도(2.2:1)의 자리. 창 모드는 격자의 빈 가운데, 띠는 하늘의 위 11%~70%.
func finale_area() -> Rect2:
	var space: Rect2
	if window_mode:
		var first: Rect2 = window_cell(Vector2i(1,1))
		space = Rect2(first.position, first.size*Vector2(2,3))
	else:
		space = Rect2(sky.position+Vector2(0,sky.size.y*0.11), Vector2(sky.size.x,sky.size.y*0.59))
	var wide: float = minf(space.size.x,space.size.y*CHART_RATIO)
	var size := Vector2(wide,wide/CHART_RATIO)
	return Rect2(space.get_center()-size/2.0,size)


## 봄의 대곡선 좌표. {area, figures: [{points, edges}], curve, marks}. 데이터가 없으면 빈 사전.
## curve는 별(marks)을 차례로 지나는 곡선이고 별 k는 curve[k * CURVE_STEPS]. 자리가 바뀔 때만 다시 만든다.
func finale_chart() -> Dictionary:
	var area: Rect2 = finale_area()
	if area != _chart_area:
		_chart_area = area
		_chart = _make_chart(area)
	return _chart


func _make_chart(area: Rect2) -> Dictionary:
	var season: SeasonDef = ContentDB.get_catalog().seasons[0]
	if season.finale_path.size() < 2:
		return {}
	var figures: Array[Dictionary] = []
	for id: StringName in season.island_ids:
		var def: IslandDef = ContentDB.get_island(id)
		if def == null or def.chart_points.is_empty() or def.chart_points.size() != def.star_points.size():
			return {}
		var points := PackedVector2Array()
		for point: Vector2 in def.chart_points:
			points.append(area.position+area.size*point)
		figures.append({"points": points, "edges": def.star_edges + def.star_finale_edges})
	var marks := PackedVector2Array()
	for star: Vector2i in season.finale_path:
		if star.x < 0 or star.x >= figures.size() or star.y < 0 or star.y >= figures[star.x].points.size():
			return {}
		marks.append(figures[star.x].points[star.y])
	var curve := PackedVector2Array()
	for i: int in range(marks.size()-1):
		var a: Vector2 = marks[i]
		var b: Vector2 = marks[i+1]
		# 끝에서는 이웃 별을 반대로 비춘 점을 쓴다.
		var before: Vector2 = marks[i-1] if i > 0 else a*2.0-b
		var after: Vector2 = marks[i+2] if i+2 < marks.size() else b*2.0-a
		# centripetal: 구간 시간 = 거리의 제곱근. 간격이 고르지 않아도 갈고리처럼 꺾이지 않는다.
		var t_b: float = maxf(sqrt(a.distance_to(b)),0.001)
		var t_before: float = -maxf(sqrt(before.distance_to(a)),0.001)
		var t_after: float = t_b+maxf(sqrt(b.distance_to(after)),0.001)
		for s: int in range(CURVE_STEPS):
			curve.append(a.cubic_interpolate_in_time(b,before,after,float(s)/CURVE_STEPS,t_b,t_before,t_after))
	curve.append(marks[-1])
	return {"area": area, "figures": figures, "curve": curve, "marks": marks}


## Both the animated and settled stars use precisely the same map coordinates.
func constellation_points(region: Rect2, normalized: PackedVector2Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point: Vector2 in normalized:
		points.append(region.position + region.size * (Vector2(0.14,0.1) + Vector2(0.72,0.55) * point))
	return points
