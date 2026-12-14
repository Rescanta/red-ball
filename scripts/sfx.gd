extends RefCounted
## Sound effects synthesized in code (no audio files to ship).

const RATE := 22050

static var _explosion: AudioStreamWAV


## Short "pop + crumble" blast: a pitch-dropping thump, a noise burst and a few crackles.
static func explosion() -> AudioStreamWAV:
	if _explosion == null:
		_explosion = _make_explosion()
	return _explosion


static func _make_explosion() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7  # same sound every time
	var length := 0.9
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var low := 0.0  # low-passed noise
	var crackle := 0.0
	for i in n:
		var t := float(i) / RATE
		# Thump: sine sweeping 140 Hz -> 40 Hz, fast decay.
		var freq := 40.0 + 100.0 * exp(-t * 9.0)
		phase += TAU * freq / RATE
		var thump := sin(phase) * exp(-t * 7.0)
		# Noise burst, darker as it fades (one-pole low-pass with a closing cutoff).
		var k := 0.08 + 0.6 * exp(-t * 6.0)
		low += (rng.randf_range(-1.0, 1.0) - low) * k
		var noise := low * exp(-t * 4.5) * 1.6
		# Sparse crackles of flying fragments.
		if rng.randf() < 0.004 * exp(-t * 3.0):
			crackle = rng.randf_range(0.4, 0.9) * (1.0 if rng.randf() < 0.5 else -1.0)
		crackle *= 0.93
		var attack := minf(t / 0.004, 1.0)
		var s := clampf((thump * 0.9 + noise + crackle * 0.5) * attack * 0.6, -1.0, 1.0)
		data.encode_s16(i * 2, int(s * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
