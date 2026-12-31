class_name Constellation
extends Control
## 점등 때 섬 위에 펼쳐지는 별자리 하늘. 청백색 빛이 별을 잇고 금빛으로 완성된 뒤 5초 만에 접힌다.

const FOLD_MS: int = 5000
const FADE_MS: int = 600
const EDGE_MS: int = 400
const STAR_PULSE_MS: int = 360
const FINALE_GLOW_MS: int = 750
const SPARKLE_MS: int = 1200
const STAR_BLUE := Color("83CFFF")
const STAR_GOLD := Color("FFD992")
const STAR_WHITE := Color("FFF8ED")
# 봄의 대곡선: 마지막 섬의 연출 뒤에 이어지는 3초.
const SPRING_MS: int = 3000
const CROSS_MS: int = 300
const RUN_START_MS: int = 200
const RUN_MS: int = 2100
const FLASH_MS: int = 500
const RestoredSky = preload("res://scripts/world/restored_sky.gd")

var geo: SceneGeometry
var open: bool = false
var drawn_edges: int = 0
var finale_open: bool = false
var _spring: bool = false  # 이번 연출 뒤에 대곡선이 이어짐
var _dim: float = 1.0  # 겹쳐 사라질 때 별자리 그림에 곱하는 밝기

var _def: IslandDef
var _ms: int = 0
var _sky: ImageTexture
var _sky_key: Vector2i = Vector2i.ZERO
var _halo: ImageTexture
var _flare: ImageTexture
var _beam: ImageTexture
var _trail: ImageTexture
var _background_stars: PackedVector3Array = []


func _init() -> void:
	name = "Constellation"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	visible = false


## Prepare the optical textures before the player starts the first lighting animation.
func prepare() -> void:
	if geo == null or geo.sky.size.x <= 0.0:
		return
	_ensure_light_textures()
	_ensure_sky(float(geo.sky_wanted()) if not geo.window_mode else geo.sky.size.y)


func begin(island_id: StringName) -> void:
	_def = ContentDB.get_island(island_id)
	if _def == null:
		return
	open = true
	finale_open = false
	_spring = GameState.next_island() == &"" and not geo.finale_chart().is_empty()
	_ms = 0
	drawn_edges = 0
	modulate.a = 0.0
	visible = true
	queue_redraw()


func tick(elapsed_ms: int) -> void:
	if not open:
		return
	var before: int = _ms
	_ms += elapsed_ms
	if _spring and before < FOLD_MS and _ms > FOLD_MS:
		_ms = FOLD_MS  # 잠깐 멈췄다 돌아와도 대곡선은 처음부터 보인다
	var total: int = FOLD_MS + (SPRING_MS if _spring else 0)
	if _ms >= total:
		open = false
		finale_open = false
		drawn_edges = 0
		visible = false
		return
	var lines: float = maxf(float(_ms - FADE_MS), 0.0) / float(EDGE_MS)
	drawn_edges = mini(floori(lines), _def.star_edges.size())
	finale_open = _spring and _ms >= FOLD_MS
	# 띠는 대곡선까지 하늘을 그대로 두고, 창은 지금처럼 접은 뒤 가운데에 대곡선만 그린다.
	var end: int = FOLD_MS
	var fade_out: float = 800.0
	if _spring and not geo.window_mode:
		end = total
		fade_out = 500.0
	modulate.a = minf(minf(float(_ms) / FADE_MS, float(end - _ms) / fade_out), 1.0)
	if finale_open and geo.window_mode:
		modulate.a = 1.0
	queue_redraw()


## Crossfade the temporary finale into the persistent constellation.
func settled_fraction() -> float:
	return clampf(float(_ms - (FOLD_MS - 800)) / 800.0, 0.0, 1.0) if open else 1.0


func _draw() -> void:
	if not open or _def == null:
		return
	var optical_scale: float = clampf(geo.sky.size.y / 220.0, 0.65, 2.5)
	_ensure_light_textures()
	_dim = 1.0
	var spring_age: int = _ms - FOLD_MS
	if finale_open and geo.window_mode:
		_draw_spring(spring_age)
		return
	_ensure_sky()
	draw_texture_rect(_sky, geo.sky, false)
	_draw_background_stars(optical_scale)
	if finale_open:
		_draw_spring(spring_age)
		if spring_age >= CROSS_MS:
			return
		_dim = 1.0 - float(spring_age) / CROSS_MS
	# The settled layer carries the same stars into their window slot.
	if geo.window_mode and settled_fraction() > 0.0:
		return
	var points: Array[Vector2] = []
	points.assign(geo.constellation_points(geo.sky, _def.star_points))
	if not points.is_empty() and _ms < FADE_MS:
		_draw_ignition(points[0], optical_scale)
	var connected: Dictionary = {}
	var edges: Array[Vector2i] = []
	edges.append_array(_def.star_edges)
	edges.append_array(_def.star_finale_edges)
	var finale_age: int = _ms - (FADE_MS + edges.size() * EDGE_MS)
	var finale_glow: float = 0.0
	if finale_age >= 0:
		finale_glow = 1.0 - clampf(float(finale_age) / FINALE_GLOW_MS, 0.0, 1.0)
	for i: int in range(edges.size()):
		var edge: Vector2i = edges[i]
		var start_ms: int = FADE_MS + i * EDGE_MS
		var progress: float = clampf(float(_ms - start_ms) / EDGE_MS, 0.0, 1.0)
		if progress >= 1.0:
			if not connected.has(edge.x):
				connected[edge.x] = start_ms
			connected[edge.y] = start_ms + EDGE_MS
			_draw_golden_link(points[edge.x], points[edge.y], optical_scale, finale_glow)
		elif progress > 0.0:
			if not connected.has(edge.x):
				connected[edge.x] = start_ms
			_draw_traveling_light(points[edge.x], points[edge.y], optical_scale, progress)
	for i: int in range(points.size()):
		var age: int = _ms - int(connected[i]) if connected.has(i) else -1
		_draw_star(points[i], optical_scale, age, finale_glow)
	if finale_age >= 0 and finale_age < SPARKLE_MS:
		_draw_finale_sparkles(points, optical_scale, float(finale_age) / SPARKLE_MS)


func _draw_spring(age: int) -> void:
	var chart: Dictionary = geo.finale_chart()
	if chart.is_empty():
		return
	_dim = clampf(float(age) / CROSS_MS, 0.0, 1.0)
	var curve: PackedVector2Array = chart.curve
	var marks: PackedVector2Array = chart.marks
	var run: float = clampf(float(age - RUN_START_MS) / RUN_MS, 0.0, 1.0)
	var at: float = run * (curve.size() - 1)
	var index: int = floori(at)
	var drawn: PackedVector2Array = curve.slice(0, index + 1)
	var head: Vector2 = curve[index]
	if index < curve.size() - 1:
		head = head.lerp(curve[index + 1], at - index)
		drawn.append(head)
	var reached: int = 0 if age < RUN_START_MS else floori(at / SceneGeometry.CURVE_STEPS) + 1
	RestoredSky.draw_chart(self, chart, _halo, _dim, drawn, reached)
	var optical_scale: float = clampf(chart.area.size.y / 220.0, 0.5, 2.0)
	if run > 0.0 and run < 1.0:
		var tail: int = maxi(index - SceneGeometry.CURVE_STEPS / 2, 0)
		for i: int in range(tail, drawn.size() - 1):
			draw_line(drawn[i], drawn[i + 1], Color(STAR_BLUE, 0.8 * float(i - tail + 1) / (drawn.size() - tail)),
					3.5 * optical_scale, true)
		_draw_soft_star(head, optical_scale, STAR_BLUE, 1.0)
	# 끝의 두 별(아크투루스·스피카)에 닿으면 반짝인다.
	for k: int in range(maxi(marks.size() - 2, 0), marks.size()):
		var since: float = age - (RUN_START_MS + RUN_MS * float(k) / (marks.size() - 1))
		if since >= 0.0 and since < FLASH_MS:
			_dim = 1.0 - since / FLASH_MS
			_draw_soft_star(marks[k], optical_scale * 1.5, STAR_BLUE, 1.0)
	# 마지막에 곡선 전체가 한 번 빛나고 남는 모습으로 돌아간다.
	var pulse: float = clampf(float(age - RUN_START_MS - RUN_MS) / (SPRING_MS - RUN_START_MS - RUN_MS), 0.0, 1.0)
	if pulse > 0.0 and pulse < 1.0:
		_dim = sin(PI * pulse)
		for i: int in range(0, curve.size() - 1, 4):
			_draw_golden_link(curve[i], curve[mini(i + 4, curve.size() - 1)], optical_scale, 0.6)
		for point: Vector2 in marks:
			_draw_soft_star(point, optical_scale, STAR_GOLD, 0.8)


func _draw_ignition(first_star: Vector2, optical_scale: float) -> void:
	# 실제 등대에서 출발한 빛이 섬을 밝히고 첫 별까지 올라가는 짧은 연결 연출.
	var lit_place: Rect2 = geo.place(_def.id)
	if geo.lighthouse.size.x <= 0.0 or lit_place.size.x <= 0.0:
		return
	var phase: float = float(_ms) / FADE_MS
	var source: Vector2 = geo.slots[0].get_center()
	var lantern: Vector2 = geo.lighthouse_beacon()
	var shore: Vector2 = Vector2(lit_place.get_center().x, geo.beam_y)
	var beacon: Vector2 = geo.island_beacon(_def.id)
	if phase < 0.48:
		var progress: float = smoothstep(0.0, 0.48, phase)
		var head: Vector2 = lantern.lerp(source, progress / 0.18) if progress < 0.18 else source.lerp(shore, (progress - 0.18) / 0.82)
		var trail_progress: float = maxf(progress - 0.22, 0.0)
		var tail: Vector2 = lantern.lerp(source, trail_progress / 0.18) if trail_progress < 0.18 else source.lerp(shore, (trail_progress - 0.18) / 0.82)
		_draw_centered_texture(_halo, lantern, (58.0 - 22.0 * progress) * optical_scale, Color(STAR_GOLD, 0.9))
		_draw_beam_texture(_trail, tail, head, 32.0 * optical_scale, Color(STAR_GOLD, 0.85))
		_draw_soft_star(head, optical_scale, STAR_GOLD, 0.8)
	else:
		var progress: float = smoothstep(0.48, 1.0, phase)
		var head: Vector2 = beacon.lerp(first_star, progress)
		var tail: Vector2 = beacon.lerp(first_star, maxf(progress - 0.55, 0.0))
		_draw_centered_texture(_halo, beacon, (80.0 - 28.0 * progress) * optical_scale, Color(STAR_GOLD, 0.85))
		_draw_beam_texture(_trail, tail, head, 34.0 * optical_scale, Color(STAR_BLUE, 0.75))
		_draw_soft_star(head, optical_scale, STAR_BLUE, 1.0)


func _draw_golden_link(from: Vector2, to: Vector2, optical_scale: float, glow: float) -> void:
	# 연결 후에는 가느다란 광선의 중심과 부드러운 광학적 잔광을 남긴다.
	_draw_beam_texture(_beam, from, to, 21.0 * optical_scale, Color(STAR_GOLD, 0.25 + 0.35 * glow))
	_draw_beam_texture(_beam, from, to, 6.0 * optical_scale, Color(STAR_GOLD, 0.65 + 0.25 * glow))
	draw_line(from, to, Color(STAR_WHITE, (0.70 + 0.30 * glow) * _dim), maxf(0.8 * optical_scale, 1.0), true)


func _draw_traveling_light(from: Vector2, to: Vector2, optical_scale: float, progress: float) -> void:
	# 빛의 끝이 자연스럽게 가속·감속하며 별까지 달리고, 길게 빛나는 잔상을 남긴다.
	var fraction: float = smoothstep(0.0, 1.0, progress)
	var head: Vector2 = from.lerp(to, fraction)
	var tail: Vector2 = from.lerp(to, maxf(fraction - 0.68, 0.0))
	_draw_golden_link(from, head, optical_scale, 0.0)
	_draw_beam_texture(_trail, tail, head, 35.0 * optical_scale, Color(STAR_BLUE, 0.80))
	_draw_beam_texture(_trail, tail, head, 10.0 * optical_scale, Color(STAR_WHITE, 0.95))
	_draw_soft_star(head, optical_scale, STAR_BLUE, 1.0)


func _draw_star(center: Vector2, optical_scale: float, age: int, finale_glow: float) -> void:
	if age < 0:
		_draw_centered_texture(_halo, center, 16.0 * optical_scale, Color(STAR_BLUE, 0.20))
		draw_circle(center, maxf(0.9 * optical_scale, 0.75), Color(STAR_BLUE, 0.65 * _dim), true, -1.0, true)
		return
	var arrival: float = 1.0 - clampf(float(age) / STAR_PULSE_MS, 0.0, 1.0)
	var glow: float = maxf(arrival, finale_glow)
	var tint: Color = STAR_GOLD.lerp(STAR_BLUE, arrival * 0.70)
	if arrival > 0.0:
		_draw_centered_texture(_halo, center, (35.0 + 38.0 * (1.0 - arrival)) * optical_scale,
				Color(tint, arrival * 0.38))
	_draw_soft_star(center, optical_scale, tint, glow)


func _draw_soft_star(center: Vector2, optical_scale: float, tint: Color, glow: float) -> void:
	_draw_centered_texture(_halo, center, (34.0 + 22.0 * glow) * optical_scale, Color(tint, 0.62 + 0.25 * glow))
	_draw_centered_texture(_halo, center, (12.0 + 6.0 * glow) * optical_scale, Color(tint, 0.86))
	_draw_centered_texture(_flare, center, (22.0 + 15.0 * glow) * optical_scale, Color(STAR_WHITE, 0.94))
	draw_circle(center, (1.45 + glow * 0.65) * optical_scale, Color(STAR_WHITE, _dim), true, -1.0, true)


func _draw_finale_sparkles(points: Array[Vector2], optical_scale: float, progress: float) -> void:
	# 완성 순간 성간 먼지처럼 작은 빛 가루가 은은하게 흩어지고 사라진다.
	var opacity: float = (1.0 - progress) * (1.0 - progress) * 0.8
	for i: int in range(points.size()):
		for j: int in range(4):
			var angle: float = float(i) * 2.399 + float(j) * TAU / 4.0
			var distance: float = (5.0 + progress * (15.0 + float(j) * 4.0)) * optical_scale
			var spot: Vector2 = points[i] + Vector2(cos(angle), sin(angle)) * distance
			if geo.sky.grow(-5.0 * optical_scale).has_point(spot):
				_draw_centered_texture(_halo, spot, 8.0 * optical_scale, Color(STAR_GOLD, opacity))
				draw_circle(spot, optical_scale * (0.45 + float(j % 2) * 0.45),
						Color(STAR_WHITE, opacity), true, -1.0, true)


func _draw_centered_texture(texture: ImageTexture, center: Vector2, diameter: float, tint: Color) -> void:
	var size: Vector2 = Vector2.ONE * diameter
	tint.a *= _dim
	draw_texture_rect(texture, Rect2(center - size * 0.5, size), false, tint)


func _draw_beam_texture(texture: ImageTexture, from: Vector2, to: Vector2, width: float, tint: Color) -> void:
	var direction: Vector2 = to - from
	if direction.length_squared() <= 0.01:
		return
	draw_set_transform(from, direction.angle())
	tint.a *= _dim
	draw_texture_rect(texture, Rect2(0.0, -width * 0.5, direction.length(), width), false, tint)
	draw_set_transform(Vector2.ZERO)


static func _beam_alpha(y: int) -> float:
	var ny: float = (float(y) + 0.5) / 24.0 - 1.0
	return exp(-ny * ny * 7.5) * (1.0 - smoothstep(0.75, 1.0, absf(ny)))


## 왼쪽(꼬리)이 옅고 오른쪽(머리)이 진한 빛 꼬리. 별똥별도 쓴다.
static func make_trail() -> ImageTexture:
	var image: Image = Image.create(96, 48, false, Image.FORMAT_RGBA8)
	for y: int in range(48):
		var alpha: float = _beam_alpha(y)
		for x: int in range(96):
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha * pow(float(x) / 95.0, 1.6)))
	return ImageTexture.create_from_image(image)


## 별의 헤일로와 회절광(+자 빛) [halo, flare]. 별똥별도 쓴다.
static func make_lights() -> Array[ImageTexture]:
	var halo_image: Image = Image.create(96, 96, false, Image.FORMAT_RGBA8)
	var flare_image: Image = Image.create(96, 96, false, Image.FORMAT_RGBA8)
	for y: int in range(96):
		for x: int in range(96):
			var nx: float = (float(x) + 0.5) / 48.0 - 1.0
			var ny: float = (float(y) + 0.5) / 48.0 - 1.0
			var radius_squared: float = nx * nx + ny * ny
			var fade: float = 1.0 - smoothstep(0.72, 1.0, sqrt(radius_squared))
			var halo_alpha: float = exp(-radius_squared * 6.5) * fade
			var horizontal: float = exp(-absf(ny) * 80.0 - absf(nx) * 5.0)
			var vertical: float = exp(-absf(nx) * 80.0 - absf(ny) * 7.0)
			var core: float = exp(-radius_squared * 145.0)
			var flare_alpha: float = clampf(core + maxf(horizontal, vertical) * 0.72, 0.0, 1.0) * fade
			halo_image.set_pixel(x, y, Color(1.0, 1.0, 1.0, halo_alpha))
			flare_image.set_pixel(x, y, Color(1.0, 1.0, 1.0, flare_alpha))
	return [ImageTexture.create_from_image(halo_image), ImageTexture.create_from_image(flare_image)]


## 별의 광학적 헤일로와 회절광, 빛 꼬리를 부드러운 알파 텍스처로 한 번 생성한다.
func _ensure_light_textures() -> void:
	if _halo != null:
		return
	var lights: Array[ImageTexture] = make_lights()
	_halo = lights[0]
	_flare = lights[1]
	var beam_image: Image = Image.create(96, 48, false, Image.FORMAT_RGBA8)
	for y: int in range(48):
		var alpha: float = _beam_alpha(y)
		for x: int in range(96):
			beam_image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	_beam = ImageTexture.create_from_image(beam_image)
	_trail = make_trail()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 38127
	for i: int in range(130):
		_background_stars.append(Vector3(rng.randf(), rng.randf(), pow(rng.randf(), 2.0)))


func _draw_background_stars(optical_scale: float) -> void:
	for star: Vector3 in _background_stars:
		var center: Vector2 = geo.sky.position + geo.sky.size * Vector2(star.x, star.y)
		var edge_fade: float = smoothstep(0.0, 0.18, minf(star.x, 1.0 - star.x)) * smoothstep(0.0, 0.2, star.y)
		var opacity: float = (0.15 + star.z * 0.43) * edge_fade
		if star.z > 0.80:
			_draw_centered_texture(_halo, center, 10.0 * optical_scale, Color(STAR_BLUE, opacity * 0.35))
		draw_circle(center, (0.30 + 0.62 * star.z) * optical_scale,
				Color(STAR_WHITE, opacity), true, -1.0, true)


## 부드러운 성운 밝기와 투명 가장자리를 가진 밤하늘. 해상도에 맞춰 캐시하며 도트 스케일을 쓰지 않는다.
func _ensure_sky(height_override: float = 0.0) -> void:
	var sky_height: float = height_override if height_override > 0.0 else geo.sky.size.y
	var rows: int = clampi(roundi(sky_height),64,256)
	var cols: int = clampi(roundi(rows*geo.sky.size.x/maxf(sky_height,1.0)),64,640)
	var key: Vector2i = Vector2i(cols, rows)
	if _sky != null and key == _sky_key:
		return
	_sky_key = key
	var image: Image = Image.create(cols, rows, false, Image.FORMAT_RGBA8)
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 89231
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.018
	noise.fractal_octaves = 4
	var deep: Color = Color("060B20")
	var blue_nebula: Color = Color("293C79")
	var violet_nebula: Color = Color("563B83")
	for y: int in range(rows):
		for x: int in range(cols):
			var u: float = (float(x) + 0.5) / cols
			var v: float = (float(y) + 0.5) / rows
			var grain: float = noise.get_noise_2d(x, y)
			var wisps: float = noise.get_noise_2d(x + 173, y - 219)
			var ridge: float = v - (0.23 + 0.33 * u + wisps * 0.16)
			var band: float = exp(-ridge * ridge * 23.0)
			var density: float = clampf(0.25 + grain * 0.8 + wisps * 0.34, 0.0, 1.0)
			var color: Color = deep.lerp(blue_nebula, band * density * 0.58)
			color = color.lerp(violet_nebula, band * maxf(wisps, 0.0) * 0.38)
			var ax: float = smoothstep(0.0, 0.19, minf(u, 1.0 - u))
			var ay: float = smoothstep(0.0, 0.23, v)
			color.a = ax * ay * 0.96
			image.set_pixel(x, y, color)
	_sky = ImageTexture.create_from_image(image)
