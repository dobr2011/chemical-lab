## Отладка таблицы составов: печатает тексты всех лейблов первого блока.
extends SceneTree


func _init() -> void:
	process_frame.connect(_go, CONNECT_ONE_SHOT)


func _go() -> void:
	var room: Room = (load("res://scenes/room.tscn") as PackedScene).instantiate() as Room
	root.add_child(room)
	await process_frame
	await process_frame
	room._on_zone_clicked("compositions")
	await process_frame
	await process_frame
	var content: VBoxContainer = room.compositions._content
	print("blocks=", content.get_child_count())
	if content.get_child_count() > 0:
		var block := content.get_child(0)
		for c: Node in (block as PanelContainer).get_child(0).get_children():
			var lbl := c as Label
			if lbl != null:
				print("  text='", lbl.text, "' visible=", lbl.visible, " size=", lbl.size, " modulate=", lbl.modulate)
	quit(0)
