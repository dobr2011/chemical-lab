## AudioBus (autoload): проигрывание процедурных WAV из assets/sfx (§7.4).
## Если файлы не сгенерированы — игра молчит, это не блокер.
extends Node

var streams: Dictionary = {}
var players: Dictionary = {}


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


## Проиграть звук по имени (blip, click, pour, bubble, success, alarm, doomer).
func play(name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if Settings.muted or not players.has(name):
		return
	var player: AudioStreamPlayer = players[name]
	player.volume_db = volume_db
	player.pitch_scale = maxf(0.1, pitch)
	player.play()


## Короткий blip печаталки со случайной высотой (Undertale-стиль).
func blip() -> void:
	play("blip", -6.0, randf_range(0.94, 1.06))
