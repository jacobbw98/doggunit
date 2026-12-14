# RoomDecorator - Places 3D model decorations on the interior surface of sphere rooms
# Imported model transforms are preserved inside a separately grounded pivot.
class_name RoomDecorator
extends RefCounted

class ModelEntry:
	var path: String
	var min_scale: float
	var max_scale: float
	var weight: float
	var categories: Array
	func _init(p: String, min_s: float, max_s: float, w: float, cats: Array) -> void:
		path = p; min_scale = min_s; max_scale = max_s; weight = w; categories = cats

var model_catalog: Array = []
var _scene_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()

const ROOM_NORMAL := 0
const ROOM_BOSS := 1
const ROOM_ITEM := 2
const ROOM_SHOP := 3
const ROOM_GAMBLING := 4
const ROOM_SPECIAL := 5
const ROOM_SECRET := 6

var decoration_profiles: Dictionary = {
	ROOM_NORMAL: { "density": 1.0, "categories": ["tree", "rock", "structure"], "structure_chance": 0.15 },
	ROOM_BOSS: { "density": 0.3, "categories": ["rock"], "structure_chance": 0.0 },
	ROOM_ITEM: { "density": 0.5, "categories": ["rock", "structure"], "structure_chance": 0.8 },
	ROOM_SHOP: { "density": 0.6, "categories": ["structure", "rock"], "structure_chance": 0.9 },
	ROOM_GAMBLING: { "density": 0.4, "categories": ["rock"], "structure_chance": 0.3 },
	ROOM_SPECIAL: { "density": 2.0, "categories": ["tree", "rock"], "structure_chance": 0.05 },
	ROOM_SECRET: { "density": 0.6, "categories": ["tree", "rock"], "structure_chance": 0.5 },
}

const MIN_DECORATION_SPACING: float = 3.0
const MIN_PORTAL_DISTANCE: float = 6.0

func _init() -> void:
	_build_model_catalog()
	_rng.randomize()

func set_seed(value: int) -> void:
	_rng.seed = value

func _build_model_catalog() -> void:
	# Scale = target visual height in game units (auto-calculated from room radius later)
	# These are relative weights - actual scale is computed per-room
	model_catalog = [
		ModelEntry.new("res://resources/Models/oaktree.glb", 0.15, 0.3, 3.0, ["tree", "nature"]),
		ModelEntry.new("res://resources/Models/pinetree.glb", 0.15, 0.3, 3.0, ["tree", "nature"]),
		ModelEntry.new("res://resources/Models/minipinetree.glb", 0.1, 0.2, 4.0, ["tree", "nature"]),
		ModelEntry.new("res://resources/Models/single rock.glb", 0.05, 0.12, 5.0, ["rock", "nature"]),
		ModelEntry.new("res://resources/Models/small rock cluster.glb", 0.05, 0.12, 3.0, ["rock", "nature"]),
		ModelEntry.new("res://resources/Models/big rock cluster.glb", 0.08, 0.15, 2.0, ["rock", "nature"]),
		ModelEntry.new("res://resources/Models/House1.1.glb", 0.2, 0.4, 1.5, ["structure"]),
		ModelEntry.new("res://resources/Models/house2.2.glb", 0.2, 0.4, 1.5, ["structure"]),
		ModelEntry.new("res://resources/Models/well.glb", 0.15, 0.3, 2.0, ["structure"]),
	]

func _get_model_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path]
	var resource = load(path)
	if resource == null or not resource is PackedScene:
		push_warning("[RoomDecorator] Failed to load: %s" % path)
		return null
	_scene_cache[path] = resource
	return resource

func decorate_room(room: Node, room_type: int, portal_positions: Array) -> void:
	if room_type == ROOM_GAMBLING:
		return
	var room_radius: float = room.radius if room.get("radius") else 20.0
	var room_center: Vector3 = room.global_position
	
	var profile: Dictionary = decoration_profiles.get(room_type, decoration_profiles[ROOM_NORMAL])
	var density: float = profile["density"]
	var allowed_categories: Array = profile["categories"]
	if room_type == ROOM_NORMAL and room.get("biome") == 1:
		allowed_categories = ["rock"]
	var structure_chance: float = profile["structure_chance"]
	
	var total_count: int = clampi(int(ceil(floor(room_radius / 5.0) * density)), 1, 25)
	
	var available_models: Array = _filter_models(allowed_categories)
	if available_models.is_empty():
		return
	
	var structure_models: Array = _filter_models(["structure"])
	var nature_models: Array = []
	for m in available_models:
		var is_struct := false
		for c in m.categories:
			if c == "structure":
				is_struct = true
				break
		if not is_struct:
			nature_models.append(m)
	
	var placed: Array = []
	var portal_dirs: Array = []
	for pp in portal_positions:
		var d: Vector3 = (pp - room_center)
		if d.length_squared() > 0.01:
			portal_dirs.append(d.normalized())
	
	portal_dirs.append(Vector3.DOWN)
	if room.get("beach"):
		_decorate_beach(room,room_center,room_radius,portal_dirs)
		return

	# Maybe place a structure
	var placed_count: int = 0
	if structure_models.size() > 0 and _rng.randf() < structure_chance:
		var pos = _find_surface_point(room_center, room_radius, portal_dirs, placed, 20)
		if pos != Vector3.ZERO:
			_place_model(room, _weighted_pick(structure_models), pos, room_center, room_radius)
			placed.append(pos)
			placed_count += 1
	
	# Place nature decorations
	var models_to_use: Array = nature_models if nature_models.size() > 0 else available_models
	for i in range(total_count - placed_count):
		var pos = _find_surface_point(room_center, room_radius, portal_dirs, placed, 15)
		if pos == Vector3.ZERO:
			continue
		_place_model(room, _weighted_pick(models_to_use), pos, room_center, room_radius)
		placed.append(pos)
	
	if room_type == ROOM_NORMAL:
		# Frame the far bank while keeping the portal approaches open.
		for side in [-1,1]:
			for i in 3:
				var radial := Vector3((.33+.28*i)*side,.38*i-.62,-1.).normalized()
				var bank := room_center+radial*room_radius
				if portal_dirs.any(func(d): return radial.angle_to(d)*room_radius < 7.):
					continue
				if placed.any(func(p): return p.distance_to(bank) < 4.8):
					continue
				_place_model(room,model_catalog[i%2],bank,room_center,room_radius)
				placed.append(bank)
		for i in 3:
			var point := _find_surface_point(room_center,room_radius,portal_dirs,placed,24)
			if point != Vector3.ZERO:
				coast(room,"crate",point,room_center,3.8)
				placed.append(point)
	var grass := Node3D.new()
	grass.name = "ForestGrass"
	grass.set_script(load("res://scripts/level/forest_grass.gd"))
	room.add_child(grass)
	# Separate seed keeps decoration and gameplay RNG unchanged.
	grass.populate(room, int(room.room_id) * 7919 + int(_rng.seed))
	print("[RoomDecorator] %s: %d models placed (type=%d)" % [room.name, placed.size(), room_type])

func _decorate_beach(room: Node3D, center: Vector3, radius: float, avoid: Array) -> void:
	var placed := []
	var palette := ["cabana","breakwater","palm","fort","parasol","palm","beacon",
		"coral","parasol","palm","coral","fort","palm","breakwater","coral","palm"]
	var heights := [4.9,4.6,6.7,5.4,4.5,6.2,7.8,2.6,4.3,6.3,2.9,5.,6.,4.2,2.4,5.8]
	for i in palette.size():
		var point := Vector3.ZERO
		for attempt in 40:
			var dir := Vector3(_rng.randf_range(-1,1),_rng.randf_range(-1,1),_rng.randf_range(-1,1)).normalized()
			if i < 7 and attempt < 18:
				var yaw: float = [-.62,.68,.33,-1.8,-.22,-.58,.14][i]
				var arc: float = [.53,.55,.93,.61,.95,1.22,1.46][i]
				dir = Vector3.DOWN.rotated(Vector3.RIGHT,arc+.023*attempt).rotated(Vector3.UP,yaw+.14*attempt)
			var candidate := center+dir*radius
			if avoid.any(func(d): return dir.angle_to(d)*radius < 7.5):
				continue
			if placed.any(func(pos): return candidate.distance_to(pos)<6.4):
				continue
			point = candidate
			break
		if point != Vector3.ZERO:
			placed.append(point)
			coast(room,palette[i],point,center,heights[i])

func coast(parent: Node3D, id: String, point: Vector3, toward: Vector3, height: float) -> void:
	var model := ModelEntry.new("res://assets/coast/"+id+".glb",height,height,1.,[])
	_place_model(parent,model,point,toward,1.)

func _find_surface_point(center: Vector3, radius: float, portal_dirs: Array, placed: Array, attempts: int) -> Vector3:
	for _i in range(attempts):
		var dir := Vector3(_rng.randf_range(-1,1), _rng.randf_range(-1,1), _rng.randf_range(-1,1)).normalized()
		var pt: Vector3 = center + dir * radius
		
		var blocked := false
		for pd in portal_dirs:
			if dir.angle_to(pd) * radius < MIN_PORTAL_DISTANCE:
				blocked = true
				break
		if blocked:
			continue
		
		for op in placed:
			if pt.distance_to(op) < MIN_DECORATION_SPACING:
				blocked = true
				break
		if blocked:
			continue
		return pt
	return Vector3.ZERO

## Ground the model in a static cover body with local Y toward the room centre.
func _place_model(room: Node, model: ModelEntry, surface_pos: Vector3, room_center: Vector3, room_radius: float) -> void:
	var scene: PackedScene = _get_model_scene(model.path)
	if not scene:
		return
	var instance: Node3D = scene.instantiate()
	if not instance:
		return
	
	# A GLB root can carry rotation, nonuniform scale and an arbitrary export
	# offset. Include that root in the measured bounds and offset a new pivot,
	# never replace the imported root's position in a different coordinate space.
	var normalized := Node3D.new()
	normalized.name = "GroundedModel"
	normalized.add_child(instance)
	var aabb := _calculate_local_aabb(normalized)
	var center := aabb.get_center()
	normalized.position = Vector3(-center.x, -aabb.position.y, -center.z)
	var reference_size: float = maxf(aabb.size.y, 0.001)
	if "rock" in model.categories:
		reference_size = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	var scale_val: float = room_radius * _rng.randf_range(model.min_scale, model.max_scale) / maxf(reference_size, 0.001)
	
	# Local position relative to room center (room is the parent node)
	var local_pos: Vector3 = room.to_local(surface_pos)
	
	# "Up" direction for model orientation. Since the player is walking on the inside
	# of the sphere, Y-up points inward toward the center (-local_pos.normalized()).
	# This aligns the visual top of the model (positive Y) pointing toward the center
	# and the visual base on the wall (ground).
	var up: Vector3 = room.to_local(room_center) - local_pos
	up = up.normalized()
	
	# Pick a reference vector to construct a tangent basis
	var ref: Vector3 = Vector3.FORWARD
	if abs(up.dot(ref)) > 0.9:
		ref = Vector3.RIGHT
	
	# Project ref onto the tangent plane perpendicular to up
	var tangent_forward: Vector3 = (ref - up * ref.dot(up)).normalized()
	
	# Apply random spin around the up axis (yaw)
	var angle: float = _rng.randf() * TAU
	var forward: Vector3 = tangent_forward.rotated(up, angle).normalized()
	
	# Wrapper handles position + orientation + scale
	var wrapper := preload("res://scripts/level/breakable.gd").new()
	wrapper.name = "Decor_%d" % (_rng.randi() % 99999)
	wrapper.set_meta("model_path", model.path)
	wrapper.position = local_pos
	
	# Construct right-handed orthonormal basis:
	# Y points along up, Z points along forward
	wrapper.basis = Basis.looking_at(forward, up)
	wrapper.scale = Vector3.ONE * scale_val
	
	room.add_child(wrapper)
	wrapper.add_child(normalized)
	wrapper.build(normalized,aabb.size.y*scale_val)

func _calculate_local_aabb(node: Node, root: Node = null) -> AABB:
	if root == null:
		root = node
	
	var total_aabb := AABB()
	var first := true
	
	# Queue-based recursive traversal to find all MeshInstance3Ds
	var queue := [node]
	while not queue.is_empty():
		var current = queue.pop_back()
		if current is MeshInstance3D and current.mesh:
			var rel_transform := Transform3D.IDENTITY
			var p = current
			while p != root and p != null:
				if p is Node3D:
					rel_transform = p.transform * rel_transform
				p = p.get_parent()
			
			var mesh_aabb = current.mesh.get_aabb()
			var transformed_aabb = rel_transform * mesh_aabb
			if first:
				total_aabb = transformed_aabb
				first = false
			else:
				total_aabb = total_aabb.merge(transformed_aabb)
		
		for child in current.get_children():
			queue.append(child)
			
	return total_aabb

func _filter_models(categories: Array) -> Array:
	var result: Array = []
	for m in model_catalog:
		for c in m.categories:
			if c in categories:
				result.append(m)
				break
	return result

func _weighted_pick(models: Array) -> ModelEntry:
	if models.is_empty():
		return model_catalog[0]
	var total: float = 0.0
	for m in models:
		total += m.weight
	var roll: float = _rng.randf() * total
	var cum: float = 0.0
	for m in models:
		cum += m.weight
		if roll <= cum:
			return m
	return models[models.size() - 1]
