extends Node3D

var radius: float
var position_4d: Vector4D
var room_id: int
var gates: Array[PortalDoor] = []

func get_portals() -> Array[PortalDoor]:
	return gates
