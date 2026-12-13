extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func _run() -> void:
	var room := Node3D.new()
	room.position = Vector3(10, -4, -7)
	room.rotation = Vector3(0.3, 0.8, -0.4)
	root.add_child(room)
	current_scene = room
	var rng := RandomNumberGenerator.new()
	rng.seed = 9137
	for index in DolphinCatalog.CATALOG.size():
		var enemy := Enemy4D.new()
		enemy.configure_dolphin(DolphinCatalog.CATALOG[index].id, 1.0, rng)
		enemy.gun_stats = DogBreeds.create_stats(rng, DogBreeds.CATALOG[index % DogBreeds.CATALOG.size()].id)
		enemy.enable_4d_mode = false
		room.add_child(enemy)
		enemy.set_physics_process(false)
		enemy.set_process(false)
		await _check_enemy(enemy)
		enemy.free()
	print("ENEMY VISUALS: %d failures across %d dolphins" % [failures, DolphinCatalog.CATALOG.size()])
	quit(0 if failures == 0 else 1)

func _check_enemy(enemy: Enemy4D) -> void:
	var id := enemy.dolphin_id
	var mount := enemy.get_node("GunMesh") as Node3D
	var dog := mount.get_node("CarriedDog") as Node3D
	var saddle := mount.get_node("Saddle") as Node3D
	var dog_box := RoomEconomy.model_bounds(dog, dog.transform)
	var seat := RoomEconomy.model_bounds(saddle, saddle.transform)
	check(absf(dog_box.position.y - seat.end.y) < 0.001, id + " paws rest on the saddle")
	check(seat.has_point(Vector3(0, seat.get_center().y, 0)), id + " saddle supports the dog's center")
	var tag := mount.get_node("DogTypeTag") as MeshInstance3D
	var collar_matches := false
	for part in dog.find_children("*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(surface).resource_name == "TypeCollar":
				collar_matches = part.get_active_material(surface).albedo_color == tag.material_override.albedo_color
	check(collar_matches, id + " carried collar and elemental tag match")

	var model := enemy._dolphin_model
	var mount_relative := model.to_local(mount.global_position)
	enemy._process(0.2)
	check(model.to_local(mount.global_position).distance_to(mount_relative) < 0.0001, id + " saddle follows swimming motion")
	var mouth := dog.find_child("MouthAnchor", true, false) as Node3D
	var head := model.find_child("DolphinForehead*", true, false) as MeshInstance3D
	var full_mouth := enemy.to_local(mouth.global_position)
	var capsule := enemy.get_node("CollisionShape3D") as CollisionShape3D
	var full_center := capsule.position
	for w in [0.0, 1.6, 0.0]:
		enemy._update_slice_visibility(w)
		await physics_frame
		var factor := 0.6 if w == 1.6 else 1.0
		check(enemy.to_local(mouth.global_position).distance_to(full_mouth * factor) < 0.0001, id + " carried dog scales around the feet")
		check(enemy._muzzle_position().distance_to(mouth.global_position) < 0.0001, id + " flash and projectile originate at the mouth")
		check(capsule.position.is_equal_approx(full_center * factor), id + " collision follows slice scale")
		var side := enemy.global_basis.x * 4.0
		var query := PhysicsRayQueryParameters3D.create(head.global_position - side, head.global_position + side, 4)
		var hit := enemy.get_world_3d().direct_space_state.intersect_ray(query)
		check(hit.get("collider") == enemy, id + " a side-on hit through the visible forehead registers")
