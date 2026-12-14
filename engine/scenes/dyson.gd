extends "res://scenes/base.gd"
## A star being enclosed by a megastructure. Params: fill (0..1 start, end), dimming (bool), r, az, el.

const N := 640
const SHELL_R := 4.0

var star: MeshInstance3D
var star_mat: ShaderMaterial
var halo: MeshInstance3D
var halo_mat: ShaderMaterial
var panels: MultiMeshInstance3D
var f0 := 0.1
var f1 := 0.95
var dimming := false


func build() -> void:
	add_sky(2200)
	dimming = bool(params.get("dimming", false))
	var fl = params.get("fill", [0.1, 0.95])
	if fl is Array and fl.size() >= 2:
		f0 = float(fl[0])
		f1 = float(fl[1])
	star = MeshInstance3D.new()
	star.mesh = U.sphere(1.1, 64)
	star_mat = U.mat("star", {"core_col": Vector3(1.0, 0.92, 0.65), "edge_col": Vector3(1.0, 0.6, 0.25), "intensity": 1.6})
	star.material_override = star_mat
	add_child(star)
	halo = U.glow(Color(1.0, 0.85, 0.55), 13.0, 1.4, 2.2)
	halo_mat = halo.material_override
	add_child(halo)

	var light := OmniLight3D.new()
	light.light_energy = 8.0
	light.omni_range = 30.0
	light.light_color = Color(1.0, 0.9, 0.7)
	add_child(light)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.4, 0.55, 1.0)
	rim.light_energy = 0.7
	rim.rotation_degrees = Vector3(-20.0, 140.0, 0.0)
	add_child(rim)
	env.ambient_light_color = Color(0.05, 0.06, 0.1)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 1.0, 0.07)
	mm.mesh = bm
	mm.instance_count = N
	var order: Array = range(N)
	order.shuffle()
	var ga := PI * (3.0 - sqrt(5.0))
	for slot in N:
		var i: int = order[slot]
		var y := 1.0 - 2.0 * (float(i) + 0.5) / float(N)
		var rad := sqrt(maxf(0.0, 1.0 - y * y))
		var th := ga * float(i)
		var d := Vector3(cos(th) * rad, y, sin(th) * rad)
		var up := Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT
		var b := Basis.looking_at(d, up) * Basis.from_scale(Vector3(0.52, 0.52, 1.0))
		mm.set_instance_transform(slot, Transform3D(b, d * SHELL_R))
	panels = MultiMeshInstance3D.new()
	panels.multimesh = mm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.1, 0.11, 0.14)
	sm.metallic = 0.85
	sm.roughness = 0.32
	panels.material_override = sm
	add_child(panels)
	env.glow_intensity = 1.0


func update(t: float) -> void:
	var k := clampf(t / dur, 0.0, 1.0)
	panels.multimesh.visible_instance_count = int(N * lerpf(f0, f1, k))
	var dim := 1.0
	if dimming:
		dim = 1.0 - 0.45 * clampf(0.5 + 0.9 * sin(t * 4.0) * sin(t * 1.7 + 0.8), 0.0, 1.0)
	star_mat.set_shader_parameter("time", t)
	star_mat.set_shader_parameter("intensity", 1.6 * dim)
	halo_mat.set_shader_parameter("intensity", 1.4 * dim)
	orbit(Vector3(0, -1.0, 0), sweep("r", 20.0, 13.0, t), sweep("az", 0.0, 80.0, t), sweep("el", 15.0, 25.0, t))
	follow()
