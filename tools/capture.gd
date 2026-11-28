## Отладочный захват скриншотов реального окна (не headless).
## Запуск: Godot --path . res://tools/capture.tscn -- menu|room|book|mixing
extends Node


func _ready() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var args := OS.get_cmdline_user_args()
	var what := args[0] if args.size() > 0 else "menu"
	var root := get_tree().root
	var scene_path := "res://scenes/menu.tscn"
	match what:
		"menu", "final":
			scene_path = "res://scenes/menu.tscn"
		_:
			scene_path = "res://scenes/room.tscn"
	var scene: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	if what == "book":
		var room := scene as Room
		room._on_zone_clicked("book")
		await get_tree().process_frame
		await get_tree().process_frame
	if what in ["board", "compositions"]:
		var room_b := scene as Room
		room_b._on_zone_clicked(what)
		await get_tree().process_frame
		await get_tree().process_frame
	if what in ["mixing", "mixing_free", "mixing_overfill", "mixing_newday"]:
		var room2 := scene as Room
		if what != "mixing_free":
			room2.terminal._accept("d1_o1")
		room2._on_zone_clicked("table")
		if what == "mixing_overfill":
			room2.mixing._open_pour_dialog("r_gydrolit")
			room2.mixing._set_ml(45.0)
			room2.mixing.jitter_override = 0.5
			room2.mixing._confirm_pour()
		if what == "mixing_newday":
			room2.mixing._open_pour_dialog("r_lumenit")
			room2._end_shift_early()
			room2._on_summary_continue()
			room2._open_table()
		await get_tree().process_frame
		await get_tree().process_frame
	if what == "pouredialog":
		var room3 := scene as Room
		room3.terminal._accept("d1_o1")
		room3._on_zone_clicked("table")
		await get_tree().process_frame
		room3.mixing._open_pour_dialog("r_gydrolit")
		(room3.mixing._pour_dialog.find_children("*", "Button", true, false)[0] as Button).grab_focus()
		await get_tree().process_frame
		await get_tree().process_frame
		print("DIM visible=", room3.mixing._pour_dim.visible, " rect=", room3.mixing._pour_dim.get_global_rect())
		print("DLG visible=", room3.mixing._pour_dialog.visible, " rect=", room3.mixing._pour_dialog.get_global_rect(), " min=", room3.mixing._pour_dialog.get_combined_minimum_size())
		print("mixing rect=", room3.mixing.get_global_rect(), " size=", room3.mixing.size)
	await get_tree().process_frame
	var img := root.get_texture().get_image()
	var out := "user://capture_%s.png" % what
	img.save_png(out)
	print("CAPTURED ", out, " size=", img.get_size(), " vp=", root.get_visible_rect())
	if scene is Control:
		var c := scene as Control
		print("ROOT size=", c.size, " pos=", c.position, " anchors=", c.anchor_left, ",", c.anchor_right)
		for ch: Node in c.get_children():
			if ch is Control:
				print("  child ", ch.name, " size=", (ch as Control).size, " pos=", (ch as Control).position)
	if what == "book" and scene is Room:
		var room := scene as Room
		var book := room.book
		print("UI rect=", room.ui.get_global_rect())
		print("BOOK visible=", book.visible, " rect=", book.get_global_rect())
		print("BOOK panel rect=", book.panel.get_global_rect(), " min=", book.panel.custom_minimum_size)
		var body := book.panel.get_child(0)
		print("BOOK body rect=", (body as Control).get_global_rect())
		for ch: Node in book.panel.get_children():
			if ch is Control:
				print("  panel child ", ch.name, " rect=", (ch as Control).get_global_rect())
	get_tree().quit(0)
