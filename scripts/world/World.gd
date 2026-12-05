class_name World
extends RefCounted
## Datos del mapa y operaciones de construcción. No depende del render.

signal tiles_changed(rect: Rect2i)
signal network_changed

enum K { NONE, HOUSE, INDUSTRY, STATION, DEPOT }
enum T { GRASS, SAND, ROCK, SNOW, WATER, FARMLAND, DESERT }

var w = 128
var h = 128
var height = PackedByteArray()
var terrain = PackedByteArray()
var trees = PackedByteArray()
var road = PackedByteArray()       # bits N E S W
var road_type = PackedByteArray()
var road_owner = PackedByteArray() # 0 jugador, 1 ciudad
var rail = PackedByteArray()
var rail_type = PackedByteArray()
var obj_kind = PackedByteArray()
var obj_id = PackedInt32Array()
## Enlaces largos (puentes/túneles): clave idx*4+dir -> {to, kind, type, mode, len}
var links = {}
var network_version = 0

var towns: Array = []        # Array[Town]
var industries: Array = []   # Array[Industry]
var stations = {}           # id -> Station
var depots = {}             # idx -> {type, dir}
var next_station_id = 1
var houses = {}             # idx -> {town, key, pop}

func setup(width: int, hgt: int) -> void:
	w = width
	h = hgt
	var n = w * h
	for arr in ["height", "terrain", "trees", "road", "road_type", "road_owner", "rail", "rail_type", "obj_kind"]:
		var a = PackedByteArray()
		a.resize(n)
		a.fill(0)
		set(arr, a)
	obj_id = PackedInt32Array()
	obj_id.resize(n)
	obj_id.fill(-1)

# ------------------------------------------------------------ utilidades
func idx(x: int, y: int) -> int:
	return y * w + x

func xy(i: int) -> Vector2i:
	return Vector2i(i % w, i / w)

func inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h

func inside_v(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < w and p.y < h

func is_water(i: int) -> bool:
	return terrain[i] == T.WATER

func hgt(i: int) -> int:
	return height[i]

func neighbor(i: int, d: int) -> int:
	var p: Vector2i = xy(i) + Defs.DIRS[d]
	if not inside_v(p):
		return -1
	return idx(p.x, p.y)

func is_free_land(i: int) -> bool:
	return not is_water(i) and road[i] == 0 and rail[i] == 0 and obj_kind[i] == K.NONE

func emit_changed(p: Vector2i, r: int = 1) -> void:
	tiles_changed.emit(Rect2i(p - Vector2i(r, r), Vector2i(r * 2 + 1, r * 2 + 1)))

## removal=true cuando se pierde conectividad: los vehículos replanifican su ruta.
## Al añadir tramos no hace falta (los vehículos perdidos reintentan cada pocos días).
func bump_network(removal := false) -> void:
	if removal:
		network_version += 1
	network_changed.emit()

func update_terrain_at(i: int) -> void:
	var hh = height[i]
	if hh == 0:
		terrain[i] = T.WATER
		trees[i] = 0
		return
	if terrain[i] == T.FARMLAND or terrain[i] == T.DESERT:
		return
	var near_water = false
	var p = xy(i)
	for d in 4:
		var n = neighbor(i, d)
		if n >= 0 and height[n] == 0:
			near_water = true
	if hh >= 12:
		terrain[i] = T.SNOW
	elif hh >= 9:
		terrain[i] = T.ROCK
	elif hh == 1 and near_water:
		terrain[i] = T.SAND
	else:
		terrain[i] = T.GRASS

# ------------------------------------------------------------ consultas de objetos
func station_at(i: int):
	if obj_kind[i] == K.STATION:
		return stations.get(obj_id[i])
	return null

func industry_at(i: int):
	if obj_kind[i] == K.INDUSTRY:
		return industries_by_id(obj_id[i])
	return null

func industries_by_id(id: int):
	for ind in industries:
		if ind.id == id:
			return ind
	return null

func town_by_id(id: int):
	for t in towns:
		if t.id == id:
			return t
	return null

func nearest_town(p: Vector2i):
	var best = null
	var bd = 1e9
	for t in towns:
		var d: float = (t.center - p).length()
		if d < bd:
			bd = d
			best = t
	return best

# ------------------------------------------------------------ conectividad
func road_connects(i: int, d: int) -> bool:
	return (road[i] & Defs.DIR_BITS[d]) != 0

func rail_connects(i: int, d: int) -> bool:
	return (rail[i] & Defs.DIR_BITS[d]) != 0

## Vecinos alcanzables por carretera: Array de [tile, coste]
func road_neighbors(i: int) -> Array:
	var out = []
	for d in 4:
		if not road_connects(i, d):
			continue
		var key = i * 4 + d
		if links.has(key) and links[key].mode == "road":
			out.append([links[key].to, float(links[key].len)])
			continue
		var n = neighbor(i, d)
		if n >= 0 and road_connects(n, Defs.opposite(d)):
			out.append([n, 1.0])
	return out

func rail_neighbors(i: int, vdef: Dictionary) -> Array:
	var out = []
	for d in 4:
		if not rail_connects(i, d):
			continue
		var key = i * 4 + d
		if links.has(key) and links[key].mode == "rail":
			var l: Dictionary = links[key]
			if Defs.rail_compatible(vdef, rail_type[l.to]):
				out.append([l.to, float(l.len)])
			continue
		var n = neighbor(i, d)
		if n >= 0 and rail_connects(n, Defs.opposite(d)) and Defs.rail_compatible(vdef, rail_type[n]):
			out.append([n, 1.0])
	return out

func water_neighbors(i: int) -> Array:
	var out = []
	var p = xy(i)
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var q = p + Vector2i(dx, dy)
			if not inside_v(q):
				continue
			var n = idx(q.x, q.y)
			if not is_water(n):
				continue
			if dx != 0 and dy != 0:
				# no cortar esquinas de tierra
				if not is_water(idx(p.x + dx, p.y)) or not is_water(idx(p.x, p.y + dy)):
					continue
				out.append([n, 1.414])
			else:
				out.append([n, 1.0])
	return out

func can_slope(a: int, b: int) -> bool:
	return abs(int(height[a]) - int(height[b])) <= 1

# ------------------------------------------------------------ construcción: utilidades
## Devuelve las casillas de una línea en L de a hasta b (primero en X, luego en Y)
func l_path(a: Vector2i, b: Vector2i) -> Array:
	var pts = [a]
	var p = a
	while p.x != b.x:
		p.x += signi(b.x - p.x)
		pts.append(p)
	while p.y != b.y:
		p.y += signi(b.y - p.y)
		pts.append(p)
	return pts

func dir_between(a: Vector2i, b: Vector2i) -> int:
	var d = b - a
	for k in 4:
		if Defs.DIRS[k] == d:
			return k
	return -1

func tree_clear_cost(i: int) -> int:
	return 20 if trees[i] > 0 else 0

# ------------------------------------------------------------ carreteras
func road_tile_ok(i: int, d_in: int) -> String:
	if is_water(i):
		return "No se puede construir sobre el agua (usa un puente)."
	var k = obj_kind[i]
	if k == K.HOUSE or k == K.INDUSTRY:
		return "Hay un edificio en medio."
	if k == K.STATION:
		var st = station_at(i)
		if st.type != "road_stop":
			return "Hay una estación en medio."
	if k == K.DEPOT:
		return "Hay un depósito en medio."
	if rail[i] != 0:
		# solo cruces a nivel perpendiculares
		var straight_ns = rail[i] == 5
		var straight_ew = rail[i] == 10
		if d_in < 0:
			return ""
		if (d_in % 2 == 0 and straight_ew) or (d_in % 2 == 1 and straight_ns):
			return ""
		return "Solo se puede cruzar una vía en perpendicular."
	return ""

## Construye (o simula) una carretera a lo largo de una línea en L.
func build_road(a: Vector2i, b: Vector2i, rtype: int, dry: bool) -> Dictionary:
	var pts = l_path(a, b)
	var cost = 0
	if pts.size() < 2:
		return {"ok": false, "cost": 0, "err": "Arrastra para trazar el camino."}
	for k in range(pts.size() - 1):
		var p: Vector2i = pts[k]
		var q: Vector2i = pts[k + 1]
		var i = idx(p.x, p.y)
		var j = idx(q.x, q.y)
		var d = dir_between(p, q)
		var e = road_tile_ok(i, d)
		if e == "":
			e = road_tile_ok(j, d)
		if e != "":
			return {"ok": false, "cost": cost, "err": e}
		if not can_slope(i, j):
			return {"ok": false, "cost": cost, "err": "Pendiente demasiado pronunciada."}
	var seen = {}
	for k in range(pts.size()):
		var p: Vector2i = pts[k]
		var i = idx(p.x, p.y)
		if not seen.has(i):
			seen[i] = true
			if road[i] == 0 or road_type[i] < rtype:
				cost += Defs.ROADS[rtype].cost + tree_clear_cost(i)
	if dry:
		return {"ok": true, "cost": cost, "err": ""}
	for k in range(pts.size() - 1):
		var p: Vector2i = pts[k]
		var q: Vector2i = pts[k + 1]
		var i = idx(p.x, p.y)
		var j = idx(q.x, q.y)
		var d = dir_between(p, q)
		road[i] |= Defs.DIR_BITS[d]
		road[j] |= Defs.DIR_BITS[Defs.opposite(d)]
		for t in [i, j]:
			trees[t] = 0
			if road_type[t] < rtype:
				road_type[t] = rtype
				road_owner[t] = 0
	_changed_line(pts)
	return {"ok": true, "cost": cost, "err": ""}

# ------------------------------------------------------------ vías
func rail_tile_ok(i: int, d_in: int) -> String:
	if is_water(i):
		return "No se puede construir sobre el agua (usa un puente)."
	var k = obj_kind[i]
	if k == K.HOUSE or k == K.INDUSTRY:
		return "Hay un edificio en medio."
	if k == K.STATION:
		var st = station_at(i)
		if st.type != "rail_station":
			return "Hay una estación en medio."
	if k == K.DEPOT:
		return "Hay un depósito en medio."
	if road[i] != 0:
		var ns = road[i] == 5
		var ew = road[i] == 10
		if d_in >= 0 and ((d_in % 2 == 0 and ew) or (d_in % 2 == 1 and ns)):
			return ""
		return "Solo se puede cruzar una carretera en perpendicular."
	return ""

func build_rail(a: Vector2i, b: Vector2i, rtype: int, dry: bool) -> Dictionary:
	var pts = l_path(a, b)
	var cost = 0
	if pts.size() < 2:
		return {"ok": false, "cost": 0, "err": "Arrastra para trazar la vía."}
	for k in range(pts.size() - 1):
		var p: Vector2i = pts[k]
		var q: Vector2i = pts[k + 1]
		var i = idx(p.x, p.y)
		var j = idx(q.x, q.y)
		var d = dir_between(p, q)
		var e = rail_tile_ok(i, d)
		if e == "":
			e = rail_tile_ok(j, d)
		if e != "":
			return {"ok": false, "cost": cost, "err": e}
		if not can_slope(i, j):
			return {"ok": false, "cost": cost, "err": "Pendiente demasiado pronunciada."}
		for t in [i, j]:
			if rail[t] != 0 and Defs.RAILS[rail_type[t]].family != Defs.RAILS[rtype].family:
				return {"ok": false, "cost": cost, "err": "No se pueden unir vías de sistemas distintos."}
	var seen = {}
	for p in pts:
		var i = idx(p.x, p.y)
		if not seen.has(i):
			seen[i] = true
			if rail[i] == 0 or rail_type[i] != rtype:
				cost += Defs.RAILS[rtype].cost + tree_clear_cost(i)
	if dry:
		return {"ok": true, "cost": cost, "err": ""}
	for k in range(pts.size() - 1):
		var p: Vector2i = pts[k]
		var q: Vector2i = pts[k + 1]
		var i = idx(p.x, p.y)
		var j = idx(q.x, q.y)
		var d = dir_between(p, q)
		rail[i] |= Defs.DIR_BITS[d]
		rail[j] |= Defs.DIR_BITS[Defs.opposite(d)]
		for t in [i, j]:
			trees[t] = 0
			rail_type[t] = rtype
	_changed_line(pts)
	return {"ok": true, "cost": cost, "err": ""}

func _changed_line(pts: Array) -> void:
	var r = Rect2i(pts[0], Vector2i.ONE)
	for p in pts:
		r = r.expand(p)
	r = r.grow(1)
	tiles_changed.emit(r)
	bump_network()

# ------------------------------------------------------------ puentes y túneles
## Puente recto de a a b. mode = road|rail ; ttype = tipo de carretera/vía que lleva
func build_bridge(a: Vector2i, b: Vector2i, bridge_type: int, mode: String, ttype: int, dry: bool) -> Dictionary:
	if a.x != b.x and a.y != b.y:
		return {"ok": false, "cost": 0, "err": "Los puentes deben ser rectos."}
	var length: int = abs(b.x - a.x) + abs(b.y - a.y)
	if length < 2:
		return {"ok": false, "cost": 0, "err": "El puente es demasiado corto."}
	var bd: Dictionary = Defs.BRIDGES[bridge_type]
	if length > bd.max_len:
		return {"ok": false, "cost": 0, "err": "%s: longitud máxima %d casillas." % [bd.name, bd.max_len]}
	var ia = idx(a.x, a.y)
	var ib = idx(b.x, b.y)
	if is_water(ia) or is_water(ib):
		return {"ok": false, "cost": 0, "err": "Los extremos deben estar en tierra."}
	if height[ia] != height[ib]:
		return {"ok": false, "cost": 0, "err": "Los extremos deben estar a la misma altura."}
	var deck: int = height[ia]
	var d = dir_between(a, a + Vector2i(signi(b.x - a.x), signi(b.y - a.y)))
	var p = a
	for k in range(1, length):
		p += Defs.DIRS[d]
		var i = idx(p.x, p.y)
		if height[i] > deck:
			return {"ok": false, "cost": 0, "err": "El terreno es más alto que el tablero (usa un túnel)."}
	for e in [ia, ib]:
		var err = road_tile_ok(e, d) if mode == "road" else rail_tile_ok(e, d)
		if err != "":
			return {"ok": false, "cost": 0, "err": err}
	var cost = bd.cost * length
	cost += (Defs.ROADS[ttype].cost if mode == "road" else Defs.RAILS[ttype].cost) * 2
	if dry:
		return {"ok": true, "cost": cost, "err": ""}
	_add_link(ia, ib, d, length, "bridge", bridge_type, mode, ttype)
	return {"ok": true, "cost": cost, "err": ""}

func build_tunnel(a: Vector2i, b: Vector2i, mode: String, ttype: int, dry: bool) -> Dictionary:
	if a.x != b.x and a.y != b.y:
		return {"ok": false, "cost": 0, "err": "Los túneles deben ser rectos."}
	var length: int = abs(b.x - a.x) + abs(b.y - a.y)
	if length < 2:
		return {"ok": false, "cost": 0, "err": "El túnel es demasiado corto."}
	var ia = idx(a.x, a.y)
	var ib = idx(b.x, b.y)
	if height[ia] != height[ib] or is_water(ia):
		return {"ok": false, "cost": 0, "err": "Las bocas deben estar a la misma altura y en tierra."}
	var d = dir_between(a, a + Vector2i(signi(b.x - a.x), signi(b.y - a.y)))
	var p = a
	for k in range(1, length):
		p += Defs.DIRS[d]
		if height[idx(p.x, p.y)] <= height[ia]:
			return {"ok": false, "cost": 0, "err": "El túnel debe atravesar terreno más alto."}
	for e in [ia, ib]:
		var err = road_tile_ok(e, d) if mode == "road" else rail_tile_ok(e, d)
		if err != "":
			return {"ok": false, "cost": 0, "err": err}
	var cost = Defs.TUNNEL_COST * length
	if dry:
		return {"ok": true, "cost": cost, "err": ""}
	_add_link(ia, ib, d, length, "tunnel", 0, mode, ttype)
	return {"ok": true, "cost": cost, "err": ""}

func _add_link(ia: int, ib: int, d: int, length: int, kind: String, btype: int, mode: String, ttype: int) -> void:
	var od = Defs.opposite(d)
	links[ia * 4 + d] = {"to": ib, "kind": kind, "type": btype, "mode": mode, "len": length, "ttype": ttype}
	links[ib * 4 + od] = {"to": ia, "kind": kind, "type": btype, "mode": mode, "len": length, "ttype": ttype}
	for e in [[ia, d], [ib, od]]:
		var t: int = e[0]
		trees[t] = 0
		if mode == "road":
			road[t] |= Defs.DIR_BITS[e[1]]
			road_type[t] = max(road_type[t], ttype)
		else:
			rail[t] |= Defs.DIR_BITS[e[1]]
			rail_type[t] = ttype
	var pa = xy(ia)
	var pb = xy(ib)
	tiles_changed.emit(Rect2i(pa, Vector2i.ONE).expand(pb).grow(2))
	bump_network()

func link_from(i: int, d: int):
	return links.get(i * 4 + d)

# ------------------------------------------------------------ estaciones
func _adjacent_station(rect: Rect2i, exclude: int = -1):
	for y in range(rect.position.y - 1, rect.end.y + 1):
		for x in range(rect.position.x - 1, rect.end.x + 1):
			if not inside(x, y):
				continue
			var st = station_at(idx(x, y))
			if st != null and st.id != exclude:
				return st
	return null

func build_station(p: Vector2i, stype: String, dry: bool) -> Dictionary:
	var sd: Dictionary = Defs.STATIONS[stype]
	var rect = Rect2i(p, sd.size)
	if not inside_v(rect.position) or not inside_v(rect.end - Vector2i.ONE):
		return {"ok": false, "cost": 0, "err": "Fuera del mapa."}
	var cost: int = sd.cost
	var i = idx(p.x, p.y)
	match sd.mode:
		"road":
			if road[i] == 0 or obj_kind[i] != K.NONE:
				return {"ok": false, "cost": 0, "err": "Las paradas se construyen sobre una carretera recta."}
			if road[i] != 5 and road[i] != 10 and road[i] != 1 and road[i] != 2 and road[i] != 4 and road[i] != 8:
				return {"ok": false, "cost": 0, "err": "La carretera debe ser recta (sin cruces)."}
			if rail[i] != 0:
				return {"ok": false, "cost": 0, "err": "No en un paso a nivel."}
		"rail":
			if rail[i] == 0 or obj_kind[i] != K.NONE:
				return {"ok": false, "cost": 0, "err": "Las estaciones se construyen sobre una vía recta."}
			if rail[i] != 5 and rail[i] != 10 and rail[i] != 1 and rail[i] != 2 and rail[i] != 4 and rail[i] != 8:
				return {"ok": false, "cost": 0, "err": "La vía debe ser recta (sin desvíos)."}
			if road[i] != 0:
				return {"ok": false, "cost": 0, "err": "No en un paso a nivel."}
		"water":
			if not is_free_land(i):
				return {"ok": false, "cost": 0, "err": "El muelle necesita terreno libre en la costa."}
			if not _touches_water(i):
				return {"ok": false, "cost": 0, "err": "El muelle debe estar junto al agua."}
			cost += tree_clear_cost(i)
		"air":
			var base = 99
			for y in range(rect.position.y, rect.end.y):
				for x in range(rect.position.x, rect.end.x):
					var t = idx(x, y)
					if not is_free_land(t):
						return {"ok": false, "cost": 0, "err": "El aeropuerto necesita terreno libre."}
					base = min(base, height[t])
					cost += tree_clear_cost(t)
			for y in range(rect.position.y, rect.end.y):
				for x in range(rect.position.x, rect.end.x):
					cost += (height[idx(x, y)] - base) * 150
	if dry:
		return {"ok": true, "cost": cost, "err": ""}
	var st = _adjacent_station(rect)
	if st == null:
		st = Station.new()
		st.id = next_station_id
		next_station_id += 1
		st.world = self
		st.type = stype
		var town = nearest_town(p)
		st.town_id = town.id if town else -1
		st.name = _station_name(town, stype)
		stations[st.id] = st
	st.add_part(stype, rect)
	if sd.mode == "air":
		var base = 99
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				base = min(base, height[idx(x, y)])
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				height[idx(x, y)] = base
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var t = idx(x, y)
			obj_kind[t] = K.STATION
			obj_id[t] = st.id
			trees[t] = 0
			if sd.mode == "road":
				road[t] = 5 if road[t] in [1, 4, 5] else 10
			elif sd.mode == "rail":
				rail[t] = 5 if rail[t] in [1, 4, 5] else 10
	tiles_changed.emit(rect.grow(2))
	bump_network()
	return {"ok": true, "cost": cost, "err": "", "station": st}

func _touches_water(i: int) -> bool:
	for d in 4:
		var n = neighbor(i, d)
		if n >= 0 and is_water(n):
			return true
	return false

func _station_name(town, stype: String) -> String:
	var base: String = town.name if town else "Parada"
	var suffix = {"road_stop": "Parada", "rail_station": "Estación", "dock": "Puerto", "airfield": "Aeródromo", "airport": "Aeropuerto", "heliport": "Helipuerto", "vertiport": "Vertipuerto"}
	var name: String = "%s %s" % [base, suffix.get(stype, "")]
	var n = 2
	var final_name = name
	while _station_name_used(final_name):
		final_name = "%s %d" % [name, n]
		n += 1
	return final_name

func _station_name_used(n: String) -> bool:
	for s in stations.values():
		if s.name == n:
			return true
	return false

# ------------------------------------------------------------ depósitos
func build_depot(p: Vector2i, dtype: String, dry: bool) -> Dictionary:
	var dd: Dictionary = Defs.DEPOTS[dtype]
	var i = idx(p.x, p.y)
	if not is_free_land(i):
		return {"ok": false, "cost": 0, "err": "Necesita terreno libre."}
	var dir = -1
	for d in 4:
		var n = neighbor(i, d)
		if n < 0:
			continue
		if dd.mode == "road" and road[n] != 0 and obj_kind[n] == K.NONE and rail[n] == 0 and can_slope(i, n):
			dir = d
			break
		if dd.mode == "rail" and rail[n] != 0 and obj_kind[n] == K.NONE and road[n] == 0 and can_slope(i, n):
			dir = d
			break
		if dd.mode == "water" and is_water(n):
			dir = d
			break
	if dir < 0:
		var what = {"road": "una carretera", "rail": "una vía", "water": "el agua"}
		return {"ok": false, "cost": 0, "err": "Debe estar junto a %s." % what[dd.mode]}
	var cost: int = dd.cost + tree_clear_cost(i)
	if dry:
		return {"ok": true, "cost": cost, "err": ""}
	obj_kind[i] = K.DEPOT
	obj_id[i] = 0
	trees[i] = 0
	depots[i] = {"type": dtype, "dir": dir}
	var n = neighbor(i, dir)
	if dd.mode == "road":
		road[i] = Defs.DIR_BITS[dir]
		road_type[i] = max(1, road_type[n])
		road[n] |= Defs.DIR_BITS[Defs.opposite(dir)]
	elif dd.mode == "rail":
		rail[i] = Defs.DIR_BITS[dir]
		rail_type[i] = rail_type[n]
		rail[n] |= Defs.DIR_BITS[Defs.opposite(dir)]
	emit_changed(p, 2)
	bump_network()
	return {"ok": true, "cost": cost, "err": ""}

## Casilla de agua donde aparecen los barcos de un astillero
func shipyard_water(i: int) -> int:
	var dep = depots.get(i)
	if dep == null:
		return -1
	return neighbor(i, dep.dir)

# ------------------------------------------------------------ demolición
func demolish(p: Vector2i, dry: bool) -> Dictionary:
	if not inside_v(p):
		return {"ok": false, "cost": 0, "err": ""}
	var i = idx(p.x, p.y)
	var cost = 0
	var k = obj_kind[i]
	if k == K.INDUSTRY:
		return {"ok": false, "cost": 0, "err": "Las industrias no se pueden demoler."}
	if k == K.HOUSE:
		cost = 400 + houses[i].pop * 20
		if dry:
			return {"ok": true, "cost": cost, "err": ""}
		var hs: Dictionary = houses[i]
		var town = town_by_id(hs.town)
		if town:
			town.remove_house(i)
		houses.erase(i)
		obj_kind[i] = K.NONE
		obj_id[i] = -1
		emit_changed(p, 2)
		return {"ok": true, "cost": cost, "err": ""}
	if k == K.STATION:
		var st = station_at(i)
		cost = 300
		if dry:
			return {"ok": true, "cost": cost, "err": ""}
		var rect: Rect2i = st.remove_tile(i)
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var t = idx(x, y)
				obj_kind[t] = K.NONE
				obj_id[t] = -1
		if st.parts.is_empty():
			stations.erase(st.id)
			st.removed = true
		tiles_changed.emit(rect.grow(2))
		bump_network(true)
		return {"ok": true, "cost": cost, "err": ""}
	if k == K.DEPOT:
		cost = 200
		if dry:
			return {"ok": true, "cost": cost, "err": ""}
		var dep: Dictionary = depots[i]
		var n = neighbor(i, dep.dir)
		if n >= 0:
			if Defs.DEPOTS[dep.type].mode == "road":
				road[n] &= ~Defs.DIR_BITS[Defs.opposite(dep.dir)]
			elif Defs.DEPOTS[dep.type].mode == "rail":
				rail[n] &= ~Defs.DIR_BITS[Defs.opposite(dep.dir)]
		road[i] = 0
		rail[i] = 0
		depots.erase(i)
		obj_kind[i] = K.NONE
		obj_id[i] = -1
		emit_changed(p, 2)
		bump_network(true)
		return {"ok": true, "cost": cost, "err": ""}
	if road[i] != 0 or rail[i] != 0:
		cost = 60 if road_owner[i] == 0 else 500
		if dry:
			return {"ok": true, "cost": cost, "err": ""}
		_remove_links_at(i)
		for d in 4:
			var n = neighbor(i, d)
			if n < 0:
				continue
			road[n] &= ~Defs.DIR_BITS[Defs.opposite(d)]
			rail[n] &= ~Defs.DIR_BITS[Defs.opposite(d)]
		road[i] = 0
		rail[i] = 0
		road_type[i] = 0
		rail_type[i] = 0
		road_owner[i] = 0
		emit_changed(p, 2)
		bump_network(true)
		return {"ok": true, "cost": cost, "err": ""}
	if trees[i] > 0:
		cost = 20
		if not dry:
			trees[i] = 0
			emit_changed(p, 1)
		return {"ok": true, "cost": cost, "err": ""}
	return {"ok": false, "cost": 0, "err": "No hay nada que demoler."}

func _remove_links_at(i: int) -> void:
	for d in 4:
		var key = i * 4 + d
		if links.has(key):
			var l: Dictionary = links[key]
			var other: int = l.to
			links.erase(key)
			links.erase(other * 4 + Defs.opposite(d))
			road[other] &= ~Defs.DIR_BITS[Defs.opposite(d)]
			rail[other] &= ~Defs.DIR_BITS[Defs.opposite(d)]
			var pa = xy(i)
			var pb = xy(other)
			tiles_changed.emit(Rect2i(pa, Vector2i.ONE).expand(pb).grow(2))

func link_crosses_tile(i: int) -> bool:
	## true si un puente o túnel pasa por encima/debajo de esta casilla
	var p = xy(i)
	for key in links.keys():
		var l: Dictionary = links[key]
		var a = xy(key / 4)
		var b = xy(l.to)
		if (a.x == b.x and a.x == p.x and p.y > min(a.y, b.y) and p.y < max(a.y, b.y)) or (a.y == b.y and a.y == p.y and p.x > min(a.x, b.x) and p.x < max(a.x, b.x)):
			return true
	return false

# ------------------------------------------------------------ terreno
func terraform(p: Vector2i, delta: int, dry: bool) -> Dictionary:
	if not inside_v(p):
		return {"ok": false, "cost": 0, "err": ""}
	var i = idx(p.x, p.y)
	if road[i] != 0 or rail[i] != 0 or obj_kind[i] != K.NONE:
		return {"ok": false, "cost": 0, "err": "Despeja la casilla antes de modificar el terreno."}
	if link_crosses_tile(i):
		return {"ok": false, "cost": 0, "err": "Hay un puente o túnel en esta casilla."}
	var nh = int(height[i]) + delta
	if nh < 0 or nh > 15:
		return {"ok": false, "cost": 0, "err": "Altura límite alcanzada."}
	for d in 4:
		var n = neighbor(i, d)
		if n >= 0 and (road[n] != 0 or rail[n] != 0) and abs(nh - int(height[n])) > 1:
			return {"ok": false, "cost": 0, "err": "Rompería la pendiente de una vía o carretera vecina."}
	var cost = 250 if nh > 0 else 600
	if dry:
		return {"ok": true, "cost": cost, "err": ""}
	height[i] = nh
	if nh > 0 and terrain[i] == T.WATER:
		terrain[i] = T.GRASS
	update_terrain_at(i)
	for d in 4:
		var n = neighbor(i, d)
		if n >= 0:
			update_terrain_at(n)
	emit_changed(p, 2)
	if nh == 0 or nh - delta == 0:
		bump_network(true)
	return {"ok": true, "cost": cost, "err": ""}

func plant_tree(p: Vector2i, dry: bool) -> Dictionary:
	var i = idx(p.x, p.y)
	if not is_free_land(i) or trees[i] > 0:
		return {"ok": false, "cost": 0, "err": "No se puede plantar aquí."}
	if dry:
		return {"ok": true, "cost": 15, "err": ""}
	trees[i] = 1 + randi() % 4
	emit_changed(p, 1)
	return {"ok": true, "cost": 15, "err": ""}

# ------------------------------------------------------------ captación
## Ciudades/industrias en el radio de una casilla
func houses_in_rect(r: Rect2i) -> Array:
	var out = []
	for y in range(max(0, r.position.y), min(h, r.end.y)):
		for x in range(max(0, r.position.x), min(w, r.end.x)):
			var i = idx(x, y)
			if obj_kind[i] == K.HOUSE:
				out.append(i)
	return out

func industries_in_rect(r: Rect2i) -> Array:
	var out = []
	for ind in industries:
		if r.intersects(Rect2i(ind.pos, ind.size)):
			out.append(ind)
	return out
