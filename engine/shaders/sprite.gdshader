// Billboarded, additive, textured cloud sprites for MultiMesh.
// Instance COLOR = tint (a = opacity), INSTANCE_CUSTOM.x = rotation (rad).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform sampler2D tex : filter_linear, repeat_disable;
uniform float intensity = 1.0;

varying vec4 vcol;
varying float vrot;

void vertex() {
	vcol = COLOR;
	vrot = INSTANCE_CUSTOM.x;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 uv = UV - 0.5;
	float c = cos(vrot);
	float s = sin(vrot);
	uv = vec2(c * uv.x - s * uv.y, s * uv.x + c * uv.y) + 0.5;
	float t = texture(tex, uv).r;
	ALBEDO = vcol.rgb * intensity;
	ALPHA = clamp(t * vcol.a, 0.0, 1.0);
}
