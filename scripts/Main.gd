extends Node2D
## Escena principal: monta capas, cámara, herramientas de construcción y la interfaz.

const MapRendererScript := preload("res://scripts/render/MapRenderer.gd")
const ObjectLayerScript := preload("res://scripts/render/ObjectLayer.gd")
const VehicleLayerScript := preload("res://scripts/render/VehicleLayer.gd")
const BridgeLayerScript := preload("res://scripts/render/BridgeLayer.gd")
const OverlayScript := preload("res://scripts/render/Overlay.gd")
const UIScript := preload("res://scripts/ui/UI.gd")

var renderer
var objects
var vehicles_layer
var bridges
var overlay
var ui
var camera: Camera2D

var tool = "info"
var tool_param = null
var drag_start = Vector2i(-1, -1)
var dragging = false
var panning = false
var pan_origin = Vector2.ZERO
var order_vehicle = null
var follow_vehicle = null
var hover = Vector2i(-1, -1)
var last_preview = {}

func _ready() -> void:
	renderer = Node2D.new()
	renderer.set_script(MapRendererScript)
	add_child(renderer)
	bridges = Node2D.new()
	bridges.set_script(BridgeLayerScript)
	add_child(bridges)
	objects = Node2D.new()
	objects.set_script(ObjectLayerScript)
	add_child(objects)
	overlay = Node2D.new()
	overlay.set_script(OverlayScript)
	overlay.z_index = 20
	add_child(overlay)
	vehicles_layer = Node.new()
	vehicles_layer.set_script(VehicleLayerScript)
	add_child(vehicles_layer)
	camera = Camera2D.new()
	camera.position_smoothing_enabled = false
	add_child(camera)
	camera.make_current()
	ui = CanvasLayer.new()
	ui.set_script(UIScript)
	ui.main = self
	add_child(ui)
	Game.world_ready.connect(_on_world_ready)
	Game.era_changed.connect(func(_e): objects.refresh_all())
	Game.income_at.connect(_on_income)
	if Game.world != null:
		_on_world_ready()
	else:
		ui.show_main_menu()

func _on_world_ready() -> void:
	renderer.setup(Game.world)
	bridges.setup(Game.world)
	objects.setup(Game.world, renderer)
	overlay.world = Game.world
	vehicles_layer.setup(objects)
	order_vehicle = null
	follow_vehicle = null
	set_tool("info")
	# centrar cámara en la ciudad más grande
	var best = null
	for t in Game.world.towns:
		if best == null or t.population > best.population:
			best = t
	if best:
		center_on(Vector2(best.center) + Vector2(0.5, 0.5))
	else:
		center_on(Vector2(Game.world.w / 2.0, Game.world.h / 2.0))
	camera.zoom = Vector2(1.2, 1.2)
	ui.on_world_ready()

func center_on(g: Vector2) -> void:
	var hh = 0.0
	if Game.world and Game.world.inside(int(g.x), int(g.y)):
		hh = Game.world.height[Game.world.idx(int(g.x), int(g.y))]
	camera.position = Iso.to_screen(g.x, g.y, hh)

# ------------------------------------------------------------ herramientas
func set_tool(t: String, param = null) -> void:
	tool = t
	tool_param = param
	dragging = false
	overlay.preview_tiles = []
	overlay.footprint = Rect2i()
	overlay.area = Rect2i()
	if t != "order":
		order_vehicle = null
	ui.on_tool_changed(t, param)

func start_orders(v) -> void:
	order_vehicle = v
	set_tool("order", v)
	order_vehicle = v

func _unhandled_input(event: InputEvent) -> void:
	if Game.world == null:
		return
	if event is InputEventMouseButton:
		var mb = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom(1.12, mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom(1.0 / 1.12, mb.position)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				panning = true
				pan_origin = mb.position
				follow_vehicle = null
			else:
				if panning and mb.button_index == MOUSE_BUTTON_RIGHT and mb.position.distance_to(pan_origin) < 4:
					# clic derecho sin arrastrar = cancelar herramienta
					set_tool("info")
				panning = false
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			var t = _tile_at_mouse()
			if mb.pressed:
				drag_start = t
				dragging = true
				_update_preview(t)
			elif dragging:
				dragging = false
				_apply_tool(drag_start, t)
	elif event is InputEventMouseMotion:
		var mm = event as InputEventMouseMotion
		if panning:
			camera.position -= mm.relative / camera.zoom
		var t = _tile_at_mouse()
		if t != hover:
			hover = t
			overlay.hover = t
			_update_preview(t)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				set_tool("info")
			KEY_SPACE:
				ui.toggle_pause()
			KEY_G:
				renderer.show_grid = not renderer.show_grid
				renderer.redraw_all()
			KEY_1: ui.set_speed(1)
			KEY_2: ui.set_speed(2)
			KEY_3: ui.set_speed(3)
			KEY_4: ui.set_speed(4)
			KEY_5: ui.set_speed(5)
			KEY_DELETE: set_tool("demolish")
			KEY_F5: ui.quick_save()
			KEY_F9: ui.quick_load()

func _zoom(f: float, mouse: Vector2) -> void:
	var before = get_global_mouse_position()
	camera.zoom = (camera.zoom * f).clamp(Vector2(0.3, 0.3), Vector2(4, 4))
	var after = get_global_mouse_position()
	camera.position += before - after

func _process(delta: float) -> void:
	if Game.world == null:
		return
	var mv = Vector2.ZERO
	if not ui.text_focus():
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): mv.y -= 1
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): mv.y += 1
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): mv.x -= 1
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): mv.x += 1
	if mv != Vector2.ZERO:
		camera.position += mv.normalized() * 700.0 * delta / camera.zoom.x
		follow_vehicle = null
	if follow_vehicle != null:
		if follow_vehicle in Game.vehicles:
			var info: Array = follow_vehicle.world_pos()
			camera.position = camera.position.lerp(Iso.to_screen(info[0].x, info[0].y, info[1]), 0.15)
		else:
			follow_vehicle = null
	# ruta del vehículo seleccionado
	var sel = vehicles_layer.selected
	if sel != null and sel in Game.vehicles:
		var pts = []
		for o in sel.orders:
			var st = Game.world.stations.get(o.station)
			if st:
				pts.append(st.center())
		if pts.size() >= 2:
			pts.append(pts[0])
		overlay.route = pts
	else:
		overlay.route = []

func _tile_at_mouse() -> Vector2i:
	return renderer.pick_tile(get_global_mouse_position())

func vehicle_at_mouse():
	var mp = get_global_mouse_position()
	var best = null
	var bd = 22.0 / camera.zoom.x + 6
	for v in Game.vehicles:
		var info: Array = v.world_pos()
		if info[2]:
			continue
		var p = Iso.to_screen(info[0].x, info[0].y, info[1])
		var d = p.distance_to(mp)
		if d < bd:
			bd = d
			best = v
	return best

# ------------------------------------------------------------ previsualización y aplicación
func _dry(a: Vector2i, b: Vector2i) -> Dictionary:
	var w: World = Game.world
	match tool:
		"road": return w.build_road(a, b, tool_param, true)
		"rail": return w.build_rail(a, b, tool_param, true)
		"bridge": return w.build_bridge(a, b, tool_param.type, tool_param.mode, tool_param.ttype, true)
		"tunnel": return w.build_tunnel(a, b, tool_param.mode, tool_param.ttype, true)
		"station": return w.build_station(b, tool_param, true)
		"depot": return w.build_depot(b, tool_param, true)
		"demolish":
			var cost = 0
			var r = Rect2i(a, Vector2i.ONE).expand(b)
			r.size += Vector2i.ONE
			var any = false
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					var res = w.demolish(Vector2i(x, y), true)
					if res.ok:
						cost += res.cost
						any = true
			return {"ok": any, "cost": cost, "err": "" if any else "Nada que demoler."}
		"raise", "lower":
			return w.terraform(b, 1 if tool == "raise" else -1, true)
		"tree": return w.plant_tree(b, true)
	return {"ok": true, "cost": 0, "err": ""}

func _update_preview(t: Vector2i) -> void:
	var w: World = Game.world
	if w == null or not w.inside_v(t):
		overlay.preview_tiles = []
		ui.set_hint("")
		return
	overlay.footprint = Rect2i()
	overlay.area = Rect2i()
	match tool:
		"info", "order":
			overlay.preview_tiles = []
			ui.set_hint("")
			return
		"road", "rail":
			var a = drag_start if dragging else t
			overlay.preview_tiles = w.l_path(a, t)
		"bridge", "tunnel":
			var a2 = drag_start if dragging else t
			var b2 = t
			if dragging and a2.x != b2.x and a2.y != b2.y:
				if abs(b2.x - a2.x) > abs(b2.y - a2.y):
					b2.y = a2.y
				else:
					b2.x = a2.x
			overlay.preview_tiles = w.l_path(a2, b2)
		"station":
			var sd: Dictionary = Defs.STATIONS[tool_param]
			overlay.footprint = Rect2i(t, sd.size)
			overlay.area = Rect2i(t, sd.size).grow(sd.radius)
			overlay.preview_tiles = []
		"demolish":
			var a3 = drag_start if dragging else t
			var r = Rect2i(a3, Vector2i.ONE).expand(t)
			r.size += Vector2i.ONE
			var pts = []
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					pts.append(Vector2i(x, y))
			overlay.preview_tiles = pts
		_:
			overlay.preview_tiles = [t]
	if tool in ["road", "rail", "bridge", "tunnel"] and not dragging:
		overlay.preview_ok = true
		ui.set_hint("Haz clic y arrastra para construir.")
		return
	var a4 = drag_start if dragging else t
	var b4 = t
	if tool in ["bridge", "tunnel"] and overlay.preview_tiles.size() > 0:
		b4 = overlay.preview_tiles[-1]
	var res = _dry(a4, b4)
	overlay.preview_ok = res.ok
	if res.ok:
		ui.set_hint("Coste: %s" % Defs.money_str(res.cost))
	else:
		ui.set_hint(res.err)

func _apply_tool(a: Vector2i, b: Vector2i) -> void:
	var w: World = Game.world
	if not w.inside_v(b) or not w.inside_v(a):
		return
	match tool:
		"info":
			var v = vehicle_at_mouse()
			if v != null:
				ui.open_vehicle(v)
			else:
				ui.open_tile_info(b)
			return
		"order":
			var st = w.station_at(w.idx(b.x, b.y))
			if st == null:
				ui.toast("Haz clic en una estación para añadirla a la ruta.")
				return
			var err: String = Game.add_order(order_vehicle, st)
			if err != "":
				ui.toast(err)
			else:
				ui.toast("Orden añadida: %s" % st.name)
				if order_vehicle.state == "stopped" and order_vehicle.orders.size() >= 2:
					order_vehicle.start()
				ui.refresh_vehicle_window()
			return
	if tool in ["bridge", "tunnel"] and a.x != b.x and a.y != b.y:
		if abs(b.x - a.x) > abs(b.y - a.y):
			b.y = a.y
		else:
			b.x = a.x
	var res = _dry(a, b)
	if not res.ok:
		if res.err != "":
			ui.toast(res.err)
		return
	if not Game.can_afford(res.cost):
		ui.toast("No hay suficiente dinero (%s)." % Defs.money_str(res.cost))
		return
	var real: Dictionary
	match tool:
		"road": real = w.build_road(a, b, tool_param, false)
		"rail": real = w.build_rail(a, b, tool_param, false)
		"bridge": real = w.build_bridge(a, b, tool_param.type, tool_param.mode, tool_param.ttype, false)
		"tunnel": real = w.build_tunnel(a, b, tool_param.mode, tool_param.ttype, false)
		"station":
			real = w.build_station(b, tool_param, false)
		"depot": real = w.build_depot(b, tool_param, false)
		"demolish":
			var cost = 0
			var r = Rect2i(a, Vector2i.ONE).expand(b)
			r.size += Vector2i.ONE
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					var rr = w.demolish(Vector2i(x, y), false)
					if rr.ok:
						cost += rr.cost
			real = {"ok": true, "cost": cost}
		"raise", "lower":
			real = w.terraform(b, 1 if tool == "raise" else -1, false)
		"tree": real = w.plant_tree(b, false)
	if real.ok:
		Game.spend(real.cost, "construction")
		ui.sfx("build")
		if tool == "demolish":
			for v in Game.vehicles.duplicate():
				if v.mode in ["road", "rail"] and v.state != "stopped":
					pass
	_update_preview(b)

# ------------------------------------------------------------ ingresos flotantes
const FloatTextScript := preload("res://scripts/render/FloatText.gd")

func _on_income(g: Vector2, amount: float) -> void:
	if Game.world == null:
		return
	var hh = 0.0
	if Game.world.inside(int(g.x), int(g.y)):
		hh = Game.world.height[Game.world.idx(int(g.x), int(g.y))]
	var ft = Node2D.new()
	ft.set_script(FloatTextScript)
	ft.text = "+" + Defs.money_str(amount)
	ft.position = Iso.to_screen(g.x, g.y, hh + 4)
	ft.z_index = 30
	add_child(ft)
	ui.sfx("cash")
