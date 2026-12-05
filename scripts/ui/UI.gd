extends CanvasLayer
## Interfaz completa construida por código: barra superior, herramientas, ventanas y minimapa.

var main
var root: Control
var theme_res: Theme
var lbl_company: Label
var lbl_money: Label
var lbl_date: Label
var lbl_era: Label
var lbl_hint: Label
var lbl_news: Label
var lbl_toast: Label
var toast_t = 0.0
var speed_btns = []
var flyout: PanelContainer
var flyout_box: VBoxContainer
var tool_btns = {}
var current_cat = ""
var minimap: TextureRect
var minimap_t = 0.0
var menu_layer: Control
var last_road = 1
var last_rail = 1
var bridge_mode = "road"

# ventanas
var info_win: Window
var info_text: RichTextLabel
var info_buttons: HBoxContainer
var info_target = null
var veh_win: Window
var veh_text: RichTextLabel
var veh_orders: VBoxContainer
var veh_buttons: HBoxContainer
var veh_target = null
var buy_win: Window
var buy_list: ItemList
var buy_detail: RichTextLabel
var buy_cargo: OptionButton
var buy_wagon: OptionButton
var buy_count: SpinBox
var buy_ids = []
var buy_at = -1
var buy_station = null
var buy_mode = ""
var fin_win: Window
var fin_text: RichTextLabel
var list_win: Window
var list_items: ItemList
var list_kind = ""
var list_refs = []
var news_win: Window
var news_text: RichTextLabel
var refresh_t = 0.0

const BG := Color(0.10, 0.13, 0.18, 0.94)
const ACCENT := Color("e8b14a")

func _ready() -> void:
	layer = 10
	_build_theme()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme_res
	add_child(root)
	_build_topbar()
	_build_toolbar()
	_build_bottom()
	_build_minimap()
	_build_windows()
	Game.money_changed.connect(_on_money)
	Game.date_changed.connect(_on_date)
	Game.news_posted.connect(_on_news)
	Game.game_over.connect(_on_game_over)
	Game.era_changed.connect(func(_e): _rebuild_flyout())
	_set_hud_visible(false)

# ------------------------------------------------------------ tema
func _build_theme() -> void:
	theme_res = Theme.new()
	theme_res.default_font_size = 14
	var panel = StyleBoxFlat.new()
	panel.bg_color = BG
	panel.set_corner_radius_all(6)
	panel.set_content_margin_all(6)
	panel.border_color = Color(1, 1, 1, 0.08)
	panel.set_border_width_all(1)
	theme_res.set_stylebox("panel", "PanelContainer", panel)
	theme_res.set_stylebox("panel", "Panel", panel)
	var btn = StyleBoxFlat.new()
	btn.bg_color = Color(0.20, 0.25, 0.33)
	btn.set_corner_radius_all(4)
	btn.set_content_margin_all(5)
	var btn_h = btn.duplicate()
	btn_h.bg_color = Color(0.28, 0.35, 0.46)
	var btn_p = btn.duplicate()
	btn_p.bg_color = Color(0.55, 0.42, 0.18)
	var btn_d = btn.duplicate()
	btn_d.bg_color = Color(0.16, 0.18, 0.22)
	theme_res.set_stylebox("normal", "Button", btn)
	theme_res.set_stylebox("hover", "Button", btn_h)
	theme_res.set_stylebox("pressed", "Button", btn_p)
	theme_res.set_stylebox("disabled", "Button", btn_d)
	theme_res.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme_res.set_color("font_disabled_color", "Button", Color(0.5, 0.5, 0.55))
	var win = StyleBoxFlat.new()
	win.bg_color = Color(0.11, 0.14, 0.19, 0.97)
	win.set_corner_radius_all(6)
	win.border_color = ACCENT.darkened(0.3)
	win.set_border_width_all(1)
	win.expand_margin_top = 26
	win.set_content_margin_all(8)
	theme_res.set_stylebox("embedded_border", "Window", win)
	theme_res.set_stylebox("embedded_unfocused_border", "Window", win)
	theme_res.set_color("title_color", "Window", ACCENT)
	theme_res.set_constant("title_height", "Window", 26)

func _panel() -> PanelContainer:
	return PanelContainer.new()

func _button(text: String, cb: Callable, tip := "") -> Button:
	var b = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.pressed.connect(cb)
	return b

func _label(text: String, size := 14, col := Color.WHITE) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

# ------------------------------------------------------------ barra superior
var topbar: PanelContainer
var toolbar: PanelContainer
var bottombar: PanelContainer
var minimap_panel: PanelContainer

func _build_topbar() -> void:
	topbar = _panel()
	topbar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	topbar.offset_bottom = 40
	root.add_child(topbar)
	var hb = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	topbar.add_child(hb)
	lbl_company = _label("", 15, ACCENT)
	hb.add_child(lbl_company)
	lbl_money = _label("", 15)
	hb.add_child(lbl_money)
	lbl_date = _label("", 15)
	hb.add_child(lbl_date)
	lbl_era = _label("", 14)
	hb.add_child(lbl_era)
	var sp = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp)
	var names = ["II", "x1", "x2", "x4", "x8", "x16"]
	for k in names.size():
		var b = _button(names[k], set_speed.bind(k), "Velocidad (teclas 1-5, espacio = pausa)")
		b.toggle_mode = true
		hb.add_child(b)
		speed_btns.append(b)
	hb.add_child(VSeparator.new())
	hb.add_child(_button("Finanzas", open_finances))
	hb.add_child(_button("Vehículos", open_list.bind("vehicles")))
	hb.add_child(_button("Estaciones", open_list.bind("stations")))
	hb.add_child(_button("Ciudades", open_list.bind("towns")))
	hb.add_child(_button("Industrias", open_list.bind("industries")))
	hb.add_child(_button("Noticias", open_news))
	hb.add_child(_button("Ayuda", open_help))
	hb.add_child(_button("Guardar", quick_save, "F5"))
	hb.add_child(_button("Cargar", quick_load, "F9"))
	hb.add_child(_button("Menú", show_main_menu))

# ------------------------------------------------------------ herramientas
const CATS := [
	["info", "Info", "Inspeccionar (Esc)"],
	["road", "Carretera", "Caminos, carreteras y autopistas"],
	["rail", "Ferrocarril", "Vías, monorraíl, maglev e hyperloop"],
	["bridge", "Puentes", "Puentes y túneles"],
	["water", "Agua", "Muelles, astilleros y canales"],
	["air", "Aire", "Aeródromos, aeropuertos y helipuertos"],
	["terrain", "Terreno", "Modificar el terreno y plantar árboles"],
	["demolish", "Demoler", "Demoler (Supr)"],
]

func _build_toolbar() -> void:
	toolbar = _panel()
	toolbar.position = Vector2(8, 50)
	root.add_child(toolbar)
	var vb = VBoxContainer.new()
	toolbar.add_child(vb)
	for c in CATS:
		var b = _button(c[1], _on_cat.bind(c[0]), c[2])
		b.custom_minimum_size = Vector2(110, 34)
		b.toggle_mode = true
		vb.add_child(b)
		tool_btns[c[0]] = b
	flyout = _panel()
	flyout.position = Vector2(130, 50)
	flyout.visible = false
	root.add_child(flyout)
	var sc = ScrollContainer.new()
	sc.custom_minimum_size = Vector2(300, 0)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	flyout.add_child(sc)
	flyout_box = VBoxContainer.new()
	flyout_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(flyout_box)

func _on_cat(cat: String) -> void:
	if cat == "info":
		main.set_tool("info")
		flyout.visible = false
		current_cat = ""
		return
	if cat == "demolish":
		main.set_tool("demolish")
		flyout.visible = false
		current_cat = ""
		return
	if current_cat == cat and flyout.visible:
		flyout.visible = false
		current_cat = ""
		_sync_cat_buttons()
		return
	current_cat = cat
	_rebuild_flyout()
	flyout.visible = true
	_sync_cat_buttons()

func _sync_cat_buttons() -> void:
	for k in tool_btns.keys():
		tool_btns[k].button_pressed = (k == current_cat) or (k == main.tool and k in ["info", "demolish"])

func _opt(text: String, available: bool, year_from: int, cb: Callable, selected := false) -> void:
	var b = Button.new()
	b.text = text if available else "%s  (desde %d)" % [text, year_from]
	b.disabled = not available
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.toggle_mode = true
	b.button_pressed = selected
	b.pressed.connect(cb)
	flyout_box.add_child(b)

func _header(text: String) -> void:
	var l = _label(text, 13, ACCENT)
	flyout_box.add_child(l)

func _rebuild_flyout() -> void:
	if flyout_box == null or Game.world == null:
		return
	for c in flyout_box.get_children():
		c.queue_free()
	var y = Game.year()
	var t: String = main.tool if main else ""
	var p = main.tool_param if main else null
	match current_cat:
		"road":
			_header("Trazado (arrastrar)")
			for k in range(1, Defs.ROADS.size()):
				var d: Dictionary = Defs.ROADS[k]
				_opt("%s  ·  %d km/h  ·  %s/casilla" % [d.name, d.speed, Defs.money_str(d.cost)], y >= d.from, d.from, _pick.bind("road", k), t == "road" and p == k)
			_header("Construcciones")
			_opt("Parada (pasajeros y carga)", true, 0, _pick.bind("station", "road_stop"), t == "station" and p == "road_stop")
			_opt("Cochera (comprar vehículos)", true, 0, _pick.bind("depot", "road_depot"), t == "depot" and p == "road_depot")
		"rail":
			_header("Vías (arrastrar)")
			for k in range(1, Defs.RAILS.size()):
				var d: Dictionary = Defs.RAILS[k]
				_opt("%s  ·  %d km/h  ·  %s" % [d.name, d.speed, Defs.money_str(d.cost)], y >= d.from, d.from, _pick.bind("rail", k), t == "rail" and p == k)
			_header("Construcciones")
			_opt("Estación de tren (sobre vía recta)", true, 0, _pick.bind("station", "rail_station"), t == "station" and p == "rail_station")
			_opt("Depósito de trenes", true, 0, _pick.bind("depot", "rail_depot"), t == "depot" and p == "rail_depot")
		"bridge":
			_header("Puente o túnel para:")
			var hb = HBoxContainer.new()
			var b1 = _button("Carretera", func(): bridge_mode = "road"; _rebuild_flyout())
			b1.toggle_mode = true
			b1.button_pressed = bridge_mode == "road"
			var b2 = _button("Ferrocarril", func(): bridge_mode = "rail"; _rebuild_flyout())
			b2.toggle_mode = true
			b2.button_pressed = bridge_mode == "rail"
			hb.add_child(b1)
			hb.add_child(b2)
			flyout_box.add_child(hb)
			var tt = last_road if bridge_mode == "road" else last_rail
			var tname: String = Defs.ROADS[tt].name if bridge_mode == "road" else Defs.RAILS[tt].name
			flyout_box.add_child(_label("Llevará: %s (elige otro tipo en su menú)" % tname, 12, Color(0.8, 0.8, 0.85)))
			_header("Puentes (arrastrar de orilla a orilla)")
			for k in Defs.BRIDGES.size():
				var d: Dictionary = Defs.BRIDGES[k]
				_opt("%s  ·  máx %d  ·  %s/casilla" % [d.name, d.max_len, Defs.money_str(d.cost)], y >= d.from, d.from,
					_pick.bind("bridge", {"type": k, "mode": bridge_mode, "ttype": tt}), t == "bridge" and p is Dictionary and p.type == k)
			_header("Túnel (arrastrar entre dos laderas)")
			_opt("Túnel  ·  %s/casilla" % Defs.money_str(Defs.TUNNEL_COST), y >= Defs.TUNNEL_FROM, Defs.TUNNEL_FROM, _pick.bind("tunnel", {"mode": bridge_mode, "ttype": tt}), t == "tunnel")
		"water":
			_header("Puertos")
			_opt("Muelle (junto al agua)", true, 0, _pick.bind("station", "dock"), t == "station" and p == "dock")
			_opt("Astillero (comprar barcos)", true, 0, _pick.bind("depot", "shipyard"), t == "depot" and p == "shipyard")
			_header("Canales")
			_opt("Excavar (bajar terreno; a nivel 0 se inunda)", true, 0, _pick.bind("lower", null), t == "lower")
		"air":
			_header("Aeropuertos")
			for k in ["airfield", "airport", "heliport", "vertiport"]:
				var d: Dictionary = Defs.STATIONS[k]
				_opt("%s  ·  %dx%d  ·  %s" % [d.name, d.size.x, d.size.y, Defs.money_str(d.cost)], y >= d.from, d.from, _pick.bind("station", k), t == "station" and p == k)
			flyout_box.add_child(_label("Las aeronaves se compran desde la ventana del aeropuerto.", 12, Color(0.8, 0.8, 0.85)))
		"terrain":
			_opt("Subir terreno", true, 0, _pick.bind("raise", null), t == "raise")
			_opt("Bajar terreno", true, 0, _pick.bind("lower", null), t == "lower")
			_opt("Plantar árboles", true, 0, _pick.bind("tree", null), t == "tree")

func _pick(t: String, param) -> void:
	if t == "road":
		last_road = param
	if t == "rail":
		last_rail = param
	main.set_tool(t, param)
	_rebuild_flyout()

func on_tool_changed(t: String, _p) -> void:
	if t == "info" or t == "demolish":
		flyout.visible = false
		current_cat = ""
	_sync_cat_buttons()
	if t == "order":
		set_hint("Modo rutas: haz clic en estaciones para añadirlas. Esc o clic derecho para terminar.")
	elif t == "info":
		set_hint("")

# ------------------------------------------------------------ barra inferior
func _build_bottom() -> void:
	bottombar = _panel()
	bottombar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottombar.offset_top = -34
	bottombar.offset_right = -224
	root.add_child(bottombar)
	var hb = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 20)
	bottombar.add_child(hb)
	lbl_hint = _label("", 14, Color(0.85, 0.9, 1.0))
	lbl_hint.custom_minimum_size = Vector2(420, 0)
	hb.add_child(lbl_hint)
	lbl_news = _label("", 14, ACCENT)
	lbl_news.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_news.clip_text = true
	hb.add_child(lbl_news)
	lbl_toast = _label("", 16, Color.WHITE)
	lbl_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	lbl_toast.position = Vector2(-200, 60)
	lbl_toast.custom_minimum_size = Vector2(400, 0)
	lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl_toast.add_theme_constant_override("outline_size", 5)
	root.add_child(lbl_toast)

func set_hint(s: String) -> void:
	if lbl_hint:
		lbl_hint.text = s

func toast(s: String) -> void:
	lbl_toast.text = s
	lbl_toast.modulate.a = 1.0
	toast_t = 3.0

var _sfx_players = {}
var _sfx_last = {}

func sfx(name: String) -> void:
	var now = Time.get_ticks_msec()
	if now - int(_sfx_last.get(name, 0)) < 250:
		return
	_sfx_last[name] = now
	if not _sfx_players.has(name):
		var p = AudioStreamPlayer.new()
		p.stream = _make_sound(name)
		p.volume_db = -10.0
		add_child(p)
		_sfx_players[name] = p
	_sfx_players[name].play()

func _make_sound(name: String) -> AudioStreamWAV:
	var rate = 22050
	var notes = []
	match name:
		"cash": notes = [[1318.5, 0.07], [1760.0, 0.16]]
		"build": notes = [[140.0, 0.09]]
		_: notes = [[660.0, 0.08]]
	var data = PackedByteArray()
	for n in notes:
		var count = int(rate * n[1])
		for i in count:
			var env = 1.0 - float(i) / count
			var v = sin(TAU * n[0] * i / rate) * env * env
			if name == "build":
				v = (v + randf_range(-0.3, 0.3) * env) * 0.8
			var sv = int(clamp(v, -1.0, 1.0) * 20000)
			data.append(sv & 0xff)
			data.append((sv >> 8) & 0xff)
	var w = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

# ------------------------------------------------------------ minimapa
func _build_minimap() -> void:
	minimap_panel = _panel()
	minimap_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	minimap_panel.offset_left = -216
	minimap_panel.offset_top = -216
	minimap_panel.offset_right = -8
	minimap_panel.offset_bottom = -8
	root.add_child(minimap_panel)
	minimap = TextureRect.new()
	minimap.custom_minimum_size = Vector2(196, 196)
	minimap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	minimap.stretch_mode = TextureRect.STRETCH_SCALE
	minimap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	minimap.gui_input.connect(_on_minimap_input)
	minimap_panel.add_child(minimap)

func update_minimap() -> void:
	var w: World = Game.world
	if w == null:
		return
	var img = Image.create(w.w, w.h, false, Image.FORMAT_RGB8)
	for y in w.h:
		for x in w.w:
			var i = y * w.w + x
			var c: Color = main.renderer.TERRAIN_COLORS.get(w.terrain[i], Color.MAGENTA)
			if w.terrain[i] != World.T.WATER:
				c = c.darkened(0.25 - w.height[i] * 0.03)
			if w.trees[i] > 0:
				c = c.darkened(0.2)
			if w.road[i] != 0: c = Color("8c8c8c")
			if w.rail[i] != 0: c = Color("3a2a20")
			match w.obj_kind[i]:
				World.K.HOUSE: c = Color("c86040")
				World.K.INDUSTRY:
					var ind = w.industry_at(i)
					c = ind.def().color if ind else Color.WHITE
				World.K.STATION: c = Color("ffd84a")
				World.K.DEPOT: c = Color("ffa040")
			img.set_pixel(x, y, c)
	# rotar a vista isométrica no es necesario: se muestra en planta
	minimap.texture = ImageTexture.create_from_image(img)

func _on_minimap_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = ev.position / minimap.size
		main.center_on(Vector2(p.x * Game.world.w, p.y * Game.world.h))
	elif ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var p2: Vector2 = ev.position / minimap.size
		main.center_on(Vector2(p2.x * Game.world.w, p2.y * Game.world.h))

# ------------------------------------------------------------ eventos
func _on_money(m: float) -> void:
	lbl_money.text = "Dinero: %s" % Defs.money_str(m)
	lbl_money.add_theme_color_override("font_color", Color(1, 0.45, 0.4) if m < 0 else Color.WHITE)

func _on_date(_d: int) -> void:
	lbl_date.text = Game.date_str()
	var e: Dictionary = Defs.ERAS[Game.era]
	lbl_era.text = e.name
	lbl_era.add_theme_color_override("font_color", e.color)

func _on_news(text: String, kind: String) -> void:
	lbl_news.text = "%s — %s" % [Game.date_str(), text]
	if kind in ["era", "new", "warn"]:
		toast(text)

func _on_game_over(reason: String) -> void:
	var d = AcceptDialog.new()
	d.title = "Fin de la partida"
	d.dialog_text = reason
	root.add_child(d)
	d.popup_centered()
	d.confirmed.connect(show_main_menu)

func on_world_ready() -> void:
	_set_hud_visible(true)
	if menu_layer:
		menu_layer.queue_free()
		menu_layer = null
	Game.paused_by_menu = false
	lbl_company.text = Game.company_name
	_on_money(Game.money)
	_on_date(Game.day_abs)
	set_speed(Game.speed_idx)
	last_road = 1
	last_rail = 1
	for k in range(1, Defs.ROADS.size()):
		if Game.year() >= Defs.ROADS[k].from and k <= 3:
			last_road = k
	for k in range(1, 4):
		if Game.year() >= Defs.RAILS[k].from:
			last_rail = k
	update_minimap()
	for w in [info_win, veh_win, buy_win, fin_win, list_win, news_win]:
		w.hide()

func _set_hud_visible(v: bool) -> void:
	for n in [topbar, toolbar, bottombar, minimap_panel]:
		if n:
			n.visible = v
	if flyout and not v:
		flyout.visible = false

func set_speed(k: int) -> void:
	Game.speed_idx = k
	for i in speed_btns.size():
		speed_btns[i].button_pressed = (i == k)

var _prev_speed = 1
func toggle_pause() -> void:
	if Game.speed_idx == 0:
		set_speed(max(1, _prev_speed))
	else:
		_prev_speed = Game.speed_idx
		set_speed(0)

func text_focus() -> bool:
	var f = root.get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is SpinBox

func quick_save() -> void:
	if Game.save_game("user://partida.sav"):
		toast("Partida guardada.")
	else:
		toast("No se pudo guardar.")

func quick_load() -> void:
	if Game.load_game("user://partida.sav"):
		toast("Partida cargada.")
	else:
		toast("No hay partida guardada.")

func _process(delta: float) -> void:
	if toast_t > 0:
		toast_t -= delta
		if toast_t < 1.0:
			lbl_toast.modulate.a = max(toast_t, 0.0)
	if Game.world == null:
		return
	minimap_t += delta
	if minimap_t > 4.0:
		minimap_t = 0.0
		update_minimap()
	refresh_t += delta
	if refresh_t > 0.5:
		refresh_t = 0.0
		if info_win.visible:
			_refresh_info()
		if veh_win.visible:
			_refresh_vehicle_text()
		if fin_win.visible:
			_refresh_finances()

# ------------------------------------------------------------ ventanas
func _make_window(title: String, size: Vector2i) -> Window:
	var w = Window.new()
	w.title = title
	w.size = size
	w.transient = false
	w.wrap_controls = false
	w.unresizable = false
	w.close_requested.connect(w.hide)
	w.visible = false
	w.theme = theme_res
	root.add_child(w)
	return w

func _vbox_in(w: Window) -> VBoxContainer:
	var m = MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 8)
	w.add_child(m)
	var vb = VBoxContainer.new()
	m.add_child(vb)
	return vb

func _rich() -> RichTextLabel:
	var r = RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = false
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.scroll_active = true
	r.meta_clicked.connect(_on_meta)
	return r

func _build_windows() -> void:
	info_win = _make_window("Información", Vector2i(420, 380))
	var vb = _vbox_in(info_win)
	info_text = _rich()
	vb.add_child(info_text)
	info_buttons = HBoxContainer.new()
	vb.add_child(info_buttons)
	info_win.position = Vector2i(140, 120)

	veh_win = _make_window("Vehículo", Vector2i(440, 520))
	var vb2 = _vbox_in(veh_win)
	veh_text = _rich()
	veh_text.custom_minimum_size = Vector2(0, 170)
	veh_text.size_flags_vertical = Control.SIZE_FILL
	vb2.add_child(veh_text)
	vb2.add_child(_label("Órdenes (ruta):", 14, ACCENT))
	var sc = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	veh_orders = VBoxContainer.new()
	veh_orders.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(veh_orders)
	vb2.add_child(sc)
	veh_buttons = HBoxContainer.new()
	vb2.add_child(veh_buttons)
	var hb2 = HBoxContainer.new()
	vb2.add_child(hb2)
	veh_win.position = Vector2i(1000, 100)

	buy_win = _make_window("Comprar vehículo", Vector2i(620, 520))
	var vb3 = _vbox_in(buy_win)
	var hb = HBoxContainer.new()
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb3.add_child(hb)
	buy_list = ItemList.new()
	buy_list.custom_minimum_size = Vector2(250, 0)
	buy_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	buy_list.item_selected.connect(_on_buy_select)
	hb.add_child(buy_list)
	var right = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(right)
	buy_detail = _rich()
	right.add_child(buy_detail)
	right.add_child(_label("Carga:"))
	buy_cargo = OptionButton.new()
	right.add_child(buy_cargo)
	buy_cargo.item_selected.connect(func(_i): _update_buy_detail())
	right.add_child(_label("Vagones (solo locomotoras):"))
	var hw = HBoxContainer.new()
	buy_wagon = OptionButton.new()
	buy_wagon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_wagon.item_selected.connect(func(_i): _fill_cargo(); _update_buy_detail())
	hw.add_child(buy_wagon)
	buy_count = SpinBox.new()
	buy_count.min_value = 1
	buy_count.max_value = 10
	buy_count.value = 3
	buy_count.value_changed.connect(func(_v): _update_buy_detail())
	hw.add_child(buy_count)
	right.add_child(hw)
	right.add_child(_button("Comprar", _do_buy))
	buy_win.position = Vector2i(300, 140)

	fin_win = _make_window("Finanzas", Vector2i(480, 520))
	var vb4 = _vbox_in(fin_win)
	fin_text = _rich()
	vb4.add_child(fin_text)
	var hf = HBoxContainer.new()
	hf.add_child(_button("Pedir préstamo +10.000", func(): Game.borrow(10000 * ceil(Game.inflation())); _refresh_finances()))
	hf.add_child(_button("Devolver -10.000", func(): Game.repay(10000 * ceil(Game.inflation())); _refresh_finances()))
	vb4.add_child(hf)
	fin_win.position = Vector2i(400, 100)

	list_win = _make_window("Lista", Vector2i(520, 480))
	var vb5 = _vbox_in(list_win)
	list_items = ItemList.new()
	list_items.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_items.item_activated.connect(_on_list_activate)
	list_items.item_clicked.connect(func(i, _p, _b): _on_list_activate(i))
	vb5.add_child(list_items)
	list_win.position = Vector2i(500, 120)

	news_win = _make_window("Noticias", Vector2i(560, 460))
	var vb6 = _vbox_in(news_win)
	news_text = _rich()
	vb6.add_child(news_text)
	news_win.position = Vector2i(480, 140)

func _on_meta(meta) -> void:
	var s = str(meta)
	if s.begins_with("st:"):
		var st = Game.world.stations.get(int(s.substr(3)))
		if st:
			main.center_on(st.center())
			info_target = {"kind": "station", "ref": st}
			_refresh_info()
	elif s.begins_with("veh:"):
		for v in Game.vehicles:
			if v.id == int(s.substr(4)):
				open_vehicle(v)

# ------------------------------------------------------------ info de casilla
func open_tile_info(t: Vector2i) -> void:
	var w: World = Game.world
	var i = w.idx(t.x, t.y)
	match w.obj_kind[i]:
		World.K.STATION:
			info_target = {"kind": "station", "ref": w.station_at(i)}
		World.K.INDUSTRY:
			info_target = {"kind": "industry", "ref": w.industry_at(i)}
		World.K.HOUSE:
			info_target = {"kind": "town", "ref": w.town_by_id(w.houses[i].town), "tile": i}
		World.K.DEPOT:
			info_target = {"kind": "depot", "ref": i}
		_:
			info_target = {"kind": "tile", "ref": i}
	_refresh_info(true)
	info_win.show()

func _cargo_line(c: String, amount) -> String:
	var cd: Dictionary = Defs.CARGO[c]
	return "[color=#%s]■[/color] %s: %s" % [cd.color.to_html(false), cd.name, str(amount)]

func _refresh_info(rebuild_buttons := false) -> void:
	if info_target == null:
		return
	var w: World = Game.world
	var txt = ""
	var kind: String = info_target.kind
	var ref = info_target.ref
	if rebuild_buttons:
		for c in info_buttons.get_children():
			c.queue_free()
	main.overlay.area = Rect2i()
	main.overlay.highlight_rect = Rect2i()
	match kind:
		"station":
			if ref == null or ref.removed:
				info_win.hide()
				return
			info_win.title = ref.name
			main.overlay.area = ref.catchment()
			txt += "[b]%s[/b]\n" % ref.name
			var types = []
			for pt in ref.parts:
				var n: String = Defs.STATIONS[pt.type].name
				if not n in types:
					types.append(n)
			txt += "Instalaciones: %s\n\n[b]Carga en espera[/b]\n" % ", ".join(types)
			var any = false
			for c in ref.waiting.keys():
				if ref.waiting[c] > 0 or ref.last_pickup.has(c):
					txt += "%s  (valoración %d%%)\n" % [_cargo_line(c, ref.waiting[c]), int(ref.get_rating(c) * 100)]
					any = true
			if not any:
				txt += "Nada todavía (llegará cuando un vehículo dé servicio).\n"
			txt += "\n[b]Acepta[/b]: "
			var acc = []
			for c in ref.accepts.keys():
				acc.append(Defs.CARGO[c].name)
			txt += ", ".join(acc) if not acc.is_empty() else "nada"
			txt += "\n\n[b]Vehículos con parada aquí[/b]\n"
			for v in Game.vehicles:
				for o in v.orders:
					if o.station == ref.id:
						txt += "[url=veh:%d]%s[/url]\n" % [v.id, v.name]
						break
			if rebuild_buttons and ref.has_mode("air"):
				info_buttons.add_child(_button("Comprar aeronave", open_buy.bind("air", -1, ref)))
		"industry":
			if ref == null:
				info_win.hide()
				return
			info_win.title = ref.name
			main.overlay.highlight_rect = ref.rect()
			txt += "[b]%s[/b]\n\n" % ref.name
			if ref.is_primary():
				txt += "[b]Producción el mes pasado[/b]\n"
				for c in ref.production.keys():
					txt += "%s  (transportado %d%%)\n" % [_cargo_line(c, ref.produced_last.get(c, 0)), ref.transported_pct(c)]
				txt += "\nCapacidad: %s\n" % ", ".join(ref.production.keys().map(func(c): return "%d %s/mes" % [ref.production[c], Defs.CARGO[c].unit]))
			var acc2: Array = ref.accepted_cargos()
			if not acc2.is_empty():
				txt += "\n[b]Acepta[/b]: %s\n" % ", ".join(acc2.map(func(c): return Defs.CARGO[c].name))
				var outs: Array = ref.output_cargos()
				if not outs.is_empty():
					txt += "[b]Produce[/b]: %s\n" % ", ".join(outs.map(func(c): return Defs.CARGO[c].name))
				for c in ref.produced_last.keys():
					txt += "%s el mes pasado (transportado %d%%)\n" % [_cargo_line(c, ref.produced_last[c]), ref.transported_pct(c)]
			txt += "\n[i]Construye una estación cerca y cubre la industria con su área de captación.[/i]"
		"town":
			if ref == null:
				info_win.hide()
				return
			info_win.title = ref.name
			main.overlay.highlight_rect = Rect2i(ref.center - Vector2i(ref.radius(), ref.radius()), Vector2i(ref.radius() * 2 + 1, ref.radius() * 2 + 1))
			txt += "[b]%s[/b] %s\n\n" % [ref.name, "(ciudad)" if ref.is_city else ""]
			txt += "Población: %d\nEdificios: %d\n" % [ref.population, ref.house_tiles.size()]
			txt += "Pasajeros el mes pasado: %d (transportados %d)\n" % [ref.pass_last, ref.pass_moved_last]
			if not ref.delivered_last.is_empty():
				txt += "\n[b]Entregas recibidas el mes pasado[/b]\n"
				for c in ref.delivered_last.keys():
					txt += _cargo_line(c, ref.delivered_last[c]) + "\n"
			txt += "\n[b]Acepta[/b]: "
			var acc3 = []
			for c in Defs.TOWN_ACCEPTS.keys():
				if ref.population >= Defs.TOWN_ACCEPTS[c] and Game.cargo_available(c):
					acc3.append(Defs.CARGO[c].name)
			txt += ", ".join(acc3)
			txt += "\n\n[i]Las ciudades crecen más rápido si las conectas con transporte y les llevas mercancías, alimentos y otros bienes.[/i]"
		"depot":
			var dep = w.depots.get(ref)
			if dep == null:
				info_win.hide()
				return
			var dd: Dictionary = Defs.DEPOTS[dep.type]
			info_win.title = dd.name
			txt += "[b]%s[/b]\n\nDesde aquí puedes comprar vehículos de tipo %s.\n" % [dd.name, Defs.MODE_NAMES[dd.mode].to_lower()]
			var n = 0
			for v in Game.vehicles:
				if v.mode == dd.mode:
					n += 1
			txt += "Tienes %d vehículos de este tipo.\n" % n
			if rebuild_buttons:
				info_buttons.add_child(_button("Comprar vehículo", open_buy.bind(dd.mode, ref, null)))
		"tile":
			var p = w.xy(ref)
			info_win.title = "Terreno"
			var tn = ["Pradera", "Arena", "Roca", "Nieve", "Agua", "Cultivos", "Desierto"]
			txt += "[b]%s[/b]  (%d, %d)\nAltura: %d\n" % [tn[w.terrain[ref]], p.x, p.y, w.height[ref]]
			if w.road[ref] != 0:
				txt += "Carretera: %s%s\n" % [Defs.ROADS[max(1, w.road_type[ref])].name, " (de la ciudad)" if w.road_owner[ref] == 1 else ""]
			if w.rail[ref] != 0:
				txt += "Vía: %s\n" % Defs.RAILS[max(1, w.rail_type[ref])].name
			for d in 4:
				var l = w.link_from(ref, d)
				if l:
					txt += "%s de %d casillas\n" % [Defs.BRIDGES[l.type].name if l.kind == "bridge" else "Túnel", l.len]
			var town = w.nearest_town(p)
			if town:
				txt += "Ciudad cercana: %s\n" % town.name
	info_text.text = txt

# ------------------------------------------------------------ vehículo
func open_vehicle(v) -> void:
	veh_target = v
	main.vehicles_layer.selected = v
	veh_win.title = v.name
	_rebuild_vehicle_window()
	veh_win.show()

func refresh_vehicle_window() -> void:
	if veh_win.visible and veh_target:
		_rebuild_vehicle_window()

func _rebuild_vehicle_window() -> void:
	var v = veh_target
	for c in veh_orders.get_children():
		c.queue_free()
	for c in veh_buttons.get_children():
		c.queue_free()
	for k in v.orders.size():
		var o: Dictionary = v.orders[k]
		var st = Game.world.stations.get(o.station)
		var hb = HBoxContainer.new()
		var name: String = st.name if st else "(eliminada)"
		var lb = _label("%s %d. %s" % ["►" if k == v.cur_order else "  ", k + 1, name])
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(lb)
		var full = CheckBox.new()
		full.text = "Carga completa"
		full.button_pressed = o.get("full", false)
		full.toggled.connect(func(on): o["full"] = on)
		hb.add_child(full)
		var unl = CheckBox.new()
		unl.text = "Transbordo"
		unl.tooltip_text = "Descarga aquí toda la carga para que otro vehículo la continúe."
		unl.button_pressed = o.get("unload", false)
		unl.toggled.connect(func(on): o["unload"] = on)
		hb.add_child(unl)
		hb.add_child(_button("✕", _remove_order.bind(v, k)))
		veh_orders.add_child(hb)
	veh_buttons.add_child(_button("Añadir paradas", func(): main.start_orders(v)))
	veh_buttons.add_child(_button("Seguir", func(): main.follow_vehicle = v))
	var go_text: String = "Detener" if v.state != "stopped" else "Arrancar"
	veh_buttons.add_child(_button(go_text, _toggle_vehicle.bind(v)))
	veh_buttons.add_child(_button("Vender", _sell.bind(v)))
	_refresh_vehicle_text()

func _remove_order(v, k: int) -> void:
	v.orders.remove_at(k)
	if v.orders.size() < 2 and v.mode != "air":
		v.state = "stopped"
	elif v.orders.is_empty():
		v.state = "stopped"
	else:
		v.cur_order = v.cur_order % v.orders.size()
	_rebuild_vehicle_window()

func _toggle_vehicle(v) -> void:
	if v.state == "stopped":
		if v.orders.size() >= (1 if v.mode == "air" else 2):
			v.start()
		else:
			toast("Necesita al menos dos paradas.")
	else:
		v.state = "stopped"
	_rebuild_vehicle_window()

func _sell(v) -> void:
	Game.sell_vehicle(v)
	veh_win.hide()
	main.vehicles_layer.selected = null
	toast("Vendido por %s" % Defs.money_str(v.value()))

func _refresh_vehicle_text() -> void:
	var v = veh_target
	if v == null or not v in Game.vehicles:
		veh_win.hide()
		return
	var d: Dictionary = v.vdef()
	var txt = "[b]%s[/b]  ·  %s\n" % [v.name, Defs.MODE_NAMES[v.mode]]
	txt += "Estado: %s\n" % v.status_text()
	txt += "Carga: %s / %d\n" % [_cargo_line(v.cargo, v.load), v.capacity]
	txt += "Velocidad máx.: %d km/h\n" % int(v.max_speed_kmh())
	if v.mode == "rail" and d.kind == "engine":
		txt += "Vagones: %d\n" % v.wagons.size()
	txt += "Edad: %.1f años (vida útil %d)\n" % [v.age_days / 365.0, d.get("life", 20)]
	txt += "Beneficio este año: %s\nBeneficio año pasado: %s\n" % [Defs.money_str(v.profit_year), Defs.money_str(v.profit_last)]
	txt += "Valor: %s  ·  Coste anual: %s" % [Defs.money_str(v.value()), Defs.money_str(v.running_cost_year())]
	veh_text.text = txt

# ------------------------------------------------------------ compra
func open_buy(mode: String, at: int, station) -> void:
	buy_mode = mode
	buy_at = at
	buy_station = station
	buy_list.clear()
	buy_ids.clear()
	var y = Game.year()
	var ids = Defs.VEHICLES.keys()
	ids.sort_custom(func(a, b): return Defs.VEHICLES[a].from < Defs.VEHICLES[b].from)
	for id in ids:
		var d: Dictionary = Defs.VEHICLES[id]
		if d.mode != mode or d.get("kind", "") == "wagon":
			continue
		if not Defs.vehicle_available(id, y):
			continue
		if mode == "air" and station and not station.accepts_aircraft(d.air):
			continue
		if mode == "rail":
			var rt = Game.world.rail_type[at]
			if not Defs.rail_compatible(d, rt):
				continue
		buy_list.add_item("%s  —  %s" % [d.name, Defs.money_str(d.price)])
		buy_ids.append(id)
	buy_win.title = "Comprar: %s" % Defs.MODE_NAMES[mode]
	buy_wagon.clear()
	for wid in ["wagon_pass", "wagon_hopper", "wagon_box", "wagon_tank", "wagon_cattle"]:
		if Defs.vehicle_available(wid, y):
			buy_wagon.add_item(Defs.VEHICLES[wid].name)
			buy_wagon.set_item_metadata(buy_wagon.item_count - 1, wid)
	if buy_ids.is_empty():
		buy_detail.text = "No hay vehículos compatibles disponibles en %d." % y
		if mode == "rail":
			buy_detail.text += "\n(Comprueba el tipo de vía: los trenes eléctricos necesitan vía electrificada; monorraíl, maglev e hyperloop necesitan su propia vía.)"
	else:
		buy_list.select(buy_ids.size() - 1)
		_on_buy_select(buy_ids.size() - 1)
	buy_win.show()
	buy_win.grab_focus()

func _sel_id() -> String:
	var s = buy_list.get_selected_items()
	if s.is_empty():
		return ""
	return buy_ids[s[0]]

func _on_buy_select(_i: int) -> void:
	_fill_cargo()
	_update_buy_detail()

func _fill_cargo() -> void:
	var id = _sel_id()
	buy_cargo.clear()
	if id == "":
		return
	var d: Dictionary = Defs.VEHICLES[id]
	var classes: Array = d.get("classes", [])
	var is_engine: bool = d.mode == "rail" and d.get("kind", "") == "engine"
	buy_wagon.disabled = not is_engine
	buy_count.editable = is_engine
	if is_engine:
		buy_count.max_value = d.wagons
		if buy_wagon.selected >= 0:
			classes = Defs.VEHICLES[buy_wagon.get_item_metadata(buy_wagon.selected)].classes
	for c in Defs.cargo_classes_to_cargos(classes):
		if Game.cargo_available(c):
			buy_cargo.add_item(Defs.CARGO[c].name)
			buy_cargo.set_item_metadata(buy_cargo.item_count - 1, c)

func _update_buy_detail() -> void:
	var id = _sel_id()
	if id == "":
		return
	var d: Dictionary = Defs.VEHICLES[id]
	var txt = "[b]%s[/b]\n" % d.name
	txt += "Disponible: %d – %s\n" % [d.from, "hoy" if d.to >= 9999 else str(d.to)]
	txt += "Velocidad: %d km/h\n" % d.speed
	var price = float(d.price)
	var run = float(d.run)
	if d.mode == "rail" and d.get("kind", "") == "engine":
		var wid: String = buy_wagon.get_item_metadata(buy_wagon.selected) if buy_wagon.selected >= 0 else "wagon_pass"
		var n = int(buy_count.value)
		price += Defs.VEHICLES[wid].price * n
		run += Defs.VEHICLES[wid].run * n
		var mult = 1.35 if d.family == "maglev" else (1.15 if d.family == "monorail" else 1.0)
		txt += "Capacidad: %d (%d vagones, máx. %d)\n" % [int(Defs.VEHICLES[wid].cap * mult) * n, n, d.wagons]
		txt += "Requiere: %s%s\n" % [d.family, " electrificada" if d.electric else ""]
	else:
		txt += "Capacidad: %d\n" % d.get("cap", 0)
	if d.mode == "air":
		txt += "Alcance: %d casillas · Tipo: %s\n" % [d.range, {"plane": "avión (aeródromo)", "large": "gran avión (aeropuerto internacional)", "heli": "VTOL / helicóptero", "drone": "dron", "airship": "dirigible"}[d.air]]
	txt += "Precio: %s\nCoste anual: %s\nVida útil: %d años" % [Defs.money_str(price), Defs.money_str(run), d.get("life", 20)]
	buy_detail.text = txt

func _do_buy() -> void:
	var id = _sel_id()
	if id == "" or buy_cargo.selected < 0:
		return
	var cargo: String = buy_cargo.get_item_metadata(buy_cargo.selected)
	var wagons = []
	var d: Dictionary = Defs.VEHICLES[id]
	if d.mode == "rail" and d.get("kind", "") == "engine":
		var wid: String = buy_wagon.get_item_metadata(buy_wagon.selected)
		for k in int(buy_count.value):
			wagons.append(wid)
	var res = Game.buy_vehicle(id, buy_at, cargo, wagons, buy_station)
	if not res.ok:
		toast(res.err)
		return
	buy_win.hide()
	info_win.hide()
	var v = res.vehicle
	open_vehicle(v)
	main.start_orders(v)
	toast("¡Comprado! Ahora haz clic en las estaciones de su ruta.")

# ------------------------------------------------------------ finanzas, listas, noticias
func open_finances() -> void:
	_refresh_finances()
	fin_win.show()

func _refresh_finances() -> void:
	var names = {"income": "Ingresos por transporte", "running": "Costes de vehículos", "property": "Mantenimiento de infraestructura",
		"construction": "Construcción", "vehicles": "Compra/venta de vehículos", "interest": "Intereses del préstamo"}
	var txt = "[b]%s[/b]\n\n" % Game.company_name
	txt += "Dinero: %s\nPréstamo: %s  (máximo %s, interés 5%%)\n" % [Defs.money_str(Game.money), Defs.money_str(Game.loan), Defs.money_str(Game.max_loan())]
	txt += "Valor de la compañía: %s\n\n" % Defs.money_str(Game.company_value())
	txt += "[table=3][cell][b]Concepto[/b]   [/cell][cell][b]Este año[/b]   [/cell][cell][b]Año pasado[/b][/cell]"
	for k in names.keys():
		txt += "[cell]%s   [/cell][cell]%s   [/cell][cell]%s[/cell]" % [names[k], Defs.money_str(Game.finances.get(k, 0.0)), Defs.money_str(Game.finances_last.get(k, 0.0))]
	txt += "[/table]\n\n[b]Historial[/b]\n"
	for h in Game.history.slice(max(0, Game.history.size() - 10)):
		txt += "%d: ingresos %s · gastos %s · valor %s\n" % [h.year, Defs.money_str(h.income), Defs.money_str(h.expense), Defs.money_str(h.value)]
	fin_text.text = txt

func open_list(kind: String) -> void:
	list_kind = kind
	list_items.clear()
	list_refs.clear()
	match kind:
		"vehicles":
			list_win.title = "Vehículos (%d)" % Game.vehicles.size()
			var vs = Game.vehicles.duplicate()
			vs.sort_custom(func(a, b): return a.profit_year + a.profit_last > b.profit_year + b.profit_last)
			for v in vs:
				list_items.add_item("%s  ·  %s  ·  beneficio %s" % [v.name, v.status_text(), Defs.money_str(v.profit_year)])
				list_refs.append(v)
		"stations":
			list_win.title = "Estaciones"
			for st in Game.world.stations.values():
				var w = 0
				for c in st.waiting.values():
					w += c
				list_items.add_item("%s  ·  %d en espera" % [st.name, w])
				list_refs.append(st)
		"towns":
			list_win.title = "Ciudades"
			var ts = Game.world.towns.duplicate()
			ts.sort_custom(func(a, b): return a.population > b.population)
			for t in ts:
				list_items.add_item("%s  ·  %d habitantes" % [t.name, t.population])
				list_refs.append(t)
		"industries":
			list_win.title = "Industrias"
			var inds = Game.world.industries.duplicate()
			inds.sort_custom(func(a, b): return a.name < b.name)
			for ind in inds:
				list_items.add_item(ind.name)
				list_refs.append(ind)
	list_win.show()

func _on_list_activate(i: int) -> void:
	var r = list_refs[i]
	match list_kind:
		"vehicles":
			open_vehicle(r)
			var info: Array = r.world_pos()
			main.center_on(info[0])
		"stations":
			main.center_on(r.center())
			info_target = {"kind": "station", "ref": r}
			_refresh_info(true)
			info_win.show()
		"towns":
			main.center_on(Vector2(r.center) + Vector2(0.5, 0.5))
			info_target = {"kind": "town", "ref": r}
			_refresh_info(true)
			info_win.show()
		"industries":
			main.center_on(r.center())
			info_target = {"kind": "industry", "ref": r}
			_refresh_info(true)
			info_win.show()

func open_help() -> void:
	var txt = "[b]Cómo ganar dinero[/b]\n"
	txt += "1. Construye dos estaciones y un depósito. 2. Compra un vehículo en el depósito. 3. Haz clic en las estaciones para crear su ruta.\n"
	txt += "Cuanto más lejos y más rápido lleves la carga, más cobras. La carga que tarda demasiado pierde valor.\n\n"
	txt += "[b]Cadenas de producción[/b]\n"
	for k in Defs.INDUSTRY.keys():
		var d: Dictionary = Defs.INDUSTRY[k]
		var line = "[color=#%s]■[/color] [b]%s[/b] (%d–%s): " % [d.color.to_html(false), d.name, d.from, "hoy" if d.to >= 9999 else str(d.to)]
		if not d.produces.is_empty():
			line += "produce " + ", ".join(d.produces.keys().map(func(c): return Defs.CARGO[c].name))
		if not d.accepts.is_empty():
			line += "acepta " + ", ".join(d.accepts.map(func(c): return Defs.CARGO[c].name))
			if d.has("converts"):
				var outs = []
				for v in d.converts.values():
					if not Defs.CARGO[v].name in outs:
						outs.append(Defs.CARGO[v].name)
				if d.has("byproduct"):
					for c in d.byproduct.keys():
						outs.append(Defs.CARGO[c].name)
				line += " → produce " + ", ".join(outs)
		txt += line + "\n"
	txt += "\n[b]Las ciudades aceptan[/b] (según población)\n"
	for c in Defs.TOWN_ACCEPTS.keys():
		txt += "%s desde %d habitantes\n" % [Defs.CARGO[c].name, Defs.TOWN_ACCEPTS[c]]
	txt += "\n[b]Consejos[/b]\n· Las estaciones contiguas se unen: así puedes hacer transbordos entre tren, barco y avión.\n"
	txt += "· Marca «Carga completa» en la parada de origen de las rutas de mercancías.\n"
	txt += "· Los trenes eléctricos necesitan vía electrificada; monorraíl, maglev e hyperloop usan su propia vía.\n"
	txt += "· Bajar el terreno a nivel 0 crea canales navegables.\n"
	txt += "· Las ciudades bien comunicadas crecen y aceptan más tipos de carga."
	news_text.text = txt
	news_win.title = "Ayuda"
	news_win.show()

func open_news() -> void:
	news_win.title = "Noticias"
	var txt = ""
	var colors = {"good": "#8fe38f", "warn": "#ff9a80", "era": "#e8b14a", "new": "#80c8ff", "info": "#dddddd"}
	for n in Game.news_log:
		txt += "[color=%s]%s[/color]  %s\n" % [colors.get(n.kind, "#ffffff"), n.date, n.text]
	news_text.text = txt
	news_win.show()

# ------------------------------------------------------------ menú principal
func show_main_menu() -> void:
	if menu_layer:
		return
	Game.paused_by_menu = true
	menu_layer = ColorRect.new()
	menu_layer.color = Color(0.06, 0.08, 0.11, 0.92)
	menu_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(menu_layer)
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(center)
	var panel = _panel()
	center.add_child(panel)
	var vb = VBoxContainer.new()
	vb.custom_minimum_size = Vector2(460, 0)
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	var title = _label("TRANSPORT TYCOON 2026", 34, ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var sub = _label("De la diligencia al hyperloop", 16, Color(0.8, 0.85, 0.95))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	vb.add_child(HSeparator.new())
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	vb.add_child(grid)
	grid.add_child(_label("Compañía:"))
	var name_edit = LineEdit.new()
	name_edit.text = "Transportes del Valle"
	name_edit.custom_minimum_size = Vector2(260, 0)
	grid.add_child(name_edit)
	grid.add_child(_label("Año de inicio:"))
	var year_opt = OptionButton.new()
	for yv in [1830, 1870, 1910, 1950, 1990, 2030]:
		year_opt.add_item("%d · %s" % [yv, Defs.ERAS[Defs.era_of_year(yv)].name])
		year_opt.set_item_metadata(year_opt.item_count - 1, yv)
	grid.add_child(year_opt)
	grid.add_child(_label("Tamaño del mapa:"))
	var size_opt = OptionButton.new()
	for s in [[64, "Pequeño 64×64"], [128, "Mediano 128×128"], [192, "Grande 192×192"], [256, "Enorme 256×256"]]:
		size_opt.add_item(s[1])
		size_opt.set_item_metadata(size_opt.item_count - 1, s[0])
	size_opt.select(1)
	grid.add_child(size_opt)
	grid.add_child(_label("Agua:"))
	var sea_opt = OptionButton.new()
	for s in [[0.12, "Poca"], [0.28, "Normal"], [0.45, "Mucha (islas)"]]:
		sea_opt.add_item(s[1])
		sea_opt.set_item_metadata(sea_opt.item_count - 1, s[0])
	sea_opt.select(1)
	grid.add_child(sea_opt)
	grid.add_child(_label("Relieve:"))
	var rough_opt = OptionButton.new()
	for s in [[0.6, "Llano"], [1.0, "Colinas"], [1.4, "Montañoso"]]:
		rough_opt.add_item(s[1])
		rough_opt.set_item_metadata(rough_opt.item_count - 1, s[0])
	rough_opt.select(1)
	grid.add_child(rough_opt)
	grid.add_child(_label("Semilla:"))
	var seed_edit = LineEdit.new()
	seed_edit.placeholder_text = "aleatoria"
	grid.add_child(seed_edit)
	var start = _button("Nueva partida", func():
		var sd = randi() % 1000000
		if seed_edit.text.strip_edges() != "":
			sd = int(seed_edit.text)
		var opts = {"company": name_edit.text, "year": year_opt.get_selected_metadata(), "size": size_opt.get_selected_metadata(),
			"sea": sea_opt.get_selected_metadata(), "rough": rough_opt.get_selected_metadata(), "seed": sd}
		toast("Generando mapa...")
		Game.new_game(opts))
	start.custom_minimum_size = Vector2(0, 40)
	vb.add_child(start)
	var hb = HBoxContainer.new()
	vb.add_child(hb)
	var lb = _button("Cargar partida", func():
		if not Game.load_game("user://partida.sav"):
			toast("No hay partida guardada."))
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(lb)
	var la = _button("Cargar autoguardado", func():
		if not Game.load_game("user://autosave.sav"):
			toast("No hay autoguardado."))
	la.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(la)
	if Game.world != null:
		var cont = _button("Continuar", func():
			menu_layer.queue_free()
			menu_layer = null
			Game.paused_by_menu = false)
		vb.add_child(cont)
	vb.add_child(_button("Salir", func(): get_tree().quit()))
	var help = _label("Controles: WASD/flechas o clic derecho para mover · rueda para zoom · 1-5 velocidad · espacio pausa · G cuadrícula · Esc cancelar · F5/F9 guardar/cargar", 12, Color(0.7, 0.75, 0.8))
	help.autowrap_mode = TextServer.AUTOWRAP_WORD
	help.custom_minimum_size = Vector2(460, 0)
	vb.add_child(help)
