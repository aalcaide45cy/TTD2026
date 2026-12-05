class_name Vehicle
extends RefCounted
## Vehículo de cualquier modo. La simulación avanza con update(dt).

var id = 0
var def_id = ""
var name = ""
var mode = ""
var wagons: Array = []      # ids de vagón (solo tren)
var cargo = "passengers"
var capacity = 0
var load = 0
var cargo_src = -1
var cargo_src_pos = Vector2.ZERO
var cargo_day = 0
var orders: Array = []      # [{station:int, full:bool, unload:bool}]
var cur_order = 0
var state = "stopped"      # stopped, moving, loading, lost, flying
var path: Array = []
var path_i = 0
var seg_t = 0.0
var trail: Array = []
var tile = -1              # casilla actual (inicio del segmento)
var net_version = -1
var wait = 0.0
var age_days = 0
var profit_year = 0.0
var profit_last = 0.0
var income_total = 0.0
var lost_days = 0
var announced_old = false
var air_from = Vector2.ZERO
var air_to = Vector2.ZERO
var air_t = 0.0
var air_len = 1.0
var air_pos = Vector2.ZERO
var heading = Vector2(1, 0)  # dirección en rejilla
var hidden = false
var world: World

func vdef() -> Dictionary:
	return Defs.VEHICLES[def_id]

func max_speed_kmh() -> float:
	var s: float = vdef().get("speed", 30)
	if mode == "rail" and vdef().kind == "engine":
		var mw: int = vdef().wagons
		s *= clamp(1.0 - 0.15 * float(wagons.size()) / max(1, mw), 0.8, 1.0)
	return s

func compute_capacity() -> void:
	var d = vdef()
	if mode == "rail" and d.kind == "engine":
		capacity = 0
		var mult = 1.0
		match d.family:
			"monorail": mult = 1.15
			"maglev": mult = 1.35
		for wid in wagons:
			capacity += int(Defs.VEHICLES[wid].cap * mult)
	else:
		capacity = d.get("cap", 0)

func value() -> float:
	var price = float(vdef().price)
	for wid in wagons:
		price += Defs.VEHICLES[wid].price
	var life: float = vdef().get("life", 20) * 365.0
	return price * clamp(1.0 - 0.8 * age_days / life, 0.15, 1.0)

func running_cost_year() -> float:
	var r = float(vdef().run)
	for wid in wagons:
		r += Defs.VEHICLES[wid].run
	return r

# ------------------------------------------------------------ órdenes
func current_station():
	if orders.is_empty():
		return null
	cur_order = cur_order % orders.size()
	return world.stations.get(orders[cur_order].station)

func goals_for_station(st) -> Array:
	if st == null:
		return []
	match mode:
		"road", "rail":
			return st.tiles_for_mode(mode)
		"water":
			return st.water_berths()
	return []

func start() -> void:
	if orders.size() < 1:
		state = "stopped"
		return
	_go_next()

func _go_next() -> void:
	var st = current_station()
	if st == null:
		# estación eliminada: quitar orden
		if not orders.is_empty():
			orders.remove_at(cur_order % orders.size())
		if orders.is_empty():
			state = "stopped"
			return
		st = current_station()
	if mode == "air":
		air_from = air_pos
		air_to = st.center()
		air_len = max(0.5, air_from.distance_to(air_to))
		air_t = 0.0
		state = "flying"
		return
	_plan(st)

func _plan(st) -> void:
	var goals = goals_for_station(st)
	path = Pathfinder.find(world, mode, tile, goals, vdef())
	path_i = 0
	seg_t = 0.0
	net_version = world.network_version
	if path.is_empty():
		if state != "lost":
			lost_days = 0
		state = "lost"
		wait = 2.0 * Defs.DAY_SECONDS
	else:
		state = "moving"

# ------------------------------------------------------------ geometría
func tile_center(i: int) -> Vector2:
	var p = world.xy(i)
	return Vector2(p.x + 0.5, p.y + 0.5)

func seg_len(a: int, b: int) -> float:
	return tile_center(a).distance_to(tile_center(b))

func _is_tunnel(a: int, b: int) -> bool:
	if mode == "water":
		return false
	var d = world.dir_between(world.xy(a), world.xy(a) + _dir_sign(a, b))
	if d < 0:
		return false
	var l = world.link_from(a, d)
	return l != null and l.to == b and l.kind == "tunnel"

func _dir_sign(a: int, b: int) -> Vector2i:
	var pa = world.xy(a)
	var pb = world.xy(b)
	return Vector2i(signi(pb.x - pa.x), signi(pb.y - pa.y))

## Punto a lo largo de un segmento: [pos rejilla, altura, oculto]
func seg_point(a: int, b: int, f: float) -> Array:
	var ca = tile_center(a)
	var cb = tile_center(b)
	var p = ca.lerp(cb, f)
	var ha = float(world.height[a])
	var hb = float(world.height[b])
	var hh = lerpf(ha, hb, f)
	if mode == "water":
		hh = 0.0
	var hid = false
	if f > 0.05 and f < 0.95 and _is_tunnel(a, b):
		hid = true
	return [p, hh, hid]

## Posición actual (y la de los vagones si dist>0)
func point_back(dist: float) -> Array:
	if mode == "air":
		return [air_pos, 0.0, false]
	if path.size() >= 2 and path_i < path.size() - 1:
		var a: int = path[path_i]
		var b: int = path[path_i + 1]
		var l = seg_len(a, b)
		if seg_t >= dist:
			return seg_point(a, b, (seg_t - dist) / l)
		dist -= seg_t
		var cur = a
		for k in range(trail.size() - 1, -1, -1):
			var prev: int = trail[k]
			var sl = seg_len(prev, cur)
			if dist <= sl:
				return seg_point(prev, cur, 1.0 - dist / sl)
			dist -= sl
			cur = prev
		return seg_point(cur, cur, 0.0)
	var t = tile if tile >= 0 else 0
	var cur2 = t
	for k in range(trail.size() - 1, -1, -1):
		var prev: int = trail[k]
		var sl = seg_len(prev, cur2)
		if dist <= sl:
			return seg_point(prev, cur2, 1.0 - dist / sl)
		dist -= sl
		cur2 = prev
	return seg_point(cur2, cur2, 0.0)

# ------------------------------------------------------------ actualización
func update(dt: float) -> void:
	match state:
		"moving":
			_move(dt)
		"loading":
			wait -= dt
			if wait <= 0:
				_finish_loading()
		"lost":
			wait -= dt
			if wait <= 0:
				var st = current_station()
				_plan(st)
				if state == "lost":
					lost_days += 2
					if lost_days == 20:
						Game.news("%s no encuentra ruta hasta su destino." % name, "warn")
		"flying":
			_fly(dt)

func _speed_tiles() -> float:
	var s = max_speed_kmh()
	if mode == "road" and tile >= 0:
		var rt = world.road_type[tile]
		if rt > 0:
			s = min(s, Defs.ROADS[rt].speed)
	elif mode == "rail" and tile >= 0:
		var rt = world.rail_type[tile]
		if rt > 0:
			s = min(s, Defs.RAILS[rt].speed)
	if path.size() >= 2 and path_i < path.size() - 1:
		var a: int = path[path_i]
		var b: int = path[path_i + 1]
		var d = world.dir_between(world.xy(a), world.xy(a) + _dir_sign(a, b))
		if d >= 0 and mode != "water":
			var l = world.link_from(a, d)
			if l != null and l.to == b and l.kind == "bridge":
				s = min(s, Defs.BRIDGES[l.type].speed)
	# frenar al llegar
	if path.size() >= 2 and path_i >= path.size() - 2:
		var a2: int = path[path_i]
		var b2: int = path[path_i + 1]
		var remaining = seg_len(a2, b2) - seg_t
		if remaining < 0.6:
			s = max(s * 0.5, 8)
	return max(s, 5) * Defs.KMH_TO_TILES

func _move(dt: float) -> void:
	if path.size() < 2:
		_arrive()
		return
	seg_t += _speed_tiles() * dt
	while path_i < path.size() - 1:
		var a: int = path[path_i]
		var b: int = path[path_i + 1]
		var l = seg_len(a, b)
		var dvec = tile_center(b) - tile_center(a)
		if dvec.length() > 0.01:
			heading = dvec.normalized()
		if seg_t < l:
			break
		seg_t -= l
		trail.append(a)
		if trail.size() > 24:
			trail.pop_front()
		path_i += 1
		tile = b
		if path_i >= path.size() - 1:
			break
		# si la red ha cambiado, replanificar desde aquí
		if world.network_version != net_version:
			var st = current_station()
			var carry = seg_t
			_plan(st)
			seg_t = carry
			return
	if path_i >= path.size() - 1:
		seg_t = 0.0
		_arrive()

func _arrive() -> void:
	var st = current_station()
	if st == null:
		_go_next()
		return
	if not tile in goals_for_station(st):
		_plan(st)
		return
	_begin_loading(st)

func _fly(dt: float) -> void:
	var spd: float = vdef().speed * Defs.KMH_TO_TILES * Defs.AIR_SPEED_SCALE
	air_t += spd * dt
	var f: float = clamp(air_t / air_len, 0.0, 1.0)
	air_pos = air_from.lerp(air_to, f)
	var dv = air_to - air_from
	if dv.length() > 0.01:
		heading = dv.normalized()
	if f >= 1.0:
		var st = current_station()
		if st == null:
			_go_next()
		else:
			_begin_loading(st)

func altitude() -> float:
	if mode != "air" or state != "flying":
		return 0.0
	var f: float = clamp(air_t / air_len, 0.0, 1.0)
	var cruise = 10.0 if vdef().air in ["heli", "drone"] else 16.0
	var ramp: float = min(f, 1.0 - f) * air_len / 3.0
	return cruise * clamp(ramp, 0.0, 1.0)

# ------------------------------------------------------------ carga y descarga
func _begin_loading(st) -> void:
	state = "loading"
	var order: Dictionary = orders[cur_order % orders.size()]
	var moved = 0
	# descarga
	if load > 0:
		if order.get("unload", false):
			st.waiting[cargo] = st.waiting.get(cargo, 0) + load
			st.mark_interest(cargo, Game.day_abs)
			moved += load
			load = 0
			cargo_src = -1
		elif st.accepts.has(cargo) and st.id != cargo_src:
			var dist = cargo_src_pos.distance_to(st.center())
			var days = Game.day_abs - cargo_day
			var pay = Game.cargo_payment(cargo, load, dist, days)
			Game.deliver_cargo(self, st, cargo, load, pay)
			profit_year += pay
			income_total += pay
			moved += load
			load = 0
			cargo_src = -1
	wait = Defs.DAY_SECONDS * (0.6 + 1.5 * float(moved) / max(1, capacity))
	_try_load(st)

func _try_load(st) -> void:
	var order: Dictionary = orders[cur_order % orders.size()]
	if order.get("no_load", false):
		return
	if load < capacity:
		var got: int = st.take(cargo, capacity - load, Game.day_abs)
		if got > 0:
			if load == 0:
				cargo_src = st.id
				cargo_src_pos = st.center()
				cargo_day = Game.day_abs
			load += got
			wait += Defs.DAY_SECONDS * 1.2 * float(got) / max(1, capacity)

func _finish_loading() -> void:
	var st = current_station()
	if st == null:
		_go_next()
		return
	var order: Dictionary = orders[cur_order % orders.size()]
	if order.get("full", false) and load < capacity:
		_try_load(st)
		if load < capacity:
			wait = Defs.DAY_SECONDS * 0.5
			return
	cur_order = (cur_order + 1) % orders.size()
	_go_next()

func daily(today: int) -> void:
	age_days += 1
	var rc = running_cost_year() / 365.0
	profit_year -= rc
	Game.spend(rc, "running", false)
	var life: int = vdef().get("life", 20)
	if not announced_old and age_days > life * 365:
		announced_old = true
		Game.news("%s se ha quedado viejo; considera reemplazarlo." % name, "info")

func year_end() -> void:
	profit_last = profit_year
	profit_year = 0.0

func world_pos() -> Array:
	## [Vector2 rejilla, altura, oculto]
	if mode == "air":
		var ground = 0.0
		var tp = Vector2i(int(air_pos.x), int(air_pos.y))
		if world.inside_v(tp):
			ground = world.height[world.idx(tp.x, tp.y)]
		return [air_pos, ground + altitude(), false]
	return point_back(0.0)

func status_text() -> String:
	var st = current_station()
	var sn: String = st.name if st else "—"
	match state:
		"moving", "flying": return "Hacia %s" % sn
		"loading": return "Cargando en %s" % sn
		"lost": return "¡Perdido! No hay ruta hasta %s" % sn
		"stopped": return "Detenido (añade órdenes)"
	return state

func to_dict() -> Dictionary:
	return {"id": id, "def": def_id, "name": name, "wagons": wagons, "cargo": cargo, "load": load, "src": cargo_src,
		"src_pos": [cargo_src_pos.x, cargo_src_pos.y], "cday": cargo_day, "orders": orders, "cur": cur_order,
		"state": state, "tile": tile, "age": age_days, "py": profit_year, "pl": profit_last,
		"air_pos": [air_pos.x, air_pos.y], "trail": trail}

func from_dict(d: Dictionary, wld: World) -> void:
	world = wld
	id = d.id
	def_id = d.def
	mode = Defs.VEHICLES[def_id].mode
	name = d.name
	wagons = d.wagons
	cargo = d.cargo
	load = d.load
	cargo_src = d.src
	cargo_src_pos = Vector2(d.src_pos[0], d.src_pos[1])
	cargo_day = d.cday
	orders = d.orders
	cur_order = d.cur
	tile = d.tile
	age_days = d.age
	profit_year = d.py
	profit_last = d.pl
	air_pos = Vector2(d.air_pos[0], d.air_pos[1])
	trail = d.trail
	compute_capacity()
	var s: String = d.state
	if s == "stopped" or orders.is_empty():
		state = "stopped"
	else:
		start()
