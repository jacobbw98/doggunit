extends SceneTree

class DressedDog:
	extends Gun
	var springs := 0
	func _bonus_count(id: String) -> int:
		if id == "spring":
			return springs
		return 1 if id in ["tennis", "tag"] else 0

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 151
	for breed in DogBreeds.CATALOG:
		_test_dog(DogBreeds.create_stats(rng, breed.id))
	for starter in ["Mappo", "Freezing Pup", "Implosive Pup"]:
		var stats := GunStats.new()
		stats.gun_name = starter
		stats.mascot_visual = starter == "Mappo"
		if not stats.mascot_visual:
			stats.gun_type = GunTypes.Type.IMPLOSIVE if starter == "Implosive Pup" else GunTypes.Type.FREEZING
		_test_dog(stats)
	print("DOG VISUALS: %d failures across 23 dogs, face attachments, spring collars, recoil and reload" % failures)
	quit(1 if failures else 0)

func _test_dog(stats: GunStats) -> void:
	var gun := DressedDog.new()
	gun.stats = stats
	root.add_child(gun)
	gun.set_process(false)
	var mouth := gun.get_breed_anchor("MouthAnchor")
	var collar := gun.get_breed_anchor("CollarAnchor")
	var id := stats.gun_name
	if stats.mascot_visual:
		var mascot := gun.mascot_model
		var jaw := mascot.find_child("Mappo_JawPivot", true, false) as Node3D
		var body := mascot.find_child("Mappo_Sentinel", true, false) as MeshInstance3D
		var head := mascot.find_child("Mappo_HeadMesh", true, false) as MeshInstance3D
		check(jaw != null and body != null and head != null, "Mappo has a separate head, jaw and body")
		if not jaw or not body or not head:
			gun.free()
			return
		var pin := mascot.find_child("PinAnchor", true, false) as Node3D
		check(pin != null and pin.get_child_count() > 0, "Sentinel wears the rear paw emblem")
		var pin_pose := pin.global_transform if pin else Transform3D.IDENTITY
		var body_pose := body.global_transform
		var jaw_offset := jaw.global_position - head.global_position
		gun.springs = 3
		gun.refresh_item_visuals()
		check(pin != null and pin.global_transform.is_equal_approx(pin_pose), "Spring collars keep the emblem on the body")
		check(body.global_transform.is_equal_approx(body_pose), "Mappo's tail and feet stay put")
		check((jaw.global_position - head.global_position).is_equal_approx(jaw_offset), "The jaw rises with the face")
		check(body.get_active_material(0) is StandardMaterial3D, "Spring collars keep the matte coat")
	gun.springs = 3
	gun.refresh_item_visuals()
	var raised := gun.get_breed_anchor("MouthAnchor")
	check(raised.y - mouth.y > 0.17 and raised.y - mouth.y <= 0.181, "Three collars lift the muzzle: " + id)
	check(gun.get_breed_anchor("CollarAnchor").is_equal_approx(collar), "The spring base stays fixed: " + id)
	_check_face(gun)
	if gun.breed_model or gun.mascot_model:
		gun._animate_dog_shot()
		gun._recoil.custom_step(0.035)
		check(gun.get_breed_anchor("MouthAnchor").z > raised.z + 0.015, "Visible recoil: " + id)
		_check_face(gun)
		gun.refresh_item_visuals()
		_check_face(gun)
	gun.current_ammo = 1
	gun.reload()
	gun._process(gun.reload_duration * 0.84)
	check(gun._reload_treat.visible and gun._reload_treat.position.distance_to(gun.get_breed_anchor("MouthAnchor")) < 0.01, "Treat reaches the animated mouth: " + id)
	gun._process(gun.reload_remaining)
	_check_face(gun)
	gun.springs = 0
	gun.refresh_item_visuals()
	check(gun.get_breed_anchor("MouthAnchor").is_equal_approx(mouth), "Neutral mouth restored: " + id)
	gun.free()

func _check_face(gun: Gun) -> void:
	var ball := gun.get_node("ItemAttachments/MouthBall_0") as Node3D
	var frames := gun.get_node("ItemAttachments/Glasses_0") as Node3D
	var ball_bounds := RoomEconomy.model_bounds(ball, gun._relative_to_gun(ball))
	var glasses_bounds := RoomEconomy.model_bounds(frames, gun._relative_to_gun(frames))
	var mouth := gun.get_breed_anchor("MouthAnchor")
	var eyes := gun.get_breed_anchor("GlassesAnchor")
	check(ball_bounds.has_point(mouth) and ball_bounds.get_center().z < mouth.z, "Ball rests between the jaws: " + gun.stats.gun_name)
	check(glasses_bounds.has_point(eyes) and is_equal_approx(glasses_bounds.get_center().y, eyes.y), "Frames sit at eye level: " + gun.stats.gun_name)
