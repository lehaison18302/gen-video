extends "res://scenes/base.gd"
## Spiral galaxy made of point stars. Params: arms, spin, r, az, el, lift.

var gal: Node3D


func build() -> void:
	add_sky(1500)
	gal = Node3D.new()
	add_child(gal)
	var arms := maxi(int(pf("arms", 3.0)), 1)
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	for i in 16000:
		var r := pow(rng.randf(), 0.7) * 40.0
		var arm := i % arms
		var ang := r * 0.22 + float(arm) * TAU / float(arms) + rng.randfn(0.0, 0.1 + 0.006 * r)
		var y := rng.randfn(0.0, 0.5 + 1.5 * exp(-r * 0.12))
		pos.append(Vector3(cos(ang) * r, y, sin(ang) * r))
		var k := clampf(r / 40.0, 0.0, 1.0)
		var c := Color(1.0, 0.82, 0.55).lerp(Color(0.55, 0.7, 1.0), smoothstep(0.1, 0.6, k))
		var b := 0.3 + 0.7 * rng.randf()
		col.append(Color(c.r * b, c.g * b, c.b * b, 0.3 + 0.7 * rng.randf()))
	for i in 5000:
		var v := Vector3(rng.randfn(0, 3.2), rng.randfn(0, 1.6), rng.randfn(0, 3.2))
		pos.append(v)
		var b2 := 0.4 + 0.6 * rng.randf()
		col.append(Color(1.0 * b2, 0.82 * b2, 0.5 * b2, 0.3 + 0.7 * rng.randf()))
	gal.add_child(U.point_cloud(pos, col, 7.0))
	var g1 := U.glow(Color(1.0, 0.8, 0.5), 16.0, 1.1, 2.5)
	var g2 := U.glow(Color(1.0, 0.9, 0.7), 5.0, 1.6, 2.0)
	add_child(g1)
	add_child(g2)
	env.glow_intensity = 1.0


func update(t: float) -> void:
	gal.rotation.y = t * pf("spin", 0.06)
	var r := sweep("r", 90.0, 60.0, t)
	orbit(Vector3(0, -r * pf("lift", 0.0), 0), r, sweep("az", 0.0, 20.0, t), sweep("el", 35.0, 30.0, t))
	follow()
