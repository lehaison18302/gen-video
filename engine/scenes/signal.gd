extends "res://scenes/base.gd"
## Radio signal travelling across space. Params: col (rgb), speed, dir ("up"), r.

const RINGS := 6

var rings: Array = []
var ring_mats: Array = []
var packet: MeshInstance3D
var target: MeshInstance3D
var src: MeshInstance3D
var tint := Color(0.35, 0.85, 1.0)
const ORIGIN := Vector3(0, -8.0, 0)


func build() -> void:
	add_sky(2400)
	var c = params.get("col", null)
	if c is Array and c.size() >= 3:
		tint = Color(float(c[0]), float(c[1]), float(c[2]))
	for i in RINGS:
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		var m := U.mat("ring", {"col": U.v3(tint), "radius": 0.2, "width": 0.025})
		mi.material_override = m
		mi.position = ORIGIN
		add_child(mi)
		rings.append(mi)
		ring_mats.append(m)
	src = U.glow(Color(1.0, 1.0, 1.0), 2.4, 2.0, 2.0)
	src.position = ORIGIN
	add_child(src)
	packet = U.glow(tint, 3.0, 2.0, 2.5)
	add_child(packet)
	target = U.glow(Color(1.0, 0.9, 0.7), 26.0, 1.2, 2.5)
	target.position = Vector3(2.0, 34.0, -80.0)
	add_child(target)
	# a few distant "suns" to give depth
	for i in 5:
		var g := U.glow(Color(0.8, 0.85, 1.0), rng.randf_range(3.0, 8.0), 0.9, 3.0)
		g.position = Vector3(rng.randf_range(-40.0, 40.0), rng.randf_range(0.0, 60.0), rng.randf_range(-150.0, -60.0))
		add_child(g)
	env.glow_intensity = 1.2


func update(t: float) -> void:
	var spd := pf("speed", 0.28)
	var max_r := 36.0
	for i in RINGS:
		var u := fposmod(t * spd + float(i) / float(RINGS), 1.0)
		var mi: MeshInstance3D = rings[i]
		mi.scale = Vector3.ONE * max_r * 2.0
		var m: ShaderMaterial = ring_mats[i]
		m.set_shader_parameter("radius", u * 0.98)
		m.set_shader_parameter("width", 0.012 + 0.03 * u)
		m.set_shader_parameter("alpha", pow(1.0 - u, 1.6))
	var k := clampf(t / dur, 0.0, 1.0)
	packet.position = ORIGIN.lerp(target.position, k * k)
	packet.scale = Vector3.ONE * (3.0 + 1.2 * sin(t * 12.0))
	src.scale = Vector3.ONE * (2.4 + 0.5 * sin(t * 6.0))
	var r := sweep("r", 26.0, 22.0, t)
	cam.look_at_from_position(Vector3(sin(t * 0.25) * 2.0, 2.0, r), Vector3(0, 6.0 + 4.0 * k, 0), Vector3.UP)
	follow()
