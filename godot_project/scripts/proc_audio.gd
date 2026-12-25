class_name ProcAudio
extends RefCounted
## Lightweight synthesized WAV sound effects for metallic claw plants, jumps, and bunker hum.

static func _make_wav(samples: PackedFloat32Array, mix_rate: int = 22050, looped: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.mix_rate = mix_rate
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = false
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var s: int = int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s)
	wav.data = data
	if looped:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

static func make_claw_clank(seed_pitch: float = 1.0) -> AudioStreamWAV:
	var sr: int = 22050
	var dur: float = 0.16
	var n: int = int(sr * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_pitch * 997.0)
	for i in n:
		var t: float = float(i) / float(sr)
		var env_fast: float = exp(-t * 48.0)
		var env_body: float = exp(-t * 20.0)
		# Concrete thump + metallic claw ring
		var thump: float = sin(TAU * (95.0 * seed_pitch - 280.0 * t * 0.1) * t) * env_body * 0.55
		var ring: float = (sin(TAU * 420.0 * seed_pitch * t) * 0.22 + sin(TAU * 710.0 * seed_pitch * t) * 0.12) * env_fast
		var scrape: float = rng.randf_range(-1.0, 1.0) * exp(-t * 62.0) * 0.35
		samples[i] = (thump + ring + scrape) * 0.65
	return _make_wav(samples, sr, false)

static func make_double_push() -> AudioStreamWAV:
	var sr: int = 22050
	var dur: float = 0.28
	var n: int = int(sr * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for i in n:
		var t: float = float(i) / float(sr)
		var env: float = exp(-t * 14.0)
		var boom: float = sin(TAU * lerpf(135.0, 48.0, t / dur) * t) * env * 0.62
		var servo: float = sin(TAU * lerpf(180.0, 340.0, t / dur) * t) * sin(minf(t * 22.0, PI)) * 0.22
		var clang: float = rng.randf_range(-1.0, 1.0) * exp(-t * 38.0) * 0.28
		samples[i] = (boom + servo + clang) * 0.72
	return _make_wav(samples, sr, false)

static func make_bunker_hum() -> AudioStreamWAV:
	var sr: int = 11025
	var dur: float = 2.0
	var n: int = int(sr * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t: float = float(i) / float(sr)
		# Seamless periodic industrial fluorescent + ventilation drone
		var s: float = sin(TAU * 50.0 * t) * 0.22
		s += sin(TAU * 100.0 * t) * 0.10
		s += sin(TAU * 150.0 * t) * 0.04
		s += sin(TAU * 2.5 * t) * sin(TAU * 62.0 * t) * 0.05
		samples[i] = s * 0.22
	return _make_wav(samples, sr, true)
