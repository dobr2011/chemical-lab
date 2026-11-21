## Settings (autoload): громкость и прочие настройки, сохраняются в user://.
extends Node

const SAVE_PATH := "user://settings.cfg"
const SECTION := "audio"

var master_volume := 1.0  # 0..1
var muted := false
var _mode_before_fullscreen := Window.MODE_WINDOWED


func _ready() -> void:
	load_settings()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_F11 and event.pressed and not event.echo:
		var window := get_tree().root
		if window.mode == Window.MODE_FULLSCREEN or window.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
			window.mode = _mode_before_fullscreen
		else:
			_mode_before_fullscreen = window.mode
			window.mode = Window.MODE_FULLSCREEN
		get_viewport().set_input_as_handled()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	master_volume = clampf(float(cfg.get_value(SECTION, "master_volume", 1.0)), 0.0, 1.0)
	muted = bool(cfg.get_value(SECTION, "muted", false))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "master_volume", master_volume)
	cfg.set_value(SECTION, "muted", muted)
	cfg.save(SAVE_PATH)


func set_volume(v: float) -> void:
	master_volume = clampf(v, 0.0, 1.0)
	save_settings()


func toggle_mute() -> void:
	muted = not muted
	save_settings()
