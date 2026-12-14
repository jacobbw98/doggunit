# RoomSphere4D - Hollow sphere room where entities walk on the INSIDE surface
# Unlike Hypersphere4D (exterior walking), this has inverted normals/gravity
# so entities are pulled toward the inner surface of the sphere.
class_name RoomSphere4D
extends Object4D

## Radius of the room sphere
@export var radius: float = 20.0

## Room type for this room
@export var room_type: int = 0  # RoomTypes.RoomType enum value

## Room identifier for level graph
var room_id: int = 0

## The generator keeps unrelated, potentially overlapping W layers hidden.
var graph_visible: bool = true
var beach := false
var biome: int = 0

## Connected portal doors
var portals: Array = []
var combat_locked: bool = false
## A special room is purchased once; every entrance shares this floor-local state.
var key_locked: bool = false
var _unlock_in_progress: bool = false

## Size multiplier (1.0 = base, 1.5 = large normal, 2.0 = boss)
var size_multiplier: float = 1.0

## Material color for the interior surface
@export var room_color: Color = Color(0.2, 0.8, 1.0, 1.0)  # Cyan default

## Glow color (usually same as room_color)
@export var glow_color: Color = Color(0.2, 0.8, 1.0, 1.0)

## Mesh instance for interior visualization
var mesh_instance: MeshInstance3D

## Collision body for interior walking
var collision_body: StaticBody3D
var collision_shape: CollisionShape3D

## Sun light at room center
var sun_light: OmniLight3D
var sun_mesh: MeshInstance3D
var light_enabled: bool = false  # Start disabled, enabled based on player proximity

func _ready() -> void:
	super._ready()
	add_to_group("room_spheres_4d")
	add_to_group("hyperspheres_4d")  # Add to surfaces group for SurfaceWalker4D
	
	# Apply size multiplier to radius
	radius *= size_multiplier
	
	# Create interior mesh
	_create_mesh()
	
	# Create collision for interior walking
	_create_collision()
	
	# Create sun light at center
	_create_sun_light()

func _exit_tree() -> void:
	# The slicer and debug ghost live outside the generated room subtree.
	# Retire both when advancing a floor or restarting a run.
	for slicer in get_tree().get_nodes_in_group("slicer_4d"):
		if slicer.has_method("unregister_object"):
			slicer.unregister_object(self)
	if is_instance_valid(ghost_mesh):
		ghost_mesh.queue_free()
		ghost_mesh = null

func _create_mesh() -> void:
	mesh_instance = MeshInstance3D.new()
	
	# Create sphere mesh for interior
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = radius
	sphere_mesh.height = radius * 2
	# Keep the chord error under 3 cm even in the 40 m boss room,
	# so the floor doesn't swallow short grass between vertices.
	sphere_mesh.radial_segments = 80
	sphere_mesh.rings = 39
	sphere_mesh.is_hemisphere = false
	mesh_instance.mesh = sphere_mesh
	
	# Use shader material with portal holes support
	var shader = load("res://resources/shaders/room_sphere_portals.gdshader")
	if shader:
		var shader_mat := ShaderMaterial.new()
		shader_mat.shader = shader
		shader_mat.set_shader_parameter("beach", beach)
		shader_mat.set_shader_parameter("casino",room_type == RoomTypes.Type.GAMBLING)
		
		# Set base properties - white albedo to not tint texture
		var biome_colors := [Color(1.0, 1.03, 0.94), Color(1.08, 0.98, 0.80), Color(0.85, 1.02, 1.04)]
		shader_mat.set_shader_parameter("albedo_color", biome_colors[biome % biome_colors.size()])
		shader_mat.set_shader_parameter("emission_color", glow_color * 0.3)
		shader_mat.set_shader_parameter("emission_strength", 0.15)
		
		# The drier rock biome exposes more of the stone under the moss.
		shader_mat.set_shader_parameter("stone_coverage", 0.64 if biome == 1 else 0.34)
		var grass_texture = load("res://assets/textures/grass_lowpoly.png")
		if grass_texture:
			shader_mat.set_shader_parameter("albedo_texture", grass_texture)
		
		# Portal holes will be updated when portals are added
		shader_mat.set_shader_parameter("portal_count", 0)
		
		mesh_instance.material_override = shader_mat
	else:
		# Fallback to standard material if shader not found
		var mat := StandardMaterial3D.new()
		var grass_texture = load("res://assets/textures/grass_lowpoly.png")
		if grass_texture:
			mat.albedo_texture = grass_texture
			mat.uv1_scale = Vector3(8, 4, 1)
		else:
			mat.albedo_color = room_color
		mat.emission_enabled = true
		mat.emission = glow_color * 0.3
		mat.emission_energy_multiplier = 0.5
		mat.cull_mode = BaseMaterial3D.CULL_FRONT
		mesh_instance.material_override = mat
	
	add_child(mesh_instance)

func _create_collision() -> void:
	# Interior collision is handled manually in player_controller.gd
	# by constraining player position to stay inside the sphere radius
	# No 3D collision shape needed here - it would push player out
	pass

## Create a small glowing sun sphere with OmniLight at room center
func _create_sun_light() -> void:
	# Create small glowing sphere (the "sun")
	sun_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 16
	sphere.rings = 8
	sun_mesh.mesh = sphere
	
	# Bright emissive material
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.95, 0.8)  # Warm white
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.95, 0.8)
	mat.emission_energy_multiplier = 2.0  # Reduced for less brightness
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sun_mesh.material_override = mat
	sun_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	
	add_child(sun_mesh)
	
	# Create OmniLight for actual lighting
	sun_light = OmniLight3D.new()
	sun_light.light_color = Color(1.0, 0.95, 0.85)  # Warm white
	sun_light.light_energy = 1.5  # Reduced for less brightness
	sun_light.omni_range = radius * 1.5  # Light reaches entire room
	sun_light.omni_attenuation = 0.7  # Gentler falloff
	sun_light.shadow_enabled = false  # No shadows for performance
	
	add_child(sun_light)
	
	# Start with light disabled
	set_light_enabled(false)

## Enable or disable this room's light
func set_light_enabled(enabled: bool) -> void:
	light_enabled = enabled
	if sun_light:
		sun_light.visible = enabled
	if sun_mesh:
		sun_mesh.visible = enabled

## Add a portal to this room's portal list and update shader holes
func add_portal(portal: Node) -> void:
	if portal and portal not in portals:
		portals.append(portal)
		if combat_locked and portal.has_method("set_combat_lock"):
			portal.set_combat_lock(self, true)
		if key_locked and portal.has_method("set_key_lock"):
			portal.set_key_lock(self, true)
		# Defer shader update to next frame so portal position is set
		call_deferred("_update_shader_portal_holes")

## Combat seals are independent of whether a secret doorway was discovered.
func set_combat_locked(enabled: bool, entering_player: Node3D = null) -> void:
	if combat_locked == enabled:
		return
	combat_locked = enabled
	for portal in portals:
		if is_instance_valid(portal) and portal.has_method("set_combat_lock"):
			portal.set_combat_lock(self, enabled, entering_player)

func set_key_locked(enabled: bool) -> void:
	key_locked = enabled
	for portal in portals:
		if is_instance_valid(portal) and portal.has_method("set_key_lock"):
			portal.set_key_lock(self, enabled)

## There is no yield between spending and unlocking, so paired interactions
## cannot charge the same room twice. Combat owners remain untouched.
func unlock_with_key(run: Node) -> bool:
	if not key_locked or _unlock_in_progress or not is_instance_valid(run) or not run.has_method("spend_key"):
		return false
	_unlock_in_progress = true
	if not run.spend_key():
		_unlock_in_progress = false
		return false
	set_key_locked(false)
	_unlock_in_progress = false
	return true

## Update the shader with portal positions for hole rendering
func _update_shader_portal_holes() -> void:
	if not mesh_instance or not mesh_instance.material_override:
		return
	
	var mat = mesh_instance.material_override
	if not mat is ShaderMaterial:
		return
	
	var shader_mat: ShaderMaterial = mat as ShaderMaterial
	
	# Collect portal positions in LOCAL space (relative to this room's center)
	var positions: Array[Vector3] = []
	var radii: Array[float] = []
	
	for portal in portals:
		if not is_instance_valid(portal):
			continue
		if portal.get("available") == false:
			continue
		if positions.size() >= 8:
			break
		# Portal position relative to room center (local space)
		var local_pos: Vector3 = portal.global_position - global_position
		var portal_radius: float = portal.portal_radius if portal.get("portal_radius") else 2.0
		
		# Use exact portal radius for hole (no scaling)
		positions.append(local_pos)
		radii.append(portal_radius)
		
	
	# Update shader uniforms
	shader_mat.set_shader_parameter("portal_count", positions.size())
	
	# Pad arrays to 8 elements (shader expects fixed size)
	while positions.size() < 8:
		positions.append(Vector3.ZERO)
		radii.append(0.0)
	
	shader_mat.set_shader_parameter("portal_positions", positions)
	shader_mat.set_shader_parameter("portal_radii", radii)
	

## Get all portals connected to this room
func get_portals() -> Array:
	return portals

# Override to update mesh when slice changes
func update_slice(slice_w: float) -> void:
	super.update_slice(slice_w)
	_update_visibility()
	_update_slice_mesh(slice_w)

func _update_visibility() -> void:
	visible = is_in_slice and graph_visible

func _update_slice_mesh(slice_w: float) -> void:
	# Standard 4D slicing - room visible when player's W is within radius
	# W-sync from portals ensures destination rooms are visible by moving their W coordinate
	var w_distance: float = abs(_position_4d.w - slice_w)
	
	# Room is visible if within radius
	if w_distance >= radius:
		# Sphere is outside the slice - not visible
		if mesh_instance:
			mesh_instance.visible = false
		if collision_body:
			collision_body.set_collision_layer_value(1, false)
			collision_body.set_collision_mask_value(1, false)
		return
	
	# Calculate slice radius
	var clamped_w_dist: float = min(w_distance, radius * 0.99)
	var slice_radius: float = sqrt(radius * radius - clamped_w_dist * clamped_w_dist)
	
	if mesh_instance and mesh_instance.mesh is SphereMesh:
		var sphere_mesh := mesh_instance.mesh as SphereMesh
		sphere_mesh.radius = slice_radius
		sphere_mesh.height = slice_radius * 2
		mesh_instance.visible = true
		
		# Update shader parameters
		var mat: Material = mesh_instance.material_override
		if mat is ShaderMaterial:
			(mat as ShaderMaterial).set_shader_parameter("slice_w", slice_w)
			(mat as ShaderMaterial).set_shader_parameter("object_w", _position_4d.w)
	
	# Update collision shape to match visual
	if collision_shape and collision_shape.shape is SphereShape3D:
		(collision_shape.shape as SphereShape3D).radius = slice_radius
		collision_body.set_collision_layer_value(1, true)
		collision_body.set_collision_mask_value(1, true)

## Signed distance for interior walking sphere
## Returns NEGATIVE when entity penetrates past the inner surface (toward outside)
## Returns small POSITIVE when entity is inside but close to the wall
## This allows collision when entity approaches or passes through the wall
func get_signed_distance(point: Vector4D) -> float:
	var dist_from_center := Vector4D.distance(point, _position_4d)
	# For interior walking: entity should stay INSIDE the sphere
	# When dist_from_center approaches radius, entity is at the wall
	# When dist_from_center > radius, entity is outside (penetrating)
	# SDF: negative when penetrating wall, zero at wall, positive when inside
	return radius - dist_from_center

## INVERTED surface normal - points INWARD toward center
## This makes gravity pull entities toward the inner surface
func get_surface_normal(point: Vector4D) -> Vector4D:
	# Normal points inward (from point toward center)
	return _position_4d.subtract(point).normalized()

## Project point onto interior surface
func project_to_surface(point: Vector4D) -> Vector4D:
	var dir := point.subtract(_position_4d).normalized()
	return _position_4d.add(dir.multiply(radius))

## Get gravity direction for interior walking (toward inner surface = outward from center)
func get_gravity_direction(point: Vector4D) -> Vector4D:
	# Gravity points from center toward surface (outward)
	return point.subtract(_position_4d).normalized()

## Override ghost mesh creation for room sphere
func _create_ghost_mesh() -> void:
	ghost_mesh = MeshInstance3D.new()
	
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = radius
	sphere_mesh.height = radius * 2
	sphere_mesh.radial_segments = 32
	sphere_mesh.rings = 16
	ghost_mesh.mesh = sphere_mesh
	ghost_mesh.name = "GhostMesh_" + name
	
	_apply_ghost_material(ghost_mesh)
	
	if get_tree() and get_tree().root:
		get_tree().root.add_child(ghost_mesh)

## Set room type and update visuals
func set_room_type(type: int) -> void:
	room_type = type
	# Update color based on room type - colors will be set by RoomTypes class

## Get the spawn position inside this room
func get_spawn_position() -> Vector3:
	# Spawn inside the sphere, near the bottom
	# Position well inside the sphere wall so player doesn't clip
	var spawn_offset: float = radius - 5.0  # 5 units inside from the wall
	return global_position + Vector3(0, -spawn_offset, 0)

## Get world-space positions of all portal doors in this room
func get_portal_positions() -> Array:
	var positions: Array = []
	for portal in portals:
		if is_instance_valid(portal):
			positions.append(portal.global_position)
	return positions
