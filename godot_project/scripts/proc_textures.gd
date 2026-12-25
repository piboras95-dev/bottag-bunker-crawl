class_name ProcTextures
extends RefCounted
## Procedural PBR-style industrial textures generated in-memory (no external asset deps).

static func _hash2(x: int, y: int, seed_val: int) -> float:
	var n: int = (x * 374761393 + y * 668265263 + seed_val * 1442695041) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0

static func _smooth_noise(fx: float, fy: float, seed_val: int) -> float:
	var x0: int = int(floor(fx))
	var y0: int = int(floor(fy))
	var tx: float = fx - float(x0)
	var ty: float = fy - float(y0)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a: float = _hash2(x0, y0, seed_val)
	var b: float = _hash2(x0 + 1, y0, seed_val)
	var c: float = _hash2(x0, y0 + 1, seed_val)
	var d: float = _hash2(x0 + 1, y0 + 1, seed_val)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)

static func _fbm(fx: float, fy: float, seed_val: int, octaves: int = 3) -> float:
	var v: float = 0.0
	var amp: float = 0.5
	var freq: float = 1.0
	var total: float = 0.0
	for i in octaves:
		v += _smooth_noise(fx * freq, fy * freq, seed_val + i * 31) * amp
		total += amp
		amp *= 0.5
		freq *= 2.05
	return v / maxf(total, 0.001)

static func make_concrete_floor(size: int = 256) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half: int = size / 2
	for y in size:
		for x in size:
			var fx: float = float(x) / 28.0
			var fy: float = float(y) / 28.0
			var n: float = _fbm(fx, fy, 11, 3)
			var grit: float = _hash2(x, y, 77) * 0.09
			var base: float = 0.25 + n * 0.20 + grit
			# Warm dirty olive-grey tint matching bunker floor
			var r: float = base * 1.04
			var g: float = base * 0.99
			var b: float = base * 0.88
			# Subtle darker stain patches
			var stain: float = _smooth_noise(float(x) / 72.0, float(y) / 72.0, 203)
			if stain > 0.62:
				var sf: float = (stain - 0.62) * 0.65
				r -= sf * 0.14
				g -= sf * 0.14
				b -= sf * 0.12
			# Concrete slab expansion joints
			if x == 0 or x == 1 or y == 0 or y == 1 or x == half or y == half:
				r *= 0.48
				g *= 0.48
				b *= 0.46
			img.set_pixel(x, y, Color(clampf(r, 0.05, 0.9), clampf(g, 0.05, 0.9), clampf(b, 0.05, 0.9), 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func make_concrete_wall(size: int = 256) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var fx: float = float(x) / 36.0
			var fy: float = float(y) / 36.0
			var n: float = _fbm(fx, fy, 42, 3)
			var streak: float = _smooth_noise(float(x) / 14.0, float(y) / 120.0, 88)
			var grit: float = _hash2(x, y, 131) * 0.07
			var base: float = 0.22 + n * 0.18 + streak * 0.07 + grit
			# Dark vertical dampness near bottom
			var v_ratio: float = float(y) / float(size)
			if v_ratio > 0.72:
				base *= lerpf(1.0, 0.68, (v_ratio - 0.72) / 0.28)
			# Formwork panel seam
			if y == 0 or y == size / 2 or x == 0:
				base *= 0.62
			img.set_pixel(x, y, Color(clampf(base * 1.02, 0.04, 0.85), clampf(base * 0.99, 0.04, 0.85), clampf(base * 0.90, 0.04, 0.85), 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func make_hazard_stripes(size: int = 128) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var diag: int = (x + y) / 24
			var wear: float = _fbm(float(x) / 14.0, float(y) / 14.0, 55, 2)
			var grit: float = 0.82 + wear * 0.24
			if (diag % 2) == 0:
				img.set_pixel(x, y, Color(0.84 * grit, 0.62 * grit, 0.08 * grit, 1.0))
			else:
				img.set_pixel(x, y, Color(0.11 * grit, 0.10 * grit, 0.09 * grit, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func make_robot_beige(size: int = 256) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var n: float = _fbm(float(x) / 24.0, float(y) / 24.0, 91, 3)
			var brush: float = _smooth_noise(float(x) / 52.0, float(y) / 4.0, 14) * 0.06
			var speck: float = _hash2(x, y, 222) * 0.04
			var shade: float = 0.78 + (n - 0.5) * 0.22 + brush + speck
			# Warm industrial painted cream-beige
			var r: float = 0.82 * shade
			var g: float = 0.79 * shade
			var b: float = 0.68 * shade
			# Occasional rust fleck
			if n > 0.71:
				var rf: float = (n - 0.71) * 1.4
				r = lerpf(r, 0.44, rf)
				g = lerpf(g, 0.29, rf)
				b = lerpf(b, 0.18, rf)
			img.set_pixel(x, y, Color(clampf(r, 0.1, 0.96), clampf(g, 0.1, 0.96), clampf(b, 0.1, 0.96), 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func make_robot_blue(size: int = 128) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var n: float = _fbm(float(x) / 16.0, float(y) / 16.0, 333, 3)
			var scratch: float = _smooth_noise(float(x) / 36.0, float(y) / 3.0, 444)
			var v: float = 0.78 + n * 0.30
			var r: float = 0.10 * v
			var g: float = 0.28 * v
			var b: float = 0.64 * v
			# Chipped paint wear exposing beige/steel
			if n > 0.74 or (scratch > 0.84 and n > 0.55):
				r = 0.52
				g = 0.50
				b = 0.44
			img.set_pixel(x, y, Color(clampf(r, 0.05, 0.9), clampf(g, 0.05, 0.9), clampf(b, 0.05, 0.9), 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func make_rusty_claw(size: int = 128) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var n: float = _fbm(float(x) / 12.0, float(y) / 12.0, 515, 3)
			var pit: float = _hash2(x, y, 616) * 0.08
			var r: float = 0.28 + n * 0.26 + pit
			var g: float = 0.15 + n * 0.14 + pit * 0.5
			var b: float = 0.10 + n * 0.08 + pit * 0.3
			img.set_pixel(x, y, Color(clampf(r, 0.08, 0.7), clampf(g, 0.06, 0.5), clampf(b, 0.05, 0.4), 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func make_corrugated_steel(size: int = 128) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		var band: float = sin(float(y) / float(size) * TAU * 8.0) * 0.5 + 0.5
		var ridge: float = lerpf(0.32, 0.88, pow(band, 0.85))
		for x in size:
			var n: float = _smooth_noise(float(x) / 16.0, float(y) / 16.0, 777) * 0.14
			var v: float = clampf(ridge + n - 0.05, 0.15, 0.96)
			img.set_pixel(x, y, Color(v * 0.98, v * 0.97, v * 0.92, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
