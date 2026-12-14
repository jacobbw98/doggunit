extends Node3D

var run: Node
var room: Node3D
var model: Node3D
var sign_text: Label3D
var throwing := false

func _ready() -> void:
	name = "Velvet"
	room = get_parent()
	model = RoomEconomy.make_model("velvet",4.1,true)
	add_child(model)
	sign_text = RoomEconomy.make_label("VELVET   /   SECURITY\nBreak a game and you're out.",Color("ffda60"))
	sign_text.pixel_size = .007
	sign_text.position.y = 4.85
	add_child(sign_text)

func _process(delta: float) -> void:
	visible = RoomEconomy.room_visible(run,room)
	if visible and RoomEconomy.room_active(run,room):
		var local := to_local(run.player.global_position)
		model.rotation.y = lerp_angle(model.rotation.y,atan2(-local.x,-local.z),1-exp(-6*delta))

func eject() -> void:
	if throwing or not RoomEconomy.room_active(run,room):
		return
	throwing = true
	sign_text.text = "OUT!"
	run.pickup_message.emit("Velvet   /   That's coming out of my paycheck. OUT!")
	var tween := create_tween()
	tween.tween_property(model,"position:y",.7,.18)
	tween.tween_property(model,"position:y",0,.18)
	tween.tween_callback(_throw)

func _throw() -> void:
	throwing = false
	sign_text.text = "VELVET   /   No roughhousing."
	if not RoomEconomy.room_active(run,room):
		return
	var exit: PortalDoor
	for gate in room.get_portals():
		if not gate.available or gate.key_locked or gate.combat_locked or not gate.target_portal:
			continue
		if not exit or gate.target_portal.source_room.room_id == run.previous_room_id:
			exit = gate
	if not exit:
		return
	var destination: Node3D = exit.target_portal.source_room
	var player: CharacterBody3D = run.player
	var outward := destination.global_position.direction_to(exit.target_portal.global_position)
	var tangent := RoomEconomy._surface_right(outward)
	var normal := outward.rotated(tangent,6.0/destination.radius)
	var clearance: float = 2.0*player.size_multiplier
	player.global_position = destination.global_position + normal * maxf(1,destination.radius-clearance)
	player.reset_motion(-normal,tangent.cross(normal).normalized())
	exit._perform_portal_transition(player,destination)
	player.set_position_4d(Vector4D.from_vector3(player.global_position,player.position_4d.w))
