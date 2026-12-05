extends Node2D
## Puentes y bocas de túnel.

var world: World

func setup(w: World) -> void:
	world = w
	if not world.network_changed.is_connected(queue_redraw):
		world.network_changed.connect(queue_redraw)
	queue_redraw()

func _draw() -> void:
	if world == null:
		return
	var items = []
	for key in world.links.keys():
		var a: int = key / 4
		var l: Dictionary = world.links[key]
		if a < l.to:
			items.append([a, key % 4, l])
	items.sort_custom(func(p, q):
		var pa: Vector2i = world.xy(p[0])
		var qa: Vector2i = world.xy(q[0])
		return pa.x + pa.y < qa.x + qa.y)
	for it in items:
		var l: Dictionary = it[2]
		if l.kind == "bridge":
			_bridge(it[0], it[1], l)
		else:
			_tunnel(it[0], it[1], l)

func _bridge(a: int, d: int, l: Dictionary) -> void:
	var pa = world.xy(a)
	var pb = world.xy(l.to)
	var deck = float(world.height[a])
	var dir = Vector2(Defs.DIRS[d])
	var perp = Vector2(-dir.y, dir.x)
	var bd: Dictionary = Defs.BRIDGES[l.type]
	var ca = Vector2(pa) + Vector2(0.5, 0.5) + dir * 0.5
	var cb = Vector2(pb) + Vector2(0.5, 0.5) - dir * 0.5
	var half = 0.30
	var col: Color = bd.color
	var steps = l.len
	# pilares
	for k in range(1, steps):
		var g = Vector2(pa) + Vector2(0.5, 0.5) + dir * k
		var ti = world.idx(int(g.x), int(g.y))
		var ground = float(world.height[ti])
		var top = Iso.to_screen(g.x, g.y, deck - 0.3)
		var bot = Iso.to_screen(g.x, g.y, ground)
		draw_line(top, bot, col.darkened(0.35), 5.0)
	# tablero
	var lift = 0.0
	var p1 = Iso.to_screen(ca.x + perp.x * half, ca.y + perp.y * half, deck)
	var p2 = Iso.to_screen(cb.x + perp.x * half, cb.y + perp.y * half, deck)
	var p3 = Iso.to_screen(cb.x - perp.x * half, cb.y - perp.y * half, deck)
	var p4 = Iso.to_screen(ca.x - perp.x * half, ca.y - perp.y * half, deck)
	var thick = Vector2(0, 5)
	draw_colored_polygon(PackedVector2Array([p4, p3, p3 + thick, p4 + thick]), col.darkened(0.3))
	draw_colored_polygon(PackedVector2Array([p2, p3, p3 + thick, p2 + thick]), col.darkened(0.45))
	var surf = Color("4c4f55") if l.mode == "road" else Color("8a8070")
	if l.mode == "road" and l.ttype > 0:
		surf = Defs.ROADS[l.ttype].color
	draw_colored_polygon(PackedVector2Array([p1, p2, p3, p4]), surf)
	if l.mode == "rail":
		for s in [-0.11, 0.11]:
			var r1 = Iso.to_screen(ca.x + perp.x * s, ca.y + perp.y * s, deck)
			var r2 = Iso.to_screen(cb.x + perp.x * s, cb.y + perp.y * s, deck)
			draw_line(r1, r2, Color("d0d0d8"), 1.2)
	# barandillas / estructura según tipo
	var rail_h = 1.0
	for s in [-half, half]:
		var r1 = Iso.to_screen(ca.x + perp.x * s, ca.y + perp.y * s, deck + rail_h)
		var r2 = Iso.to_screen(cb.x + perp.x * s, cb.y + perp.y * s, deck + rail_h)
		draw_line(r1, r2, col, 1.5)
	if l.type == 2: # hierro: celosía
		for k in range(0, steps * 2):
			var f = k / float(steps * 2)
			var g1 = ca.lerp(cb, f) + perp * half
			var g2 = ca.lerp(cb, f + 0.5 / steps) + perp * half
			draw_line(Iso.to_screen(g1.x, g1.y, deck), Iso.to_screen(g2.x, g2.y, deck + 2.5), col, 1.0)
	elif l.type >= 4: # colgante: torres y cables
		var mid = steps / 2.0
		for t in [0.25, 0.75]:
			var g = ca.lerp(cb, t)
			for s in [-half, half]:
				var base = Iso.to_screen(g.x + perp.x * s, g.y + perp.y * s, deck)
				draw_line(base, base + Vector2(0, -36), col, 3.0)
		for s in [-half, half]:
			var pts = PackedVector2Array()
			for k in 21:
				var f = k / 20.0
				var g = ca.lerp(cb, f)
				var sag: float = 4.5 - abs(sin((f - 0.25) * PI * 2.0)) * 3.5 if f > 0.25 and f < 0.75 else 4.5 * (1.0 - abs(f - (0.25 if f <= 0.25 else 0.75)) * 4.0)
				pts.append(Iso.to_screen(g.x + perp.x * s, g.y + perp.y * s, deck + max(sag, 0.5)))
			draw_polyline(pts, Color(col, 0.9), 1.0)

func _tunnel(a: int, d: int, l: Dictionary) -> void:
	for e in [[a, d], [l.to, Defs.opposite(d)]]:
		var t: int = e[0]
		var p = world.xy(t)
		var dir = Vector2(Defs.DIRS[e[1]])
		var hh = float(world.height[t])
		var c = Vector2(p) + Vector2(0.5, 0.5) + dir * 0.45
		var perp = Vector2(-dir.y, dir.x)
		var pts = PackedVector2Array()
		for k in 13:
			var ang = PI * k / 12.0
			var g = c + perp * cos(ang) * 0.32
			pts.append(Iso.to_screen(g.x, g.y, hh + sin(ang) * 2.6))
		var outer = PackedVector2Array()
		for k in 13:
			var ang = PI * k / 12.0
			var g = c + perp * cos(ang) * 0.42
			outer.append(Iso.to_screen(g.x, g.y, hh + sin(ang) * 3.2))
		draw_colored_polygon(outer, Color("807868"))
		draw_colored_polygon(pts, Color("141414"))
