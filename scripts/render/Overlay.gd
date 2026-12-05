extends Node2D
## Cursor, previsualización de construcción, área de captación y ruta del vehículo seleccionado.

var world: World
var hover = Vector2i(-1, -1)
var preview_tiles: Array = []
var preview_ok = true
var area = Rect2i()          # área de captación a mostrar
var footprint = Rect2i()     # huella del objeto a construir
var route: Array = []         # puntos de rejilla de la ruta seleccionada
var highlight_rect = Rect2i()

func _process(_d: float) -> void:
	queue_redraw()

func _tile_poly(x: int, y: int, inset := 0.0) -> PackedVector2Array:
	var hh = float(world.height[world.idx(x, y)])
	return PackedVector2Array([
		Iso.to_screen(x + inset, y + inset, hh), Iso.to_screen(x + 1 - inset, y + inset, hh),
		Iso.to_screen(x + 1 - inset, y + 1 - inset, hh), Iso.to_screen(x + inset, y + 1 - inset, hh)])

func _draw() -> void:
	if world == null:
		return
	if area.size.x > 0:
		var r = area.intersection(Rect2i(0, 0, world.w, world.h))
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				draw_colored_polygon(_tile_poly(x, y), Color(0.3, 0.7, 1.0, 0.13))
	if highlight_rect.size.x > 0:
		var r2 = highlight_rect.intersection(Rect2i(0, 0, world.w, world.h))
		for y in range(r2.position.y, r2.end.y):
			for x in range(r2.position.x, r2.end.x):
				var poly = _tile_poly(x, y)
				poly.append(poly[0])
				draw_polyline(poly, Color(1, 0.9, 0.2, 0.9), 2.0)
	var col = Color(0.3, 1.0, 0.4, 0.35) if preview_ok else Color(1.0, 0.3, 0.3, 0.35)
	for t in preview_tiles:
		if world.inside_v(t):
			draw_colored_polygon(_tile_poly(t.x, t.y, 0.06), col)
	if footprint.size.x > 0:
		var fr = footprint.intersection(Rect2i(0, 0, world.w, world.h))
		for y in range(fr.position.y, fr.end.y):
			for x in range(fr.position.x, fr.end.x):
				draw_colored_polygon(_tile_poly(x, y, 0.04), col)
	if world.inside_v(hover):
		var poly = _tile_poly(hover.x, hover.y)
		poly.append(poly[0])
		draw_polyline(poly, Color(1, 1, 1, 0.85), 1.5)
	if route.size() >= 2:
		var pts = PackedVector2Array()
		for g in route:
			var ti = world.idx(clamp(int(g.x), 0, world.w - 1), clamp(int(g.y), 0, world.h - 1))
			pts.append(Iso.to_screen(g.x, g.y, world.height[ti] + 0.5))
		draw_polyline(pts, Color(1, 0.85, 0.2, 0.8), 2.5)
		for p in pts:
			draw_circle(p, 5, Color(1, 0.85, 0.2, 0.9))
