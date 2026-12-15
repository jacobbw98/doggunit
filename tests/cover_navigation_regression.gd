extends SceneTree
class Dummy:
	extends CharacterBody3D
	var position_4d := Vector4D.zero()
	var hits := 0
	func take_damage(_amount: int, _type := 0) -> void:
		hits += 1


func _initialize() -> void:
	call_deferred("begin")

func begin() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	current_scene = stage
	var props := RoomDecorator.new()
	props.set_seed(1)
	var cases := []
	# Eight isolated lanes exercise flat, convex and concave movement.
	for i in 8:
		var center := Vector3(i*70,0,0)
		var player := Dummy.new()
		stage.add_child(player)
		if i < 3:
			var planet = null
			var foe = load("res://scripts/campaign/critter.gd").new()
			stage.add_child(foe)
			if i == 0:
				foe.position = center+Vector3.BACK*6
				player.position = center+Vector3(0,1,-5)
				props.coast(stage,"crate",center,center+Vector3.UP,2.45)
				stage.get_child(-1).basis = Basis.IDENTITY.scaled(stage.get_child(-1).scale)
			else:
				planet = load("res://scripts/campaign/planet.gd").new()
				stage.add_child(planet)
				planet.position = center
				planet.radius = 19.
				foe.position = center+Vector3.UP.rotated(Vector3.RIGHT,.47)*19.
				player.position = center+Vector3.UP.rotated(Vector3.RIGHT,-.3)*20.
				props.coast(planet,"coral",center+Vector3.UP*18.85,center+Vector3.UP*20,3.35)
			foe.spawn(player,planet,i==2,0)
			cases.append([foe,player,false])
		else:
			var room := RoomSphere4D.new()
			room.room_id = i
			room.position_4d = Vector4(center.x,0,0,0)
			stage.add_child(room)
			props.coast(room,"cabana",center+Vector3.DOWN*20,center,4.9)
			var foe := Enemy4D.new()
			foe.configure_archetype(i-3)
			foe.set_meta("encounter_room",i)
			foe.position = Vector3.DOWN.rotated(Vector3.RIGHT,-.39)*18.8
			player.position = center+Vector3.DOWN.rotated(Vector3.RIGHT,.39)*18.
			room.add_child(foe)
			foe.target = player
			foe.fire_cooldown = 60. # Keep the cabana intact for the full test.
			cases.append([foe,player,false])
	for t in 720:
		await physics_frame
		for i in cases.size():
			var foe = cases[i][0]
			var player = cases[i][1]
			var d = foe.global_position.distance_to(player.global_position)
			if i < 3:
				cases[i][2] = player.hits > 0
			elif foe._has_clear_shot() and d <= foe.attack_range:
				cases[i][2] = true
		if t > 30 and cases.all(func(c): return c[2]):
			break
	var failed := 0
	for pair in cases:
		if not pair[2]:
			push_error("Could not get around cover: "+pair[0].display_name)
			failed += 1
	if get_nodes_in_group("cover").size() != 8:
		push_error("The obstacles must remain intact")
		failed += 1
	print("Stalled enemies: ",failed)
	stage.free()
	quit(failed)
