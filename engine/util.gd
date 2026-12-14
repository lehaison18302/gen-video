extends RefCounted
## Shared builders for the procedural space scenes.

static var res_scale: float = 1.0
static var _cloud: ImageTexture = null
static var _shaders: Dictionary = {}


static func sh(shader_name: String) -> Shader:
	if not _shaders.has(shader_name):
		_shaders[shader_name] = load("res://shaders/%s.gdshader" % shader_name)
	return _shaders[shader_name]


static func mat(shader_name: String, params: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh(shader_name)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


static func v3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


static func sphere(radius: float, segs: int = 64) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = segs
	s.rings = maxi(segs / 2, 8)
	return s


static func cloud_tex() -> ImageTexture:
	if _cloud != null:
		return _cloud
	var sz := 128
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.035
	n.fractal_octaves = 4
	n.seed = 7
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := sz * 0.5
	for y in sz:
		for x in sz:
			var d := Vector2(x - half, y - half).length() / half
			var fall := clampf(1.0 - d, 0.0, 1.0)
			fall = fall * fall * (3.0 - 2.0 * fall)
			var v := n.get_noise_2d(x, y) * 0.5 + 0.5
			var val := fall * lerpf(0.35, 1.0, v)
			img.set_pixel(x, y, Color(val, val, val, 1.0))
	_cloud = ImageTexture.create_from_image(img)
	return _cloud


## pos: points, col: rgb tint, alpha = size in 0..1 (multiplied by size_px).
static func point_cloud(pos: PackedVector3Array, col: PackedColorArray, size_px: float) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_COLOR] = col
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat("stars", {"size_max": size_px * res_scale})
	mi.custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
	return mi


static func star_sky(count: int, radius: float, seed_v: int, size_px: float = 6.0) -> MeshInstance3D:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	for i in count:
		var d := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized()
		pos.append(d * radius)
		var b := pow(r.randf(), 3.0)
		var c := Color(0.75, 0.85, 1.0).lerp(Color(1.0, 0.85, 0.65), r.randf())
		var br := 0.35 + 0.65 * b
		col.append(Color(c.r * br, c.g * br, c.b * br, 0.12 + 0.88 * b))
	return point_cloud(pos, col, size_px)


static func glow(c: Color, size: float, intensity: float = 1.0, falloff: float = 2.0) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.scale = Vector3(size, size, size)
	mi.material_override = mat("glow", {"col": v3(c), "intensity": intensity, "falloff": falloff})
	return mi


static func sprite_field(count: int, intensity: float = 1.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat("sprite", {"tex": cloud_tex(), "intensity": intensity})
	mmi.custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
	return mmi


static func put(mm: MultiMesh, i: int, pos: Vector3, size: float, c: Color, rot: float = 0.0) -> void:
	mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(size, size, size)), pos))
	mm.set_instance_color(i, c)
	mm.set_instance_custom_data(i, Color(rot, 0.0, 0.0, 0.0))
