## AudioBus (autoload): проигрывание процедурных WAV из assets/sfx (§7.4).
## Если файлы не сгенерированы — игра молчит, это не блокер.
extends Node

var streams: Dictionary = {}
var players: Dictionary = {}
var loop_players: Dictionary = {}


func _ready() -> void:
	for name: String in UITheme.SFX_PATHS.keys():
		var path := String(UITheme.SFX_PATHS[name])
		if ResourceLoader.exists(path):
			var stream: Variant = load(path)
			if stream is AudioStream:
				streams[name] = stream
				var player := AudioStreamPlayer.new()
				player.stream = stream
				player.name = "Sfx_" + name
				add_child(player)
				players[name] = player


## Мастер-громкость (учёт настроек): 0 — тишина.
func _apply_volume(player: AudioStreamPlayer, base_db: float) -> bool:
	var master := Settings.master_volume
	if Settings.muted or master <= 0.001:
		return false
	player.volume_db = base_db + linear_to_db(master)
	return true


## Проиграть звук по имени (blip, click, pour, bubble, success, alarm, doomer).
func play(name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not players.has(name):
		return
	var player: AudioStreamPlayer = players[name]
	if not _apply_volume(player, volume_db):
		return
	player.pitch_scale = maxf(0.1, pitch)
	player.play()


## Зацикленный звук (струя налива). Останов — stop_loop().
func play_loop(name: String, volume_db: float = -6.0) -> void:
	if not streams.has(name) or loop_players.has(name):
		return
	var player := AudioStreamPlayer.new()
	var stream: AudioStream = streams[name]
	if stream is AudioStreamWAV:
		var wav := (stream as AudioStreamWAV).duplicate()
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = maxi(1, int(wav.data.size() / 2))  # кадров в 16-бит моно
		player.stream = wav
	else:
		player.stream = stream
	if not _apply_volume(player, volume_db):
		player.queue_free()
		return
	player.name = "Loop_" + name
	add_child(player)
	loop_players[name] = player
	player.play()


func stop_loop(name: String) -> void:
	if loop_players.has(name):
		var player: AudioStreamPlayer = loop_players[name]
		player.stop()
		player.queue_free()
		loop_players.erase(name)


func stop_all_loops() -> void:
	for name: String in loop_players.keys().duplicate():
		stop_loop(name)


## Короткий blip печаталки со случайной высотой (Undertale-стиль).
func blip() -> void:
	play("blip", -6.0, randf_range(0.94, 1.06))
