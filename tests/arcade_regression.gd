extends SceneTree

var failures := 0
var run
var level
var room
var player
var ui

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func enter(target) -> void:
	player.global_position = target.get_spawn_position()
	run.generator.set_active_room(target.room_id)
	player.set_position_4d(Vector4D.from_vector3(player.global_position,target.position_4d.w))

func stand(game) -> void:
	var pos: Vector3 = game.global_position + game.global_basis.y*1.6 - game.global_basis.z*2.8
	player.set_position_4d(Vector4D.from_vector3(pos,room.position_4d.w))
	player.reset_motion(game.global_basis.y,game.global_basis.z)
	player.camera.look_at(game.get_interaction_position(),game.global_basis.y)

func _run() -> void:
	root.get_node("GameManager").run_seed = 31
	level = load("res://scenes/levels/procedural_level.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	run = level.get_node("RunManager")
	ui = level.get_node("RunUI")
	while run.loading:
		await process_frame
	run.include_opening = true
	player = run.player
	player.set_physics_process(false)
	run.generator.set_process(false)
	var shop
	var boss
	for r in run.generator.rooms:
		match r.room_type:
			LevelGenerator.ROOM_GAMBLING: room = r
			LevelGenerator.ROOM_SHOP: shop = r
			LevelGenerator.ROOM_BOSS: boss = r
	for floor_number in range(1,6):
		check(RoomEconomy.shop_price(15,floor_number) == [15,30,60,120,240][floor_number-1],"Floor pricing")
	run.acquire_item(PetItems.find_item("punch_card"))
	run.add_bones(500)
	enter(shop)
	for child in shop.get_children():
		if child is ItemPedestal:
			check(child.price == child.item.shop_price*4,"Campaign prices use displayed floor")
			player.global_position = child.global_position + child.global_basis.y*2
			var paid: int = child.price
			check(child.interact(run) and run.bones == 500-paid and run.loyalty_stamps == 1,"Stamp after successful purchase")
			break
	run.acquire_item(PetItems.find_item("treat_jar"))
	enter(room)
	var timing
	var bank
	var slot = room.get_node("BoneSlotMachine")
	for actor in get_nodes_in_group("casino_cabinets"):
		if actor.has_method("bank"):
			if actor.timing: timing = actor
			else: bank = actor
	check(room.get_node("Velvet").model.get_child(0).scene_file_path.ends_with("velvet.glb"),"Real bouncer mesh")
	check(get_nodes_in_group("casino_cabinets").size()==5,"Five cabinets in the arcade")
	for id in ["BigSpin","ClawGame"]:
		var game = room.get_node(id)
		stand(game)
		check(ui._find_interactable(true)==game,"Can target "+id)
		var awards := 0
		for roll in 100:
			run.add_bones(game.stake)
			var initial: int = run.bones
			var before := get_nodes_in_group("item_pedestals")
			check(game.interact(run),id+" paid start")
			game.pending_roll = roll
			if game.claw:
				game._process(.58)
				check(game.interact(run),"Free second press drops the claw")
			check(not game.interact(run) and run.bones == initial-game.stake,"Single charge")
			game._process(2.5)
			game._process(3.)
			var stock := get_nodes_in_group("item_pedestals")
			var added := stock.size()-before.size()
			awards += added
			check(added == (1 if roll==0 else 0),id+" roll "+str(roll))
			if added:
				var prize = stock.filter(func(p): return p not in before)[0]
				check(prize.room == room and prize.price == 0 and prize.choice_token.is_empty(),"One free independent prize")
				prize.retire()
			elif game.claw or roll <= 30:
				check(run.bones==initial+game.stake+2,"Double Dip adds two to payout")
			else:
				check(run.bones==initial-game.stake,"No payout on a miss")
		check(awards==1,id+" gives exactly one item per 100 distinct rolls")
	stand(timing)
	var balance: int = run.bones
	check(ui._find_interactable(true) == timing and timing.interact(run) and run.wagered,"Timing game reachable and wager marked")
	timing._process(timing.target/1.18)
	check(timing.interact(run) and run.bones == balance+12 and not timing.playing,"Timing payout with jar")
	timing.interact(run)
	timing._process(3.1)
	check(not timing.playing and run.bones == balance+7,"Timeout loses stake")
	stand(bank)
	for attempt in 20:
		bank.interact(run)
		if bank.playing: break
	balance = run.bones
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	ui._input(key)
	check(not bank.playing and run.bones == balance+12 and not bank.bank(run),"E banks double plus jar exactly once")
	stand(slot)
	balance = run.bones
	slot.interact(run)
	slot.pending_roll = 0
	slot.resolve_spin()
	check(slot.broken and run.bones == balance+99,"Jackpot pays and breaks")
	await create_timer(.5).timeout
	check(run.current_room_id != room.room_id and run.generator.current_lit_room_id == run.current_room_id,"Fox removes jackpot winner")
	enter(room)
	stand(timing)
	var bomb = load("res://scripts/items/run_bomb.gd").spawn(run)
	bomb.global_position = timing.global_position
	bomb.detonate()
	await create_timer(.5).timeout
	check(timing.broken and not timing.interact(run) and run.current_room_id != room.room_id,"Bomb damage ejects player")
	enter(room)
	stand(bank)
	await physics_frame
	await physics_frame
	for i in 2:
		var origin: Vector3 = player.camera.global_position
		var aim: Vector3 = origin.direction_to(bank.get_interaction_position())
		var shot := Projectile.create_from_stats(player.weapon_manager.guns[0].stats,origin,aim,player,player.position_4d.w,false)
		level.add_child(shot)
		shot.launch(aim)
		await create_timer(.2).timeout
	await create_timer(.5).timeout
	check(bank.broken and run.current_room_id != room.room_id,"Direct shots also trigger Velvet")
	run.acquire_item(PetItems.find_item("rain_boot"))
	run.acquire_item(PetItems.find_item("puppy_bank"))
	player.is_sliding = true
	run.room_states[run.current_room_id] = {"combat_started":true,"cleared":false,"remaining":1}
	balance = run.bones
	check(run.adjust_hit(20)==15 and run.adjust_hit(20)==15 and run.bones==balance+4,"Slide guard and first-hit deposit")
	run.acquire_item(PetItems.find_item("nap_mat"))
	run.acquire_item(PetItems.find_item("last_bite"))
	check(is_equal_approx(player.weapon_manager.get_current_gun()._bonus("last_bite"),.9),"Last bite binds to selected dog")
	var pup = player.weapon_manager.get_current_gun()
	var damage := []
	for rounds in [1,0]:
		pup.current_ammo = rounds
		pup._spawn_projectile(player.camera.global_position, Vector3.UP, false, player.position_4d.w)
		var shot = get_nodes_in_group("projectiles").back()
		damage.append(shot.damage)
		shot.queue_free()
	check(is_equal_approx(damage[1],damage[0]*1.9),"Only the last round gets the crunch bonus")
	player.current_health = 50
	run.room_states[shop.room_id] = {"combat_started":true,"cleared":false}
	run._clear_room(shop.room_id)
	check(player.current_health==70,"Clean room pays mat healing plus base")
	run.wagered = false
	run.room_states[boss.room_id] = {"cleared":true}
	enter(boss)
	run.floor_won = true
	run.request_floor_exit()
	check(paused and ui.modal=="wager","Skipped game shows coin warning")
	ui._resume()
	run.mark_wager()
	run.request_floor_exit()
	check(ui.modal=="floor","Paid players leave safely")
	# Reopen the same exit under both deterministic coin outcomes.
	for outcome in [1,0]:
		ui._resume()
		run._floor_completion_announced = false
		run.wagered = false
		run.request_floor_exit()
		var probe := RandomNumberGenerator.new()
		probe.state = run._rng.state
		while probe.randi_range(0,1) != outcome:
			run._rng.state = probe.state
		ui._risk_exit()
		check(ui.modal == ("floor" if outcome else "end"),"Exit coin resolves once with the promised outcome")
	paused = false
	level.free()
	print("Arcade failures ",failures)
	quit(1 if failures else 0)
