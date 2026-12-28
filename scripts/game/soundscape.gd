extends Node

const SCORE = [
	preload("res://assets/music/floor_1.ogg"), preload("res://assets/music/floor_2.ogg"),
	preload("res://assets/music/floor_3.ogg"), preload("res://assets/music/floor_4.ogg"),
	preload("res://assets/music/floor_5.ogg")
]
const HITS = [preload("res://assets/music/pluck.ogg"), preload("res://assets/music/crunch.ogg"),
	preload("res://assets/music/pop.ogg")]
const COMBAT_CUES = preload("res://scripts/game/combat_cues.gd")
# Skip the silent mixer for dedicated headless tests and servers.
var playback := DisplayServer.get_name() != "headless" or AudioServer.get_driver_name() != "Dummy"
var music := AudioStreamPlayer.new()
var analyzer := AudioEffectSpectrumAnalyzer.new()
var meter: AudioEffectSpectrumAnalyzerInstance
var floor_number := 0
var pulse := 0.0
var gust := 0.0
var hurt := 0.0
var clock := 0.0
var voices: Array[AudioStreamPlayer] = []
var next := 0
var quiet := false
var reduced := false
const PREFS := "user://presentation.cfg"
var cues := {}
var danger_player := AudioStreamPlayer.new()
var danger_loop: AudioStreamWAV
var lint := CPUParticles3D.new()
@onready var run = $"../RunManager"
@onready var player = $"../Player"
@onready var grade: ShaderMaterial = $"../Player/Camera3D/ComicPrint".mesh.material

func _ready() -> void:
	add_to_group("soundscape")
	var prefs := ConfigFile.new()
	if prefs.load(PREFS) == OK:
		quiet = prefs.get_value("sound","quiet",false)
		reduced = prefs.get_value("screen","reduced",false)
	run.item_acquired.connect(func(_item): cue("item"))
	run.combat_cleared.connect(_on_combat_cleared)
	cues = {"bone": _bells([1046,1318],.045), "ready": _bells([660,880],.055), "item": _bells([784,1175,1568],.075),
		"clear": _bells([523,659,784,1046],.10), "hurt": _thud(), "recover": _breath()}
	cues.merge(COMBAT_CUES.build_all())
	danger_loop = _heartbeat()
	# Danger heartbeat: a low loop that starts when the player drops below
	# 40% health and stops when they recover above it (or when combat ends).
	danger_player.stream = danger_loop
	danger_player.volume_db = -14.
	add_child(danger_player)
	add_child(music)
	music.volume_db = -11
	for i in 8:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voice.volume_db = -13
		voices.append(voice)
	AudioServer.add_bus_effect(0, analyzer)
	meter = AudioServer.get_bus_effect_instance(0, AudioServer.get_bus_effect_count(0)-1)
	# Loose fibres follow the local tangent even on inverted floors.
	var puff := SphereMesh.new()
	puff.radius = .022
	puff.height = .044
	puff.radial_segments = 6
	puff.rings = 3
	var fluff := StandardMaterial3D.new()
	fluff.albedo_color = Color("fff3ce")
	fluff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material = fluff
	lint.mesh = puff
	lint.amount = 68
	lint.lifetime = 3.0
	lint.preprocess = 2.0
	lint.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	lint.emission_box_extents = Vector3(8,5,8)
	lint.scale_amount_min = .35
	lint.scale_amount_max = 1.
	player.add_child(lint)

func _exit_tree() -> void:
	music.stop()
	for voice in voices:
		voice.stop()
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0,i) == analyzer:
			AudioServer.remove_bus_effect(0,i)
			break

func impact(kind: int) -> void:
	var voice := voices[next]
	next = (next+1) % voices.size()
	voice.stream = HITS[kind]
	voice.pitch_scale = .94 + .03 * (next % 5)
	if playback:
		voice.play()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode == KEY_M:
		toggle_music()
		run.pickup_message.emit("Music off" if quiet else "Music on")

func _process(delta: float) -> void:
	if run.loading and floor_number == 0:
		return
	var stage := clampi(run.display_floor() + (0 if run.include_opening else 2),1,SCORE.size())
	if floor_number != stage:
		floor_number = stage
		music.stream = SCORE[stage-1]
		if playback:
			music.play()
			music.stream_paused = quiet
	var bass := meter.get_magnitude_for_frequency_range(36,185).length() if meter else 0.
	var highs := meter.get_magnitude_for_frequency_range(250,5500).length() if meter else 0.
	react(delta,bass,highs)
	if is_instance_valid(player):
		var low: bool = player.max_health > 0 and float(player.current_health)/float(player.max_health) < .4
		if low and not danger_player.playing:
			danger_player.play()
		elif not low and danger_player.playing:
			danger_player.stop()
	clock += delta * (1.3 + gust * 2.)
	lint.gravity = player.global_basis * Vector3(.42+gust*2.,.16*sin(clock),.24)
	grade.set_shader_parameter("pulse",0. if reduced else pulse)
	grade.set_shader_parameter("hurt",hurt*.25 if reduced else hurt)
	hurt = move_toward(hurt,0.,delta*4.)
	for cloud in get_tree().get_nodes_in_group("clouds"):
		cloud.rotation.z = (.026+gust*.05)*sin(clock+cloud.position.x)
	get_tree().call_group("wind_scenery","breeze",clock,gust)

func react(delta: float, bass: float, highs: float) -> void:
	pulse = maxf(pulse - delta*3.8, clampf(bass*13. + highs*11.,0.,1.))
	gust = lerpf(gust,clampf(highs*32. + pulse*.52,0.,1.),1.-exp(-delta*9.))

func toggle_music() -> void:
	quiet = not quiet
	music.stream_paused = quiet
	save_preferences()

func save_preferences() -> void:
	var prefs := ConfigFile.new()
	prefs.set_value("sound","quiet",quiet)
	prefs.set_value("screen","reduced",reduced)
	prefs.save(PREFS)

func cue(id: String) -> void:
	if not playback or not cues.has(id):
		return
	var voice := voices[next]
	next = (next+1)%voices.size()
	voice.stream = cues[id]
	voice.pitch_scale = 1.
	voice.play()

# Small overlapping mallet notes with a soft attack and a short release.
func _bells(notes: Array, interval: float) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	var samples := PackedByteArray()
	var frames := int((notes.size()*interval+.22)*clip.mix_rate)
	samples.resize(frames*2)
	for i in frames:
		var sample := 0.
		for j in notes.size():
			var t := float(i)/clip.mix_rate-interval*j
			if t < 0. or t > .22:
				continue
			var phase: float = TAU*notes[j]*t
			var envelope := minf(1.,t*300.)*exp(-21.*t)*minf(1.,(.22-t)*100.)
			sample += envelope*(sin(phase)+.19*sin(phase*2.01))
		samples.encode_s16(i*2,roundi(sample*8800.))
	clip.data = samples
	return clip

# A low two-beat heartbeat (lub-dub) on a 0.9s loop, synthesized as a
# decaying low sine burst so it can run under the floor music.
func _heartbeat() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_begin = 0
	clip.loop_end = int(.9*clip.mix_rate)
	var frames := clip.loop_end
	var samples := PackedByteArray()
	samples.resize(frames*2)
	for i in frames:
		var t := float(i)/clip.mix_rate
		var sample := 0.
		for beat in [0., .28]:
			var bt: float = t - float(beat)
			if bt >= 0. and bt < .18:
				sample += exp(-28.*bt)*sin(TAU*55.*bt)*.9
		var value := int(clampf(sample,-1.,1.)*32767.)
		samples.encode_s16(i*2, value)
	clip.data = samples
	return clip

# A relieved breath: a soft, slow swelling noise burst with a gentle
# descending tone, played when a fight ends and the player can breathe.
func _breath() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	var frames := int(.8*clip.mix_rate)
	var samples := PackedByteArray()
	samples.resize(frames*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var smooth := 0.
	for i in frames:
		var t := float(i)/clip.mix_rate
		var env := sin(PI*clampf(t/.8,0.,1.))
		smooth = lerpf(smooth, rng.randf_range(-1.,1.), .12)
		var tone := sin(TAU*(300.-140.*t/.8)*t)*.25
		var value := int(clampf(env*(smooth*.5+tone),-1.,1.)*32767.)
		samples.encode_s16(i*2, value)
	clip.data = samples
	return clip

# The moment the dog can stop worrying: combat clears, the heartbeat
# stops, and a relieved breath plays over the clear chime.
func _on_combat_cleared() -> void:
	stop_danger()
	cue("clear")
	cue("recover")

func stop_danger() -> void:
	if danger_player.playing:
		danger_player.stop()

func _thud() -> AudioStreamWAV:
	# Low thud for when a pup takes a hit: distinct from the bright
	# mallet cues, so damage reads by ear before the flash fades.
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	var frames := int(.18 * clip.mix_rate)
	var samples := PackedByteArray()
	samples.resize(frames * 2)
	var phase := 0.
	for i in frames:
		var t := float(i) / clip.mix_rate
		var freq := lerpf(120., 55., minf(1., t * 9.))
		phase += TAU * freq / clip.mix_rate
		var envelope := minf(1., t * 240.) * exp(-26. * t) * minf(1., (.18 - t) * 80.)
		var snap := 0. if t > .015 else (randf() * 2. - 1.) * (1. - t / .015) * .35
		samples.encode_s16(i * 2, roundi((envelope * sin(phase) + snap) * 8800.))
	clip.data = samples
	return clip
