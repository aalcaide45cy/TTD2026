extends Node2D
## Un trozo del mapa. Dibuja terreno, vías, carreteras, andenes y árboles.

var renderer
var rect: Rect2i
const LIGHT := Vector3(-0.55, -0.35, 0.76)

func _ready() -> void:
	# Limitar el área visible para que Godot no dibuje chunks fuera de pantalla
	pass

func _draw() -> void:
	var world: World = renderer.world
	if world == null:
		return
	var tiles = []
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			tiles.append(Vector2i(x, y))
	tiles.sort_custom(func(a, b): return a.x + a.y < b.x + b.y)
	for t in tiles:
		_draw_terrain(world, t.x, t.y)
	for t in tiles:
		_draw_infra(world, t.x, t.y)
	for t in tiles:
		var i: int = t.y * world.w + t.x
		if world.trees[i] > 0 and world.obj_kind[i] == World.K.NONE:
			_draw_tree(world, t.x, t.y, world.trees[i])

func _hash(x: int, y: int) -> float:
	var n = x * 374761393 + y * 668265263
	n = (n ^ (n >> 13)) * 1274126177
	return float(n & 0xffff) / 65535.0

func _corner(x: int, y: int) -> Vector2:
	return Iso.to_screen(x, y, renderer.ch(x, y))

func _shade(col: Color, a: Vector3, b: Vector3, c: Vector3) -> Color:
	var n = (b - a).cross(c - a).normalized()
	if n.z < 0:
		n = -n
	var l = n.dot(LIGHT.normalized())
	return col * clamp(0.72 + l * 0.38, 0.7, 1.1)

func _draw_terrain(world: World, x: int, y: int) -> void:
	var i = y * world.w + x
	var t: int = world.terrain[i]
	var hh = float(world.height[i])
	var base: Color = renderer.TERRAIN_COLORS.get(t, Color.MAGENTA)
	var v = _hash(x, y)
	if t == World.T.WATER:
		var deep = 0.0
		for d in 4:
			var n = world.neighbor(i, d)
			if n >= 0 and not world.is_water(n):
				deep -= 0.08
		var col = base.lightened(0.04 * v + max(deep, -0.2) * -0.6)
		var pts = PackedVector2Array([Iso.to_screen(x, y), Iso.to_screen(x + 1, y), Iso.to_screen(x + 1, y + 1), Iso.to_screen(x, y + 1)])
		draw_colored_polygon(pts, col)
		if v > 0.7:
			var c = Iso.to_screen(x + 0.5, y + 0.5)
			draw_line(c + Vector2(-6, 0), c + Vector2(6, 0), Color(1, 1, 1, 0.18), 1.0)
		return
	base = base.lightened((v - 0.5) * 0.08)
	var hN: float = renderer.ch(x, y)
	var hE: float = renderer.ch(x + 1, y)
	var hS: float = renderer.ch(x + 1, y + 1)
	var hW: float = renderer.ch(x, y + 1)
	hh = lerpf((hN + hE + hS + hW) * 0.25, hh, 0.5)
	var c3 = Vector3(x + 0.5, y + 0.5, hh * 0.5)
	var N3 = Vector3(x, y, hN * 0.5)
	var E3 = Vector3(x + 1, y, hE * 0.5)
	var S3 = Vector3(x + 1, y + 1, hS * 0.5)
	var W3 = Vector3(x, y + 1, hW * 0.5)
	var cs = Iso.to_screen(x + 0.5, y + 0.5, hh)
	var ns = Iso.to_screen(x, y, hN)
	var es = Iso.to_screen(x + 1, y, hE)
	var ss = Iso.to_screen(x + 1, y + 1, hS)
	var ws = Iso.to_screen(x, y + 1, hW)
	draw_colored_polygon(PackedVector2Array([ns, es, cs]), _shade(base, N3, E3, c3))
	draw_colored_polygon(PackedVector2Array([es, ss, cs]), _shade(base, E3, S3, c3))
	draw_colored_polygon(PackedVector2Array([ss, ws, cs]), _shade(base, S3, W3, c3))
	draw_colored_polygon(PackedVector2Array([ws, ns, cs]), _shade(base, W3, N3, c3))
	if t == World.T.FARMLAND:
		var stripe = base.darkened(0.18)
		for k in range(1, 4):
			var f = k / 4.0
			draw_line(ns.lerp(ws, f), es.lerp(ss, f), stripe, 1.0)
	elif t == World.T.GRASS and v > 0.82:
		draw_circle(cs + Vector2((v - 0.9) * 40, 2), 1.5, Color(0.95, 0.9, 0.5, 0.7))
	if renderer.show_grid:
		draw_polyline(PackedVector2Array([ns, es, ss, ws, ns]), Color(0, 0, 0, 0.12), 1.0)

# ------------------------------------------------------------ infraestructura
func _edge_mid(world: World, i: int, x: int, y: int, d: int) -> Vector3:
	## Punto medio del borde en dirección d (x,y,h)
	var off: Vector2 = [Vector2(0.5, 0), Vector2(1, 0.5), Vector2(0.5, 1), Vector2(0, 0.5)][d]
	var hh = float(world.height[i])
	var n = world.neighbor(i, d)
	var l = world.link_from(i, d)
	if n >= 0 and l == null:
		hh = (hh + world.height[n]) * 0.5
	return Vector3(x + off.x, y + off.y, hh)

func _p(v: Vector3) -> Vector2:
	return Iso.to_screen(v.x, v.y, v.z)

func _quad(a: Vector3, b: Vector3, half: float, col: Color, lift := 0.0) -> void:
	var dir = Vector2(b.x - a.x, b.y - a.y).normalized()
	var perp = Vector3(-dir.y, dir.x, 0) * half
	var la = Vector3(0, 0, lift)
	draw_colored_polygon(PackedVector2Array([_p(a + perp + la), _p(b + perp + la), _p(b - perp + la), _p(a - perp + la)]), col)

func _diamond(c: Vector3, half: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([_p(c + Vector3(-half, -half, 0)), _p(c + Vector3(half, -half, 0)), _p(c + Vector3(half, half, 0)), _p(c + Vector3(-half, half, 0))]), col)

func _draw_infra(world: World, x: int, y: int) -> void:
	var i = y * world.w + x
	var k: int = world.obj_kind[i]
	var hh = float(world.height[i])
	var c = Vector3(x + 0.5, y + 0.5, hh)
	# plataformas de estación
	if k == World.K.STATION:
		var st = world.station_at(i)
		if st:
			var part_type = _part_type(st, Vector2i(x, y))
			var mode: String = Defs.STATIONS[part_type].mode
			if mode == "air":
				_diamond(c, 0.5, Color("5a5e62"))
				if (x + y) % 2 == 0:
					_diamond(c, 0.08, Color("f0e060"))
			elif mode == "water":
				_diamond(c, 0.5, Color("8a6a48"))
				_diamond(c, 0.42, Color("a5845c"))
			elif mode == "rail":
				_diamond(c, 0.5, Color("b8b0a0"))
			elif mode == "road":
				_diamond(c, 0.5, Color("a8a49a"))
	if k == World.K.DEPOT:
		_diamond(c, 0.48, Color("7a6a58"))
	if world.road[i] != 0:
		_draw_road(world, i, x, y, c)
	if world.rail[i] != 0:
		_draw_rail(world, i, x, y, c)

func _part_type(st, p: Vector2i) -> String:
	for pt in st.parts:
		if pt.rect.has_point(p):
			return pt.type
	return st.type

func _draw_road(world: World, i: int, x: int, y: int, c: Vector3) -> void:
	var rt: int = max(1, world.road_type[i])
	var rd: Dictionary = Defs.ROADS[rt]
	var half: float = rd.width * 0.5
	var col: Color = rd.color
	var edge = col.darkened(0.25)
	var bits: int = world.road[i]
	var mids = []
	for d in 4:
		if bits & Defs.DIR_BITS[d]:
			mids.append([d, _edge_mid(world, i, x, y, d)])
	# borde
	for m in mids:
		_quad(c, m[1], half + 0.04, edge)
	_diamond(c, half + 0.04, edge)
	for m in mids:
		_quad(c, m[1], half, col)
	_diamond(c, half, col)
	# marcas
	if rt >= 3:
		var line_col = Color(1, 1, 1, 0.75) if rt != 5 else Color(0.4, 0.9, 1.0, 0.9)
		for m in mids:
			var a: Vector3 = c.lerp(m[1], 0.25)
			var b: Vector3 = c.lerp(m[1], 0.75)
			draw_line(_p(a), _p(b), line_col, 1.0)
		if rt >= 4:
			for m in mids:
				var dir = Vector2(m[1].x - c.x, m[1].y - c.y).normalized()
				var perp = Vector3(-dir.y, dir.x, 0) * (half - 0.06)
				draw_line(_p(c + perp), _p(m[1] + perp), Color(1, 0.85, 0.3, 0.8), 1.0)
				draw_line(_p(c - perp), _p(m[1] - perp), Color(1, 0.85, 0.3, 0.8), 1.0)
	elif rt == 2:
		for m in mids:
			for f in [0.3, 0.6, 0.9]:
				var p: Vector3 = c.lerp(m[1], f)
				draw_circle(_p(p), 1.0, col.darkened(0.2))

func _draw_rail(world: World, i: int, x: int, y: int, c: Vector3) -> void:
	var rt: int = max(1, world.rail_type[i])
	var rd: Dictionary = Defs.RAILS[rt]
	var bits: int = world.rail[i]
	var mids = []
	for d in 4:
		if bits & Defs.DIR_BITS[d]:
			mids.append([d, _edge_mid(world, i, x, y, d)])
	var segs = []
	# Una curva (dos direcciones perpendiculares) se dibuja como arco suave
	if mids.size() == 1:
		segs.append([c, mids[0][1]])
	else:
		for m in mids:
			segs.append([c, m[1]])
	match rd.family:
		"rail":
			var tie_col = Color("6a4a2a") if rt <= 2 else Color("a8a49c")
			var bal = Color("8a8070") if rt <= 2 else Color("9c9890")
			for s in segs:
				_quad(s[0], s[1], 0.22, bal)
			_diamond(c, 0.22, bal)
			for s in segs:
				for f in [0.1, 0.35, 0.6, 0.85]:
					var p: Vector3 = s[0].lerp(s[1], f)
					var dir = Vector2(s[1].x - s[0].x, s[1].y - s[0].y).normalized()
					var perp = Vector3(-dir.y, dir.x, 0) * 0.19
					var along = Vector3(dir.x, dir.y, 0) * 0.04
					draw_colored_polygon(PackedVector2Array([_p(p + perp - along), _p(p + perp + along), _p(p - perp + along), _p(p - perp - along)]), tie_col)
			var rail_col = Color("d0d0d8") if rt >= 2 else Color("9a9aa0")
			for s in segs:
				var dir = Vector2(s[1].x - s[0].x, s[1].y - s[0].y).normalized()
				var perp = Vector3(-dir.y, dir.x, 0) * 0.11
				draw_line(_p(s[0] + perp), _p(s[1] + perp), rail_col, 1.2)
				draw_line(_p(s[0] - perp), _p(s[1] - perp), rail_col, 1.2)
			if rd.electric:
				var pole = c + Vector3(0.32, 0.32, 0)
				draw_line(_p(pole), _p(pole + Vector3(0, 0, 3.0)), Color("505058"), 1.5)
				for s in segs:
					draw_line(_p(s[0] + Vector3(0, 0, 2.6)), _p(s[1] + Vector3(0, 0, 2.6)), Color(0.2, 0.2, 0.25, 0.6), 1.0)
		"monorail":
			for s in segs:
				_quad(s[0], s[1], 0.10, Color("707880"), 1.6)
				_quad(s[0], s[1], 0.08, Color("c8ccd2"), 1.8)
			draw_line(_p(c), _p(c + Vector3(0, 0, 1.6)), Color("606870"), 3.0)
		"maglev":
			for s in segs:
				_quad(s[0], s[1], 0.26, Color("b8bcc4"), 0.4)
				_quad(s[0], s[1], 0.06, Color("3a7ad0"), 0.45)
			_diamond(c + Vector3(0, 0, 0.4), 0.26, Color("b8bcc4"))
		"hyperloop":
			draw_line(_p(c), _p(c + Vector3(0, 0, 2.0)), Color("707070"), 4.0)
			for s in segs:
				_quad(s[0], s[1], 0.22, Color("8a9098"), 2.0)
				_quad(s[0], s[1], 0.12, Color("e4e8ee"), 2.3)
				_quad(s[0], s[1], 0.03, Color("ffffff"), 2.5)

func _draw_tree(world: World, x: int, y: int, kind: int) -> void:
	var i = y * world.w + x
	var tex: Texture2D = Art.tex("tree_%d" % kind)
	var v = _hash(x, y)
	var p = Iso.to_screen(x + 0.5 + (v - 0.5) * 0.3, y + 0.5 + (_hash(y, x) - 0.5) * 0.3, world.height[i])
	var scale = 0.85 + v * 0.35
	var tw = 30.0 * scale
	var th = tw * tex.get_height() / tex.get_width()
	draw_texture_rect(tex, Rect2(p.x - tw / 2.0, p.y - th + 3, tw, th), false)
