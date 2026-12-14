extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)

func clear_foes() -> void:
	for foe in get_nodes_in_group("enemies"):
		foe.take_damage(2000)

func shoot(scene: Node, player: Node, origin: Vector3, target: Vector3) -> Projectile:
	var stats: GunStats = player.weapon_manager.guns[1].stats
	var shot := Projectile.create_from_stats(stats,origin,origin.direction_to(target),player,player.position_4d.w,false)
	scene.add_child(shot)
	shot.launch(shot.direction)
	return shot

func _run() -> void:
	var layouts := []
	for seed_value in [31,173,31]:
		root.get_node("GameManager").run_seed = seed_value
		var scene = load("res://scenes/levels/campaign.tscn").instantiate()
		root.add_child(scene)
		current_scene = scene
		var run = scene.get_node("RunManager")
		await process_frame
		await physics_frame
		var op = run.opening
		check(op != null and run.display_floor() == 1,"Campaign must start on the flat floor")
		layouts.append(op.centers.duplicate())
		if layouts.size() < 3:
			scene.free()
			continue
		check(layouts[0] == layouts[2] and layouts[0] != layouts[1],"Repeatable and varied layouts")
		var p = run.player
		p.set_meta("god_mode",true)
		var pup = p.weapon_manager.get_current_gun()
		for i in 12:
			await physics_frame
		Input.action_press("move_forward")
		for i in 6:
			await physics_frame
		check(-p.velocity.z >= 7.9,"Reach walking speed within 100 ms")
		Input.action_release("move_forward")
		for i in 5:
			await physics_frame
		check(absf(p.velocity.z) < .1,"Brake within 83 ms")
		Input.action_press("jump")
		await physics_frame
		Input.action_release("jump")
		var high: float = p.global_position.y
		for i in 38:
			await physics_frame
			high = maxf(high,p.global_position.y)
		check(high > 2. and p.is_on_floor(),"Jump must clear a metre and land within 650 ms")
		var bug = get_first_node_in_group("enemies")
		bug.freeze(1)
		shoot(scene,p,p.camera.global_position,bug.global_position + Vector3.UP)
		for tick in 20:
			await physics_frame
		check(bug.current_health < bug.max_health,"A real starter shot damages a beetle")
		for id in op.centers.size():
			check(op.index == id and op.remaining > 0,"Active dungeon fight %d" % id)
			clear_foes()
			await physics_frame
			if op.changing:
				break
			p.global_position = op.centers[id]
			p.global_position.y = 1
			p.reset_motion(Vector3.UP,op.centers[id].direction_to(op.centers[id+1]))
			Input.action_press("move_forward")
			for i in 150:
				await physics_frame
				if op.index != id:
					break
			Input.action_release("move_forward")
			if op.index == id:
				push_error("Exit blocked at %d" % id)
				quit(1)
				return
		await create_timer(1.5).timeout
		check(op.stage == 2 and p.planet == op.planets[0],"Shrink into the exterior")
		for id in op.planets.size():
			var planet = op.planets[id]
			check(p.planet == planet and p.position_4d.w == planet.position_4d.w,"Exterior W crossing")
			check(planet.gates[0].combat_locked,"Combat seals the ring")
			if id == op.planets.size()-1:
				var king = get_first_node_in_group("bosses")
				check(king != null and king.claws.size() >= 2,"Articulated crab boss")
				king.freeze(1)
				shoot(scene,p,p.camera.global_position,king.global_position + king.global_basis.y * 2.6)
				for tick in 47:
					await physics_frame
				check(king.current_health < king.max_health,"A shot on the boss W slice damages the king")
				king.take_damage(320)
				check(king.boss_phase == 2,"Crab enters second phase")
				king.frozen = 0.0
				king.dash = 0.001
				king.heading = -king.global_basis.z
				for tick in 8:
					await physics_frame
				check(planet.get_children().any(func(node): return node is MeshInstance3D and node.mesh is TorusMesh),"Enraged slam sends a wave across the globe")
				clear_foes()
				break
			clear_foes()
			await physics_frame
			if id == 1:
				# Retreat through blue, then walk back into a cleared world.
				for dest in [0,1]:
					p.sphere_facing = -p.sphere_facing
					Input.action_press("move_forward")
					for tick in 110:
						await physics_frame
						if op.index == dest:
							break
					Input.action_release("move_forward")
					check(op.index == dest and op.remaining == 0, "Cleared rings allow return without respawning the fight")
			var gate = planet.gates.back()
			check(not gate.combat_locked,"Ring reopens")
			var shot := shoot(scene,p,gate.to_global(Vector3(0,0,1)),gate.global_position)
			for tick in 4:
				await physics_frame
			check(is_instance_valid(shot) and shot.position_4d.w == gate.target_w and shot.global_position.distance_to(gate.target_portal.global_position) < 3,"Shots cross W and leave the receiving ring")
			Input.action_press("move_forward")
			for i in 310:
				await physics_frame
				if op.index != id:
					break
			Input.action_release("move_forward")
			if op.index == id:
				push_error("Walk missed ring %d at %s local %s" % [id,p.global_position,gate.to_local(p.global_position)])
				quit(1)
				return
		await create_timer(3.4).timeout
		check(run.opening == null and run.display_floor() == 3 and not run.loading,"Collapse enters the beach")
		check(run.generator.get_start_room().beach and scene.get_node("Soundscape").floor_number == 3,"Beach floor and score")
		check(p.planet == null and p.position_4d.w == 0 and p.weapon_manager.get_current_gun() == pup and run.bones > 0,"Keep inventory and reset gravity and W")
		scene.free()
	print("Campaign failures: ",failures)
	quit(1 if failures else 0)
