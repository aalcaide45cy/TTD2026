class_name Industry
extends RefCounted

var id = 0
var type = ""
var name = ""
var pos = Vector2i.ZERO
var size = Vector2i(2, 2)
var production = {}   # carga -> unidades/mes (primarias)
var stock = {}        # carga producida pendiente (secundarias)
var produced_month = {}
var transported_month = {}
var produced_last = {}
var transported_last = {}
var delivered_year = 0
var years_unserved = 0
var closing = false

func def() -> Dictionary:
	return Defs.INDUSTRY[type]

func accepted_cargos() -> Array:
	var out = []
	for c in def().accepts:
		if Game.cargo_available(c):
			out.append(c)
	return out

func output_cargos() -> Array:
	var out = production.keys()
	var d = def()
	if d.has("converts"):
		for v in d.converts.values():
			if not v in out:
				out.append(v)
	if d.has("byproduct"):
		for c in d.byproduct.keys():
			if Game.cargo_available(c) and not c in out:
				out.append(c)
	return out

func rect() -> Rect2i:
	return Rect2i(pos, size)

func center() -> Vector2:
	return Vector2(pos) + Vector2(size) * 0.5

## Llamado cada ciclo de producción (fraction = parte del mes)
func produce(world: World, fraction: float, today: int) -> void:
	var out = {}
	for c in production.keys():
		out[c] = production[c] * fraction
	for c in stock.keys():
		out[c] = out.get(c, 0.0) + stock[c]
	stock.clear()
	if out.is_empty():
		return
	var near = []
	for st in world.stations.values():
		if st.catchment().intersects(rect()):
			near.append(st)
	for c in out.keys():
		var amount = int(round(out[c]))
		if amount <= 0:
			continue
		produced_month[c] = produced_month.get(c, 0) + amount
		var cands = []
		for st in near:
			if st.last_pickup.has(c):
				cands.append(st)
		if cands.is_empty():
			continue
		cands.sort_custom(func(a, b): return a.get_rating(c) > b.get_rating(c))
		if cands.size() > 2:
			cands = cands.slice(0, 2)
		var share = amount / float(cands.size()) if cands.size() == 1 else amount * 0.5
		var moved = 0
		for st in cands:
			moved += st.supply(c, int(round(share * (1.2 if st == cands[0] and cands.size() > 1 else 1.0))))
		transported_month[c] = transported_month.get(c, 0) + moved

## Recibe carga entregada; las secundarias la transforman
func deliver(cargo: String, amount: int) -> void:
	var d = def()
	delivered_year += amount
	if d.has("converts") and d.converts.has(cargo):
		var outc: String = d.converts[cargo]
		stock[outc] = stock.get(outc, 0.0) + amount * 0.9
	if d.has("byproduct"):
		for c in d.byproduct.keys():
			if Game.cargo_available(c):
				stock[c] = stock.get(c, 0.0) + amount * d.byproduct[c]

func month_end() -> void:
	produced_last = produced_month.duplicate()
	transported_last = transported_month.duplicate()
	produced_month.clear()
	transported_month.clear()

func transported_pct(c: String) -> int:
	var p: int = produced_last.get(c, 0)
	if p == 0:
		return 0
	return int(100.0 * transported_last.get(c, 0) / p)

func is_primary() -> bool:
	return not production.is_empty()

func to_dict() -> Dictionary:
	return {"id": id, "type": type, "name": name, "pos": [pos.x, pos.y], "production": production, "stock": stock,
		"produced_last": produced_last, "transported_last": transported_last, "years_unserved": years_unserved, "delivered_year": delivered_year}

func from_dict(d: Dictionary) -> void:
	id = d.id
	type = d.type
	name = d.name
	pos = Vector2i(d.pos[0], d.pos[1])
	size = Defs.INDUSTRY[type].size
	production = d.production
	stock = d.stock
	produced_last = d.produced_last
	transported_last = d.transported_last
	years_unserved = d.years_unserved
	delivered_year = d.delivered_year
