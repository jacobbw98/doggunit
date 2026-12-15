extends "res://scripts/items/cabinet.gd"

# One roll at payment. Claw timing can win bones, never another item roll.
enum Phase { IDLE, SPIN, AIM, DROP }
var claw := false
var stake := 5
var phase := Phase.IDLE
var elapsed := 0.
var pending_roll := -1
var caught := false
var moving := Node3D.new()
var start_angle := 0.
var prize_count := 0
var title: String

func _ready() -> void:
	super._ready()
	name = "ClawGame" if claw else "BigSpin"
	title = "PUPPY CLAW" if claw else "BIG SPIN"
	_model = RoomEconomy.make_model("claw_game" if claw else "big_spin",4.5 if claw else 5.3,true)
	add_child(_model)
	var hitbox := get_child(0) as CollisionShape3D
	(hitbox.shape as BoxShape3D).size = Vector3(3.6,4.5,2) if claw else Vector3(4.24,5.2,1.6)
	hitbox.position.y = hitbox.shape.size.y*.5
	_label = RoomEconomy.make_label(title,Color("ffe18c"))
	_label.position.y = 5.1 if claw else 5.95
	_label.pixel_size = .007
	add_child(_label)
	add_child(moving)
	if claw:
		moving.position = Vector3(0,3.38,-.34)
		_part(Vector3(.08,1.4,.08),Vector3(0,.7,0),0.,"293050")
		_part(Vector3(.53,.25,.38),Vector3.ZERO,0.,"ffbf44")
		for sign_x in [-1,1]:
			_part(Vector3(.1,.48,.12),Vector3(.28*sign_x,-.24,0),.33*sign_x,"fff0cb")
			_part(Vector3(.11,.28,.12),Vector3(.28*sign_x,-.52,0),-.65*sign_x,"fff0cb")
	else:
		moving.position = Vector3(0,2.76,-.1)
		moving.add_child(preload("res://assets/items/prize_disc.glb").instantiate())
	_reset()

func _part(size: Vector3, pos: Vector3, turn: float, color: String) -> void:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(color)
	box.material = paint
	part.mesh = box
	part.position = pos
	part.rotation.z = turn
	moving.add_child(part)

func get_interaction_position() -> Vector3:
	return to_global(Vector3(0,2.65,-.55))

func get_interaction_text(actor: Node) -> String:
	if broken or not RoomEconomy.can_interact(actor,room,self):
		return ""
	match phase:
		Phase.SPIN: return "Spinning…"
		Phase.AIM: return "Drop over the green pup for bones"
		Phase.DROP: return "Grabbing…"
	return "%s   •   %d bones   •   1%% item" % [title,stake] + ("   •   Need more bones" if actor.bones < stake else "")

func interact(actor: Node) -> bool:
	if actor != run or get_interaction_text(actor).is_empty():
		return false
	if phase == Phase.AIM:
		_drop()
		return true
	if phase != Phase.IDLE or not bet(stake):
		return false
	pending_roll = RoomEconomy._rng(run).randi_range(0,99)
	elapsed = 0.
	start_angle = moving.rotation.z
	phase = Phase.AIM if claw else Phase.SPIN
	if claw:
		moving.position.x = -1.3
	_label.text = "F • DROP ON GREEN" if claw else "GOLD • ITEM    MINT • BONES"
	return true

func _drop() -> void:
	caught = absf(moving.position.x) <= .22
	elapsed = 0.
	phase = Phase.DROP
	_label.text = "GRABBING…"

static func awards_item(roll: int) -> bool:
	return roll == 0

func _process(delta: float) -> void:
	super._process(delta)
	if broken or phase == Phase.IDLE:
		return
	elapsed += delta
	match phase:
		Phase.SPIN:
			# Land on gold, a mint payout or one of the remaining colours.
			var tile := 0 if awards_item(pending_roll) else (1+(pending_roll-1)%6 if pending_roll <= 30 else 7+pending_roll%13)
			var end := TAU*3. + tile*TAU/20.
			moving.rotation.z = lerpf(start_angle,end,1.-pow(1.-minf(1.,elapsed/2.4),3.))
			if elapsed >= 2.4:
				_resolve(pending_roll <= 30)
		Phase.AIM:
			moving.position.x = 2.6*pingpong(elapsed*.86,1.)-1.3
			if elapsed >= 4.:
				_drop()
				caught = false
		Phase.DROP:
			moving.position.y = 3.38-.79*sin(PI*minf(1.,elapsed/.88))
			if elapsed >= .88:
				_resolve(caught)

func _resolve(bones: bool) -> void:
	if pending_roll < 0 or broken:
		return
	if awards_item(pending_roll):
		var prize := RoomEconomy.spawn_reward(run,room,1,false)[0] as ItemPedestal
		var outward := (global_position-room.global_position).normalized()
		var pos := global_position-global_basis.z*(4.+prize_count*2.)
		RoomEconomy.place_on_surface(prize,room,room.global_position.direction_to(pos),outward)
		prize_count += 1
		_reset("ITEM WON!")
	elif bones:
		var payout := stake*2 + bonus()
		_reset("+%d BONES" % payout)
		run.add_bones(payout)
	else:
		_reset("TRY AGAIN")

func _reset(result := "") -> void:
	pending_roll = -1
	phase = Phase.IDLE
	_label.text = "%s\n%d BONES • 1%% ITEM" % [title if result.is_empty() else result,stake]

func wreck() -> void:
	pending_roll = -1
	phase = Phase.IDLE
	moving.hide()
	super.wreck()
