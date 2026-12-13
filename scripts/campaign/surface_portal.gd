extends PortalDoor

# The outside worlds have separated centers. Map tangent frames as well as W.
func passage() -> Transform3D:
	return target_portal.global_transform * Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO) * global_transform.affine_inverse()

func _perform_portal_transition(body: Node3D, destination: Node) -> void:
	var transfer := passage()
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
