extends SceneTree

var failures := 0

class BehindCover:
	extends Node3D
	var hits := 0
	func take_damage(_amount: int, _type: int) -> void:
		hits += 1

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)

func _run() -> void:
	var before := AudioServer.get_bus_effect_count(0)
	var scene = load("res://scenes/levels/campaign.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var run = scene.get_node("RunManager")
	var sound = scene.get_node("Soundscape")
	while run.loading:
		await process_frame
	await process_frame
	check(sound.floor_number == 1 and sound.music.stream == sound.SCORE[0],"Burrow soundtrack")
	var bpms := [114,96,104,88,132]
	for i in 5:
		var track: AudioStreamOggVorbis = sound.SCORE[i]
		check(track.loop and track.bpm == bpms[i] and absf(track.get_length()*track.bpm/60.-64.) < .03,"Loop length %d"%i)
	sound.react(.05,.08,.02)
	check(sound.pulse > .9 and sound.gust > .2,"Music response")
	sound.react(1.,0.,0.)
	check(sound.pulse == 0 and sound.gust < .01,"Silence")
	sound.react(.05,0.,.07)
	check(sound.pulse > .3 and sound.gust > .2,"Effects response")
	var foe = get_nodes_in_group("enemies")[0]
	foe.take_damage(1)
	check(foe.hit_frame > 0. and not foe.model.find_child("glintL",true,false).visible,"Squint on impact")
	await create_timer(.32).timeout
	check(foe.model.find_child("glintL",true,false).visible,"Recover after impact")
	scene.free()
	check(AudioServer.get_bus_effect_count(0) == before,"Analyzer removed")
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var decorator := RoomDecorator.new()
	decorator.set_seed(763)
	var dummy := BehindCover.new()
	world.add_child(dummy)
	dummy.position = Vector3(0,1.3,-3)
	dummy.add_to_group("enemies")
	for i in 3:
		var id: String = ["coral","crate","breakwater"][i]
		decorator.coast(world,id,Vector3.ZERO,Vector3.UP,3.)
		var cover = world.get_child(-1)
		check(cover.tier==i,"Tier "+id)
		cover.hide()
		check(cover.collision_layer == 0,"No hidden collision")
		cover.show()
		await physics_frame
		await physics_frame
		var origin := Vector3(0,1.3,5)
		var ray := PhysicsRayQueryParameters3D.create(origin,origin+Vector3.FORWARD*10.,1)
		var space := world.get_world_3d().direct_space_state
		check(space.intersect_ray(ray).get("collider")==cover,"Cover collision "+id)
		for j in [1,3,5][i]:
			check(is_instance_valid(cover) and not cover.is_queued_for_deletion(),"Premature break "+id)
			var shot := Projectile.new()
			shot.damage = 45
			shot.speed = 800.
			shot.position = origin
			shot.position_4d = Vector4D.from_vector3(origin,0.)
			world.add_child(shot)
			shot.launch(Vector3.FORWARD)
			shot._physics_process(.013)
			check(shot.is_queued_for_deletion(),"Shot intercepted "+id)
			await physics_frame
			await physics_frame
		check(dummy.hits == 0,"Splash blocked through breaking hit "+id)
		check(not is_instance_valid(cover) and space.intersect_ray(ray).is_empty(),"Path clear "+id)
	world.free()
	print("Plush failures: ",failures)
	quit(1 if failures else 0)
