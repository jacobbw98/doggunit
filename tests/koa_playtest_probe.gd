extends SceneTree
# Koa playtest probe: empirical behavior of the merged 88-item catalog.
# Suite member (run by tests/run_checks.sh / run_checks.ps1). Reports
# interval/speed/damage/health/jump before and after acquisitions, including
# pup-switch shedding. Seed 73921; per-breed baselines, not borrowed ones.

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)
		push_error(description)
	print("PROBE ", "OK  " if condition else "FAIL", " ", description)

func _run() -> void:
	var game: Node = root.get_node("GameManager")
	game.run_seed = 73921
	var level: Node = load("res://scenes/levels/procedural_level.tscn").instantiate()
	level.get_node("RunUI").free()
	level.get_node("LevelGenerator").enable_decorations = false
	root.add_child(level)
	current_scene = level
	var run: Node = level.get_node("RunManager")
	for frame in range(180):
		await process_frame
		if not run.loading:
			break
	if run.loading:
		print("PROBE ABORT: run never became ready")
		quit(1)
		return
	run.player.set_physics_process(false)
	run.player.set_meta("god_mode", true)
	run.generator.set_process(false)
	run.set_process(false)
	var inventory: WeaponManager = run.player.weapon_manager
	var selected: Gun = inventory.get_current_gun()
	var other: Gun = inventory.guns[1]

	var base_interval: float = selected.get_shot_interval()
	var base_mag: int = selected.get_magazine_size()
	var base_speed_mult: float = selected._multiplier("speed")
	var base_damage_mult: float = selected._multiplier("damage")
	var base_proj_mult: float = selected._multiplier("projectile_speed")
	var base_health_mult: float = run.get_stat_multiplier("health")
	print("PROBE baseline: interval=%.4f mag=%d speed=%.4f damage=%.4f proj=%.4f health=%.4f" % [base_interval, base_mag, base_speed_mult, base_damage_mult, base_proj_mult, base_health_mult])
	# The unequipped slot gun is a different breed with its own fire rate;
	# give it its own baselines instead of borrowing the selected pup's.
	var other_base_interval: float = other.get_shot_interval()
	var other_base_damage_mult: float = other._multiplier("damage")
	var other_base_speed_mult: float = other._multiplier("speed")
	print("PROBE other baseline: interval=%.4f damage=%.4f speed=%.4f" % [other_base_interval, other_base_damage_mult, other_base_speed_mult])

	# Megaphone: damage x1.4, fire_rate factor 1.15 must SLOW (longer interval).
	run.acquire_item(PetItems.find_item("big_bark_megaphone"))
	check(is_equal_approx(selected.get_shot_interval(), base_interval * 1.15), "megaphone interval x1.15 (slower)")
	check(is_equal_approx(selected._multiplier("damage"), base_damage_mult * 1.4), "megaphone damage x1.4")
	# (other is the second slot gun, not yet equipped, so its queries see
	# no pup stamp; pup isolation is checked with a fresh gun below.)
	check(is_equal_approx(other.get_shot_interval(), other_base_interval), "unequipped slot gun not stamped (own baseline)")

	# Espresso bone: crit up, fire_rate 1.1 slows.
	run.acquire_item(PetItems.find_item("espresso_bone"))
	check(is_equal_approx(selected.get_shot_interval(), base_interval * 1.15 * 1.1), "espresso interval x1.1 on top of megaphone")
	check(is_equal_approx(selected._bonus("crit_chance"), 0.15), "espresso crit +0.15")

	# Opal's spare_tire uses the same >1 convention; it must slow too.
	run.acquire_item(PetItems.find_item("spare_tire"))
	check(is_equal_approx(selected.get_shot_interval(), base_interval * 1.15 * 1.1 * 1.15), "spare_tire interval x1.15 (same convention)")

	# Global pretzel stacks infinitely, upside and downside together.
	run.acquire_item(PetItems.find_item("soggy_pretzel"))
	run.acquire_item(PetItems.find_item("soggy_pretzel"))
	check(is_equal_approx(selected._multiplier("damage"), base_damage_mult * 1.4 * 1.35 * 1.25 * 1.25), "pretzel damage stacks x1.25^2 (with spare_tire)")
	check(is_equal_approx(selected._multiplier("speed"), base_speed_mult * 0.92 * 0.92), "pretzel speed stacks x0.92^2")
	check(is_equal_approx(other._multiplier("damage"), base_damage_mult * 1.25 * 1.25), "global pretzel reaches other pup")

	# Slingshot x3: extra shots up, magazine down, never below 1 round.
	run.acquire_item(PetItems.find_item("pocket_slingshot"))
	run.acquire_item(PetItems.find_item("pocket_slingshot"))
	run.acquire_item(PetItems.find_item("pocket_slingshot"))
	check(selected._bonus("extra_shots") == 3, "slingshot extra_shots == 3")
	check(selected.get_magazine_size() >= 1, "magazine clamped >= 1 after 3 slingshots (got %d)" % selected.get_magazine_size())
	check(selected.current_ammo <= selected.get_magazine_size(), "current_ammo clamped to magazine")

	# Pup switch: a fresh gun of the other type (like a real pickup), then
	# swap back to the original gun object.
	var fresh: Gun = other.duplicate()
	fresh.stats = other.stats.duplicate()
	var detached: Gun = inventory.swap_current_gun(fresh)
	check(detached == selected, "swap_current_gun returns the old gun")
	# Only now is fresh inside the tree, so its queries reach RunManager.
	check(is_equal_approx(fresh.get_shot_interval(), other_base_interval), "switched-in pup has clean interval (own baseline, no stamp)")
	check(is_equal_approx(fresh._multiplier("speed"), other_base_speed_mult * 0.92 * 0.92), "global pretzel persists across switch")
	check(is_equal_approx(fresh._multiplier("damage"), other_base_damage_mult * 1.25 * 1.25), "global pretzel damage persists across switch")
	var back: Gun = inventory.swap_current_gun(selected)
	check(back == fresh, "swap back returns the fresh gun")
	check(is_equal_approx(selected.get_shot_interval(), base_interval * 1.15 * 1.1 * 1.15), "returning pup keeps its own downsides")

	# Backpack: health bonus up, jump down, both stacking.
	run.acquire_item(PetItems.find_item("overstuffed_backpack"))
	run.acquire_item(PetItems.find_item("overstuffed_backpack"))
	check(is_equal_approx(run.get_stat_bonus("health"), 80.0), "backpack health +80 for 2")
	check(is_equal_approx(run.get_stat_multiplier("jump"), 0.88 * 0.88), "backpack jump x0.88^2")

	# Harness: health multiplier, speed down.
	run.acquire_item(PetItems.find_item("heavy_harness"))
	run.acquire_item(PetItems.find_item("heavy_harness"))
	check(is_equal_approx(run.get_stat_multiplier("health"), base_health_mult * 1.15 * 1.15), "harness health x1.15^2")

	# Whistle: faster fire (interval x0.85), slower shots.
	run.acquire_item(PetItems.find_item("marathon_whistle"))
	check(is_equal_approx(selected.get_shot_interval(), base_interval * 1.15 * 1.1 * 1.15 * 0.85), "whistle interval x0.85 (faster)")
	check(is_equal_approx(selected._multiplier("projectile_speed"), base_proj_mult * 0.8), "whistle projectile_speed x0.8")

	# Sleepy eyedropper: shots faster, fire slower, both stacking.
	run.acquire_item(PetItems.find_item("sleepy_eyedropper"))
	run.acquire_item(PetItems.find_item("sleepy_eyedropper"))
	check(is_equal_approx(selected._multiplier("projectile_speed"), base_proj_mult * 0.8 * 1.45 * 1.45), "eyedropper projectile_speed x1.45^2")
	check(is_equal_approx(selected.get_shot_interval(), base_interval * 1.15 * 1.1 * 1.15 * 0.85 * 1.15 * 1.15), "eyedropper interval x1.15^2 (slower)")

	# Turbo leash and sticky kibble.
	run.acquire_item(PetItems.find_item("turbo_leash"))
	check(is_equal_approx(selected._multiplier("speed"), base_speed_mult * 0.92 * 0.92 * 0.85 * 0.85 * 1.18), "turbo_leash speed x1.18 (with harness downs)")
	check(is_equal_approx(selected._multiplier("damage"), base_damage_mult * 1.4 * 1.35 * 1.25 * 1.25 * 0.92), "turbo_leash damage x0.92 (with spare_tire)")
	run.acquire_item(PetItems.find_item("sticky_kibble"))
	check(is_equal_approx(run.get_stat_bonus("heal_on_kill"), 5.0), "sticky_kibble heal_on_kill +5")
	check(is_equal_approx(selected._multiplier("speed"), base_speed_mult * 0.92 * 0.92 * 0.85 * 0.85 * 1.18 * 0.94), "sticky_kibble speed x0.94 (with harness downs)")

	print("PROBE DONE failures=%d" % failures.size())
	# The swap-back leaves the fresh gun detached; free it so the suite
	# runner's ^ERROR: leak gate sees a clean exit.
	if is_instance_valid(back):
		back.free()
	quit(1 if failures.size() > 0 else 0)
