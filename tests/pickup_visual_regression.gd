extends SceneTree

class TestRoom extends Node3D:
	var room_id := 1
	var radius := 20.0

class TestRun extends Node:
	var player: Node3D
	func get_bone_damage() -> float:
		return 1.0

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	var room := TestRoom.new()
	room.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(room)
	var run := TestRun.new()
	run.player = room
	root.add_child(run)
	var pending_models := [
		# Opal's 10 (model requests recorded in ITEM_CATALOG.md)
		"hubcap_haste", "slushie_shakes", "car_fresh_tree", "jerrycan", "air_matress",
		"fuzzy_dice", "wiper_fluid", "spare_tire", "spark_plug", "backfire_pipe",
		# Koa's 10
		"soggy_pretzel", "overstuffed_backpack", "turbo_leash", "marathon_whistle", "big_bark_megaphone",
		"pocket_slingshot", "espresso_bone", "sticky_kibble", "heavy_harness", "sleepy_eyedropper",
		# Glimmer's 20
		"short_ribbon", "short_step", "short_bow", "short_glance", "short_bark",
		"short_tail", "short_biscuit", "short_howl", "short_shadow", "short_key",
		"long_ribbon", "long_step", "long_bow", "long_glance", "long_bark",
		"long_tail", "long_biscuit", "long_howl", "long_shadow", "long_key",
	]
	for item in PetItems.CATALOG + PetItems.CONSUMABLES:
		if item.id in pending_models:
			continue
		var model := RoomEconomy.make_model(item.id, ItemPedestal.ITEM_SIZE)
		check(model.get_child(0).scene_file_path.ends_with(item.id + ".glb"), "Real pickup mesh for " + item.id)
		var bounds := RoomEconomy.model_bounds(model, model.transform)
		check(is_zero_approx(bounds.position.y) and is_equal_approx(bounds.size[bounds.size.max_axis_index()], ItemPedestal.ITEM_SIZE), "Pedestal scale and clearance for " + item.id)
		for mesh in model.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count():
				check(mesh.get_active_material(surface) != null, "Missing material on " + item.id)
		model.free()
	for variant in range(4):
		_check_bone(room, run, variant)
	_check_reels(room, run)
	await _check_dropped_dog(room, run)
	room.free()
	run.free()
	print("PICKUP VISUALS: %d failures across item models, bone pivots, cactus spikes and slot reels" % failures)
	quit(0 if failures == 0 else 1)

func _check_bone(room: TestRoom, run: TestRun, variant: int) -> void:
	var bone := BonePickup.new()
	bone.configure(run, room, 1, variant)
	room.add_child(bone)
	bone.position = Vector3.DOWN * room.radius
	bone.constrain_to_room()
	var shaft := bone.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	bone._visual.rotation.z = PI / 2.0
	var bounds := RoomEconomy.model_bounds(bone)
	check(bounds.get_center().is_zero_approx(), "Bone %d spins about its centre" % variant)
	bone._tick_swarm(0.0)
	check(is_instance_valid(bone._spikes), "Bone %d shows spikes before first swarm contact" % variant)
	bone._tick_spikes()
	check(bone._spikes.get_child_count() == 8, "One set of eight spikes")
	for spike in bone._spikes.get_children():
		var offset: Vector3 = spike.global_basis.y * spike.mesh.height * 0.5
		check(_intersects(shaft, spike.global_position - offset, spike.global_position + offset), "Bone %d spike emerges from mesh" % variant)
	# Every vertex must remain inside the wall inset throughout a full spin.
	var radius := 0.0
	for part in bone.find_children("*", "MeshInstance3D", true, false):
		for vertex in part.mesh.get_faces():
			radius = maxf(radius, bone.global_position.distance_to(part.to_global(vertex)))
	check(bone.position.length() + radius < room.radius, "Bone %d clears the wall at every rotation" % variant)
	bone.free()

func _check_reels(room: TestRoom, run: TestRun) -> void:
	var machine := SlotMachine.new()
	machine.configure(run, room)
	room.add_child(machine)
	machine.rotation = Vector3(0.6, 0.4, 0.2)
	var cabinet := machine._model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	machine._set_reels("★")
	for reel in machine._reels:
		# The coloured icons project in front of the ivory cylinder by a few cm.
		var start := reel.global_position
		check(_intersects(cabinet, start, start - reel.global_basis.z * 0.025), "Reel symbol sits flush over a raised icon")
	check(machine.get_interaction_position().is_equal_approx(machine._reels[1].global_position), "Aim at the middle reel")
	machine.free()

func _check_dropped_dog(room: TestRoom, run: TestRun) -> void:
	var gun := Gun.new()
	gun.stats = GunStats.new()
	gun.stats.mascot_visual = true
	room.add_child(gun)
	gun.current_ammo = 1
	gun.reload()
	gun._process(gun.reload_duration * 0.3)
	room.remove_child(gun)
	var stand := DogGunPickup.new()
	stand.configure(run, room, gun)
	room.add_child(stand)
	for i in range(9):
		stand._process(0.1)
		var bounds := RoomEconomy.model_bounds(gun, gun.transform)
		check(gun.scale.is_equal_approx(Vector3.ONE * 3.0), "Dropped dog retains full display size during reload")
		check(bounds.position.y > 0.9 and Vector2(bounds.get_center().x, bounds.get_center().z).is_zero_approx(), "Dog bows above the centre of its stand")
		gun._process(gun.reload_duration * 0.1)
		await process_frame
	check(not gun.is_reloading and gun.rotation.is_zero_approx(), "Reload finishes upright")
	check(stand._label.text.ends_with("%d/%d ammo" % [gun.current_ammo, gun.get_magazine_size()]), "Stand shows refilled magazine")
	stand.free()

func _intersects(mesh: MeshInstance3D, start: Vector3, end: Vector3) -> bool:
	var a := mesh.to_local(start)
	var b := mesh.to_local(end)
	var faces := mesh.mesh.get_faces()
	for i in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(a, b, faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false
