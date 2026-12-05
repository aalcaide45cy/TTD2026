class_name Town
extends RefCounted

var id = 0
var name = ""
var center = Vector2i.ZERO
var house_tiles: Array = []
var population = 0
var growth_points = 0.0
var pass_month = 0      # pasajeros generados
var pass_moved = 0
var pass_last = 0
var pass_moved_last = 0
var mail_month = 0
var mail_moved = 0
var delivered_month = {}
var delivered_last = {}
var founded = 1830
var is_city = false

func radius() -> int:
	return 3 + int(sqrt(float(population)) / 5.0)

func recalc(world: World) -> void:
	population = 0
	for i in house_tiles:
		if world.houses.has(i):
			population += world.houses[i].pop

func remove_house(i: int) -> void:
	house_tiles.erase(i)

func add_house(world: World, i: int, key: String, pop: int) -> void:
	world.houses[i] = {"town": id, "key": key, "pop": pop}
	world.obj_kind[i] = World.K.HOUSE
	world.obj_id[i] = id
	world.trees[i] = 0
	if not i in house_tiles:
		house_tiles.append(i)
	population += pop

## Producción de pasajeros y correo
func produce(world: World, fraction: float) -> void:
	if house_tiles.is_empty():
		return
	var near = []
	var r = Rect2i(center, Vector2i.ONE).grow(radius() + 8)
	for st in world.stations.values():
		if st.catchment().intersects(r):
			near.append(st)
	for hi in house_tiles:
		var hs = world.houses.get(hi)
		if hs == null:
			continue
		var pax = int(round(hs.pop * 0.30 * fraction * randf_range(0.6, 1.4)))
		var mail = int(round(hs.pop * 0.08 * fraction * randf_range(0.5, 1.5)))
		pass_month += pax
		mail_month += mail
		if near.is_empty():
			continue
		var p = world.xy(hi)
		var best = null
		var best_r = -1.0
		for st in near:
			if st.catchment().has_point(p) and st.last_pickup.has("passengers"):
				var rt: float = st.get_rating("passengers")
				if rt > best_r:
					best_r = rt
					best = st
		if best != null:
			pass_moved += best.supply("passengers", pax)
			if best.last_pickup.has("mail"):
				mail_moved += best.supply("mail", mail)

func delivered(cargo: String, amount: int) -> void:
	delivered_month[cargo] = delivered_month.get(cargo, 0) + amount

func town_road_type(year: int) -> int:
	var e = Defs.era_of_year(year)
	if e == 0:
		return 1
	if e == 1:
		return 2
	return 3

## Crecimiento mensual
func month_end(world: World, year: int) -> Array:
	var news = []
	pass_last = pass_month
	pass_moved_last = pass_moved
	delivered_last = delivered_month.duplicate()
	pass_month = 0
	pass_moved = 0
	mail_month = 0
	mail_moved = 0
	delivered_month.clear()
	# Puntuación de servicio
	var served = 0
	var r = Rect2i(center, Vector2i.ONE).grow(radius() + 2)
	for st in world.stations.values():
		if st.catchment().intersects(r) and st.last_pickup.has("passengers"):
			if Game.day_abs - int(st.last_pickup["passengers"]) < 45:
				served += 1
	var pts = 0.25 + 0.6 * min(served, 5)
	if pass_last > 0:
		pts += 1.5 * float(pass_moved_last) / pass_last
	for c in delivered_last.keys():
		if c == "passengers" or c == "mail":
			continue
		pts += min(delivered_last[c] / 60.0, 1.5)
	growth_points += pts * randf_range(0.6, 1.3)
	var tries = 0
	while growth_points >= 1.0 and tries < 12:
		growth_points -= 1.0
		tries += 1
		grow_step(world, year)
	var was_city = is_city
	recalc(world)
	is_city = population >= 2500
	if is_city and not was_city:
		news.append("¡%s ya es una ciudad! Población: %d" % [name, population])
	return news

func grow_step(world: World, year: int) -> void:
	var roll = randf()
	if roll < 0.28:
		_extend_road(world, year)
	elif roll < 0.42:
		_rebuild_house(world, year)
	else:
		if not _place_house(world, year):
			_extend_road(world, year)

func _random_road_tile(world: World) -> int:
	var rad = radius()
	for k in 40:
		var p = center + Vector2i(randi_range(-rad, rad), randi_range(-rad, rad))
		if not world.inside_v(p):
			continue
		var i = world.idx(p.x, p.y)
		if world.road[i] != 0 and world.obj_kind[i] == World.K.NONE:
			return i
	return -1

func _extend_road(world: World, year: int) -> bool:
	var i = _random_road_tile(world)
	if i < 0:
		return false
	var dirs = [0, 1, 2, 3]
	dirs.shuffle()
	for d in dirs:
		var n = world.neighbor(i, d)
		if n < 0 or not world.is_free_land(n):
			continue
		if not world.can_slope(i, n):
			continue
		var np = world.xy(n)
		if (np - center).length() > radius() + 2:
			continue
		# evitar carreteras pegadas en paralelo
		var side1 = world.neighbor(n, (d + 1) % 4)
		var side2 = world.neighbor(n, (d + 3) % 4)
		if (side1 >= 0 and world.road[side1] != 0) or (side2 >= 0 and world.road[side2] != 0):
			continue
		var rt = town_road_type(year)
		world.road[i] |= Defs.DIR_BITS[d]
		world.road[n] |= Defs.DIR_BITS[Defs.opposite(d)]
		world.trees[n] = 0
		world.road_type[n] = rt
		world.road_owner[n] = 1
		if world.road_owner[i] == 1 and world.road_type[i] < rt:
			world.road_type[i] = rt
		world.emit_changed(np, 1)
		world.bump_network()
		return true
	return false

func pick_house(year: int, near_center: bool) -> Dictionary:
	var era = Defs.era_of_year(year)
	var cands = []
	var total = 0.0
	for hd in Defs.HOUSES:
		if hd.era > era or hd.era < era - 1:
			continue
		var wgt: float = hd.w
		if hd.era < era:
			wgt *= 0.3
		if near_center and hd.pop >= 60:
			wgt *= 2.5
		if not near_center and hd.pop >= 100:
			wgt *= 0.3
		if population < 300 and hd.pop >= 100:
			wgt *= 0.1
		cands.append([hd, wgt])
		total += wgt
	var r = randf() * total
	for c in cands:
		r -= c[1]
		if r <= 0:
			return c[0]
	return cands[0][0] if not cands.is_empty() else Defs.HOUSES[0]

func _place_house(world: World, year: int) -> bool:
	var i = _random_road_tile(world)
	if i < 0:
		return false
	var dirs = [0, 1, 2, 3]
	dirs.shuffle()
	for d in dirs:
		var n = world.neighbor(i, d)
		if n < 0 or not world.is_free_land(n):
			continue
		if world.link_crosses_tile(n):
			continue
		var p = world.xy(n)
		var near_center = (p - center).length() < radius() * 0.5
		var hd = pick_house(year, near_center)
		add_house(world, n, hd.key, hd.pop)
		world.emit_changed(p, 1)
		return true
	return false

func _rebuild_house(world: World, year: int) -> bool:
	if house_tiles.is_empty():
		return false
	var i: int = house_tiles[randi() % house_tiles.size()]
	var hs = world.houses.get(i)
	if hs == null:
		return false
	var era = Defs.era_of_year(year)
	var cur_era = 0
	for hd in Defs.HOUSES:
		if hd.key == hs.key:
			cur_era = hd.era
	if cur_era >= era:
		return false
	var p = world.xy(i)
	var hd = pick_house(year, (p - center).length() < radius() * 0.5)
	population -= hs.pop
	hs.key = hd.key
	hs.pop = hd.pop
	population += hd.pop
	world.emit_changed(p, 1)
	return true

func to_dict() -> Dictionary:
	return {"id": id, "name": name, "center": [center.x, center.y], "houses": house_tiles, "growth": growth_points,
		"pass_last": pass_last, "pass_moved_last": pass_moved_last, "delivered_last": delivered_last, "founded": founded}

func from_dict(d: Dictionary) -> void:
	id = d.id
	name = d.name
	center = Vector2i(d.center[0], d.center[1])
	house_tiles = d.houses
	growth_points = d.growth
	pass_last = d.pass_last
	pass_moved_last = d.pass_moved_last
	delivered_last = d.delivered_last
	founded = d.founded
