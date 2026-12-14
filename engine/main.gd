extends Node
## Offline renderer: reads a timeline JSON, renders every frame of a SubViewport to JPEG files.
## Usage: godot --path engine --rendering-method gl_compatibility -- --timeline=<json> --out=<dir>
##        [--start=<sec>] [--end=<sec>] [--stride=<n>]

const U := preload("res://util.gd")
const SCENES := {
	"black_hole": preload("res://scenes/black_hole.gd"),
	"supernova": preload("res://scenes/supernova.gd"),
	"galaxy": preload("res://scenes/galaxy.gd"),
	"nebula": preload("res://scenes/nebula.gd"),
	"planet": preload("res://scenes/planet.gd"),
	"signal": preload("res://scenes/signal.gd"),
	"dyson": preload("res://scenes/dyson.gd"),
}

const FADE := 0.3

var vp: SubViewport
var cam: Camera3D
var env: Environment
var fade_rect: ColorRect
var overlay_mat: ShaderMaterial


func _ready() -> void:
	await _render()
	get_tree().quit()


func _args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv := a.substr(2).split("=", true, 1)
			out[kv[0]] = kv[1]
	return out


func _reset_env() -> void:
	env.glow_enabled = true
	env.glow_intensity = 1.0
	env.glow_strength = 1.0
	env.glow_bloom = 0.1
	env.glow_hdr_threshold = 0.75
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.02, 0.025, 0.05)
	env.ambient_light_energy = 1.0


func _render() -> void:
	var args := _args()
	if not args.has("timeline") or not args.has("out"):
		push_error("missing --timeline / --out")
		return
	var f := FileAccess.open(args["timeline"], FileAccess.READ)
	if f == null:
		push_error("cannot open timeline: " + str(args["timeline"]))
		return
	var tl: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	var out_dir: String = args["out"]
	DirAccess.make_dir_recursive_absolute(out_dir)

	var w := int(tl["width"])
	var h := int(tl["height"])
	var fps := int(tl["fps"])
	var total := float(tl["total"])
	var scenes: Array = tl["scenes"]
	U.res_scale = float(w) / 1080.0

	vp = SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)

	cam = Camera3D.new()
	cam.fov = 60.0
	cam.near = 0.05
	cam.far = 3000.0
	vp.add_child(cam)

	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	_reset_env()
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	var layer := CanvasLayer.new()
	vp.add_child(layer)
	var vig := ColorRect.new()
	vig.size = Vector2(w, h)
	overlay_mat = U.mat("overlay", {"strength": 0.6})
	vig.material = overlay_mat
	layer.add_child(vig)
	fade_rect = ColorRect.new()
	fade_rect.size = Vector2(w, h)
	fade_rect.color = Color(0, 0, 0, 1)
	layer.add_child(fade_rect)

	var t0 := float(args.get("start", 0.0))
	var t1 := float(args.get("end", total))
	var stride := maxi(int(args.get("stride", 1)), 1)
	var first := int(round(t0 * fps))
	var last := int(round(minf(t1, total) * fps))

	var cur_idx := -1
	var cur: Node3D = null
	var started := Time.get_ticks_msec()
	for fr in range(first, last, stride):
		var t := float(fr) / float(fps)
		var idx := _scene_at(scenes, t)
		var sc: Dictionary = scenes[idx]
		var s_start := float(sc["start"])
		var s_dur := float(sc["duration"])
		if idx != cur_idx:
			if cur != null:
				cur.free()
			_reset_env()
			var script = SCENES.get(str(sc["type"]), null)
			if script == null:
				push_error("unknown scene type: " + str(sc["type"]))
				return
			cur = script.new()
			cur.name = "Scene%d" % idx
			vp.add_child(cur)
			cur.setup(cam, env, sc.get("params", {}), s_dur, int(sc.get("seed", idx + 1)))
			cur_idx = idx
		var lt := t - s_start
		cur.update(lt)
		overlay_mat.set_shader_parameter("time", fmod(t, 7.0))
		var fi := 1.0 - clampf(lt / FADE, 0.0, 1.0)
		var fo := 1.0 - clampf((s_dur - lt) / FADE, 0.0, 1.0)
		if idx == scenes.size() - 1:
			fo = 1.0 - clampf((s_dur - lt) / 0.8, 0.0, 1.0)
		fade_rect.color = Color(0, 0, 0, maxf(fi, fo))
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.save_jpg("%s/f%05d.jpg" % [out_dir, fr], 0.95)
		if fr % (fps * 2) == 0:
			var el := (Time.get_ticks_msec() - started) / 1000.0
			print("frame %d/%d  (%.1fs elapsed)" % [fr, last, el])
	print("RENDER_DONE")


func _scene_at(scenes: Array, t: float) -> int:
	var idx := 0
	for i in scenes.size():
		if t >= float(scenes[i]["start"]):
			idx = i
	return idx
