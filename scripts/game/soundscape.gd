extends Node

const SCORE = [
	preload("res://assets/music/floor_1.ogg"), preload("res://assets/music/floor_2.ogg"),
	preload("res://assets/music/floor_3.ogg"), preload("res://assets/music/floor_4.ogg"),
	preload("res://assets/music/floor_5.ogg")
]
const HITS = [preload("res://assets/music/pluck.ogg"), preload("res://assets/music/crunch.ogg"),
	preload("res://assets/music/pop.ogg")]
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
var lint := CPUParticles3D.new()
@onready var run = $"../RunManager"
@onready var player = $"../Player"
@onready var grade: ShaderMaterial = $"../Player/Camera3D/ComicPrint".mesh.material

func _ready() -> void:
	add_to_group("soundscape")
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
		quiet = not quiet
		music.stream_paused = quiet

func _process(delta: float) -> void:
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
	clock += delta * (1.3 + gust * 2.)
	lint.gravity = player.global_basis * Vector3(.42+gust*2.,.16*sin(clock),.24)
	grade.set_shader_parameter("pulse",pulse)
	grade.set_shader_parameter("hurt",hurt)
	hurt = move_toward(hurt,0.,delta*4.)
	for cloud in get_tree().get_nodes_in_group("clouds"):
		cloud.rotation.z = (.026+gust*.05)*sin(clock+cloud.position.x)
	get_tree().call_group("wind_scenery","breeze",clock,gust)

func react(delta: float, bass: float, highs: float) -> void:
	pulse = maxf(pulse - delta*3.8, clampf(bass*13. + highs*11.,0.,1.))
	gust = lerpf(gust,clampf(highs*32. + pulse*.52,0.,1.),1.-exp(-delta*9.))
