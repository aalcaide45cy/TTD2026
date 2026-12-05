extends Node
## Genera capturas: godot --path . res://tools/Screenshot.tscn -- out=/tmp/shot.png year=1830 seed=7
func _ready() -> void:
	var args = {}
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var main = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	await get_tree().process_frame
	Game.new_game({"size": int(args.get("size", "96")), "seed": int(args.get("seed", "7")), "year": int(args.get("year", "1830"))})
	for i in 10:
		await get_tree().process_frame
	main.camera.zoom = Vector2(float(args.get("zoom", "1.3")), float(args.get("zoom", "1.3")))
	if args.has("demo"):
		_demo(main)
		for i in 5:
			await get_tree().process_frame
	if args.has("menu"):
		Game.world = null
	for i in 10:
		await get_tree().process_frame
	var img = get_viewport().get_texture().get_image()
	img.save_png(args.get("out", "/tmp/shot.png"))
	get_tree().quit()

func _demo(main) -> void:
	var w: World = Game.world
	var town = w.towns[0]
	for t in w.towns:
		if t.population > town.population:
			town = t
	var straight = []
	for i in w.road.size():
		if (w.road[i] == 5 or w.road[i] == 10) and w.obj_kind[i] == World.K.NONE and (w.xy(i) - town.center).length() < 10:
			straight.append(i)
	var a = straight[0]
	var b = straight[-1]
	var s1 = w.build_station(w.xy(a), "road_stop", false)
	var s2 = w.build_station(w.xy(b), "road_stop", false)
	var dep = -1
	for i in w.road.size():
		if dep >= 0: break
		if w.road[i] != 0 and w.obj_kind[i] == World.K.NONE and (w.xy(i) - town.center).length() < 6:
			for d in 4:
				var n = w.neighbor(i, d)
				if n >= 0 and w.build_depot(w.xy(n), "road_depot", false).ok:
					dep = n
					break
	for k in 3:
		var v = Game.buy_vehicle("stagecoach" if k < 2 else "horse_cart", dep, "passengers" if k < 2 else "goods").vehicle
		Game.add_order(v, s1.station)
		Game.add_order(v, s2.station)
		v.start()
	# vía con estación al lado de la ciudad
	var c = town.center
	var built = false
	for off in [Vector2i(-6, 4), Vector2i(4, 4), Vector2i(-6, -5), Vector2i(3, -6), Vector2i(-8, 6)]:
		var p0 = c + off
		var p1 = p0 + Vector2i(9, 0)
		if w.build_rail(p0, p1, 1, true).ok:
			w.build_rail(p0, p1, 1, false)
			var r1 = w.build_station(p0 + Vector2i(1, 0), "rail_station", false)
			var r2 = w.build_station(p1 - Vector2i(1, 0), "rail_station", false)
			for x in range(p0.x + 3, p1.x - 2):
				var dr = w.build_depot(Vector2i(x, p0.y + 1), "rail_depot", false)
				if dr.ok and r1.ok and r2.ok:
					var tr = Game.buy_vehicle("steam_pioneer", w.idx(x, p0.y + 1), "passengers", ["wagon_pass", "wagon_pass", "wagon_pass"]).vehicle
					Game.add_order(tr, r1.station)
					Game.add_order(tr, r2.station)
					tr.start()
					built = true
					break
			if built: break
	for k in 40:
		Game.step(Defs.DAY_SECONDS / 4.0)
	main.center_on(Vector2(town.center) + Vector2(0.5, 0.5))
	main.vehicles_layer._process(0.0)
