class_name Station
extends RefCounted
## Estación (puede combinar varias partes: parada, andén, muelle, aeropuerto…)

var id = 0
var name = ""
var type = ""          # tipo de la primera parte (para el icono)
var world: World
var town_id = -1
var parts: Array = []   # [{type, rect}]
var waiting = {}       # carga -> unidades
var rating = {}        # carga -> 0..1
var last_pickup = {}   # carga -> día absoluto
var accepts = {}       # carga -> true
var removed = false
var stats_month = {}   # carga -> recogido este mes
var stats_last = {}

func add_part(stype: String, rect: Rect2i) -> void:
	parts.append({"type": stype, "rect": rect})
	if type == "":
		type = stype
	update_acceptance()

func remove_tile(i: int) -> Rect2i:
	var p = world.xy(i)
	for k in parts.size():
		var r: Rect2i = parts[k].rect
		if r.has_point(p):
			parts.remove_at(k)
			if not parts.is_empty():
				type = parts[0].type
			update_acceptance()
			return r
	return Rect2i(p, Vector2i.ONE)

func has_mode(mode: String) -> bool:
	for pt in parts:
		if Defs.STATIONS[pt.type].mode == mode:
			return true
	return false

func air_types() -> Array:
	var out = []
	for pt in parts:
		if Defs.STATIONS[pt.type].mode == "air":
			out.append(pt.type)
	return out

func accepts_aircraft(air: String) -> bool:
	for t in air_types():
		if Defs.air_compatible(air, t):
			return true
	return false

func tiles_for_mode(mode: String) -> Array:
	var out = []
	for pt in parts:
		if Defs.STATIONS[pt.type].mode != mode:
			continue
		var r: Rect2i = pt.rect
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				out.append(world.idx(x, y))
	return out

## Casillas de agua donde atracan los barcos
func water_berths() -> Array:
	var out = []
	for i in tiles_for_mode("water"):
		for d in 4:
			var n = world.neighbor(i, d)
			if n >= 0 and world.is_water(n):
				out.append(n)
	return out

func center() -> Vector2:
	var r: Rect2i = parts[0].rect if not parts.is_empty() else Rect2i()
	return Vector2(r.position) + Vector2(r.size) * 0.5

func center_tile() -> Vector2i:
	var c = center()
	return Vector2i(int(c.x), int(c.y))

func catchment() -> Rect2i:
	var r = Rect2i()
	var first = true
	for pt in parts:
		var rad: int = Defs.STATIONS[pt.type].radius
		var pr: Rect2i = pt.rect.grow(rad)
		r = pr if first else r.merge(pr)
		first = false
	return r

func update_acceptance() -> void:
	accepts.clear()
	if parts.is_empty():
		return
	var c = catchment()
	for ind in world.industries_in_rect(c):
		for cg in ind.accepted_cargos():
			accepts[cg] = true
	var houses = world.houses_in_rect(c)
	if houses.size() > 0:
		var town_pop = {}
		for hi in houses:
			var t: int = world.houses[hi].town
			if not town_pop.has(t):
				var town = world.town_by_id(t)
				town_pop[t] = town.population if town else 0
		var maxpop = 0
		for v in town_pop.values():
			maxpop = max(maxpop, v)
		for cg in Defs.TOWN_ACCEPTS.keys():
			if maxpop >= Defs.TOWN_ACCEPTS[cg] and Game.cargo_available(cg):
				accepts[cg] = true

func get_rating(cargo: String) -> float:
	return rating.get(cargo, 0.0)

## Recalcula la valoración de una carga (llamado cada pocos días)
func update_rating(cargo: String, today: int, best_speed: float) -> void:
	if not last_pickup.has(cargo):
		return
	var days: int = today - last_pickup[cargo]
	var r = 0.35
	if days < 8: r += 0.25
	elif days < 20: r += 0.15
	elif days < 40: r += 0.05
	r += clamp(best_speed / 400.0, 0.0, 0.2)
	var wt: int = waiting.get(cargo, 0)
	if wt < 50: r += 0.15
	elif wt < 200: r += 0.05
	elif wt > 600: r -= 0.15
	r = clamp(r, 0.05, 0.95)
	var cur: float = rating.get(cargo, 0.6)
	rating[cargo] = lerp(cur, r, 0.25)

## Entrega producción a la estación (según valoración). Devuelve lo aceptado.
func supply(cargo: String, amount: int) -> int:
	if not last_pickup.has(cargo):
		return 0
	var got = int(round(amount * get_rating(cargo)))
	waiting[cargo] = min(waiting.get(cargo, 0) + got, 4000)
	return got

func take(cargo: String, amount: int, today: int) -> int:
	var avail: int = waiting.get(cargo, 0)
	var t: int = min(avail, amount)
	waiting[cargo] = avail - t
	last_pickup[cargo] = today
	if not rating.has(cargo):
		rating[cargo] = 0.6
	stats_month[cargo] = stats_month.get(cargo, 0) + t
	return t

func mark_interest(cargo: String, today: int) -> void:
	if not last_pickup.has(cargo):
		last_pickup[cargo] = today
		rating[cargo] = 0.6

func to_dict() -> Dictionary:
	var ps = []
	for pt in parts:
		ps.append({"type": pt.type, "rect": [pt.rect.position.x, pt.rect.position.y, pt.rect.size.x, pt.rect.size.y]})
	return {"id": id, "name": name, "type": type, "town_id": town_id, "parts": ps, "waiting": waiting, "rating": rating, "last_pickup": last_pickup}

func from_dict(d: Dictionary, wld: World) -> void:
	world = wld
	id = d.id
	name = d.name
	type = d.type
	town_id = d.town_id
	for pt in d.parts:
		var r: Array = pt.rect
		parts.append({"type": pt.type, "rect": Rect2i(r[0], r[1], r[2], r[3])})
	waiting = d.waiting
	rating = d.rating
	last_pickup = d.last_pickup
