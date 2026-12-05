extends Node2D
## Edificios (casas, industrias, estaciones, depósitos) como sprites ordenados por Y.
## Los vehículos también se añaden aquí para que se ordenen con los edificios.

var world: World
var renderer
var sprites = {}   # idx ancla -> {key, node}

func _ready() -> void:
	y_sort_enabled = true

func setup(w: World, r) -> void:
	world = w
	renderer = r
	for s in sprites.values():
		s.node.queue_free()
	sprites.clear()
	if not world.tiles_changed.is_connected(_on_changed):
		world.tiles_changed.connect(_on_changed)
	_on_changed(Rect2i(0, 0, world.w, world.h))

func refresh_all() -> void:
	_on_changed(Rect2i(0, 0, world.w, world.h))

func _on_changed(r: Rect2i) -> void:
	var rr = r.grow(4).intersection(Rect2i(0, 0, world.w, world.h))
	for y in range(rr.position.y, rr.end.y):
		for x in range(rr.position.x, rr.end.x):
			_update_tile(x, y)

func station_sprite_key(stype: String, rail_t: int) -> String:
	var era: int = Game.era
	match stype:
		"road_stop":
			return "st_coach_stop" if era <= 1 else ("st_bus_station" if era <= 3 else "st_bus_modern")
		"rail_station":
			if rail_t > 0:
				var fam: String = Defs.RAILS[rail_t].family
				if fam == "maglev": return "st_maglev"
				if fam == "hyperloop": return "st_hyperloop"
				if fam == "monorail": return "st_monorail"
			return "st_rail_old" if era <= 1 else ("st_rail_mid" if era <= 3 else "st_rail_modern")
		"dock":
			return "st_dock_old" if era <= 1 else "st_dock_modern"
	return "st_" + stype

func _desired(x: int, y: int) -> Dictionary:
	## Qué sprite debe anclarse en esta casilla (o vacío)
	var i = world.idx(x, y)
	var k: int = world.obj_kind[i]
	var hh = float(world.height[i])
	match k:
		World.K.HOUSE:
			var hs = world.houses.get(i)
			if hs:
				return {"key": hs.key, "tiles": 1, "pos": Iso.to_screen(x + 0.94, y + 0.94, hh), "scale": 0.88}
		World.K.INDUSTRY:
			var ind = world.industry_at(i)
			if ind and ind.pos == Vector2i(x, y):
				var end = ind.pos + ind.size
				return {"key": "ind_" + ind.type, "tiles": ind.size.x, "pos": Iso.to_screen(end.x, end.y, hh), "scale": 1.0}
		World.K.STATION:
			var st = world.station_at(i)
			if st:
				for pt in st.parts:
					if pt.rect.position == Vector2i(x, y):
						var mode: String = Defs.STATIONS[pt.type].mode
						var key = station_sprite_key(pt.type, world.rail_type[i])
						if mode == "road" or mode == "rail":
							# edificio pequeño a un lado de la vía
							var side = Vector2(0.0, -0.32) if world.road[i] == 10 or world.rail[i] == 10 else Vector2(-0.32, 0.0)
							return {"key": key, "tiles": 1, "pos": Iso.to_screen(x + 0.5 + side.x + 0.3, y + 0.5 + side.y + 0.3, hh), "scale": 0.62}
						var end2: Vector2i = pt.rect.end
						return {"key": key, "tiles": pt.rect.size.x, "pos": Iso.to_screen(end2.x, end2.y, hh), "scale": 1.0}
		World.K.DEPOT:
			var dep = world.depots.get(i)
			if dep:
				var keys = {"road_depot": "dep_road", "rail_depot": "dep_rail", "shipyard": "dep_ship"}
				return {"key": keys[dep.type], "tiles": 1, "pos": Iso.to_screen(x + 1, y + 1, hh), "scale": 0.95}
	return {}

func _update_tile(x: int, y: int) -> void:
	var i = world.idx(x, y)
	var want = _desired(x, y)
	var cur = sprites.get(i)
	if want.is_empty():
		if cur:
			cur.node.queue_free()
			sprites.erase(i)
		return
	if cur and cur.key == want.key and cur.node.position == want.pos:
		return
	if cur:
		cur.node.queue_free()
	var spr = Sprite2D.new()
	var tex: Texture2D = Art.tex(want.key)
	spr.texture = tex
	spr.centered = false
	var target_w: float = 64.0 * want.tiles * want.scale * (1.0 if not Art.has_real(want.key) else 1.04)
	var sc = target_w / tex.get_width()
	spr.scale = Vector2(sc, sc)
	spr.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height())
	spr.position = want.pos
	add_child(spr)
	sprites[i] = {"key": want.key, "node": spr}
