extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game := root.get_node("GameManager")
	game.run_seed = 20260929
	var level = load("res://scenes/levels/campaign.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	var run = level.get_node("RunManager")
	while run.loading:
		await process_frame
	await process_frame
	var ui = level.get_node("RunUI")
	var audio = level.get_node("Soundscape")
	var hud = run.player.get_node("PlayerHUD")
	var pack = run.player.weapon_manager
	var first = pack.get_current_gun()
	check(ui.arrival.visible and ui.arrival.text.contains("BURROW"),"Opening title")
	check(not ui.active_slot.visible,"No empty item box")
	run.add_bones(3)
	run.add_bones(5)
	ui._process(.1)
	check(ui.gain.visible and ui.gain.text=="+8","Group simultaneous bone drops")
	first.current_ammo = 1
	first.reload()
	first._process(1.)
	hud._process(.01)
	check(hud.reload_progress > 0. and hud.reload_progress < 1.,"Progress ring during reload")
	pack.switch_to_weapon(1)
	hud._process(.01)
	check(hud.reload_progress < 0. and not first.gun_fired.is_connected(hud._fired),"Inactive pup cannot move reticle")
	pack.switch_to_weapon(0)
	hud._process(.01)
	first._process(15.)
	hud._process(.01)
	check(hud.reload_progress < 0. and first.current_ammo == first.get_magazine_size(),"Ring clears on refill")
	var foe = get_nodes_in_group("enemies")[0]
	var shot := Projectile.create_from_stats(pack.guns[1].stats,foe.global_position,Vector3.FORWARD,run.player,0.,false)
	level.add_child(shot)
	shot._resolve_collision(foe,Vector3.UP)
	check(hud.hit_time>0. and not hud.finishing_hit,"Player hit confirms")
	hud._process(.4)
	check(hud.hit_time==0.,"Marker expires")
	for key in ["bone","ready","item","clear"]:
		check(audio.cues[key].get_length() > .18,"Cue generated "+key)
	var original_music: bool = audio.quiet
	var original_pulse: bool = audio.reduced
	game.pause_game()
	ui._show_pause()
	for setting in ["Music","ScreenPulse"]:
		ui.content.find_child(setting,true,false).pressed.emit()
	check(audio.quiet!=original_music and audio.reduced!=original_pulse,"Pause controls")
	var prefs := ConfigFile.new()
	check(prefs.load(audio.PREFS)==OK and prefs.get_value("screen","reduced")==audio.reduced and prefs.get_value("sound","quiet")==audio.quiet,"Preference storage")
	for setting in ["Music","ScreenPulse"]:
		ui.content.find_child(setting,true,false).pressed.emit()
	ui._resume()
	check(not paused and audio.quiet==original_music and audio.reduced==original_pulse,"Restore preferences and resume")
	level.free()
	print("Presentation failures ",failures)
	quit(1 if failures else 0)
