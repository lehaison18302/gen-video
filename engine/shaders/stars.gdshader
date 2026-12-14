// Point-sprite stars. Vertex COLOR.rgb = colour, COLOR.a = size (0..1) * size_max px.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform float size_max = 6.0;
varying vec3 vcol;

void vertex() {
	vcol = COLOR.rgb;
	POINT_SIZE = max(COLOR.a * size_max, 1.0);
}

void fragment() {
	vec2 pc = POINT_COORD * 2.0 - 1.0;
	float d = length(pc);
	float a = clamp(1.0 - d, 0.0, 1.0);
	a = a * a;
	ALBEDO = vcol * 1.4;
	ALPHA = a;
}
