extends RefCounted

# Hit frames squeeze around the mesh centre even for baked GLB vertices.
static func wince(model: Node3D) -> void:
	if not is_instance_valid(model):
		return
	if model.has_meta("wince"):
		model.get_meta("wince").kill()
	var tween := model.create_tween()
	model.set_meta("wince",tween)
	for part in model.find_children("*","MeshInstance3D",true,false):
		var label := String(part.name).to_lower()
		if "glint" in label:
			part.hide()
			tween.parallel().tween_callback(part.show).set_delay(.18)
		elif label.begins_with("iris") or "dark eye" in label:
			if not part.has_meta("rest"):
				part.set_meta("rest",part.transform)
			var rest: Transform3D = part.get_meta("rest")
			var centre: Vector3 = rest * part.get_aabb().get_center()
			var pinch := Basis(Vector3.FORWARD,signf(centre.x)*.4).scaled(Vector3(1.22,.28,1.12))
			part.transform = Transform3D(pinch,centre-pinch*centre)*rest
			tween.parallel().tween_property(part,"transform",rest,.09).set_delay(.12)
	tween.parallel().tween_interval(.22)

static func burst(target: Node3D, point: Vector3, color: Color, broken: bool, kind := 0) -> void:
	var audio := target.get_tree().get_first_node_in_group("soundscape")
	if audio:
		audio.impact(2 if broken else kind)
	var sparks := CPUParticles3D.new()
	sparks.name = "ToyBurst"
	sparks.amount = 24 if broken else 9
	sparks.lifetime = .48 if broken else .29
	sparks.one_shot = true
	sparks.explosiveness = 1.
	sparks.spread = 105
	var up := target.global_basis.y.normalized()
	sparks.direction = up
	sparks.gravity = -up*11.
	sparks.initial_velocity_min = 2.
	sparks.initial_velocity_max = 7. if broken else 4.
	sparks.angular_velocity_max = 520.
	sparks.angular_velocity_min = -520.
	sparks.scale_amount_min = .55
	sparks.scale_amount_max = 1.6 if broken else 1.
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE,color,Color(color,0.)])
	fade.offsets = PackedFloat32Array([0.,.32,1.])
	sparks.color_ramp = fade
	var star := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	star.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
	for i in 10:
		star.surface_add_vertex(Vector3.ZERO)
		for j in [i,i+1]:
			star.surface_add_vertex(Vector3.UP.rotated(Vector3.BACK,j*PI/5.)*(.14 if j%2==0 else .061))
	star.surface_end()
	sparks.mesh = star
	target.get_parent().add_child(sparks)
	sparks.global_position = point
	sparks.finished.connect(sparks.queue_free)
	sparks.restart()
