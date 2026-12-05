extends Node
## Carga de sprites. Si falta un PNG en assets/sprites, genera un sprite isométrico
## procedural, así el juego siempre funciona aunque falte arte.

const SPRITE_DIR := "res://assets/sprites/"
var cache = {}

## Colores de reserva para sprites procedurales
const HOUSE_COLORS := {
	"house_cottage": [Color("d9cbb0"), Color("8a5a3a"), 18], "house_timber": [Color("e8dcc0"), Color("6a4030"), 20],
	"house_inn": [Color("c8a070"), Color("7a3a2a"), 26], "house_rowhouse": [Color("b0563c"), Color("4a4a50"), 30],
	"house_victorian": [Color("c9a8b8"), Color("4a3a50"), 34], "house_church": [Color("d8d0c0"), Color("606070"), 44],
	"house_deco": [Color("e0d0a0"), Color("806040"), 46], "house_shops": [Color("c87050"), Color("505050"), 32],
	"house_block": [Color("b8b8b0"), Color("707070"), 60], "house_office": [Color("8090a0"), Color("405060"), 54],
	"house_tower": [Color("70a0c8"), Color("305070"), 90], "house_modern": [Color("f0f0f0"), Color("404040"), 24],
	"house_eco": [Color("80c090"), Color("e0f0e0"), 100], "house_dome": [Color("e0f0ff"), Color("a0c0e0"), 26],
}

func tex(key: String) -> Texture2D:
	if cache.has(key):
		return cache[key]
	var path = SPRITE_DIR + key + ".png"
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	if t == null:
		t = _procedural(key)
	cache[key] = t
	return t

func has_real(key: String) -> bool:
	return ResourceLoader.exists(SPRITE_DIR + key + ".png")

# ------------------------------------------------------------ procedural
func _procedural(key: String) -> Texture2D:
	if HOUSE_COLORS.has(key):
		var c: Array = HOUSE_COLORS[key]
		return _box(1, c[2], c[0], c[1])
	if key.begins_with("ind_"):
		var t = key.substr(4)
		var col: Color = Defs.INDUSTRY[t].color if Defs.INDUSTRY.has(t) else Color.GRAY
		return _box(2, 34, col.lightened(0.2), col.darkened(0.3), true)
	if key.begins_with("dep_"):
		return _box(1, 22, Color("a08060"), Color("604030"))
	if key.begins_with("st_"):
		var sz = 1
		var t2 = key.substr(3)
		var sd = Defs.STATIONS.get(t2)
		if sd: sz = sd.size.x
		var roof = Color("3060a0")
		if "rail" in t2: roof = Color("a03030")
		elif "dock" in t2: roof = Color("306060")
		elif "maglev" in t2 or "hyperloop" in t2: roof = Color("e0e8f0")
		return _box(sz, 14 if sz > 1 else 18, Color("c0b8a8"), roof)
	if key.begins_with("tree_"):
		return _tree(int(key.substr(5)))
	if key.begins_with("veh_"):
		var id = key.substr(4)
		var d = Defs.VEHICLES.get(id)
		var colors = {"road": Color("d04030"), "rail": Color("305080"), "water": Color("f0f0f0"), "air": Color("e0e0e8")}
		var col2: Color = colors.get(d.mode, Color.WHITE) if d else Color.WHITE
		var length = 1.0
		if d:
			if d.mode == "water": length = 2.2
			elif d.mode == "air": length = 2.0
			elif d.get("kind", "") == "wagon": length = 1.0
		return _vehicle(col2, length)
	return _box(1, 12, Color.MAGENTA, Color.PURPLE)

func _poly(img: Image, pts: PackedVector2Array, col: Color) -> void:
	var miny = INF
	var maxy = -INF
	for p in pts:
		miny = min(miny, p.y)
		maxy = max(maxy, p.y)
	for y in range(int(floor(miny)), int(ceil(maxy)) + 1):
		if y < 0 or y >= img.get_height():
			continue
		var xs = []
		var n = pts.size()
		for i in n:
			var a = pts[i]
			var b = pts[(i + 1) % n]
			if (a.y <= y + 0.5 and b.y > y + 0.5) or (b.y <= y + 0.5 and a.y > y + 0.5):
				xs.append(a.x + (y + 0.5 - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			for x in range(int(round(xs[k])), int(round(xs[k + 1]))):
				if x >= 0 and x < img.get_width():
					img.set_pixel(x, y, col)

## Caja isométrica: tamaño en casillas, altura en px; imagen con la base abajo
func _box(tiles: int, hpx: int, wall: Color, roof: Color, factory := false) -> Texture2D:
	var s = 4 # super-muestreo
	var fw = 64 * tiles
	var fh = 32 * tiles
	var inset = 6 * tiles
	var W = fw * s
	var H = (fh + hpx + 30) * s
	var img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx = W / 2.0
	var by = H - 1.0
	var hw = (fw / 2.0 - inset) * s
	var hh = (fh / 2.0 - inset / 2.0) * s
	var bottom = Vector2(cx, by - inset / 2.0 * s)
	var left = bottom + Vector2(-hw, -hh)
	var right = bottom + Vector2(hw, -hh)
	var top = bottom + Vector2(0, -hh * 2)
	var up = Vector2(0, -hpx * s)
	_poly(img, PackedVector2Array([left, bottom, bottom + up, left + up]), wall.darkened(0.15))
	_poly(img, PackedVector2Array([bottom, right, right + up, bottom + up]), wall.darkened(0.35))
	# tejado a dos aguas
	var rh = Vector2(0, -12 * s) if not factory else Vector2.ZERO
	var l2 = left + up
	var b2 = bottom + up
	var r2 = right + up
	var t2 = top + up
	if factory:
		_poly(img, PackedVector2Array([l2, b2, r2, t2]), roof)
		var ch = Vector2(cx + hw * 0.3, by - (hpx + 10) * s - hh)
		_poly(img, PackedVector2Array([ch + Vector2(-4 * s, 0), ch + Vector2(4 * s, 0), ch + Vector2(4 * s, -26 * s), ch + Vector2(-4 * s, -26 * s)]), Color("6a4a3a"))
	else:
		var m1 = (l2 + b2) / 2.0 + rh
		var m2 = (t2 + r2) / 2.0 + rh
		_poly(img, PackedVector2Array([l2, b2, m1]), wall.darkened(0.15))
		_poly(img, PackedVector2Array([b2, r2, m2, m1]), roof.darkened(0.2))
		_poly(img, PackedVector2Array([l2, m1, m2, t2]), roof)
	# ventanas
	if hpx >= 18:
		var rows = int(hpx / 14)
		for r in rows:
			for k in [0.3, 0.7]:
				var p = left.lerp(bottom, k) + Vector2(0, -(8 + r * 14) * s)
				_poly(img, PackedVector2Array([p, p + Vector2(4 * s, 2 * s), p + Vector2(4 * s, -4 * s), p + Vector2(0, -6 * s)]), Color("f8e8a0"))
				var q = bottom.lerp(right, k) + Vector2(0, -(8 + r * 14) * s)
				_poly(img, PackedVector2Array([q, q + Vector2(4 * s, -2 * s), q + Vector2(4 * s, -8 * s), q + Vector2(0, -6 * s)]), Color("d8c880"))
	img.resize(W / s, H / s, Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(img)

func _tree(kind: int) -> Texture2D:
	var s = 4
	var W = 32 * s
	var H = 48 * s
	var img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx = W / 2.0
	var base = H - 4.0 * s
	_poly(img, PackedVector2Array([Vector2(cx - 2 * s, base), Vector2(cx + 2 * s, base), Vector2(cx + 2 * s, base - 12 * s), Vector2(cx - 2 * s, base - 12 * s)]), Color("5a3a20"))
	match kind:
		2: # pino
			for k in 3:
				var y = base - (10 + k * 9) * s
				var wd = (11 - k * 3) * s
				_poly(img, PackedVector2Array([Vector2(cx - wd, y), Vector2(cx + wd, y), Vector2(cx, y - 16 * s)]), Color("2a5a34").lightened(k * 0.06))
		5: # palmera
			_poly(img, PackedVector2Array([Vector2(cx - 1.5 * s, base), Vector2(cx + 1.5 * s, base), Vector2(cx + 3 * s, base - 30 * s), Vector2(cx, base - 30 * s)]), Color("8a6a40"))
			for a in 6:
				var ang = a * TAU / 6.0
				var tip = Vector2(cx + 1.5 * s, base - 30 * s) + Vector2(cos(ang), sin(ang) * 0.5) * 13 * s
				_poly(img, PackedVector2Array([Vector2(cx + 1.5 * s, base - 31 * s), tip, tip + Vector2(0, 3 * s)]), Color("3a8a3a"))
		4: # arbusto
			_blob(img, Vector2(cx, base - 6 * s), 9 * s, Color("4a7a30"))
		_:
			var col = Color("3d7a2e") if kind == 1 else Color("6a9a3a")
			_blob(img, Vector2(cx, base - 20 * s), 12 * s, col)
			_blob(img, Vector2(cx - 4 * s, base - 24 * s), 7 * s, col.lightened(0.12))
	img.resize(32, 48, Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(img)

func _blob(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y in range(int(c.y - r), int(c.y + r)):
		for x in range(int(c.x - r), int(c.x + r)):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var d = Vector2(x, y).distance_to(c)
			if d < r:
				var shade = col.darkened(clamp((x - c.x + y - c.y) / (r * 3.0), -0.15, 0.3))
				img.set_pixel(x, y, shade)

func _vehicle(col: Color, length: float) -> Texture2D:
	var s = 4
	var W = int(48 * length) * s
	var H = int(36 * length) * s
	var img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c = Vector2(W / 2.0, H * 0.62)
	# caja orientada hacia abajo-izquierda
	var ax = Vector2(-1, 0.5).normalized() * 16 * length * s
	var ay = Vector2(1, 0.5).normalized() * 7 * s
	var up = Vector2(0, -9 * s)
	var p0 = c - ax - ay
	var p1 = c + ax - ay
	var p2 = c + ax + ay
	var p3 = c - ax + ay
	_poly(img, PackedVector2Array([p3, p2, p2 + up, p3 + up]), col.darkened(0.3))
	_poly(img, PackedVector2Array([p1, p2, p2 + up, p1 + up]), col.darkened(0.1))
	_poly(img, PackedVector2Array([p0 + up, p1 + up, p2 + up, p3 + up]), col.lightened(0.2))
	img.resize(W / s, H / s, Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(img)
