extends Node3D
## Independent F6 lighting and print proofs. No gameplay scene reads this script.
@export_range(1,20) var look := 1
# Name, sky, floor, key, ink, shadow, paper, line px, bands, saturation,
# pattern (plain/dot/hatch/dither/scanline/grain/neon), pixel size, tone mix, ink strength.
const LOOKS := [
	["Jelly Pop","669ae9","36c1a6","fff6db","27143b","352859","ffe3ab",3,5,1.23,0,1,.04,1],
	["Newsstand","f4ba4a","e9554e","ffe8ae","231932","471d34","fff4c1",5,4,1.1,1,1,.09,1],
	["Sea Glass","96d8e1","5c9aa9","d5fff6","195968","244757","baf3dc",2,8,.82,0,1,.18,.65],
	["Carbon Copy","e7dcc3","65584f","fff4dd","160f1e","120e16","fcebcf",4,4,0,2,1,.74,1],
	["After Hours","181040","522e91","f477ff","53ebf4","2b114e","fd4cce",3,6,1.45,6,1,.06,.76],
	["Peach Sorbet","ffb8a5","e994a2","ffe4c4","a84b63","8a4457","ffddb5",2,9,.84,0,1,.18,.72],
	["Pocket Arcade","46469c","309b91","e2fdd2","1e113d","23104a","ffc84d",6,4,1.25,3,6,.04,1],
	["Midnight Stamp","172e55","30577e","a8ccff","11223e","03162d","72eff2",3,5,.38,1,1,.57,.94],
	["Pulp Western","ea7c34","b5482c","ffb15b","411b23","420e19","ffcb64",4,3,.8,2,1,.16,.94],
	["Milk Candy","f9d6fb","7ed5de","fffcf4","ffedca","c9a8ed","fcfff7",3,7,1,0,1,.16,.93],
	["Woodblock","638b98","e2ae64","ffdda0","2b2530","472335","ffc268",6,3,.78,5,1,.14,1],
	["Laser Tag","150b35","193c74","53edff","ff55af","161449","59cdff",3,5,1.35,4,1,.025,.92],
	["Matcha","c2d786","56894b","f6ffa7","253c35","173b39","fff2b2",2,5,.6,5,1,.14,.86],
	["Firefly","292431","45403e","ffbf4b","ffa02e","391225","fec14f",2,4,1.3,6,1,.02,.8],
	["Stencil","e65058","263450","ffffff","16142c","121025","ff5967",6,2,.12,0,1,.95,1],
	["Blue Riso","4760d0","5689b8","ffdaf1","202054","201076","ff91a3",4,4,.56,1,1,.45,.92],
	["Plush Toy","aed4fd","94c2a0","fff1d9","33253a","475585","ffd4ab",1,18,.97,0,1,.04,0],
	["Pocket Moss","abb74b","536536","f9f8ae","102927","152a23","dde574",5,4,0,3,5,.86,1],
	["Hot Sauce","ef4338","53376c","ff8367","290d2d","4d1731","ffa54b",5,4,1.55,0,1,.04,1],
	["Sunday Strip","79c4f0","fff0b3","fff9ef","25213e","2b335f","ffe4c6",4,5,1.05,2,1,.05,.94]
]

func _ready() -> void:
	var spec: Array = LOOKS[look-1]
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(spec[1])
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(spec[1]).lerp(Color.WHITE,.38)
	env.ambient_light_energy = .63
	env.glow_enabled = spec[10] == 6
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var light := DirectionalLight3D.new()
	add_child(light)
	light.position = Vector3(-4,7,5)
	light.look_at(Vector3.ZERO)
	light.light_color = Color(spec[3])
	light.light_energy = 1.68
	light.shadow_enabled = true
	var camera := Camera3D.new()
	add_child(camera)
	camera.fov = 41
	camera.position = Vector3(0,3.23,9.54)
	camera.look_at(Vector3(0,1.64,0))
	camera.make_current()
	var overlay := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2,2)
	overlay.mesh = quad
	overlay.position.z = -1
	overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scenes/art_lab/proof.gdshader")
	var keys := ["ink","shade","paper","width","bands","saturation","pattern","pixels","mix_tone","outlines"]
	for i in keys.size():
		mat.set_shader_parameter(keys[i],Color(spec[i+4]) if i<3 else float(spec[i+4]))
	overlay.material_override = mat
	camera.add_child(overlay)
	_prop("items/velvet",Vector3(-.39,0,-.8),3.95,-.14)
	_prop("campaign/jellybug",Vector3(-2.95,0,1.05),1.95,.3)
	_prop("campaign/pincher",Vector3(3.03,0,.94),1.8,-.27)
	_prop("items/slot_machine",Vector3(-4.3,0,-2.5),3.42,.5)
	_prop("items/biscuit_bank",Vector3(4.24,0,-2.5),3.42,-.5)
	_prop("campaign/paw",Vector3(4.075,1.90,-1.86),.78,-.5)
	var dog = preload("res://scenes/mascot/mascot_dog.tscn").instantiate()
	dog.animate = false
	dog.target_height = 1.62
	dog.rotation.y = PI-.39
	dog.position = Vector3(-.02,0,1.63)
	add_child(dog)
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = 9
	floor_mesh.bottom_radius = 9
	floor_mesh.height = .3
	_shape(floor_mesh,Vector3(0,-.15,0),spec[2])
	for i in 6:
		var bubble := SphereMesh.new()
		bubble.radial_segments = 10
		bubble.rings = 6
		bubble.radius = [1.4,.55,1.2,1.9,.48,.85][i]
		bubble.height = bubble.radius*2
		_shape(bubble,Vector3([-8.,-5.,-3.4,3.6,5.4,7.7][i],[5.2,5.65,3.5,4.7,3.,5.4][i],-7),[spec[6],spec[4],spec[2]][i%3])
	var hoop := TorusMesh.new()
	hoop.inner_radius = 2.91
	hoop.outer_radius = 3.17
	hoop.rings = 36
	hoop.ring_segments = 6
	_shape(hoop,Vector3(0,1.08,-4.8),spec[6]).rotation.x = PI/2

func _prop(path: String, at: Vector3, height: float, yaw: float) -> void:
	var model = load("res://assets/"+path+".glb").instantiate()
	var bounds := RoomEconomy.model_bounds(model)
	var size := height/bounds.size.y
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.add_child(model)
	model.position -= Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	pivot.scale = Vector3.ONE * size
	pivot.rotation.y = PI+yaw
	pivot.position = at

func _shape(shape: Mesh, at: Vector3, tint: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(tint)
	paint.roughness = .94
	node.mesh = shape
	node.material_override = paint
	node.position = at
	add_child(node)
	return node
