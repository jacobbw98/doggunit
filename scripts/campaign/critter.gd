extends CharacterBody3D

const CoverSteering = preload("res://scripts/enemies/cover_steering.gd")
var steering := CoverSteering.new()

signal defeated
var player: CharacterBody3D
var planet: Node3D
var position_4d: Vector4D
var display_name := "Jellybug"
var boss_phase := 1
var max_health := 40
var current_health := 40
var _dead := false
var boss := false
var model: Node3D
var feet: Array[Node] = []
var claws: Array[Node] = []
var size := 1.0
var clock := 0.0
var cooldown := 0.0
var windup := 0.0
var dash := 0.0
var heading := Vector3.ZERO
var frozen := 0.0
var impulse := Vector3.ZERO
var flash := 0.0
var hit_material := StandardMaterial3D.new()
var parts: Array[Node]
var landed := false

func spawn(target: CharacterBody3D, world: Node3D, king: bool, index: int) -> void:
	player = target
	planet = world
	boss = king
	add_to_group("enemies")
	if boss:
		add_to_group("bosses")
		display_name = "King Click • The Last Crustacean"
		max_health = 545
		size = 2.65
	elif planet:
		max_health = 78 if index % 2 else 68
	else:
		size = 0.85 if index % 2 == 0 else 1.1
		max_health = 40 if index % 2 == 0 else 72
	current_health = max_health
	clock = index * 1.9
	cooldown = 1.1 + index * 0.44
	collision_layer = 4
	collision_mask = 1 | 4
	model = load("res://assets/campaign/pincher.glb" if planet else "res://assets/campaign/jellybug.glb").instantiate()
	add_child(model)
	# A small contact shadow keeps the feet readable against the patterned floor.
	var shadow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.radial_segments = 12
	disc.height = .01
	disc.top_radius = size
	disc.bottom_radius = size
	shadow.mesh = disc
	shadow.position.y = .025
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tint := StandardMaterial3D.new()
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_color = Color(.09,.04,.17,.45)
	shadow.material_override = tint
	add_child(shadow)
	model.scale = Vector3.ONE * size
	if planet and not boss:
		model.find_child("crown",true,false).hide()
	if not planet and index % 2 == 1:
		var shell := model.find_child("shell",true,false) as MeshInstance3D
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color("28bdd4")
		shell.material_override = paint
	feet = model.find_children("foot*", "Node3D", true, false)
	claws = model.find_children("claw*", "Node3D", true, false)
	parts = model.find_children("*", "MeshInstance3D", true, false)
	hit_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hit_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hit_material.albedo_color = Color("fff7adab")
	for x in ([-1,0,1] if planet else [0]):
		var collider := CollisionShape3D.new()
		var shape := SphereShape3D.new()
		shape.radius = (0.94 if x == 0 else 0.56) * size
		collider.shape = shape
		collider.position = Vector3(x * 1.46, 0.98, -abs(x)) * size
		add_child(collider)
	position_4d = Vector4D.from_vector3(global_position, player.position_4d.w)

const ToyHit = preload("res://scripts/effects/toy_hit.gd")
var hit_frame := 0.

func take_damage(amount: int, _type: int = 0) -> void:
	if _dead:
		return
	current_health -= amount
	hit_frame = .19
	ToyHit.wince(model)
	ToyHit.burst(self,global_position+global_basis.y*size,Color("ffe054"),current_health <= 0)
	flash = 0.085
	for part in parts:
		if not String(part.name).begins_with("eye") and not String(part.name).begins_with("iris"):
			part.material_overlay = hit_material
	if current_health <= 0:
		_dead = true
		defeated.emit()
		queue_free()
	elif boss and current_health <= max_health / 2:
		boss_phase = 2

func freeze(duration: float) -> void:
	frozen = duration

func apply_external_force(force: Vector3) -> void:
	impulse += force.limit_length(12.0) / size

func _physics_process(delta: float) -> void:
	if _dead or not is_instance_valid(player):
		return
	if flash > 0:
		flash -= delta
		if flash <= 0:
			for part in parts:
				part.material_overlay = null
	if frozen > 0:
		frozen -= delta
		return
	var up := Vector3.UP
	if planet:
		up = planet.global_position.direction_to(global_position)
		global_position = planet.global_position + up * planet.radius
	up_direction = up
	var offset := player.global_position - global_position
	var aim := offset.slide(up).normalized()
	if aim.is_zero_approx():
		aim = -global_basis.z
	var reach := 1.0 + size * 1.38
	var pace := (2.65 if boss else 3.9 / size) + (boss_phase - 1) * 1.25
	clock += delta * pace
	cooldown -= delta
	hit_frame = maxf(0.,hit_frame-delta)
	var squash := .31 if hit_frame > .10 else (-.12 if hit_frame > 0. else 0.)
	var shielded := CoverSteering.blocked(self,global_position+up*size,player.global_position)
	var route := aim
	if dash <= 0 and windup <= 0 and (shielded or offset.length() >= reach):
		var clearance := size*(1.85 if planet else 1.04)
		route = steering.steer(self,aim,size,clearance,offset.length(),delta)
	if dash > 0:
		dash -= delta
		if dash <= 0 and boss_phase == 2:
			_slam()
		aim = heading.slide(up).normalized()
		pace = 13.0 + boss_phase * 2.0
		if not landed and not shielded and offset.length() < reach:
			player.take_damage(13 if boss else 7)
			landed = true
	elif windup > 0:
		windup -= delta
		pace = 0
		aim = heading.slide(up).normalized()
		squash = 0.24
		if windup <= 0:
			dash = 0.39 if boss else 0.31
			landed = false
			cooldown = 2.1 if boss_phase == 1 else 1.8
	elif not shielded and route == aim and cooldown <= 0 and offset.length() < reach + (7 if boss else 3.5):
		windup = (.8 if boss_phase == 1 else .56) if boss else .48
		heading = aim
	elif not shielded and offset.length() < reach:
		pace = 0
	else:
		aim = route
	if not aim.is_zero_approx():
		global_basis = Basis.looking_at(aim, up)
	velocity = aim * pace + impulse.slide(up)
	impulse = impulse.move_toward(Vector3.ZERO, 25 * delta)
	move_and_slide()
	position_4d = Vector4D.from_vector3(global_position, player.position_4d.w)
	var bounce := absf(sin(clock * 5.0))
	model.position.y = size * (bounce * 0.09 + (0.15 if dash > 0 else 0.0))
	model.rotation.z = sin(clock * 5.0) * 0.055
	model.scale = size * Vector3(1 + squash, 1 - squash + bounce * 0.04, 1 + squash)
	for i in feet.size():
		feet[i].rotation.x = sin(clock * 5 + i * PI) * 0.45
	for i in claws.size():
		claws[i].rotation.z = (1 if i == 0 else -1) * (squash * 3.8 + sin(clock * 3) * 0.22)

# A latitude circle expanding from the impact normal follows the convex floor.
func _slam() -> void:
	var ring := MeshInstance3D.new()
	var hoop := TorusMesh.new()
	hoop.inner_radius = .97
	hoop.outer_radius = 1.03
	hoop.rings = 64
	hoop.ring_segments = 6
	ring.mesh = hoop
	var foam := StandardMaterial3D.new()
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.albedo_color = Color("ffefac")
	foam.emission_enabled = true
	foam.emission = Color("ff6b35")
	ring.material_override = foam
	planet.add_child(ring)
	ring.global_basis = global_basis
	var normal := global_basis.y
	var hit := [false]
	var wave := create_tween()
	wave.tween_method(func(angle: float):
		var radius: float = planet.radius
		var span := radius * sin(angle)
		ring.position = normal * ((radius + .12) * cos(angle))
		ring.scale = Vector3(span,6.,span)
		var offset := player.global_position - planet.global_position
		if not hit[0] and absf(normal.angle_to(offset) - angle) * radius < .58 and offset.length() < radius + 1.4:
			hit[0] = true
			player.take_damage(7)
	,.03,.82,1.1)
	wave.tween_callback(ring.queue_free)
	tree_exiting.connect(ring.queue_free, CONNECT_ONE_SHOT)
