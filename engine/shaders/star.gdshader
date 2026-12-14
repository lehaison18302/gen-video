// Emissive star surface with animated granulation.
shader_type spatial;
render_mode unshaded;

#include "res://shaders/noise.gdshaderinc"

uniform vec3 core_col = vec3(1.0, 0.75, 0.35);
uniform vec3 edge_col = vec3(1.0, 0.35, 0.1);
uniform float intensity = 1.2;
uniform float heat = 0.0;
uniform float time = 0.0;
uniform float gran = 3.5;

varying vec3 opos;

void vertex() {
	opos = VERTEX;
}

void fragment() {
	vec3 p = normalize(opos);
	float n = fbm3(p * gran + vec3(0.0, time * 0.12, 0.0));
	float n2 = fbm3(p * gran * 2.3 - vec3(time * 0.2, 0.0, 0.0));
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	vec3 cc = mix(core_col, vec3(0.75, 0.88, 1.0), heat);
	vec3 ee = mix(edge_col, vec3(0.35, 0.55, 1.0), heat);
	vec3 c = mix(cc, ee, fres) * (0.65 + 0.7 * n + 0.25 * n2);
	ALBEDO = c * intensity;
}
