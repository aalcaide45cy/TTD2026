extends Node
## Estado global de la partida: fecha, dinero, vehículos, eventos y guardado.

signal world_ready
signal money_changed(money: float)
signal date_changed(day_abs: int)
signal news_posted(text: String, kind: String)
signal vehicle_added(v)
signal vehicle_removed(v)
signal era_changed(era: int)
signal game_over(reason: String)
signal income_at(grid_pos: Vector2, amount: float)

const EPOCH := 1800
const MONTH_DAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
const MONTH_NAMES := ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"]
const CARGO_FROM := {"chemicals": 1910, "rare_metals": 1960, "electronics": 1965, "lithium": 2000, "batteries": 2005, "hydrogen": 2030, "oil": 1875, "fuel": 1885}
const SPEEDS := [0.0, 1.0, 2.0, 4.0, 8.0, 16.0]

var world: World
var vehicles: Array = []
var next_vehicle_id = 1
var money = 0.0
var loan = 0.0
var company_name = "Mi Compañía de Transportes"
var day_abs = 0
var day_accum = 0.0
var speed_idx = 1
var start_year = 1830
var era = 0
var finances = {}       # categoría -> importe este año
var finances_last = {}
var history: Array = []  # [{year, income, expense, value}]
var news_log: Array = []
var first_arrivals = {} # "station:cargo" -> true
var neg_quarters = 0
var running = false
var map_seed = 0
var vehicle_counters = {}
var deliveries_total = {}
var paused_by_menu = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

# ------------------------------------------------------------ fecha
func year() -> int:
	return EPOCH + day_abs / 365

func day_of_year() -> int:
	return day_abs % 365

func month() -> int:
	var d = day_of_year()
	var m = 0
	while m < 11 and d >= MONTH_DAYS[m]:
		d -= MONTH_DAYS[m]
		m += 1
	return m

func day_of_month() -> int:
	var d = day_of_year()
	var m = 0
	while m < 11 and d >= MONTH_DAYS[m]:
		d -= MONTH_DAYS[m]
		m += 1
	return d + 1

func date_str() -> String:
	return "%d %s %d" % [day_of_month(), MONTH_NAMES[month()], year()]

func cargo_available(c: String) -> bool:
	return year() >= CARGO_FROM.get(c, 0)

func inflation() -> float:
	return 1.0 + max(0, year() - 1830) * 0.012

func max_loan() -> float:
	return round(300000.0 * inflation() / 10000.0) * 10000.0

# ------------------------------------------------------------ nueva partida
func new_game(opts: Dictionary) -> void:
	vehicles.clear()
	news_log.clear()
	first_arrivals.clear()
	finances.clear()
	finances_last.clear()
	history.clear()
	vehicle_counters.clear()
	deliveries_total.clear()
	next_vehicle_id = 1
	start_year = opts.get("year", 1830)
	day_abs = (start_year - EPOCH) * 365
	era = Defs.era_of_year(start_year)
	map_seed = opts.get("seed", randi())
	company_name = opts.get("company", "Mi Compañía de Transportes")
	world = World.new()
	WorldGen.generate(world, opts.get("size", 128), map_seed, start_year, opts)
	for st in world.stations.values():
		st.update_acceptance()
	loan = 100000.0 * inflation()
	loan = round(loan / 10000.0) * 10000.0
	money = loan
	neg_quarters = 0
	speed_idx = 1
	running = true
	world_ready.emit()
	money_changed.emit(money)
	news("Bienvenido a %s. ¡Es %s y empieza la %s!" % [company_name, date_str(), Defs.ERAS[era].name], "era")

# ------------------------------------------------------------ dinero
func can_afford(c: float) -> bool:
	return money >= c

func spend(amount: float, cat: String, emit := true) -> void:
	money -= amount
	finances[cat] = finances.get(cat, 0.0) - amount
	if emit:
		money_changed.emit(money)

func earn(amount: float, cat: String) -> void:
	money += amount
	finances[cat] = finances.get(cat, 0.0) + amount
	money_changed.emit(money)

func borrow(amount: float) -> void:
	amount = min(amount, max_loan() - loan)
	if amount <= 0:
		return
	loan += amount
	money += amount
	money_changed.emit(money)

func repay(amount: float) -> void:
	amount = min(amount, loan, money)
	if amount <= 0:
		return
	loan -= amount
	money -= amount
	money_changed.emit(money)

## Ejecuta una operación de construcción cobrándola. Devuelve el resultado.
func try_build(result: Dictionary, apply: Callable) -> Dictionary:
	if not result.ok:
		return result
	if not can_afford(result.cost):
		return {"ok": false, "cost": result.cost, "err": "No hay suficiente dinero (%s)." % Defs.money_str(result.cost)}
	var r: Dictionary = apply.call()
	if r.ok:
		spend(r.cost, "construction")
	return r

# ------------------------------------------------------------ pagos
func cargo_payment(cargo: String, amount: int, dist: float, days: int) -> float:
	var cd: Dictionary = Defs.CARGO[cargo]
	var tf = 1.0
	if days > cd.days:
		tf = max(0.25, 1.0 - float(days - cd.days) / (cd.days * 3.0))
	return amount * cd.pay * max(dist, 1.0) * tf * inflation() * 1.6

func deliver_cargo(v, st, cargo: String, amount: int, pay: float) -> void:
	earn(pay, "income")
	income_at.emit(st.center(), pay)
	deliveries_total[cargo] = deliveries_total.get(cargo, 0) + amount
	var c = st.catchment()
	var best = null
	var bd = 1e9
	for ind in world.industries_in_rect(c):
		if cargo in ind.accepted_cargos():
			var d: float = ind.center().distance_to(st.center())
			if d < bd:
				bd = d
				best = ind
	if best != null:
		best.deliver(cargo, amount)
	else:
		var houses = world.houses_in_rect(c)
		if not houses.is_empty():
			var t = world.town_by_id(world.houses[houses[0]].town)
			if t:
				t.delivered(cargo, amount)
	var key = "%d:%s" % [st.id, cargo]
	if not first_arrivals.has(key):
		first_arrivals[key] = true
		var what = "pasajeros" if cargo == "passengers" else Defs.CARGO[cargo].name.to_lower()
		news("¡Fiesta en %s! Llega el primer cargamento de %s con %s." % [st.name, what, v.name], "good")

func news(text: String, kind: String = "info") -> void:
	news_log.push_front({"date": date_str(), "text": text, "kind": kind})
	if news_log.size() > 200:
		news_log.pop_back()
	news_posted.emit(text, kind)

# ------------------------------------------------------------ vehículos
func buy_vehicle(def_id: String, at: int, cargo: String, wagons: Array = [], station = null) -> Dictionary:
	var d: Dictionary = Defs.VEHICLES[def_id]
	if not Defs.vehicle_available(def_id, year()):
		return {"ok": false, "err": "Ese vehículo no está disponible este año."}
	var price = float(d.price)
	for wid in wagons:
		price += Defs.VEHICLES[wid].price
	if not can_afford(price):
		return {"ok": false, "err": "No hay suficiente dinero (%s)." % Defs.money_str(price)}
	var v = Vehicle.new()
	v.world = world
	v.id = next_vehicle_id
	next_vehicle_id += 1
	v.def_id = def_id
	v.mode = d.mode
	v.wagons = wagons.duplicate()
	v.cargo = cargo
	v.compute_capacity()
	vehicle_counters[def_id] = vehicle_counters.get(def_id, 0) + 1
	v.name = "%s %d" % [d.name, vehicle_counters[def_id]]
	match d.mode:
		"road", "rail":
			v.tile = at
		"water":
			v.tile = world.shipyard_water(at)
		"air":
			if station == null:
				return {"ok": false, "err": "Los aviones se compran en un aeropuerto."}
			v.air_pos = station.center()
			v.orders.append({"station": station.id, "full": false, "unload": false})
	spend(price, "vehicles")
	vehicles.append(v)
	vehicle_added.emit(v)
	return {"ok": true, "vehicle": v}

func sell_vehicle(v) -> void:
	earn(v.value(), "vehicles")
	vehicles.erase(v)
	vehicle_removed.emit(v)

func add_order(v, st, full := false) -> String:
	if st == null:
		return "No es una estación."
	match v.mode:
		"road", "rail", "water":
			if not st.has_mode(v.mode):
				return "%s no tiene instalaciones de %s." % [st.name, Defs.MODE_NAMES[v.mode].to_lower()]
		"air":
			if not st.accepts_aircraft(v.vdef().air):
				return "%s no admite este tipo de aeronave." % st.name
			if not v.orders.is_empty():
				var prev = world.stations.get(v.orders[-1].station)
				if prev and prev.center().distance_to(st.center()) > v.vdef().range:
					return "Fuera de alcance (máx. %d casillas)." % v.vdef().range
	v.orders.append({"station": st.id, "full": full, "unload": false})
	st.mark_interest(v.cargo, day_abs)
	return ""

# ------------------------------------------------------------ simulación
func _process(delta: float) -> void:
	if not running or world == null or paused_by_menu:
		return
	var sp: float = SPEEDS[speed_idx]
	if sp <= 0:
		return
	step(delta * sp)

func step(dt: float) -> void:
	var remaining = dt
	while remaining > 0.0:
		var s: float = min(remaining, 0.1)
		remaining -= s
		for v in vehicles:
			v.update(s)
		day_accum += s
		while day_accum >= Defs.DAY_SECONDS:
			day_accum -= Defs.DAY_SECONDS
			_new_day()

func _new_day() -> void:
	var old_year = year()
	var old_month = month()
	day_abs += 1
	for v in vehicles:
		v.daily(day_abs)
	if day_abs % 8 == 0:
		var frac = 8.0 / 30.0
		for ind in world.industries:
			ind.produce(world, frac, day_abs)
		for t in world.towns:
			t.produce(world, frac)
		_update_ratings()
	if month() != old_month:
		_month_end()
	if year() != old_year:
		_year_end(old_year)
	date_changed.emit(day_abs)
	money_changed.emit(money)

func _update_ratings() -> void:
	var best_speed = {}
	for v in vehicles:
		for o in v.orders:
			best_speed[o.station] = max(best_speed.get(o.station, 0.0), v.max_speed_kmh())
	for st in world.stations.values():
		for c in st.last_pickup.keys():
			st.update_rating(c, day_abs, best_speed.get(st.id, 0.0))

func _month_end() -> void:
	for ind in world.industries:
		ind.month_end()
	for t in world.towns:
		for msg in t.month_end(world, year()):
			news(msg, "good")
	for st in world.stations.values():
		st.update_acceptance()
		st.stats_last = st.stats_month.duplicate()
		st.stats_month.clear()
	# mantenimiento de infraestructura
	var roads = 0
	var rails = 0
	for i in world.road.size():
		if world.road[i] != 0 and world.road_owner[i] == 0:
			roads += 1
		if world.rail[i] != 0:
			rails += 1
	var stc = 0
	for st in world.stations.values():
		stc += st.parts.size()
	var maint = (roads * 2.0 + rails * 5.0 + stc * 40.0 + world.links.size() * 6.0) * inflation()
	spend(maint, "property")
	if loan > 0:
		spend(loan * 0.05 / 12.0, "interest")
	if month() % 3 == 0:
		if money < 0:
			neg_quarters += 1
			if neg_quarters == 2:
				news("Tu compañía está en números rojos. ¡Pide un préstamo o reduce gastos!", "warn")
			if neg_quarters >= 4:
				running = false
				game_over.emit("La compañía ha quebrado tras un año en números rojos.")
		else:
			neg_quarters = 0

func _year_end(old_year: int) -> void:
	var y = year()
	var income: float = finances.get("income", 0.0)
	var expense = 0.0
	for k in finances.keys():
		if k != "income":
			expense += finances[k]
	history.append({"year": old_year, "income": income, "expense": expense, "value": company_value()})
	finances_last = finances.duplicate()
	finances.clear()
	for v in vehicles:
		v.year_end()
	# nuevos vehículos e infraestructuras
	for id in Defs.VEHICLES.keys():
		var d: Dictionary = Defs.VEHICLES[id]
		if d.from == y and d.get("kind", "") != "wagon":
			news("¡Novedad! Ya está disponible: %s (%s)." % [d.name, Defs.MODE_NAMES[d.mode]], "new")
	for arr in [Defs.ROADS, Defs.RAILS, Defs.BRIDGES]:
		for d in arr:
			if d is Dictionary and d.has("from") and d.from == y:
				news("Nueva tecnología de construcción: %s." % d.name, "new")
	for k in Defs.STATIONS.keys():
		if Defs.STATIONS[k].from == y:
			news("Nueva infraestructura disponible: %s." % Defs.STATIONS[k].name, "new")
	var ne = Defs.era_of_year(y)
	if ne != era:
		era = ne
		era_changed.emit(era)
		news("Comienza la %s. Nuevas tecnologías transformarán el transporte." % Defs.ERAS[era].name, "era")
	_industry_year()
	if y % 1 == 0 and not OS.has_feature("headless_test"):
		save_game("user://autosave.sav")

func _industry_year() -> void:
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	var y = year()
	var to_close = []
	for ind in world.industries:
		var d: Dictionary = ind.def()
		if y >= d.to:
			to_close.append(ind)
			continue
		if ind.is_primary():
			var served = false
			for c in ind.production.keys():
				if ind.transported_pct(c) > 0:
					served = true
			if served:
				ind.years_unserved = 0
			else:
				ind.years_unserved += 1
			var good = 0
			for c in ind.production.keys():
				good = max(good, ind.transported_pct(c))
			var r = rng.randf()
			var up = 0.10 + good / 400.0
			var down = 0.10 if good > 40 else 0.2
			for c in ind.production.keys():
				if r < up:
					ind.production[c] = int(min(ind.production[c] * 1.35 + 2, 600))
				elif r > 1.0 - down:
					ind.production[c] = int(max(ind.production[c] * 0.75, 8))
			if r < up and good > 0:
				news("%s aumenta su producción." % ind.name, "good")
			if ind.years_unserved >= 6 and rng.randf() < 0.35:
				to_close.append(ind)
	for ind in to_close:
		close_industry(ind)
	# nuevas industrias
	var types = []
	for k in Defs.INDUSTRY.keys():
		var d: Dictionary = Defs.INDUSTRY[k]
		if y >= d.from and y < d.to:
			types.append(k)
	var target = int(world.w * world.h / 520.0)
	var n_new = 1 if rng.randf() < 0.7 else 0
	if world.industries.size() < target:
		n_new += 1
	# industrias de nueva era aparecen con prioridad
	for k in types:
		if Defs.INDUSTRY[k].from == y or Defs.INDUSTRY[k].from == y - 1:
			var ind = WorldGen.place_industry(world, k, rng)
			if ind:
				news("Se inaugura %s." % ind.name, "new")
	for n in n_new:
		var ind = WorldGen.place_industry(world, types[rng.randi() % types.size()], rng)
		if ind:
			news("Se inaugura %s." % ind.name, "new")

func close_industry(ind) -> void:
	world.industries.erase(ind)
	for y in range(ind.pos.y, ind.pos.y + ind.size.y):
		for x in range(ind.pos.x, ind.pos.x + ind.size.x):
			var i = world.idx(x, y)
			world.obj_kind[i] = World.K.NONE
			world.obj_id[i] = -1
	world.tiles_changed.emit(ind.rect().grow(2))
	news("%s ha cerrado." % ind.name, "warn")
	for st in world.stations.values():
		st.update_acceptance()

func company_value() -> float:
	var v = money - loan
	for veh in vehicles:
		v += veh.value()
	return v

# ------------------------------------------------------------ guardado
func save_game(path: String) -> bool:
	if world == null:
		return false
	var data = {
		"version": 1,
		"w": world.w, "h": world.h,
		"height": world.height, "terrain": world.terrain, "trees": world.trees,
		"road": world.road, "road_type": world.road_type, "road_owner": world.road_owner,
		"rail": world.rail, "rail_type": world.rail_type,
		"obj_kind": world.obj_kind, "obj_id": world.obj_id,
		"links": world.links, "depots": world.depots, "houses": world.houses,
		"next_station_id": world.next_station_id,
		"towns": world.towns.map(func(t): return t.to_dict()),
		"industries": world.industries.map(func(t): return t.to_dict()),
		"stations": world.stations.values().map(func(t): return t.to_dict()),
		"vehicles": vehicles.map(func(t): return t.to_dict()),
		"next_vehicle_id": next_vehicle_id, "vehicle_counters": vehicle_counters,
		"money": money, "loan": loan, "company": company_name, "day_abs": day_abs, "start_year": start_year,
		"finances": finances, "finances_last": finances_last, "history": history, "news": news_log,
		"first_arrivals": first_arrivals, "seed": map_seed, "deliveries_total": deliveries_total,
	}
	var f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_var(data)
	return true

func load_game(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f = FileAccess.open(path, FileAccess.READ)
	var data = f.get_var()
	if not data is Dictionary:
		return false
	world = World.new()
	world.setup(data.w, data.h)
	for k in ["height", "terrain", "trees", "road", "road_type", "road_owner", "rail", "rail_type", "obj_kind", "obj_id"]:
		world.set(k, data[k])
	world.links = data.links
	world.depots = data.depots
	world.houses = data.houses
	world.next_station_id = data.next_station_id
	for td in data.towns:
		var t = Town.new()
		t.from_dict(td)
		world.towns.append(t)
	for idd in data.industries:
		var ind = Industry.new()
		ind.from_dict(idd)
		world.industries.append(ind)
	for sd in data.stations:
		var st = Station.new()
		st.from_dict(sd, world)
		world.stations[st.id] = st
	for t in world.towns:
		t.recalc(world)
	for st in world.stations.values():
		st.update_acceptance()
	money = data.money
	loan = data.loan
	company_name = data.company
	day_abs = data.day_abs
	start_year = data.start_year
	finances = data.finances
	finances_last = data.finances_last
	history = data.history
	news_log = data.news
	first_arrivals = data.first_arrivals
	map_seed = data.seed
	deliveries_total = data.get("deliveries_total", {})
	era = Defs.era_of_year(year())
	vehicles.clear()
	next_vehicle_id = data.next_vehicle_id
	vehicle_counters = data.vehicle_counters
	running = true
	world_ready.emit()
	for vd in data.vehicles:
		var v = Vehicle.new()
		v.from_dict(vd, world)
		vehicles.append(v)
		vehicle_added.emit(v)
	money_changed.emit(money)
	return true
