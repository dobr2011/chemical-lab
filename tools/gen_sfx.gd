## Генератор процедурных звуков §7.4: синус/квадрат/шум → WAV 16 бит 44100 Гц
## → assets/sfx/. Запуск один раз: Godot --headless --path . -s res://tools/gen_sfx.gd
## Звук не блокирует тесты: если файлов нет — игра молчит.
extends SceneTree

const RATE := 44100
const OUT := "res://assets/sfx/"


func _init() -> void:
	var made := 0
	made += int(_save("blip.wav", _square(880.0, 0.03, 0.5)))
	made += int(_save("click.wav", _noise(0.02, 0.6, 0.9)))
	made += int(_save("pour.wav", _pink(0.4, 0.35)))
	made += int(_save("bubble.wav", _sweep(200.0, 500.0, 0.25, 0.4)))
	made += int(_save("success.wav", _arpeggio([523.25, 659.25, 783.99], 0.16, 0.4)))
	made += int(_save("alarm.wav", _alarm(0.9)))
	made += int(_save("doomer.wav", _hum(1.5, 0.4)))
	print("gen_sfx: записано файлов: %d" % made)
	quit(0)


func _save(fname: String, samples: PackedFloat32Array) -> bool:
	var bytes := PackedByteArray()
	bytes.append_array("RIFF".to_ascii_buffer())
	_append_u32(bytes, 36 + samples.size() * 2)
	bytes.append_array("WAVE".to_ascii_buffer())
	bytes.append_array("fmt ".to_ascii_buffer())
	_append_u32(bytes, 16)
	_append_u16(bytes, 1)              # PCM
	_append_u16(bytes, 1)              # mono
	_append_u32(bytes, RATE)
	_append_u32(bytes, RATE * 2)
	_append_u16(bytes, 2)              # байт на сэмпл
	_append_u16(bytes, 16)             # бит
	bytes.append_array("data".to_ascii_buffer())
	_append_u32(bytes, samples.size() * 2)
	for s: float in samples:
		var v := int(clampf(s, -1.0, 1.0) * 32767.0)
		_append_u16(bytes, v & 0xFFFF)
	var file := FileAccess.open(OUT + fname, FileAccess.WRITE)
	if file == null:
		push_error("gen_sfx: не открыть %s" % fname)
		return false
	file.store_buffer(bytes)
	file.close()
	print("  + ", fname)
	return true


func _append_u32(bytes: PackedByteArray, v: int) -> void:
	bytes.append(v & 0xFF)
	bytes.append((v >> 8) & 0xFF)
	bytes.append((v >> 16) & 0xFF)
	bytes.append((v >> 24) & 0xFF)


func _append_u16(bytes: PackedByteArray, v: int) -> void:
	bytes.append(v & 0xFF)
	bytes.append((v >> 8) & 0xFF)


func _seconds(dur: float) -> int:
	return int(RATE * dur)


## Квадратная волна с мягкой огибающей.
func _square(freq: float, dur: float, vol: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := _seconds(dur)
	for i: int in n:
		var t := float(i) / RATE
		var s := 1.0 if fmod(t * freq, 1.0) < 0.5 else -1.0
		out.append(s * vol * _fade(i, n))
	return out


## Белый шум с быстрым затуханием.
func _noise(dur: float, vol: float, decay: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := _seconds(dur)
	for i: int in n:
		var t := float(i) / maxf(1.0, float(n))
		out.append(randf_range(-1.0, 1.0) * vol * pow(1.0 - t, decay * 4.0))
	return out


## Розовый шум (однополюсный фильтр по белому) — шум струи.
func _pink(dur: float, vol: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := _seconds(dur)
	var lp := 0.0
	for i: int in n:
		var white := randf_range(-1.0, 1.0)
		lp = lp * 0.92 + white * 0.08
		var t := float(i) / maxf(1.0, float(n))
		var envelope := minf(1.0, t * 8.0) * (1.0 - t * 0.35)
		out.append(lp * vol * 3.0 * envelope)
	return out


## Синус со свипом частоты — «бульк».
func _sweep(f0: float, f1: float, dur: float, vol: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := _seconds(dur)
	var phase := 0.0
	for i: int in n:
		var t := float(i) / maxf(1.0, float(n))
		var f := lerpf(f0, f1, t)
		phase += TAU * f / RATE
		out.append(sin(phase) * vol * (1.0 - t * 0.6))
	return out


## Арпеджио C5-E5-G5 — успех.
func _arpeggio(freqs: Array, note_dur: float, vol: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for f: float in freqs:
		var n := _seconds(note_dur)
		for i: int in n:
			var t := float(i) / RATE
			var envelope := minf(1.0, t * 40.0) * _fade(i, n)
			out.append(sin(TAU * f * t) * vol * envelope)
	return out


## Тревога: пила 220/440 Гц, три повторения.
func _alarm(total_dur: float, vol: float = 0.35) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := _seconds(total_dur)
	for i: int in n:
		var t := float(i) / RATE
		var f := 440.0 if fmod(t, 0.3) < 0.15 else 220.0
		var phase := fmod(t * f, 1.0)
		var saw := phase * 2.0 - 1.0
		out.append(saw * vol * (0.7 + 0.3 * sin(TAU * 4.0 * t)))
	return out


## Низкий гул 60 Гц — увольнение.
func _hum(dur: float, vol: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := _seconds(dur)
	for i: int in n:
		var t := float(i) / RATE
		var s := sin(TAU * 60.0 * t) + 0.4 * sin(TAU * 90.0 * t)
		var envelope := minf(1.0, t * 3.0) * _fade(i, n)
		out.append(s * vol * envelope * 0.6)
	return out


func _fade(i: int, n: int) -> float:
	var tail := 64
	if i > n - tail:
		return float(n - i) / float(tail)
	return 1.0
