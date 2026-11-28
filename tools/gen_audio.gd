extends SceneTree
## Offline sound synthesizer. Regenerates every SFX and the music loops into res://assets/audio/.
## Run: godot --headless --path . -s res://tools/gen_audio.gd
## The game just loads the .wav files, so any of them can later be swapped for recorded/Meshy-era audio.

const RATE := 22050
const OUT := "res://assets/audio/"
const BPM := 120.0

func _init() -> void:
	seed(1234)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_save("bolt", _bolt())
	_save("cannon", _cannon())
	_save("explosion", _explosion())
	_save("hit", _hit())
	_save("pop", _pop())
	_save("coin", _coin())
	_save("build", _build())
	_save("upgrade", _upgrade())
	_save("sell", _sell())
	_save("leak", _leak())
	_save("wave_start", _wave_start())
	_save("wave_clear", _wave_clear())
	_save("click", _click())
	_save("error", _error())
	_save("victory", _victory())
	_save("defeat", _defeat())
	_save("frost", _frost())
	_save("zap", _zap())
	_save("orb", _orb())
	_save("flame", _flame())
	_save("beam", _beam())
	_save("heal", _heal())
	_save("income", _income())
	_save("music_calm", _music(false), 0.8)
	_save("music_battle", _music(true), 0.8)
	print("audio generated")
	quit()

# ---------------------------------------------------------------- primitives

func _buf(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(sec * RATE))
	return b

static func midi(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)

## Adds an oscillator note. decay > 0: exponential decay; decay == 0: sustained with 0.25s release.
func _tone(b: PackedFloat32Array, start: float, dur: float, f0: float, f1: float, amp: float,
		wave: String = "sine", attack: float = 0.004, decay: float = 0.0, wrap: bool = false) -> void:
	var n0 := int(start * RATE)
	var n := int(dur * RATE)
	var phase := 0.0
	var size := b.size()
	for i in n:
		var t := float(i) / RATE
		var k := float(i) / float(n)
		var f := f0 * pow(f1 / f0, k)
		phase += f / RATE
		var ph := phase - floorf(phase)
		var s: float
		match wave:
			"square":
				s = 1.0 if ph < 0.5 else -1.0
			"saw":
				s = 2.0 * ph - 1.0
			"tri":
				s = 4.0 * absf(ph - 0.5) - 1.0
			_:
				s = sin(TAU * ph)
		var env := minf(1.0, t / maxf(attack, 0.0001))
		if decay > 0.0:
			env *= exp(-t * decay)
		else:
			env *= clampf((dur - t) / 0.25, 0.0, 1.0)
		var idx := n0 + i
		if wrap:
			idx = idx % size
		elif idx >= size:
			break
		b[idx] += s * amp * env

## Adds filtered noise. lp = one-pole low-pass coefficient (1 = unfiltered, 0.05 = very dark).
func _noise(b: PackedFloat32Array, start: float, dur: float, amp: float, decay: float,
		lp: float = 1.0, wrap: bool = false) -> void:
	var n0 := int(start * RATE)
	var n := int(dur * RATE)
	var y := 0.0
	var size := b.size()
	for i in n:
		var t := float(i) / RATE
		y += lp * ((randf() * 2.0 - 1.0) - y)
		var env := minf(1.0, t / 0.002) * exp(-t * decay)
		var idx := n0 + i
		if wrap:
			idx = idx % size
		elif idx >= size:
			break
		b[idx] += y * amp * env

func _lowpass(b: PackedFloat32Array, k: float) -> void:
	var y := 0.0
	for i in b.size():
		y += k * (b[i] - y)
		b[i] = y

func _save(name: String, buf: PackedFloat32Array, gain: float = 0.9) -> void:
	var peak := 0.0
	for v in buf:
		peak = maxf(peak, absf(v))
	var k := gain / peak if peak > 0.0 else 1.0
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i] * k, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	var err := w.save_to_wav(OUT + name + ".wav")
	if err != OK:
		push_error("failed to save %s: %s" % [name, err])

# ---------------------------------------------------------------- sound effects

func _bolt() -> PackedFloat32Array:
	var b := _buf(0.16)
	_noise(b, 0, 0.06, 0.5, 60, 0.7)
	_tone(b, 0, 0.14, 1500, 450, 0.6, "tri", 0.001, 28)
	return b

func _cannon() -> PackedFloat32Array:
	var b := _buf(0.5)
	_tone(b, 0, 0.45, 150, 42, 1.0, "sine", 0.002, 8)
	_noise(b, 0, 0.3, 0.8, 14, 0.25)
	return b

func _explosion() -> PackedFloat32Array:
	var b := _buf(1.0)
	_noise(b, 0, 1.0, 1.0, 4.5, 0.1)
	_noise(b, 0, 0.15, 0.5, 25, 0.6)
	_tone(b, 0, 0.6, 95, 32, 0.9, "sine", 0.002, 6)
	return b

func _hit() -> PackedFloat32Array:
	var b := _buf(0.06)
	_noise(b, 0, 0.05, 0.6, 90, 0.8)
	_tone(b, 0, 0.05, 2200, 1300, 0.3, "sine", 0.0005, 60)
	return b

func _pop() -> PackedFloat32Array:
	var b := _buf(0.22)
	_tone(b, 0, 0.2, 750, 150, 0.8, "sine", 0.001, 16)
	_noise(b, 0, 0.08, 0.35, 40, 0.5)
	return b

func _coin() -> PackedFloat32Array:
	var b := _buf(0.45)
	_tone(b, 0, 0.12, midi(88), midi(88), 0.45, "sine", 0.001, 25)
	_tone(b, 0.07, 0.38, midi(93), midi(93), 0.6, "sine", 0.001, 9)
	_tone(b, 0.07, 0.3, midi(105), midi(105), 0.12, "sine", 0.001, 14)
	return b

func _build() -> PackedFloat32Array:
	var b := _buf(0.35)
	_tone(b, 0, 0.25, 210, 90, 0.9, "tri", 0.002, 14)
	_noise(b, 0, 0.12, 0.5, 30, 0.3)
	_tone(b, 0.09, 0.2, 260, 120, 0.6, "tri", 0.002, 18)
	_noise(b, 0.09, 0.1, 0.3, 35, 0.3)
	return b

func _upgrade() -> PackedFloat32Array:
	var b := _buf(0.9)
	var notes := [72, 76, 79, 84]
	for i in notes.size():
		_tone(b, i * 0.07, 0.5, midi(notes[i]), midi(notes[i]), 0.45, "tri", 0.003, 7)
	_tone(b, 0.21, 0.6, midi(96), midi(96), 0.18, "sine", 0.002, 6)
	_tone(b, 0.26, 0.5, midi(100), midi(100), 0.12, "sine", 0.002, 7)
	return b

func _sell() -> PackedFloat32Array:
	var b := _buf(0.5)
	var notes := [91, 88, 84]
	for i in notes.size():
		_tone(b, i * 0.07, 0.3, midi(notes[i]), midi(notes[i]), 0.5, "sine", 0.001, 12)
	return b

func _leak() -> PackedFloat32Array:
	var b := _buf(0.6)
	_tone(b, 0, 0.5, 120, 95, 0.6, "square", 0.005, 4)
	_tone(b, 0, 0.5, 82, 70, 0.6, "sine", 0.005, 4)
	_lowpass(b, 0.25)
	return b

func _wave_start() -> PackedFloat32Array:
	var b := _buf(1.4)
	_tone(b, 0.0, 0.4, midi(55), midi(55), 0.6, "saw", 0.03, 0.0)
	_tone(b, 0.35, 0.95, midi(62), midi(62), 0.7, "saw", 0.04, 0.0)
	_tone(b, 0.35, 0.95, midi(50), midi(50), 0.4, "saw", 0.04, 0.0)
	_lowpass(b, 0.12)
	return b

func _wave_clear() -> PackedFloat32Array:
	var b := _buf(1.0)
	var notes := [79, 84, 88]
	for i in notes.size():
		_tone(b, i * 0.1, 0.6, midi(notes[i]), midi(notes[i]), 0.5, "tri", 0.003, 5)
	return b

func _click() -> PackedFloat32Array:
	var b := _buf(0.04)
	_tone(b, 0, 0.035, 1900, 1300, 0.5, "sine", 0.0005, 110)
	return b

func _error() -> PackedFloat32Array:
	var b := _buf(0.3)
	_tone(b, 0, 0.1, 220, 210, 0.5, "square", 0.002, 10)
	_tone(b, 0.13, 0.12, 196, 185, 0.5, "square", 0.002, 10)
	_lowpass(b, 0.3)
	return b

func _victory() -> PackedFloat32Array:
	var b := _buf(2.6)
	var notes := [72, 76, 79, 84]
	for i in notes.size():
		_tone(b, i * 0.15, 0.4, midi(notes[i]), midi(notes[i]), 0.5, "tri", 0.003, 4)
	for m in [72, 76, 79, 84, 60]:
		_tone(b, 0.62, 1.9, midi(m), midi(m), 0.3, "tri", 0.01, 1.6)
	return b

func _defeat() -> PackedFloat32Array:
	var b := _buf(2.4)
	var notes := [69, 65, 62, 57]
	for i in notes.size():
		_tone(b, i * 0.3, 0.7, midi(notes[i]), midi(notes[i]), 0.5, "tri", 0.01, 3)
	_tone(b, 1.2, 1.2, midi(45), midi(45), 0.5, "sine", 0.02, 2)
	return b

func _frost() -> PackedFloat32Array:
	var b := _buf(0.7)
	for m in [96, 100, 103]:
		_tone(b, 0, 0.6, midi(m), midi(m - 2), 0.25, "sine", 0.01, 5)
	_noise(b, 0, 0.5, 0.3, 6, 0.9)
	return b

func _zap() -> PackedFloat32Array:
	var b := _buf(0.3)
	_noise(b, 0, 0.25, 0.8, 14, 1.0)
	_tone(b, 0, 0.25, 900, 220, 0.5, "square", 0.001, 12)
	return b

func _orb() -> PackedFloat32Array:
	var b := _buf(0.3)
	_tone(b, 0, 0.28, 520, 900, 0.6, "sine", 0.01, 8)
	_tone(b, 0, 0.28, 780, 1350, 0.25, "tri", 0.01, 9)
	return b

func _flame() -> PackedFloat32Array:
	var b := _buf(0.35)
	_noise(b, 0, 0.35, 0.8, 5, 0.18)
	_noise(b, 0, 0.1, 0.3, 30, 0.6)
	return b

func _beam() -> PackedFloat32Array:
	var b := _buf(0.25)
	_tone(b, 0, 0.25, 180, 180, 0.4, "saw", 0.02, 0.0)
	_tone(b, 0, 0.25, 360, 362, 0.3, "sine", 0.02, 0.0)
	_lowpass(b, 0.3)
	return b

func _heal() -> PackedFloat32Array:
	var b := _buf(0.6)
	_tone(b, 0, 0.5, midi(84), midi(84), 0.4, "sine", 0.02, 5)
	_tone(b, 0.08, 0.5, midi(91), midi(91), 0.3, "sine", 0.02, 5)
	return b

func _income() -> PackedFloat32Array:
	var b := _buf(0.7)
	for i in 4:
		_tone(b, i * 0.06, 0.4, midi(88 + i * 2), midi(88 + i * 2), 0.35, "sine", 0.001, 9)
	return b

# ---------------------------------------------------------------- music

## 8 bars of C - Am - F - G at 120 BPM (16 s), rendered with wrap-around so the loop is seamless.
## The battle layer is the same harmony plus drums and a driving bass, so the two can crossfade.
func _music(battle: bool) -> PackedFloat32Array:
	var beat := 60.0 / BPM
	var bar := beat * 4.0
	var b := _buf(bar * 8.0)
	var chords := [[48, 52, 55], [45, 48, 52], [41, 45, 48], [43, 47, 50]]
	var roots := [36, 33, 29, 31]
	var arp_pattern := [0, 1, 2, 1, 2, 1, 0, 2]
	for bar_i in 8:
		var ci := bar_i % 4
		var t0 := bar_i * bar
		var chord: Array = chords[ci]
		# Pad
		for m in chord:
			_tone(b, t0, bar + 0.3, midi(m + 12), midi(m + 12), 0.07, "tri", 0.35, 0.0, true)
		# Plucked arpeggio (eighth notes)
		for step in 8:
			var note: int = chord[arp_pattern[step]] + 24
			if bar_i % 2 == 1 and step == 7:
				note += 2
			_tone(b, t0 + step * beat * 0.5, 0.45, midi(note), midi(note), 0.07 if battle else 0.06, "tri", 0.004, 7.0, true)
		# Bass
		var root: int = roots[ci]
		if battle:
			for step in 8:
				_tone(b, t0 + step * beat * 0.5, 0.24, midi(root), midi(root), 0.22, "tri", 0.005, 6.0, true)
		else:
			_tone(b, t0, bar * 0.9, midi(root), midi(root), 0.16, "sine", 0.05, 0.0, true)
		if battle:
			for k in 4:
				var bt := t0 + k * beat
				_tone(b, bt, 0.25, 130, 42, 0.55, "sine", 0.001, 16.0, true)
				_noise(b, bt + beat * 0.5, 0.06, 0.06, 70.0, 1.0, true)
				if k == 1 or k == 3:
					_noise(b, bt, 0.18, 0.22, 20.0, 0.5, true)
					_tone(b, bt, 0.1, 210, 160, 0.12, "sine", 0.001, 30.0, true)
	return b
