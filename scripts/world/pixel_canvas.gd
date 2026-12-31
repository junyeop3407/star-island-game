extends RefCounted
## Pixel-size material painter. Sprites are built once; the game renders cached textures.
var image: Image
var rng := RandomNumberGenerator.new()

func _init(w: int, h: int, seed: int = 9317) -> void:
	image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	rng.seed = seed

func box(x: int, y: int, w: int, h: int, color: String) -> void:
	image.fill_rect(Rect2i(x, y, w, h), Color(color))

func poly(coords: Array, color: String, shade: float = 0.17, texture_amount: float = 0.06) -> void:
	var points := PackedVector2Array()
	var bounds := Rect2(Vector2(coords[0], coords[1]), Vector2.ZERO)
	for i: int in range(0, coords.size(), 2):
		var point := Vector2(coords[i], coords[i + 1])
		points.append(point)
		bounds = bounds.expand(point)
	var ink := Color(color)
	for y: int in range(maxi(0, floori(bounds.position.y)), mini(image.get_height(), ceili(bounds.end.y))):
		for x: int in range(maxi(0, floori(bounds.position.x)), mini(image.get_width(), ceili(bounds.end.x))):
			if not Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), points):
				continue
			var u: float = (x - bounds.position.x) / maxf(bounds.size.x, 1)
			var v: float = (y - bounds.position.y) / maxf(bounds.size.y, 1)
			var highlight: float = (0.72 - u * 0.45 - v * 0.82) * shade + rng.randf_range(-texture_amount, texture_amount)
			image.set_pixel(x, y, ink.lightened(maxf(highlight, 0.0)).darkened(maxf(-highlight, 0.0)))

func oval(cx: int, cy: int, rx: int, ry: int, color: String, grain: float = 0.06) -> void:
	var ink := Color(color)
	for y: int in range(maxi(cy - ry, 0), mini(cy + ry + 1, image.get_height())):
		for x: int in range(maxi(cx - rx, 0), mini(cx + rx + 1, image.get_width())):
			var dx: float = float(x - cx) / maxf(rx, 1)
			var dy: float = float(y - cy) / maxf(ry, 1)
			if dx * dx + dy * dy > 1.0:
				continue
			var shade: float = -dy * 0.10 - dx * 0.05 + rng.randf_range(-grain, grain)
			image.set_pixel(x, y, ink.lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0)))

func line(x0: int, y0: int, x1: int, y1: int, color: String, thick: int = 1) -> void:
	var count: int = maxi(absi(x1-x0), absi(y1-y0))
	for i: int in range(count + 1):
		var t: float = float(i) / maxf(count, 1)
		var x: int = roundi(lerpf(x0, x1, t))
		var y: int = roundi(lerpf(y0, y1, t))
		if x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height():
			box(x, y, thick, thick, color)

func texture(night: bool = false, lights: Array[Vector3] = []) -> ImageTexture:
	var result := image.duplicate() as Image
	for y: int in range(result.get_height()):
		for x: int in range(result.get_width()):
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a == 0.0:
				continue
			var tint: Color = pixel
			if night:
				tint = Color("17283e").lerp(pixel, 0.35)
			else:
				var ambient: float = 0.0
				for light: Vector3 in lights:
					var dist: float = Vector2(x, y).distance_to(Vector2(light.x, light.y))
					ambient = maxf(ambient, exp(-dist * dist / (light.z * light.z)) * 0.45)
				tint = pixel.lerp(Color("e0a15a"), ambient * 0.48).lightened(ambient * 0.14)
			tint.a = pixel.a
			result.set_pixel(x, y, tint)
	return ImageTexture.create_from_image(result)

## Highest opaque source pixel in each group of three columns for the native window shape.
func alpha_profile() -> PackedInt32Array:
	var result := PackedInt32Array()
	for x: int in range(0,image.get_width(),3):
		var top: int = image.get_height()
		for y: int in range(image.get_height()):
			for dx: int in range(3):
				if x+dx<image.get_width() and image.get_pixel(x+dx,y).a>0.0:
					top=y
					break
			if top<image.get_height():
				break
		result.append(top)
	return result
