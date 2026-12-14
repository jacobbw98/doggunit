extends PortalDoor

# The outside worlds have separated centers. Map tangent frames as well as W.
func passage() -> Transform3D:
	return target_portal.global_transform * Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO) * global_transform.affine_inverse()

# Unlike a hole in an interior wall, a standing ring can be approached
# from behind. Always emerge facing away from the receiving seal.
var reverse_entry := false

func _check_player_crossing(body: Node3D) -> void:
	var current := to_local(body.global_position)
	var previous: Vector3 = _previous_player_positions.get(body, current)
	if previous.z < 0 and current.z >= 0 and contains_player_aperture(previous.lerp(current, -previous.z / (current.z - previous.z)),body) and not combat_locked:
		reverse_entry = true
		_perform_portal_transition(body,target_room)
		reverse_entry = false
		_forget_player(body)
		return
	super._check_player_crossing(body)

func _perform_portal_transition(body: Node3D, destination: Node) -> void:
	var transfer := target_portal.global_transform * global_transform.affine_inverse() if reverse_entry else passage()
	body.global_position = transfer * body.global_position + target_portal.global_basis.z * 1.35
	body.velocity = transfer.basis * body.velocity
	body.sphere_facing = transfer.basis * body.sphere_facing
	body.current_gravity_up = transfer.basis * body.current_gravity_up
	body.global_basis = transfer.basis * body.global_basis
	body.slide_direction = transfer.basis * body.slide_direction
	body.planet = destination
	body.position_4d = Vector4D.from_vector3(body.global_position, target_w)
	var slicer := get_tree().get_first_node_in_group("slicer_4d")
	if slicer:
		slicer.target_w = target_w
		slicer.slice_w = target_w
	player_transitioned.emit(source_w, target_w)
