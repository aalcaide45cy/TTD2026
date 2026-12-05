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
	if args.has("menu"):
		Game.world = null
	for i in 10:
		await get_tree().process_frame
	var img = get_viewport().get_texture().get_image()
	img.save_png(args.get("out", "/tmp/shot.png"))
	get_tree().quit()
