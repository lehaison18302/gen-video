extends "res://scenes/base.gd"
## Ray-marched black hole with accretion disk. Params: r, az, el, roll, lift, bright, disk_in, disk_out.

var mat: ShaderMaterial


func build() -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	mi.mesh = q
	mi.extra_cull_margin = 16384.0
	mat = U.mat("blackhole", {
		"bright": pf("bright", 1.0),
		"disk_in": pf("disk_in", 3.0),
		"disk_out": pf("disk_out", 11.0),
	})
	mi.material_override = mat
	add_child(mi)
	env.glow_intensity = 1.1


func update(t: float) -> void:
	var r := sweep("r", 30.0, 22.0, t)
	var az := sweep("az", 0.0, 30.0, t)
	var el := sweep("el", 10.0, 12.0, t)
	var roll := sweep("roll", 0.0, 0.0, t)
	var lift := pf("lift", 0.14)
	# The camera orbits the hole (origin) but looks at a point slightly below it,
	# so the hole sits in the upper half of the portrait frame (captions go below).
	var pos := Vector3(cos(deg_to_rad(el)) * cos(deg_to_rad(az)), sin(deg_to_rad(el)), cos(deg_to_rad(el)) * sin(deg_to_rad(az))) * r
	cam.look_at_from_position(pos, Vector3(0, -r * lift, 0), Vector3.UP)
	if roll != 0.0:
		cam.rotate_object_local(Vector3(0, 0, 1), deg_to_rad(roll))
	mat.set_shader_parameter("time", t)
