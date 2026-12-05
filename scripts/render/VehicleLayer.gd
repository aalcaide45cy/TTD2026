extends Node
## Crea y actualiza los sprites de los vehículos (dentro de la capa de objetos ordenada).

var objects: Node2D
var views = {}   # vehicle -> {sprites:[Sprite2D], shadow}
var selected = null

func setup(obj_layer: Node2D) -> void:
	objects = obj_layer
	for v in views.keys():
		_remove(v)
	views.clear()
	if not Game.vehicle_added.is_connected(_add):
		Game.vehicle_added.connect(_add)
		Game.vehicle_removed.connect(_remove)
	for v in Game.vehicles:
		_add(v)

func _sprite_for(key: String, width_px: float) -> Sprite2D:
	var s = Sprite2D.new()
	var tex: Texture2D = Art.tex(key)
	s.texture = tex
	var sc = width_px / tex.get_width()
	s.scale = Vector2(sc, sc)
	s.offset = Vector2(0, -tex.get_height() * 0.28)
	objects.add_child(s)
	return s

func _add(v) -> void:
	if views.has(v) or objects == null:
		return
	var d: Dictionary = v.vdef()
	var sprites = []
	var widths = {"road": 34.0, "rail": 44.0, "water": 70.0, "air": 64.0}
	var w: float = widths[v.mode]
	if v.mode == "water" and d.cap > 300:
		w = 92.0
	if v.mode == "air" and d.air in ["heli", "drone"]:
		w = 40.0
	if v.mode == "air" and d.air == "large":
		w = 84.0
	sprites.append(_sprite_for("veh_" + v.def_id, w))
	if v.mode == "rail":
		if d.kind == "engine":
			for wid in v.wagons:
				var key: String = "veh_" + wid
				if d.family in ["maglev", "monorail"]:
					key = "veh_%s_car" % v.def_id
				sprites.append(_sprite_for(key, 40.0))
		elif d.kind == "unit" and d.family != "hyperloop":
			for k in 3:
				sprites.append(_sprite_for("veh_" + v.def_id, 44.0))
	var shadow = null
	if v.mode == "air":
		shadow = Polygon2D.new()
		var pts = PackedVector2Array()
		for a in 12:
			pts.append(Vector2(cos(a * TAU / 12.0) * 14, sin(a * TAU / 12.0) * 5))
		shadow.polygon = pts
		shadow.color = Color(0, 0, 0, 0.25)
		objects.add_child(shadow)
	views[v] = {"sprites": sprites, "shadow": shadow}

func _remove(v) -> void:
	var vw = views.get(v)
	if vw == null:
		return
	for s in vw.sprites:
		s.queue_free()
	if vw.shadow:
		vw.shadow.queue_free()
	views.erase(v)

func _process(_delta: float) -> void:
	for v in views.keys():
		var vw: Dictionary = views[v]
		var sprites: Array = vw.sprites
		var spacing = 0.62
		for k in sprites.size():
			var info: Array = v.point_back(k * spacing) if k > 0 else v.world_pos()
			var g: Vector2 = info[0]
			var hh: float = info[1]
			var hidden: bool = info[2]
			var spr: Sprite2D = sprites[k]
			# carril derecho en carretera
			var hd: Vector2 = v.heading
			if k > 0:
				var ahead: Array = v.point_back((k - 1) * spacing) if k > 1 else v.world_pos()
				var dd: Vector2 = ahead[0] - g
				if dd.length() > 0.01:
					hd = dd.normalized()
			if v.mode == "road":
				g += Vector2(-hd.y, hd.x) * 0.14
			var p = Iso.to_screen(g.x, g.y, hh)
			if v.mode == "water":
				p.y += sin(Time.get_ticks_msec() / 400.0 + v.id) * 1.0
			spr.position = p
			spr.visible = not hidden
			var sdir = Vector2(hd.x - hd.y, (hd.x + hd.y) * 0.5)
			spr.flip_h = sdir.x * sdir.y > 0.0
			spr.modulate = Color(1.3, 1.3, 0.8) if v == selected else Color.WHITE
			if v.mode == "air" and k == 0:
				var ground = v.world.height[v.world.idx(clamp(int(g.x), 0, v.world.w - 1), clamp(int(g.y), 0, v.world.h - 1))]
				var gp = Iso.to_screen(g.x, g.y, ground)
				if vw.shadow:
					vw.shadow.position = gp
					vw.shadow.visible = v.state == "flying"
				# los aviones en vuelo siempre por encima
				spr.z_index = 5 if v.state == "flying" else 0
