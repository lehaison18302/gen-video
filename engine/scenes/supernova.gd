extends "res://scenes/base.gd"
## Star life-and-death scene.
## Params: collapse_at (0..1 of the scene; >=1 keeps the star calm), remnant ("nebula"|"black_hole"),
##         r, az, el (camera), red (0..1 star redness)

const N := 700

var star: MeshInstance3D
var star_mat: ShaderMaterial
var shell: MeshInstance3D
var shell_mat: ShaderMaterial
var flash: MeshInstance3D
var flash_mat: ShaderMaterial
var core: MeshInstance3D
var ring: MeshInstance3D
var ring_mat: ShaderMaterial
var deb: MultiMeshInstance3D
var dirs := PackedVector3Array()
var spd := PackedFloat32Array()
var szs := PackedFloat32Array()
var cols := PackedColorArray()
var remnant := "nebula"
var c0 := 0.4
var c1 := 0.5


func build() -> void:
	remnant = str(params.get("remnant", "nebula"))
	c0 = pf("collapse_at", 0.4)
	c1 = c0 + 0.1
	add_sky()

	star = MeshInstance3D.new()
	star.mesh = U.sphere(1.0, 64)
	star_mat = U.mat("star", {
		"core_col": Vector3(1.0, 0.62, 0.22),
		"edge_col": Vector3(1.0, 0.22, 0.05),
		"intensity": 1.0,
	})
	star.material_override = star_mat
	add_child(star)

	flash = U.glow(Color(1.0, 0.92, 0.75), 1.0, 0.0, 2.0)
	flash_mat = flash.material_override
	add_child(flash)

	shell = MeshInstance3D.new()
	shell.mesh = U.sphere(1.0, 48)
	shell_mat = U.mat("shell", {"col": Vector3(1.0, 0.6, 0.3), "power": 2.2, "alpha": 0.0})
	shell.material_override = shell_mat
	add_child(shell)

	deb = U.sprite_field(N, 1.0)
	add_child(deb)
	var pal := [Color(1.0, 0.35, 0.15), Color(0.9, 0.2, 0.5), Color(0.3, 0.5, 1.0), Color(1.0, 0.75, 0.3)]
	for i in N:
		dirs.append(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized())
		spd.append(rng.randf_range(4.0, 22.0))
		szs.append(rng.randf_range(1.5, 4.5))
		var c: Color = pal[rng.randi() % pal.size()]
		cols.append(c)

	core = MeshInstance3D.new()
	core.mesh = U.sphere(0.5, 32)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color.BLACK
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core.material_override = cm
	add_child(core)
	ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.75
	tm.outer_radius = 1.0
	ring.mesh = tm
	ring_mat = U.mat("star", {"core_col": Vector3(1.0, 0.7, 0.35), "edge_col": Vector3(1.0, 0.4, 0.1), "intensity": 2.0})
	ring.material_override = ring_mat
	add_child(ring)
	env.glow_intensity = 1.0


func update(t: float) -> void:
	var p := t / dur
	var age := maxf(0.0, (p - c1) * dur)
	var bh := remnant == "black_hole"
	var red := pf("red", 1.0)

	# --- star body ---
	star_mat.set_shader_parameter("time", t)
	if p < c0:
		var R := 2.2 * (1.0 + 0.03 * sin(t * 2.5))
		star.scale = Vector3.ONE * R
		star.visible = true
		star_mat.set_shader_parameter("heat", 0.0)
		star_mat.set_shader_parameter("core_col", Vector3(1.0, lerpf(0.8, 0.3, red), lerpf(0.5, 0.08, red)))
		star_mat.set_shader_parameter("edge_col", Vector3(0.85, 0.1, 0.02))
	elif p < c1:
		var k := (p - c0) / (c1 - c0)
		star.scale = Vector3.ONE * lerpf(2.2, 0.15, k * k)
		star.visible = true
		star_mat.set_shader_parameter("heat", k)
	else:
		star.visible = false

	# --- flash ---
	var fi := 0.0
	var fs := 6.0
	if p >= c0 and p < c1:
		var k2 := (p - c0) / (c1 - c0)
		fi = 0.2 + 1.5 * k2 * k2
		fs = 5.0 + 8.0 * k2
	elif p >= c1:
		fi = (0.5 if bh else 5.0) * exp(-age * (4.0 if bh else 2.2))
		fs = 6.0 + (10.0 if bh else 36.0) * (1.0 - exp(-age * 1.5))
	flash_mat.set_shader_parameter("intensity", fi)
	flash.scale = Vector3.ONE * fs

	# --- shockwave ---
	if p >= c1:
		var rr := 0.3 + 24.0 * (1.0 - exp(-age * 0.8))
		shell.scale = Vector3.ONE * rr
		shell.visible = true
		var al := exp(-age * 0.35) * (0.25 if bh else 1.0)
		shell_mat.set_shader_parameter("alpha", al)
	else:
		shell.visible = false

	# --- debris ---
	deb.visible = p >= c1
	if p >= c1:
		var mm := deb.multimesh
		var fade := minf(1.0, age * 3.0) * exp(-age * 0.12) * (0.1 if bh else 0.1)
		for i in N:
			var dist := 0.4 + spd[i] * (1.0 - exp(-age * 0.5))
			var c := cols[i]
			c.a = fade
			U.put(mm, i, dirs[i] * dist, szs[i] * (0.5 + age * 0.22), c, float(i) * 0.37)

	# --- black hole remnant ---
	core.visible = bh and p >= c1
	ring.visible = bh and p >= c1
	if bh and p >= c1:
		var grow := minf(1.0, age * 1.2)
		core.scale = Vector3.ONE * grow
		ring.scale = Vector3(2.4, 0.5, 2.4) * grow
		ring.rotation = Vector3(0.28, t * 1.2, 0.0)
		ring_mat.set_shader_parameter("time", t)

	# --- camera ---
	var r := sweep("r", 10.0, 14.0, t) + age * (0.6 if bh else 1.4)
	orbit(Vector3.ZERO, r, sweep("az", 0.0, 40.0, t), sweep("el", 14.0, 20.0, t))
	follow()
