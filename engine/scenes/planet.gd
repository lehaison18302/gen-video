extends "res://scenes/base.gd"
## Planet close-up. Params: kind ("earth"|"alien"|"ice"), streaks (count of meteors), sun_az,
##                          r, az, el, lift, spin

const KINDS := {
	"earth": {
		"ocean_col": Vector3(0.02, 0.09, 0.3), "land_a": Vector3(0.09, 0.28, 0.1), "land_b": Vector3(0.45, 0.38, 0.24),
		"atmos_col": Vector3(0.3, 0.55, 1.0), "sea_level": 0.52, "cloud_amt": 0.65, "city_amt": 1.0,
	},
	"alien": {
		"ocean_col": Vector3(0.25, 0.05, 0.3), "land_a": Vector3(0.1, 0.45, 0.4), "land_b": Vector3(0.75, 0.35, 0.5),
		"atmos_col": Vector3(0.8, 0.4, 1.0), "sea_level": 0.45, "cloud_amt": 0.35, "city_amt": 0.0,
	},
	"ice": {
		"ocean_col": Vector3(0.45, 0.6, 0.75), "land_a": Vector3(0.8, 0.88, 0.95), "land_b": Vector3(0.95, 0.97, 1.0),
		"atmos_col": Vector3(0.5, 0.8, 1.0), "sea_level": 0.4, "cloud_amt": 0.3, "city_amt": 0.0,
	},
}

var planet: MeshInstance3D
var pmat: ShaderMaterial
var streaks: Array = []
var s_start: Array = []
var s_phase: Array = []
var holder: Node3D


func build() -> void:
	add_sky(2000)
	var kind := str(params.get("kind", "earth"))
	var k: Dictionary = KINDS.get(kind, KINDS["earth"])
	var sa := deg_to_rad(pf("sun_az", 40.0))
	var sun := Vector3(cos(sa), 0.25, sin(sa)).normalized()
	holder = Node3D.new()
	add_child(holder)
	planet = MeshInstance3D.new()
	planet.mesh = U.sphere(2.0, 96)
	pmat = U.mat("planet", {"sun_dir": sun, "seed": rng.randf_range(1.0, 50.0)})
	for key in k:
		pmat.set_shader_parameter(key, k[key])
	planet.material_override = pmat
	holder.add_child(planet)

	var atm := MeshInstance3D.new()
	atm.mesh = U.sphere(2.12, 64)
	var ac: Vector3 = k["atmos_col"]
	atm.material_override = U.mat("shell", {"col": ac, "power": 3.2, "alpha": 0.9, "gain": 0.8})
	holder.add_child(atm)

	var sg := U.glow(Color(1.0, 0.95, 0.85), 40.0, 1.2, 3.0)
	sg.position = sun * 70.0
	add_child(sg)

	var n := int(pf("streaks", 0.0))
	for i in n:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.025, 0.025, 1.4)
		mi.mesh = bm
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.albedo_color = Color(1.0, 0.75, 0.4).lerp(Color(1.0, 1.0, 0.9), rng.randf())
		mi.material_override = sm
		add_child(mi)
		streaks.append(mi)
		s_start.append(Vector3(rng.randfn(), rng.randf_range(0.2, 1.4), rng.randfn()).normalized() * rng.randf_range(7.0, 10.0))
		s_phase.append(rng.randf())
	env.glow_intensity = 0.9


func update(t: float) -> void:
	pmat.set_shader_parameter("time", t)
	planet.rotation.y = t * pf("spin", 0.12)
	for i in streaks.size():
		var u := fposmod(t * 0.55 + float(s_phase[i]), 1.0)
		var a: Vector3 = s_start[i]
		var b: Vector3 = a.normalized() * 2.05
		var pos := a.lerp(b, u)
		var mi: MeshInstance3D = streaks[i]
		mi.visible = u < 0.97
		if mi.visible:
			mi.look_at_from_position(pos, b, Vector3.UP)
			mi.scale = Vector3(1, 1, clampf(u * 6.0, 0.1, 1.0))
	var r := sweep("r", 10.0, 7.0, t)
	orbit(Vector3(0, -pf("lift", 0.9), 0), r, sweep("az", -30.0, 5.0, t), sweep("el", 12.0, 8.0, t))
	follow()
