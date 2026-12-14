// Faceted lumpy rock / dust grain with flat shading.
shader_type spatial;

#include "res://shaders/noise.gdshaderinc"

uniform vec3 tint = vec3(0.38, 0.32, 0.28);

varying vec3 opos;

void vertex() {
	opos = VERTEX;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, normalize(VIEW)) < 0.0) {
		n = -n;
	}
	NORMAL = n;
	float m = fbm3(opos * 5.0);
	ALBEDO = tint * (0.45 + m);
	ROUGHNESS = 0.9;
	METALLIC = 0.05;
}
