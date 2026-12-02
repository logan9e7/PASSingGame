class_name PlaygroundArena
extends Node3D

const Rules = preload("res://scripts/core/round_rules.gd")
var _materials: Dictionary = {}
var _textures: Dictionary = {}

func _ready() -> void:
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("a5d0db")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("f5e8d7")
	settings.ambient_light_energy = 0.36
	environment.environment = settings
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -30, 0)
	sun.light_color = Color("ffe8cd")
	sun.light_energy = 0.68
	sun.light_angular_distance = 2.0
	sun.shadow_blur = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 65
	add_child(sun)
	# Shadowless fill approximates warm courtyard bounce on Compatibility/mobile.
	var bounce := DirectionalLight3D.new()
	bounce.rotation_degrees = Vector3(-24, 145, 0)
	bounce.light_color = Color("ffd7ad")
	bounce.light_energy = 0.10
	add_child(bounce)
	# Dust court, terracotta walking loop and generous clear central chase lanes.
	box(Vector3(0, -0.25, 0), Vector3(110, 0.4, 110), Color("b79d79"))
	box(Vector3(0, -0.025, 0), Vector3(40, 0.05, 40), Color("b98162"))
	box(Vector3(0, 0.01, 0), Vector3(34.4, 0.05, 34.4), Color("cfad86"))
	for side in [-1, 1]:
		box(Vector3(side * 18.5, 0.01, 0), Vector3(2.7, 0.05, 39), Color("b77e62"))
		box(Vector3(0, 0.01, side * 18.5), Vector3(39, 0.05, 2.7), Color("b77e62"))
		box(Vector3(side * 17, 0.065, 0), Vector3(0.13, 0.02, 34), Color("f4ce4c"))
		box(Vector3(0, 0.065, side * 17), Vector3(34, 0.02, 0.13), Color("f4ce4c"))
		# Physical wall outside the elimination line, with a clear gate opening.
		for n in [-1, 1]:
			box(Vector3(n * 12, 0.85, side * 20.5), Vector3(15, 1.7, 0.4), Color("e7d2b2"))
			box(Vector3(side * 20.5, 0.85, n * 12), Vector3(0.4, 1.7, 15), Color("e7d2b2"))
	for o in Rules.OBSTACLES:
		if o.kind == "bench":
			_bench(Vector3(o.p.x, 0, o.p.y))
			continue
		var at := Vector3(o.p.x, o.top * 0.5, o.p.y)
		var size := Vector3(o.half.x * 2, o.top, o.half.y * 2)
		box(at, size, Color("d9c4a0") if o.kind != "step" else Color("c18b65"))
		box(Vector3(o.p.x, o.top - 0.04, o.p.y), Vector3(size.x + 0.06, 0.08, size.z + 0.06), Color("bd7c61"))
		_solid_box(at, size)
		if o.kind == "planter":
			box(Vector3(o.p.x, o.top + 0.005, o.p.y), Vector3(size.x - 0.25, 0.02, size.z - 0.25), Color("6d6841"))
			for i in range(7):
				var p := Vector3(o.p.x - 1.2 + i * 0.4, o.top + 0.15, o.p.y)
				_sphere(p, Vector3(0.28, 0.25, 0.3), Color("6b954d"))
				_sphere(p + Vector3(0, 0.12, 0.06), Vector3(0.08, 0.08, 0.08), Color("edb8b0") if i % 2 else Color("eecb72"))
	_banyan(Vector3(-12, 0, -11))
	# Chalk cricket creases and hopscotch add childhood context without clutter.
	for z in [-4.5, 4.5]:
		box(Vector3(0, 0.065, z), Vector3(3.1, 0.015, 0.065), Color("eee0c7"))
		for x in [-1.3, 1.3]:
			box(Vector3(x, 0.065, z + 0.5), Vector3(0.06, 0.015, 1.1), Color("eee0c7"))
	for i in range(6):
		var x: float = -3.6 + (0.45 if i % 2 else 0)
		var z := 6.0 + i * 0.7
		for side in [-1, 1]:
			box(Vector3(x + side * 0.42, 0.065, z), Vector3(0.035, 0.015, 0.7), Color("eee0c7"))
			box(Vector3(x, 0.065, z + side * 0.35), Vector3(0.88, 0.015, 0.035), Color("eee0c7"))
	var palette := [Color("dfac96"), Color("e1cb90"), Color("a8bcb2"), Color("c7b3c6"), Color("a9c5cc")]
	for side in [-1, 1]:
		for i in range(4):
			var along := -17.0 + i * 11.5
			_building(Vector3(along, 0, side * 26), 0.0 if side == -1 else PI, palette[(i + (1 if side == 1 else 0)) % 5], i)
			_building(Vector3(side * 26, 0, along), PI * 0.5 if side == -1 else -PI * 0.5, palette[(i + 2) % 5], i + 1)
	for x in [-19.0, 19.0]:
		for z in [-16.0, 0.0, 16.0]:
			_pot(Vector3(x, 0, z))
	var sign := Label3D.new()
	sign.text = "SHANTI COURT\nPLAY TOGETHER"
	sign.position = Vector3(0, 2.9, -20.6)
	sign.font_size = 64
	sign.pixel_size = 0.008
	sign.modulate = Color("f7ead3")
	add_child(sign)
	box(Vector3(0, 2.9, -20.8), Vector3(5.5, 1.4, 0.2), Color("405c57"))
	_batch_geometry()

func material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.9
		var surface := "foliage" if color.g > color.r * 1.1 and color.g > color.b * 1.12 else "paving" if color in [Color("b98162"), Color("b77e62"), Color("bd7c61")] else "dust" if color in [Color("b79d79"), Color("cfad86")] else ""
		if not surface.is_empty():
			mat.albedo_texture = surface_texture(surface)
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3.ONE * (1.4 if surface == "foliage" else 0.6)
		_materials[key] = mat
	return _materials[key]

func mesh_at(shape: Mesh, at: Vector3, color: Color, rotation_y: float = 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material(color)
	node.position = at
	node.rotation.y = rotation_y
	add_child(node)
	return node

func box(at: Vector3, size: Vector3, color: Color, angle: float = 0.0) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return mesh_at(shape, at, color, angle)

func _sphere(at: Vector3, size: Vector3, color: Color) -> void:
	var shape := SphereMesh.new()
	shape.radius = 1
	shape.height = 2
	shape.radial_segments = 12
	shape.rings = 6
	var node := mesh_at(shape, at, color)
	node.scale = size

func _cylinder(at: Vector3, radius: float, height: float, color: Color) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = radius * 0.85
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = 12
	mesh_at(shape, at, color)

func _solid_box(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _bench(at: Vector3) -> void:
	for y in [0.48, 0.69, 0.85]:
		box(at + Vector3(0, y, 0.25 if y > 0.5 else 0), Vector3(2.7, 0.13, 0.13 if y > 0.5 else 0.7), Color("986b4f"))
	for x in [-1.0, 1.0]:
		box(at + Vector3(x, 0.25, 0), Vector3(0.09, 0.5, 0.65), Color("405c57"))
	_solid_box(at + Vector3(0, 0.45, 0), Vector3(2.7, 0.9, 0.86))

func _banyan(at: Vector3) -> void:
	_cylinder(at + Vector3(0, 2.3, 0), 0.65, 4.6, Color("81634c"))
	for i in range(9):
		var a := i * TAU / 9
		var p := at + Vector3(cos(a) * 2.1, 4.8 + sin(i) * 0.4, sin(a) * 2.1)
		_sphere(p, Vector3(2.3, 1.5, 2.0), Color("64874e") if i % 2 else Color("789853"))
	_sphere(at + Vector3(0, 5.7, 0), Vector3(2.6, 1.3, 2.4), Color("7c9b57"))
	var body := StaticBody3D.new()
	body.position = at + Vector3(0, 2, 0)
	var shape := CylinderShape3D.new()
	shape.radius = 0.65
	shape.height = 4
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _pot(at: Vector3) -> void:
	_cylinder(at + Vector3(0, 0.27, 0), 0.3, 0.55, Color("b77656"))
	for i in range(3):
		_sphere(at + Vector3(sin(i * 2) * 0.2, 0.65 + i * 0.13, cos(i * 2) * 0.2), Vector3(0.3, 0.32, 0.25), Color("668556"))

func _building(origin: Vector3, angle: float, tint: Color, variant: int) -> void:
	var basis := Basis(Vector3.UP, angle)
	var floors := 3 + variant % 2
	box(origin + Vector3(0, floors * 1.6, 0), Vector3(10.6, floors * 3.2, 7), tint, angle)
	box(origin + Vector3(0, floors * 3.2 + 0.16, 0), Vector3(11, 0.32, 7.4), Color("e6d4b5"), angle)
	for floor_index in range(floors):
		var y := 1.5 + floor_index * 3.2
		for x in [-3.3, 0.0, 3.3]:
			var p := origin + basis * Vector3(x, y, 3.55)
			box(p, Vector3(1.5, 1.9, 0.12), Color("e9d7b8"), angle)
			box(p + basis * Vector3(0, 0, 0.09), Vector3(1.28, 1.65, 0.08), Color("55777e"), angle)
			box(p + basis * Vector3(0, 0, 0.14), Vector3(0.06, 1.65, 0.03), Color("e0c8a5"), angle)
			if floor_index > 0:
				box(p + basis * Vector3(0, -0.85, 0.55), Vector3(2.0, 0.16, 1.15), Color("e7d1b1"), angle)
				for rail in range(5):
					box(p + basis * Vector3(-0.8 + rail * 0.4, -0.38, 1.08), Vector3(0.045, 0.8, 0.05), Color("455f61"), angle)
				box(p + basis * Vector3(0, 0.03, 1.08), Vector3(1.9, 0.05, 0.05), Color("455f61"), angle)
				box(p + basis * Vector3(0.38, -0.58, 1.13), Vector3(0.5, 0.6, 0.06), Color("d7aa99") if variant % 2 else Color("a7bdb8"), angle)

func _batch_geometry() -> void:
	# One static mesh per material, avoiding hundreds of building draw calls.
	var batches := {}
	for child in get_children():
		if not child is MeshInstance3D:
			continue
		var key: String = child.material_override.resource_name + str(child.material_override.get_instance_id())
		if not batches.has(key):
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surface.set_material(child.material_override)
			batches[key] = surface
		batches[key].append_from(child.mesh, 0, child.transform)
		child.hide()
		child.queue_free()
	for surface in batches.values():
		var combined := MeshInstance3D.new()
		combined.mesh = surface.commit()
		add_child(combined)

# Small original seeded textures are generated once and shared across props.
# No external assets, asynchronous noise jobs, or per-frame texture uploads.
func surface_texture(surface: String) -> ImageTexture:
	if _textures.has(surface):
		return _textures[surface]
	var image := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 107 if surface == "grass" else 211 if surface == "paving" else 313
	for y in range(128):
		for x in range(128):
			var value := rng.randf_range(0.83, 1.0)
			if surface == "paving" and (y % 32 < 2 or (x + (16 if (y / 32) % 2 == 0 else 0)) % 32 < 2):
				value = 0.68
			elif surface == "foliage":
				value = 0.78 + sin(float(x) * 0.31) * sin(float(y) * 0.31) * 0.12 + rng.randf() * 0.1
			image.set_pixel(x, y, Color(value, value, value))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	_textures[surface] = texture
	return texture
