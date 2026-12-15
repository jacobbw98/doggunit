extends RefCounted

# Probe the local walking plane, including on the far side of a sphere.
# Layer 5 contains only intact scenery. The regular body still resolves motion.
const COVER := 16
var probe := PhysicsShapeQueryParameters3D.new()
var sphere := SphereShape3D.new()
var side := 0.
var clear_time := 0.

func _init() -> void:
	probe.shape = sphere
	probe.collision_mask = COVER

static func blocked(body: Node3D, from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from,to,COVER)
	return not body.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _space_ahead(space: PhysicsDirectSpaceState3D, motion: Vector3) -> float:
	probe.motion = motion
	return space.cast_motion(probe)[0]

func steer(body: CharacterBody3D, direction: Vector3, height: float, radius: float, distance: float, delta: float) -> Vector3:
	if direction.is_zero_approx():
		return direction
	var up := body.up_direction
	var space := body.get_world_3d().direct_space_state
	var start := body.global_position + up*height
	sphere.radius = radius
	probe.transform = Transform3D(Basis.IDENTITY,start)
	var reach := minf(distance,2.1+radius)
	var forward := direction.normalized()*reach
	var free := _space_ahead(space,forward)
	if free >= 1. and not blocked(body,start,start+forward):
		clear_time += delta
		if clear_time > .35:
			side = 0.
		return direction
	clear_time = 0.
	# Commit to a flank until clear to avoid flipping at a symmetrical obstacle.
	var best := direction
	var score := -1.
	for degrees in [35,65,90,115,145]:
		for turn in [1.,-1.]:
			if side != 0. and turn != side:
				continue
			var option := forward.rotated(up,deg_to_rad(degrees)*turn)
			var fraction := _space_ahead(space,option)
			if fraction > score:
				score = fraction
				best = option.normalized()
				if fraction >= 1.:
					side = turn
					return best
	return best
