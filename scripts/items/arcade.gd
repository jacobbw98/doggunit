extends "res://scripts/items/cabinet.gd"

# Fetch Fever is a timing game. Biscuit Bank lets you press or bank a pot.
var timing := false
var stake := 5
var playing := false
var elapsed := 0.0
var pot := 0
var target := 0.5
var screen: Label3D
var pointer: MeshInstance3D
var zone: MeshInstance3D
var game_name: String
const WINDOW := .092

func _ready() -> void:
	super._ready()
	game_name = "FETCH FEVER" if timing else "BISCUIT BANK"
	_model = RoomEconomy.make_model("fetch_fever" if timing else "biscuit_bank",4.04,true)
	add_child(_model)
	_label = RoomEconomy.make_label(game_name,Color("ffdc74"))
	_label.position.y = 4.55
	_label.pixel_size = .008
	add_child(_label)
	screen = RoomEconomy.make_label("",Color("fff1cd"))
	screen.position = Vector3(0,2.7,-.75)
	screen.font_size = 40
	screen.pixel_size = .005
	add_child(screen)
	if timing:
		pointer = _bar(.075,.43,"ffdc64")
		zone = _bar(WINDOW*3.6,.31,"21ebac")
	_reset()

func _bar(width: float, height: float, tint: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width,height,.04)
	node.mesh = mesh
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(tint)
	node.material_override = paint
	add_child(node)
	node.position = Vector3(0,2.33,-.85 if width < .1 else -.78)
	return node

func _reset(result := "") -> void:
	playing = false
	pot = 0
	if timing:
		pointer.hide()
		zone.hide()
	screen.text = result + "\n%d BONES\n" % stake + ("STOP IN GREEN" if timing else "2 IN 3 • DOUBLE")

func get_interaction_position() -> Vector3:
	return screen.global_position

func get_interaction_text(actor: Node) -> String:
	if broken or not RoomEconomy.can_interact(actor,room,self):
		return ""
	if playing:
		return "Stop in green for %d bones" % (stake*3+bonus()) if timing else "Risk %d for double (2 in 3)   •   E bank %d" % [pot,pot+bonus()]
	return game_name + "   •   %d bones" % stake + ("   •   Need more bones" if actor.bones < stake else "")

func _process(delta: float) -> void:
	super._process(delta)
	if not playing or broken:
		return
	if not RoomEconomy.room_active(run,room):
		_reset("FORFEIT")
		return
	if timing:
		elapsed += delta
		pointer.position.x = (cursor()-.5)*1.8
		if elapsed >= 3.0:
			_reset("TIME UP")

func cursor() -> float:
	return pingpong(elapsed*1.18,1.0)

func interact(actor: Node) -> bool:
	if actor != run or get_interaction_text(actor).is_empty():
		return false
	if not playing:
		if not bet(stake):
			return false
		playing = true
		if timing:
			elapsed = 0
			target = RoomEconomy._rng(run).randf_range(.26,.8)
			zone.position.x = (target-.5)*1.8
			pointer.position.x = -.9
			zone.show()
			pointer.show()
			screen.text = "F   STOP\n\n"
			return true
		pot = stake
	if timing:
		if absf(cursor()-target) <= WINDOW:
			_pay(stake*3)
		else:
			_reset("MISS")
	elif RoomEconomy._rng(run).randi_range(1,3) == 1:
		_reset("BUST")
	else:
		pot *= 2
		if pot >= stake * 16:
			_pay(pot)
		else:
			screen.text = "%d BONES\nF   DOUBLE\nE   BANK" % pot
	return true

func bank(actor: Node) -> bool:
	if timing or not playing or broken or actor != run or not RoomEconomy.can_interact(actor,room,self):
		return false
	_pay(pot)
	return true

func _pay(amount: int) -> void:
	var payout := amount + bonus()
	run.add_bones(payout)
	_reset("+%d BONES" % payout)

func wreck() -> void:
	playing = false
	pot = 0
	screen.hide()
	if timing:
		zone.hide()
		pointer.hide()
	super.wreck()
