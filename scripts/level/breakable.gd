extends StaticBody3D

const Hit = preload("res://scripts/effects/toy_hit.gd")
const HEALTH = [30,95,225]
const COLORS = [Color("92ffce"),Color("ffbd43"),Color("9aaaff")]
var tier := 0
var health := 0
var visual: Node3D
var rest: Transform3D
var flash := 0.
var height := 0.

func build(model: Node3D, size: float) -> void:
	visual = model
	rest = model.transform
	height = size
	var id := str(get_meta("model_path")).get_file().get_basename().to_lower()
	if "rock" in id or id in ["breakwater","beacon","well"]:
		tier = 2
	elif "house" in id or id in ["crate","cabana","fort","oaktree"]:
		tier = 1
	health = HEALTH[tier]
	if "room_id" in get_parent():
		set_meta("room_id",get_parent().room_id)
	add_to_group("cover")
	add_to_group("wind_scenery")
	var faces := PackedVector3Array()
	for part in visual.find_children("*","MeshInstance3D",true,false):
		if part.mesh:
			var relative: Transform3D = global_transform.affine_inverse()*part.global_transform
			faces.append_array(relative * part.mesh.get_faces())
	var shell := ConcavePolygonShape3D.new()
	shell.backface_collision = true
	shell.set_faces(faces)
	var collider := CollisionShape3D.new()
	collider.shape = shell
	add_child(collider)
	collision_mask = 0
	visibility_changed.connect(_sync)
	_sync()

func _sync() -> void:
	collision_layer = 17 if health > 0 and is_visible_in_tree() else 0

func get_position_4d() -> Vector4D:
	var room := get_parent()
	return Vector4D.from_vector3(global_position,room.position_4d.w if "position_4d" in room else 0.)

func breeze(clock: float, gust: float) -> void:
	if not is_visible_in_tree():
		return
	var bend := sin(clock+position.x)*(.008+.028*gust) if tier == 0 else 0.
	visual.transform = Transform3D(Basis(Vector3.BACK,bend).scaled(Vector3(1.+flash*.4,1.-flash,1.+flash*.4)),Vector3.ZERO)*rest

func take_damage(amount: int, _type := 0, point := Vector3.INF) -> void:
	if health <= 0:
		return
	health -= amount
	if not point.is_finite():
		point = global_position + global_basis.y.normalized()*height*.55
	Hit.burst(self,point,COLORS[tier],health <= 0,mini(tier,1))
	if health <= 0:
		hide()
		queue_free()
	else:
		flash = .13
		create_tween().tween_property(self,"flash",0.,.14)
