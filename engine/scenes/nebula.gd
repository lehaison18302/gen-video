extends "res://scenes/base.gd"
## Gas & dust scenes. Params: style = "fly" | "pillars" | "shell" | "grain", palette, r, az, el, z.

var style := "fly"
var field: MultiMeshInstance3D
var pulsar: MeshInstance3D
var grain: MeshInstance3D
var rocks: Array = []
var rock_vel: Array = []
var rock_base: Array = []
var holder: Node3D


func build() -> void:
	style = str(params.get("style", "fly"))
	add_sky(1800)
	holder = Node3D.new()
	add_child(holder)
	match style:
		"pillars":
			_build_pillars()
		"shell":
			_build_shell()
		"grain":
			_build_grain()
		_:
			_build_fly()
	env.glow_intensity = 1.0


func _build_fly() -> void:
	var pal := palette([Color(0.55, 0.2, 0.85), Color(0.2, 0.45, 1.0), Color(1.0, 0.4, 0.2)])
	var n := 650
	field = U.sprite_field(n, 1.0)
	holder.add_child(field)
	var mm := field.multimesh
	for i in n:
		var p := Vector3(rng.randf_range(-34.0, 34.0), rng.randf_range(-24.0, 24.0), rng.randf_range(0.0, 170.0))
		var k := clampf(0.5 + 0.5 * sin(p.x * 0.07 + p.z * 0.045 + p.y * 0.09), 0.0, 1.0)
		var c: Color = (pal[0] as Color).lerp(pal[1], k)
		if rng.randf() < 0.28:
			c = (pal[2] as Color).lerp(c, 0.35)
		c.a = rng.randf_range(0.05, 0.15)
		U.put(mm, i, p, rng.randf_range(10.0, 26.0), c, rng.randf() * TAU)
	for i in 14:
		var g := U.glow(Color(0.8, 0.9, 1.0), rng.randf_range(1.5, 3.5), 1.2, 3.0)
		g.position = Vector3(rng.randf_range(-20.0, 20.0), rng.randf_range(-14.0, 14.0), rng.randf_range(8.0, 160.0))
		holder.add_child(g)


func _build_pillars() -> void:
	var n_per := 260
	var xs := [-7.5, 1.0, 9.0]
	var hs := [17.0, 23.0, 13.0]
	field = U.sprite_field(n_per * 3 + 140, 1.0)
	holder.add_child(field)
	var mm := field.multimesh
	var idx := 0
	for j in 3:
		var bx: float = xs[j]
		var h: float = hs[j]
		var bz := rng.randf_range(-2.0, 2.0)
		for i in n_per:
			var y := rng.randf() * h
			var w := lerpf(3.2, 1.3, y / h) + 0.7 * sin(y * 0.7 + float(j))
			var x := bx + rng.randfn(0.0, w * 0.33) + 0.9 * sin(y * 0.3 + float(j) * 2.0)
			var z := bz + rng.randfn(0.0, w * 0.33)
			var top := smoothstep(0.78, 1.0, y / h)
			var c := Color(0.62, 0.26, 0.1).lerp(Color(1.0, 0.62, 0.25), top)
			c.a = rng.randf_range(0.10, 0.2)
			U.put(mm, idx, Vector3(x, y - 12.0, z), rng.randf_range(2.4, 4.8) * (w / 3.0), c, rng.randf() * TAU)
			idx += 1
		var g := U.glow(Color(1.0, 0.8, 0.5), 3.0, 1.4, 2.2)
		g.position = Vector3(bx, h - 11.5, bz + 1.0)
		holder.add_child(g)
	while idx < mm.instance_count:
		var p := Vector3(rng.randf_range(-40.0, 40.0), rng.randf_range(-20.0, 30.0), rng.randf_range(-40.0, -22.0))
		var c2 := Color(0.15, 0.4, 0.75)
		c2.a = rng.randf_range(0.05, 0.1)
		U.put(mm, idx, p, rng.randf_range(24.0, 44.0), c2, rng.randf() * TAU)
		idx += 1


func _build_shell() -> void:
	var n := 900
	field = U.sprite_field(n, 1.0)
	holder.add_child(field)
	var mm := field.multimesh
	for i in n:
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var rr := 9.0 + rng.randfn(0.0, 1.3)
		var c := Color(1.0, 0.32, 0.18) if rng.randf() < 0.7 else Color(0.25, 0.7, 1.0)
		c.a = rng.randf_range(0.07, 0.2)
		U.put(mm, i, d * rr, rng.randf_range(1.2, 3.2), c, rng.randf() * TAU)
	var inner := U.glow(Color(0.35, 0.55, 1.0), 14.0, 0.7, 2.0)
	holder.add_child(inner)
	pulsar = U.glow(Color(0.9, 0.95, 1.0), 3.0, 2.0, 2.5)
	holder.add_child(pulsar)


func _rock(radius: float, seed_v: int) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 32
	sm.rings = 16
	var arrays := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	nz.frequency = 0.9
	nz.fractal_octaves = 4
	for i in verts.size():
		var v := verts[i]
		var d := 1.0 + 0.38 * nz.get_noise_3dv(v * 1.6) + 0.1 * nz.get_noise_3dv(v * 5.0)
		verts[i] = v * d * radius
	arrays[Mesh.ARRAY_VERTEX] = verts
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func _build_grain() -> void:
	var rmat := U.mat("rock", {"tint": Vector3(0.42, 0.34, 0.3)})
	grain = MeshInstance3D.new()
	grain.mesh = _rock(2.2, 3)
	grain.material_override = rmat
	holder.add_child(grain)
	for i in 26:
		var mi := MeshInstance3D.new()
		mi.mesh = _rock(rng.randf_range(0.08, 0.3), 10 + i)
		mi.material_override = rmat
		mi.position = Vector3(rng.randf_range(-9.0, 9.0), rng.randf_range(-14.0, 14.0), rng.randf_range(-12.0, 6.0))
		holder.add_child(mi)
		rocks.append(mi)
		rock_base.append(mi.position)
		rock_vel.append(Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.2, 0.9), rng.randf_range(-0.1, 0.1)))
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.light_energy = 2.2
	sun.rotation_degrees = Vector3(-25.0, 50.0, 0.0)
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.4, 0.55, 1.0)
	rim.light_energy = 0.8
	rim.rotation_degrees = Vector3(20.0, -130.0, 0.0)
	add_child(rim)
	env.ambient_light_color = Color(0.1, 0.11, 0.18)
	env.ambient_light_energy = 1.0
	# faint haze behind
	var haze := U.sprite_field(40, 1.0)
	add_child(haze)
	for i in 40:
		var c := Color(0.5, 0.3, 0.7).lerp(Color(0.2, 0.4, 0.9), rng.randf())
		c.a = rng.randf_range(0.04, 0.09)
		U.put(haze.multimesh, i, Vector3(rng.randf_range(-30.0, 30.0), rng.randf_range(-30.0, 30.0), rng.randf_range(-70.0, -30.0)), rng.randf_range(25.0, 50.0), c, rng.randf() * TAU)


func update(t: float) -> void:
	match style:
		"pillars":
			orbit(Vector3(0, 0, 0), sweep("r", 44.0, 30.0, t), sweep("az", -100.0, -80.0, t), sweep("el", 4.0, 8.0, t))
		"shell":
			holder.rotation.y = t * 0.12
			pulsar.scale = Vector3.ONE * (3.0 + 0.8 * sin(t * 40.0))
			orbit(Vector3.ZERO, sweep("r", 34.0, 22.0, t), sweep("az", 0.0, 50.0, t), sweep("el", 20.0, 30.0, t))
		"grain":
			grain.rotation = Vector3(t * 0.25, t * 0.4, 0.0)
			for i in rocks.size():
				var mi: MeshInstance3D = rocks[i]
				var v: Vector3 = rock_vel[i]
				mi.position = rock_base[i] + v * t
				mi.rotation = Vector3(0.3, 0.6, 0.0) * t * (1.0 + float(i % 3))
			var rr := sweep("r", 12.0, 6.5, t)
			orbit(Vector3.ZERO, rr, sweep("az", 0.0, 70.0, t), sweep("el", 12.0, 22.0, t))
		_:
			var z := sweep("z", 0.0, 120.0, t)
			var pos := Vector3(sin(t * 0.4) * 2.5, cos(t * 0.3) * 1.5, z)
			var tgt := Vector3(sin(t * 0.2 + 1.0) * 4.0, cos(t * 0.17) * 2.0, z + 14.0)
			cam.look_at_from_position(pos, tgt, Vector3.UP)
	follow()
