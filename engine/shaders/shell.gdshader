// Fresnel shell (atmospheres, shockwaves). Additive.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 col = vec3(1.0, 0.6, 0.3);
uniform float power = 2.5;
uniform float alpha = 1.0;
uniform float gain = 1.0;

void fragment() {
	float f = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), power);
	ALBEDO = col * gain;
	ALPHA = clamp(f * alpha, 0.0, 1.0);
}
