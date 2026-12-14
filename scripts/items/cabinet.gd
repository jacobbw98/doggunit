extends StaticBody3D

signal wrecked
var run: Node
var room: Node3D
var room_id := -1
var broken := false
var durability := 80
var _model: Node3D
var _label: Label3D
var position_4d: Vector4D:
	get:
		return Vector4D.from_vector3(global_position,room.position_4d.w)

func configure(owner_run: Node, owner_room: Node3D) -> void:
	run = owner_run
	room = owner_room
	room_id = room.room_id
	set_meta("room_id",room_id)

func _ready() -> void:
	add_to_group("casino_cabinets")
	add_to_group("item_interactables")
	collision_layer = 4
	collision_mask = 0
	var hitbox := CollisionShape3D.new()
	var hull := BoxShape3D.new()
	hull.size = Vector3(2.45,4,1.4)
	hitbox.shape = hull
	hitbox.position.y = 2
	add_child(hitbox)

func requires_interaction() -> bool:
	return true

func _process(_delta: float) -> void:
	visible = RoomEconomy.room_visible(run,room)
	collision_layer = 4 if not broken and RoomEconomy.room_active(run,room) else 0

func take_damage(amount: int, _kind := 0) -> void:
	if broken or amount <= 0 or not RoomEconomy.room_active(run,room):
		return
	durability -= amount
	if durability <= 0:
		wreck()
	elif run.has_signal("pickup_message"):
		run.pickup_message.emit("Velvet   /   Break it and you're out!   %d HP" % durability)

func wreck() -> void:
	if broken:
		return
	broken = true
	collision_layer = 0
	_model.hide()
	_label.text = "OUT OF ORDER"
	wrecked.emit()

func bet(cost: int) -> bool:
	if not run.spend_bones(cost):
		return false
	if run.has_method("mark_wager"):
		run.mark_wager()
	return true

func bonus() -> int:
	return 2 * run.get_item_count("treat_jar") if run.has_method("get_item_count") else 0
