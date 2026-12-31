extends RefCounted
## Shared radial falloff for local amber lights and optical bloom.
static var _halo: ImageTexture

static func halo() -> ImageTexture:
	if _halo == null:
		var img := Image.create(128,128,false,Image.FORMAT_RGBA8)
		for y: int in range(128):
			for x: int in range(128):
				var v := (Vector2(x,y)-Vector2(63.5,63.5))/64.0
				var r: float = v.length()
				var a: float = exp(-r*r*7.5)*(1.0-smoothstep(0.7,1.0,r))
				img.set_pixel(x,y,Color(1,1,1,a))
		_halo = ImageTexture.create_from_image(img)
	return _halo
