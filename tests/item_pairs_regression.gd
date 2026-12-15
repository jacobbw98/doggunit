extends SceneTree

# Exercise actual pickup code and derived stats for every catalog pair.
# Runtime actions (clears, hits, active use, ricochets, banking) have separate suites.
var run
var player
var gun
var failures := 0
var cases := 0
var ids: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(str(ids)+" "+what)

func n(id: String) -> int:
	return ids.count(id)

func verify() -> void:
	run.run_modifiers.clear()
	run.active_item = {}
	run._apply_player_modifiers()
	gun.current_ammo = 10
	var active := ""
	for id in ids:
		var item := PetItems.find_item(id)
		check(run.acquire_item(item),"acquisition")
		if PetItems.is_active(item):
			active = id
		else:
			check(run.get_item_count(id,gun.get_instance_id()) > 0,"passive retained")
	check(run.active_item.get("id","")==active,"active slot")
	var dog := pow(2.,n("aminita")+n("cubensis"))
	var body := dog if n("aminita") else 1.
	var tofu := n("tofu")
	var health := 100+25*n("cone")+50*tofu+5*tofu*(tofu-1)
	check(player.max_health == roundi(health*(1.+.1*n("flesh"))*body),"health")
	check(player.size_multiplier==body,"size")
	check(is_equal_approx(player.walk_speed,run._base_player_stats.walk*pow(1.12,n("zoomies"))*body),"speed")
	check(is_equal_approx(player.jump_velocity,run._base_player_stats.jump*pow(1.15,n("spring"))*body),"jump")
	var damage: float = gun.stats.get_scaled_damage()*dog*pow(1.5,n("biscuit"))
	check(is_equal_approx(run.get_current_damage(),damage),"damage")
	check(is_equal_approx(run.get_bone_damage(),damage*.4*n("magnet")),"spikes")
	check(is_equal_approx(gun.get_shot_interval(),gun.stats.fire_rate*pow(.82,n("squeaker"))/dog),"interval")
	check(is_equal_approx(gun.get_reload_seconds(),gun.stats.get_reload_seconds()/dog),"reload")
	check(gun.get_magazine_size()==(gun.stats.max_ammo+12*n("bowl"))*dog and gun.current_ammo==10+12*n("bowl"),"magazine")
	check(gun.get_display_info().ammo=="%d / %d" % [gun.current_ammo,gun.get_magazine_size()],"magazine display")
	var crit: float = gun.stats.get_scaled_crit_chance()+.1*n("tag")-(.001 if n("tag")==2 else 0.)
	check(is_equal_approx(gun.get_crit_chance(),crit*dog),"critical chance")
	check(gun._bonus("extra_shots")==n("tennis"),"extra shots")
	check(is_equal_approx(gun._bonus("last_bite"),.9*n("last_bite")),"last round")
	check(is_equal_approx(gun._multiplier("projectile_speed"),dog*pow(1.3,n("flagella"))),"shot speed")
	check(run.get_stat_bonus("heal_on_kill")==3*n("kibble"),"kill healing")
	check(run.get_stat_bonus("heal_clear")==12*n("nap_mat"),"clear healing")
	player.is_sliding = true
	check(run.adjust_hit(80)==roundi(80*pow(.75,n("rain_boot"))),"sliding")
	player.is_sliding = false
	for id in ["homing","bounce","lazer"]:
		check(gun._bonus_count(id)==n(id),"projectile "+id)
	for id in ["boneswarm","puppy_bank","punch_card","treat_jar"]:
		check(run.get_item_count(id)==n(id),"copies "+id)
	if n("aminita") and n("cubensis"):
		player.current_health = 120
		player.weapon_manager.switch_to_weapon(1)
		check(player.current_health==60 and player.max_health==200,"switch away from fungus")
		player.weapon_manager.switch_to_weapon(0)
		check(player.current_health==120 and player.max_health==400,"no free health on switch back")
	cases += 1

func _run() -> void:
	root.get_node("GameManager").run_seed = 31
	var level = load("res://scenes/levels/procedural_level.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	run = level.get_node("RunManager")
	while run.loading:
		await process_frame
	player = run.player
	player.set_physics_process(false)
	gun = player.weapon_manager.get_current_gun()
	for item in PetItems.CATALOG:
		ids.assign([item.id])
		verify()
		for second in PetItems.CATALOG:
			ids.assign([item.id,second.id])
			verify()
		await process_frame
	_mixed_volley()
	print("Catalog cases ",cases," failures ",failures)
	level.free()
	quit(1 if failures else 0)

func _mixed_volley() -> void:
	run.run_modifiers.clear()
	run._apply_player_modifiers()
	ids.assign(["biscuit","tennis","last_bite","flagella","bounce","homing","bowl","aminita","cubensis"])
	for id in ids:
		check(run.acquire_item(PetItems.find_item(id)),"combined pickup")
	# Control the crit roll so we can check every pellet's final-round damage.
	gun.stats.crit_chance = 0.
	gun.current_ammo = 1
	gun.fire(player.camera.global_position,Vector3.UP,player.position_4d.w)
	var shots := get_nodes_in_group("projectiles")
	check(shots.size()==8 and gun.is_reloading,"eight shots from the final round and auto-reload")
	for shot in shots:
		check(is_equal_approx(shot.damage,gun.stats.get_scaled_damage()*1.5*4.*1.9),"stacked pellet damage")
		check(is_equal_approx(shot.speed,gun.stats.get_scaled_projectile_speed()*1.3*4.+1.),"boosted homing speed")
		check(shot.bounce_count==3 and shot.homing_strength==7. and shot.power_multiplier==4.,"projectile modifiers")
	gun._process(20.)
	check(gun.current_ammo==168 and not gun.is_reloading,"scaled reload refills expanded magazine")
