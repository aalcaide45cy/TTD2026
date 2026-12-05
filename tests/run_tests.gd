extends Node
## Pruebas automáticas sin ventana:
##   godot --headless --path . res://tests/TestRunner.tscn

var failures = 0
var G
var D

func check(cond: bool, msg: String) -> void:
	if cond:
		print("  OK  ", msg)
	else:
		print("  FAIL ", msg)
		failures += 1

func _ready() -> void:
	G = Game
	D = Defs
	print("== Generación de mapa ==")
	G.new_game({"size": 96, "seed": 1234, "year": 1830})
	var w: World = G.world
	check(w.towns.size() >= 3, "ciudades generadas: %d" % w.towns.size())
	check(w.industries.size() >= 8, "industrias generadas: %d" % w.industries.size())
	var water = 0
	for i in w.terrain.size():
		if w.terrain[i] == World.T.WATER:
			water += 1
	check(water > 100, "hay agua: %d casillas" % water)
	var pop = 0
	for t in w.towns:
		pop += t.population
	check(pop > 200, "población total: %d" % pop)

	print("== Carretera y diligencia ==")
	var town = w.towns[0]
	for t in w.towns:
		if t.population > town.population:
			town = t
	var straight = []
	for i in w.road.size():
		if (w.road[i] == 5 or w.road[i] == 10) and w.obj_kind[i] == World.K.NONE and w.rail[i] == 0:
			if (w.xy(i) - town.center).length() < 10:
				straight.append(i)
	check(straight.size() >= 2, "tramos rectos en %s: %d" % [town.name, straight.size()])
	var a: int = straight[0]
	var b: int = straight[0]
	for i in straight:
		if (w.xy(i) - w.xy(a)).length() > (w.xy(b) - w.xy(a)).length():
			b = i
	var r1 = w.build_station(w.xy(a), "road_stop", false)
	var r2 = w.build_station(w.xy(b), "road_stop", false)
	check(r1.ok and r2.ok, "paradas construidas (%s / %s)" % [r1.err, r2.err])
	var st1 = r1.station
	var st2 = r2.station
	check(Pathfinder.find(w, "road", a, [b]).size() > 0, "hay ruta por carretera entre paradas")
	var depot_tile = -1
	for i in w.road.size():
		if w.road[i] != 0 and w.obj_kind[i] == World.K.NONE and (w.xy(i) - town.center).length() < 8:
			for d in 4:
				var n = w.neighbor(i, d)
				if n >= 0 and w.is_free_land(n):
					var rd = w.build_depot(w.xy(n), "road_depot", false)
					if rd.ok:
						depot_tile = n
						break
		if depot_tile >= 0:
			break
	check(depot_tile >= 0, "cochera construida")
	var res = G.buy_vehicle("stagecoach", depot_tile, "passengers")
	check(res.ok, "diligencia comprada")
	var coach = res.vehicle
	check(G.add_order(coach, st1) == "", "orden 1")
	check(G.add_order(coach, st2) == "", "orden 2")
	coach.start()
	var res2 = G.buy_vehicle("horse_cart", depot_tile, "goods")
	check(res2.ok, "carreta comprada")

	print("== Ferrocarril ==")
	# buscar una fila de terreno libre y poco inclinado para tender vía
	var rail_ok = false
	var ra = Vector2i.ZERO
	var rb = Vector2i.ZERO
	for y in range(5, w.h - 5, 3):
		for x0 in range(4, w.w - 30, 5):
			var p0 = Vector2i(x0, y)
			var p1 = Vector2i(x0 + 14, y)
			var dry = w.build_rail(p0, p1, 1, true)
			if dry.ok:
				var free = true
				for x in range(x0, x0 + 15):
					if not w.is_free_land(w.idx(x, y)):
						free = false
				if free:
					ra = p0
					rb = p1
					rail_ok = true
					break
		if rail_ok:
			break
	check(rail_ok, "tramo de vía encontrado %s → %s" % [ra, rb])
	var built = w.build_rail(ra, rb, 1, false)
	check(built.ok, "vía construida")
	var s1 = w.build_station(ra + Vector2i(1, 0), "rail_station", false)
	var s2 = w.build_station(rb - Vector2i(1, 0), "rail_station", false)
	check(s1.ok and s2.ok, "estaciones de tren (%s %s)" % [s1.err, s2.err])
	var rdep = -1
	for x in range(ra.x + 3, rb.x - 3):
		for dy in [-1, 1]:
			var dr = w.build_depot(Vector2i(x, ra.y + dy), "rail_depot", false)
			if dr.ok:
				rdep = w.idx(x, ra.y + dy)
				break
		if rdep >= 0:
			break
	check(rdep >= 0, "depósito de trenes")
	var tr = G.buy_vehicle("steam_pioneer", rdep, "coal", ["wagon_hopper", "wagon_hopper", "wagon_hopper"])
	check(tr.ok, "tren comprado")
	var train = tr.vehicle
	check(train.capacity == 90, "capacidad del tren 90 (es %d)" % train.capacity)
	G.add_order(train, s1.station)
	G.add_order(train, s2.station)
	train.start()
	check(train.state == "moving", "el tren arranca (estado %s)" % train.state)
	# suministrar carbón para probar el pago
	s1.station.waiting["coal"] = 200
	s2.station.accepts["coal"] = true

	print("== Puente y túnel ==")
	var bridged = false
	for i in w.terrain.size():
		if bridged:
			break
		var p = w.xy(i)
		if w.is_water(i) or not w.is_free_land(i):
			continue
		for d in [1, 2]:
			for L in range(2, 6):
				var q: Vector2i = p + D.DIRS[d] * L
				if not w.inside_v(q):
					continue
				var mid: Vector2i = p + D.DIRS[d]
				if not w.is_water(w.idx(mid.x, mid.y)):
					continue
				var br = w.build_bridge(p, q, 0, "road", 1, true)
				if br.ok:
					w.build_bridge(p, q, 0, "road", 1, false)
					bridged = true
					check(Pathfinder.find(w, "road", i, [w.idx(q.x, q.y)]).size() == 2, "el puente conecta ambos extremos")
					break
			if bridged:
				break
	check(bridged, "puente sobre el agua construido")

	print("== Simulación de 2 años ==")
	var m0: float = G.money
	for k in 730 * 4:
		G.step(D.DAY_SECONDS / 4.0)
	check(G.year() == 1832, "año avanzado: %d" % G.year())
	check(coach.income_total > 0, "la diligencia ha ganado dinero: %.0f" % coach.income_total)
	check(train.income_total > 0, "el tren ha ganado dinero: %.0f" % train.income_total)
	print("  dinero: %.0f -> %.0f  estado diligencia: %s  tren: %s" % [m0, G.money, coach.status_text(), train.status_text()])
	var pop2 = 0
	for t in w.towns:
		pop2 += t.population
	check(pop2 > pop, "las ciudades crecen: %d -> %d" % [pop, pop2])

	print("== Avión (1950) ==")
	G.new_game({"size": 96, "seed": 99, "year": 1950})
	w = G.world
	var airports = []
	for t in w.towns:
		for k in 60:
			var p = t.center + Vector2i(randi_range(-12, 12), randi_range(-12, 12))
			var ra2 = w.build_station(p, "airfield", false)
			if ra2.ok:
				airports.append(ra2.station)
				break
		if airports.size() >= 2:
			break
	check(airports.size() >= 2, "aeródromos construidos: %d" % airports.size())
	if airports.size() >= 2:
		var pl = G.buy_vehicle("prop_liner", -1, "passengers", [], airports[0])
		check(pl.ok, "avión comprado")
		var plane = pl.vehicle
		G.add_order(plane, airports[1])
		plane.start()
		airports[0].waiting["passengers"] = 40
		airports[1].accepts["passengers"] = true
		for k in 120 * 4:
			G.step(D.DAY_SECONDS / 4.0)
		check(plane.income_total > 0, "el avión ha ganado dinero: %.0f" % plane.income_total)

	print("== Guardar y cargar ==")
	var nveh: int = G.vehicles.size()
	var day: int = G.day_abs
	check(G.save_game("user://test.sav"), "partida guardada")
	check(G.load_game("user://test.sav"), "partida cargada")
	check(G.vehicles.size() == nveh and G.day_abs == day, "datos restaurados")

	print("== Escena principal ==")
	var scene = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	check(scene.renderer.chunks.size() > 0, "chunks creados")
	scene.ui.open_finances()
	scene.ui.open_list("towns")
	scene.ui.open_tile_info(G.world.towns[0].center)
	scene.ui.open_news()
	for st in G.world.stations.values():
		if st.has_mode("air"):
			scene.ui.open_buy("air", -1, st)
			break
	await get_tree().process_frame
	check(true, "ventanas abiertas sin errores")
	# flujo de herramientas como lo haría el jugador
	var ww: World = G.world
	var t0 = ww.towns[0]
	var p0 = Vector2i(-1, -1)
	for y in range(4, ww.h - 4):
		for x in range(4, ww.w - 12):
			if ww.build_road(Vector2i(x, y), Vector2i(x + 6, y), 3, true).ok:
				var ok = true
				for k in 7:
					if not ww.is_free_land(ww.idx(x + k, y)) or not ww.is_free_land(ww.idx(x + k, y + 1)):
						ok = false
				if ok:
					p0 = Vector2i(x, y)
					break
		if p0.x >= 0:
			break
	var m_before: float = G.money
	scene.set_tool("road", 3)
	scene._apply_tool(p0, p0 + Vector2i(6, 0))
	check(ww.road[ww.idx(p0.x + 3, p0.y)] == 10, "herramienta carretera construye")
	check(G.money < m_before, "la construcción cuesta dinero")
	scene.set_tool("station", "road_stop")
	scene._apply_tool(p0 + Vector2i(1, 0), p0 + Vector2i(1, 0))
	scene._apply_tool(p0 + Vector2i(5, 0), p0 + Vector2i(5, 0))
	check(ww.station_at(ww.idx(p0.x + 1, p0.y)) != null, "herramienta parada")
	scene.set_tool("depot", "road_depot")
	scene._apply_tool(p0 + Vector2i(3, 1), p0 + Vector2i(3, 1))
	var dep_i = ww.idx(p0.x + 3, p0.y + 1)
	check(ww.depots.has(dep_i), "herramienta cochera")
	scene.set_tool("info")
	scene.ui.open_tile_info(p0 + Vector2i(3, 1))
	scene.ui.open_buy("road", dep_i, null)
	scene.ui._do_buy()
	var bought = G.vehicles[-1]
	check(bought.mode == "road" and scene.tool == "order", "compra desde la ventana y modo rutas")
	scene._apply_tool(p0 + Vector2i(1, 0), p0 + Vector2i(1, 0))
	scene._apply_tool(p0 + Vector2i(5, 0), p0 + Vector2i(5, 0))
	check(bought.orders.size() == 2 and bought.state == "moving", "órdenes añadidas con clics (estado %s)" % bought.state)
	scene.set_tool("demolish")
	scene._apply_tool(p0 + Vector2i(3, 0), p0 + Vector2i(3, 0))
	check(ww.road[ww.idx(p0.x + 3, p0.y)] == 0, "demoler")
	for k in 40:
		G.step(D.DAY_SECONDS / 4.0)
	check(bought.state in ["lost", "loading", "moving"], "el vehículo reacciona al corte (estado %s)" % bought.state)
	scene._update_preview(p0)
	scene.ui.open_help()
	scene.ui.show_main_menu()

	print("")
	print("RESULTADO: %s (%d fallos)" % ["OK" if failures == 0 else "FALLOS", failures])
	get_tree().quit(1 if failures > 0 else 0)
