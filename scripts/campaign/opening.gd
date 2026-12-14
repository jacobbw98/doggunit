extends Node3D

const Critter = preload("res://scripts/campaign/critter.gd")
const Planet = preload("res://scripts/campaign/planet.gd")
const Gate = preload("res://scripts/campaign/surface_portal.gd")
const PALETTE := ["1bc3af","fa7091","8790fc","ffd257","90d657","f79148"]
var run: RunManager
var player: CharacterBody3D
var rng := RandomNumberGenerator.new()
var stage := 1
var index := -1
var centers: Array[Vector3] = []
var gates: Array[Node3D] = []
var planets: Array[Node3D] = []
var slices: Array[MeshInstance3D] = []
var cleared := {}
var remaining := 0
var changing := false
var props := RoomDecorator.new()
var world: Node3D
var message := ""
var environment: Environment
var old_sky: Color

func begin(manager: RunManager) -> void:
	run = manager
	props.set_seed(GameManager.run_seed)
	player = run.player
	rng.seed = GameManager.run_seed
	environment = run.get_parent().get_node("WorldEnvironment").environment.duplicate()
	run.get_parent().get_node("WorldEnvironment").environment = environment
	old_sky = environment.background_color
	_start_stage()

func _start_stage() -> void:
	world = Node3D.new()
	add_child(world)
	index = -1
	cleared.clear()
	centers.clear()
	gates.clear()
	changing = false
	player.reset_motion(Vector3.UP, Vector3.FORWARD)
	if stage == 1:
		_dungeon()
	else:
		_soup()
	player.camera.rotation.x = -.17 if stage == 1 else -.33
	player.position_4d = Vector4D.from_vector3(player.global_position, 0)
	player.set_physics_process(true)
	run.loading = false
	_enter(0)

func _mesh(parent: Node3D, shape: Mesh, pos: Vector3, tint: String, pattern := false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.position = pos
	if pattern:
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://resources/shaders/peppermint.gdshader")
		paint.set_shader_parameter("paint", Color(tint))
		paint.set_shader_parameter("tile", shape is BoxMesh)
		mesh.material_override = paint
	else:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(tint)
		mesh.material_override = mat
	parent.add_child(mesh)
	return mesh

func _solid(parent: Node3D, pos: Vector3, shape: Shape3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
	body.position = pos
	return body

func _box(pos: Vector3, dimensions: Vector3, tint: String, solid := true, tiled := false) -> Node3D:
	var block := BoxMesh.new()
	block.size = dimensions
	if not solid:
		return _mesh(world,block,pos,tint,tiled)
	var shape := BoxShape3D.new()
	shape.size = dimensions
	var body := _solid(world,pos,shape)
	_mesh(body,block,Vector3.ZERO,tint,tiled)
	return body

func _dungeon() -> void:
	centers.append(Vector3.ZERO)
	for i in range(1, rng.randi_range(5,7)):
		var dir := Vector3.FORWARD
		if i > 1 and centers[i-1].z < centers[i-2].z and rng.randf() < .76:
			dir = Vector3.RIGHT if rng.randf() > 0.5 else Vector3.LEFT
		centers.append(centers.back() + dir * 22)
	for i in centers.size():
		var c := centers[i]
		for sign_x in [-1,1]:
			var corner := c + Vector3(4.95*sign_x,0.,-4.95)
			props.coast(world,"crate",corner,corner+Vector3.UP,2.45)
			world.get_child(-1).set_meta("room_id",i)
		_box(c+Vector3.DOWN*0.25,Vector3(18,0.5,18),"74668e",true,true)
		_box(c+Vector3.UP*7.25,Vector3(18,0.5,18),"372959")
		var light := OmniLight3D.new()
		world.add_child(light)
		light.position = c + Vector3.UP * 5.6
		light.omni_range = 16
		light.light_energy = 5.0
		light.light_color = Color("ffd6b0")
		var trim: String = PALETTE[i % PALETTE.size()]
		for dir in [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]:
			var side: Vector3 = dir.cross(Vector3.UP)
			var next: bool = i+1 < centers.size() and centers[i+1] == c + dir*22
			var open: bool = next or (i > 0 and centers[i-1] == c + dir*22)
			var wall: Vector3 = c + dir*9
			if next:
				_box(wall+dir*2+Vector3.DOWN*.25,dir.abs()*4+side.abs()*5+Vector3.UP*.5,"74668e",true,true)
				_box(wall+dir*2+Vector3.UP*4.25,dir.abs()*4+side.abs()*5+Vector3.UP*.5,trim)
				for sign_x in [-1,1]:
					_box(wall+dir*2+side*2.5*sign_x+Vector3.UP*2,dir.abs()*4+side.abs()*.5+Vector3.UP*4,"493764")
				var gate := _box(wall+Vector3.UP*2,dir.abs()*.36+side.abs()*4.6+Vector3.UP*4,"be395e")
				gates.append(gate)
				var emblem := preload("res://assets/campaign/paw.glb").instantiate()
				gate.add_child(emblem)
				emblem.position = -dir * .21
				emblem.basis = Basis.looking_at(-dir,Vector3.UP)
				for offset in [-1.7,1.7]:
					_box(wall-dir*.54+side*offset+Vector3.UP*4.9,Vector3(.42,.42,.42),"ffbb39",false).rotation.z = PI/4
				var text := Label3D.new()
				world.add_child(text)
				text.position = wall - dir*.6 + Vector3.UP*4.9
				text.text = "▼   %02d   ▼" % (i+2)
				text.font_size = 96
				text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			for x in [-1,1]:
				var length := 6.75 if open else 9.0
				var foot: Vector3 = wall + side * x * (9 - length*.5)
				_box(foot+Vector3.UP*3.5,side.abs()*length+dir.abs()*.6+Vector3.UP*7,"534375")
				for h in [0.35,4.15,6.7]:
					_box(foot+Vector3.UP*h,side.abs()*length+dir.abs()*.88+Vector3.UP*.27,trim,false)
				for j in 3:
					_box(foot+Vector3.UP*1.6+side*(j-1)*length/3,side.abs()*(length/3-.09)+dir.abs()*.68+Vector3.UP*1.7,"685488",false)
			if open:
				_box(wall+Vector3.UP*5.5,side.abs()*4.5+dir.abs()*.64+Vector3.UP*3,trim)
			var column: Vector3 = wall-dir*1.8 + side*7.2
			_box(column+Vector3.UP*3.5,Vector3(1.45,7,1.45),"372959")
			for h in [.5,3.8,6.4]:
				_box(column+Vector3.UP*h,Vector3(1.68,.55,1.68),trim,false)
	player.global_position = Vector3(0,1,5)

func _soup() -> void:
	environment.background_color = Color("36216a")
	rng.seed = GameManager.run_seed ^ 0x51ced
	for i in rng.randi_range(4,6):
		var p := Planet.new()
		world.add_child(p)
		p.room_id = i
		p.radius = rng.randf_range(14,19) if i < 3 else rng.randf_range(18,22)
		p.position = Vector3(i*58,rng.randf_range(-8,8),rng.randf_range(-16,16))
		p.position_4d = Vector4D.from_vector3(p.position, i*8.0)
		centers.append(p.position)
		planets.append(p)
		var globe := SphereMesh.new()
		globe.radius = p.radius
		globe.height = 2*p.radius
		globe.radial_segments = 40
		globe.rings = 22
		_mesh(p,globe,Vector3.ZERO,PALETTE[i],true)
		var shell := SphereShape3D.new()
		shell.radius = p.radius
		_solid(p,Vector3.ZERO,shell)
		for side in [-1,1]:
			var normal := Vector3(.52*side,1.,-.31).normalized()
			props.coast(p,"coral",p.position+normal*(p.radius-.15),p.position+normal*(p.radius+1.),3.35)
			for j in 3:
				var cloud := preload("res://assets/coast/cloud.glb").instantiate()
				p.add_child(cloud)
				cloud.position = Vector3(side*(13+j*5),p.radius+4+j*6,-24+j*20)
				cloud.scale = Vector3.ONE*(1.6+.5*j)
				cloud.add_to_group("clouds")
		if i > 0:
			var outward := _door(planets[i-1],p,rng.randf_range(.52,.72))
			var inward := _door(p,planets[i-1],-.53)
			outward.link_to_portal(inward)
	for i in 245:
		var pos := Vector3(rng.randf_range(-155,440),rng.randf_range(-120,138),rng.randf_range(-175,175))
		if absf(pos.z) < 56 and absf(pos.y) < 55:
			continue
		var bubble := SphereMesh.new()
		bubble.radial_segments = 10
		bubble.rings = 6
		var slice := _mesh(world,bubble,pos,PALETTE[i%6],true)
		slice.set_meta("w",rng.randf_range(-12,54))
		slice.set_meta("r",rng.randf_range(7,25))
		slices.append(slice)
	player.planet = planets[0]
	player.global_position = centers[0] + Vector3.UP*(planets[0].radius+.93)

func _door(home: Node3D, dest: Node3D, angle: float) -> PortalDoor:
	var door := Gate.new()
	door.source_room = home
	door.target_room = dest
	door.door_color = Color("ff5468" if dest.room_id > home.room_id else "65faff")
	var up := Vector3.UP.rotated(Vector3.RIGHT,-angle)
	var forward := Vector3.FORWARD.rotated(Vector3.RIGHT,-angle) * signf(angle)
	door.position = up * (home.radius + 1.8)
	door.basis = Basis.looking_at(forward,up)
	door.portal_direction = forward
	door._destination_label = "W %+d" % dest.position_4d.w
	home.add_child(door)
	home.gates.append(door)
	door.player_transitioned.connect(_crossed.bind(dest.room_id))
	return door

func _crossed(_from: float, _to: float, id: int) -> void:
	_enter(id)

func _enter(id: int) -> void:
	index = id
	run.current_room_id = id
	if stage == 2:
		for slice in slices:
			var dw: float = player.position_4d.w - slice.get_meta("w")
			var radius: float = slice.get_meta("r")
			var squared := radius * radius - dw * dw
			slice.visible = squared > 0
			slice.scale = Vector3.ONE * (2 * sqrt(maxf(.001,squared)))
	if cleared.has(id):
		return
	var boss := stage == 2 and id == centers.size()-1
	if stage == 2:
		for gate in planets[id].gates:
			gate.set_combat_lock(planets[id],true,player)
	remaining = 1 if boss else (2 + id % 2)
	for j in remaining:
		var foe := Critter.new()
		world.add_child(foe)
		foe.set_meta("encounter_room",id)
		var pos := centers[id]
		if stage == 1:
			var entry := (centers[id-1]-pos).normalized() if id else Vector3.BACK
			pos += entry.cross(Vector3.UP)*(j-0.5*(remaining-1))*3.7 - entry*rng.randf_range(-1,3)
		else:
			var normal := Vector3.UP.rotated(Vector3.RIGHT,-.41 if id == 0 else (-.38 if boss else -.18))
			normal = normal.rotated(Vector3.BACK,(j-.5*(remaining-1))*.24)
			pos += normal * planets[id].radius
		foe.global_position = pos
		foe.spawn(player,player.planet,boss,j)
		foe.defeated.connect(_kill)

func _kill() -> void:
	GameManager.enemy_killed()
	remaining -= 1
	run.bones += 1
	if remaining > 0:
		return
	GameManager.room_cleared()
	cleared[index] = true
	player.heal(5 if stage == 1 else 7)
	if index == centers.size()-1:
		changing = true
		call_deferred("_transition")
	elif stage == 1:
		gates[index].queue_free()
		run.pickup_message.emit("Clear! Follow the numbered arch.")
	else:
		for gate in planets[index].gates:
			gate.set_combat_lock(planets[index],false)
		run.pickup_message.emit("Clear! Take the pink ring.")

func _physics_process(_delta: float) -> void:
	if changing or stage != 1 or index < 0 or remaining > 0:
		return
	if index+1 < centers.size() and player.global_position.distance_to(centers[index+1]) < 8.1:
		_enter(index+1)

func _transition() -> void:
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	player.weapon_manager.hide()
	player.get_node("CrosshairUI").hide()
	player.get_node("PlayerHUD").hide()
	for shot in get_tree().get_nodes_in_group("projectiles"):
		shot.queue_free()
	var lens: Camera3D = player.camera
	var fov := lens.fov
	var body_height := player.position.y
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC)
	if stage == 1:
		message = "SHRINKING   /   INTO THE SOUP"
		tween.tween_property(player,"scale",Vector3.ONE*.055,1.25)
		tween.tween_property(player,"position:y",.06,1.25)
		tween.tween_property(lens,"fov",122.,1.25)
	else:
		message = "SINGULARITY   /   HOLD ON"
		var p: Node3D = player.planet
		var center := p.global_position
		var up := center.direction_to(player.global_position)
		var view := Camera3D.new()
		world.add_child(view)
		view.global_position = center + up * p.radius * 3.1
		view.look_at(center,player.sphere_facing)
		view.make_current()
		var disk := _mesh(world,QuadMesh.new(),center,"ffffff")
		disk.global_basis = view.global_basis
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://resources/shaders/event_horizon.gdshader")
		disk.material_override = mat
		tween.tween_property(p,"scale",Vector3.ONE*.002,1.8).set_ease(Tween.EASE_IN)
		tween.tween_property(disk,"scale",Vector3.ONE*21.,1.8)
		tween.chain().tween_property(view,"global_position",center+up,.72).set_ease(Tween.EASE_IN)
	var titles := CanvasLayer.new()
	world.add_child(titles)
	titles.layer = 5
	var caption := KennelUI.label(message,32,KennelUI.CREAM)
	caption.add_theme_color_override("font_outline_color",Color("170f2e"))
	caption.add_theme_constant_override("outline_size",8)
	titles.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	caption.position.y -= 100
	await tween.finished
	lens.make_current()
	if stage == 1:
		player.scale = Vector3.ONE
		player.position.y = body_height
	lens.fov = fov
	player.planet = null
	player.reset_motion(Vector3.UP,Vector3.FORWARD)
	player.set_process_unhandled_input(true)
	player.weapon_manager.show()
	player.get_node("CrosshairUI").show()
	player.get_node("PlayerHUD").show()
	world.queue_free()
	await get_tree().process_frame
	message = ""
	if stage == 1:
		stage = 2
		for pup in player.weapon_manager.guns:
			if pup:
				pup.refill_magazine()
		_start_stage()
	else:
		environment.background_color = old_sky
		var slicer := run.get_parent().get_node("Slicer4D")
		slicer.target_w = 0.
		slicer.slice_w = 0.
		run.opening = null
		run._generate_floor()
		queue_free()

func status() -> String:
	if changing:
		return message
	return "FLOOR %d / 5   ·   %s   %02d / %02d\n%d left   ·   SEED %d   ·   SCORE %d" % [stage,"BURROW" if stage == 1 else "SPHERE SOUP",index+1,centers.size(),remaining,GameManager.run_seed,GameManager.current_score]

func hint() -> String:
	if changing:
		return message
	var guide := "Clear the bugs and follow the numbered arches." if stage == 1 else "Clear the shells. Pink goes forward, blue goes back."
	if stage == 2 and remaining == 0 and index+1 < planets.size():
		var goal: Vector3 = planets[index].gates.back().global_position
		var bearing := player.to_local(goal)
		var angle := rad_to_deg(atan2(bearing.x,-bearing.z))
		guide = "Pink ring   •   Straight ahead" if absf(angle) < 10 else "Pink ring   •   Turn %s %d°" % ["right" if angle > 0 else "left",absi(roundi(angle))]
	if index == centers.size()-1 and stage == 2:
		guide = "Watch the claws. Sidestep when the king crouches!"
		var king := get_tree().get_first_node_in_group("bosses")
		if king and king.boss_phase == 2:
			guide = "Sidestep the charge. Jump the shockwave!"
	return guide + "\nWASD   MOVE     •     SPACE   JUMP   •   CTRL   SLIDE   •   R   RELOAD"
