extends RefCounted

# Procedural pup-handling combat cues (SOUND_EFFECTS.md: empty, reload_start,
# reload_finish, swap_pup). Deterministic seeded synthesis at 22050 Hz 16-bit
# mono, matched in level and tail cleanliness to soundscape.gd's mallet/thud cues.

const MIX_RATE := 22050
const PEAK_SCALE := 9600.0

static func build_all() -> Dictionary:
	return {
		"empty": build_empty(),
		"reload_start": build_reload_start(),
		"reload_finish": build_reload_finish(),
		"swap_pup": build_swap_pup(),
	}

# Bowl clink: two light ceramic/tin rim taps with inharmonic overtones.
static func build_empty() -> AudioStreamWAV:
	var duration := 0.18
	var frames := int(duration * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(frames)
	var strikes := [
		{"t0": 0.004, "f": 1380.0, "amp": 0.72, "decay": 28.0},
		{"t0": 0.046, "f": 1525.0, "amp": 0.36, "decay": 34.0},
	]
	for i in frames:
		var t := float(i) / MIX_RATE
		var s := 0.0
		for strike in strikes:
			var dt: float = t - strike.t0
			if dt < 0.0:
				continue
			var att := minf(1.0, dt * 600.0)
			var env: float = att * exp(-strike.decay * dt)
			var f: float = strike.f
			var ring := (
				sin(TAU * f * dt)
				+ 0.42 * sin(TAU * f * 2.76 * dt) * exp(-18.0 * dt)
				+ 0.22 * sin(TAU * f * 4.38 * dt) * exp(-32.0 * dt)
			)
			s += strike.amp * env * ring * 0.58
		buf[i] = s
	return _encode_wav(buf, duration)

# Treat bag opening: foil/paper crinkle with rapid micro-pop bursts.
static func build_reload_start() -> AudioStreamWAV:
	var duration := 0.24
	var frames := int(duration * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202612271
	var bursts := [
		{"t0": 0.008, "w": 0.026, "amp": 0.55},
		{"t0": 0.044, "w": 0.032, "amp": 0.78},
		{"t0": 0.088, "w": 0.028, "amp": 0.68},
		{"t0": 0.130, "w": 0.036, "amp": 0.60},
		{"t0": 0.176, "w": 0.030, "amp": 0.38},
	]
	var prev := 0.0
	var prev2 := 0.0
	for i in frames:
		var t := float(i) / MIX_RATE
		var white := rng.randf_range(-1.0, 1.0)
		# Simple 2nd-order high-pass difference for crisp paper/foil sheen.
		var hp := white - 1.35 * prev + 0.45 * prev2
		prev2 = prev
		prev = white
		var env := 0.0
		for b in bursts:
			var d: float = (t - b.t0) / b.w
			if absf(d) < 3.0:
				env += b.amp * exp(-d * d * 1.4)
		var sheen := 0.14 * sin(TAU * 3150.0 * t) + 0.09 * sin(TAU * 4620.0 * t)
		buf[i] = clampf(env * (0.62 * hp + sheen * (0.4 + 0.6 * absf(white))), -1.0, 1.0)
	return _encode_wav(buf, duration)

# Crunch and satisfied sniff: two dry biscuit bites followed by a soft inhale.
static func build_reload_finish() -> AudioStreamWAV:
	var duration := 0.34
	var frames := int(duration * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202612272
	var lp := 0.0
	var hp_prev := 0.0
	var sniff_phase := 0.0
	for i in frames:
		var t := float(i) / MIX_RATE
		var white := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, white, 0.24)
		var bp := lp - hp_prev * 0.62
		hp_prev = lp
		var s := 0.0
		# Phase 1: two crisp biscuit crunches (0.008s and 0.064s).
		for bite in [{"t0": 0.008, "amp": 0.92, "f": 460.0}, {"t0": 0.064, "amp": 0.78, "f": 540.0}]:
			var dt: float = t - bite.t0
			if dt >= 0.0 and dt < 0.062:
				var env: float = minf(1.0, dt * 450.0) * exp(-52.0 * dt)
				var crackle := bp * 1.35 + 0.38 * sin(TAU * bite.f * dt) * exp(-35.0 * dt)
				s += bite.amp * env * crackle
		# Phase 2: satisfied sniff (0.155s..0.315s), soft rising breath formant.
		if t >= 0.155 and t <= 0.320:
			var u := (t - 0.155) / 0.165
			var sniff_env := sin(PI * u) * pow(sin(PI * u), 0.35)
			var f_sniff := lerpf(720.0, 1280.0, u)
			sniff_phase += TAU * f_sniff / MIX_RATE
			var breath := (0.48 * bp + 0.16 * sin(sniff_phase))
			s += 0.56 * sniff_env * breath
		buf[i] = clampf(s, -1.0, 1.0)
	return _encode_wav(buf, duration)

# Harness buckle and a small excited huff.
static func build_swap_pup() -> AudioStreamWAV:
	var duration := 0.23
	var frames := int(duration * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202612273
	var lp := 0.0
	var huff_phase := 0.0
	for i in frames:
		var t := float(i) / MIX_RATE
		var white := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, white, 0.28)
		var s := 0.0
		# Phase 1: crisp harness buckle click-latch (0.005s and 0.023s).
		for click in [{"t0": 0.005, "f": 2250.0, "amp": 0.65}, {"t0": 0.023, "f": 3180.0, "amp": 0.85}]:
			var dt: float = t - click.t0
			if dt >= 0.0 and dt < 0.028:
				var env: float = minf(1.0, dt * 1100.0) * exp(-150.0 * dt)
				s += click.amp * env * (0.65 * sin(TAU * click.f * dt) + 0.35 * sin(TAU * click.f * 1.63 * dt) + 0.25 * white)
		# Phase 2: small excited dog huff (0.068s..0.205s).
		if t >= 0.068 and t <= 0.205:
			var u := (t - 0.068) / 0.137
			var huff_env := sin(PI * u) * exp(-1.2 * u)
			var f_huff := 285.0 + 135.0 * sin(PI * minf(1.0, u * 1.25)) - 55.0 * u
			huff_phase += TAU * f_huff / MIX_RATE
			var voice := 0.42 * sin(huff_phase) + 0.18 * sin(huff_phase * 2.02) + 0.52 * lp
			s += 0.68 * huff_env * voice
		buf[i] = clampf(s, -1.0, 1.0)
	return _encode_wav(buf, duration)

static func _encode_wav(buf: PackedFloat32Array, duration: float) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = MIX_RATE
	var frames := buf.size()
	var fade_in := mini(frames, int(0.003 * MIX_RATE))
	var fade_out := mini(frames, int(0.010 * MIX_RATE))
	var samples := PackedByteArray()
	samples.resize(frames * 2)
	for i in frames:
		var env := 1.0
		if i < fade_in:
			env *= float(i) / float(maxi(1, fade_in))
		if i >= frames - fade_out:
			env *= float(frames - 1 - i) / float(maxi(1, fade_out))
		var v := clampf(buf[i] * env, -1.0, 1.0)
		samples.encode_s16(i * 2, roundi(v * PEAK_SCALE))
	clip.data = samples
	return clip
