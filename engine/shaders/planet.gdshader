// Procedural planet: oceans, land, clouds, city lights, atmosphere rim. Unshaded (lighting is computed here).
shader_type spatial;
render_mode unshaded;

#include "res://shaders/noise.gdshaderinc"

uniform vec3 sun_dir = vec3(0.8, 0.25, 0.5);
uniform vec3 ocean_col = vec3(0.02, 0.1, 0.32);
uniform vec3 land_a = vec3(0.1, 0.3, 0.1);
uniform vec3 land_b = vec3(0.45, 0.38, 0.25);
uniform vec3 atmos_col = vec3(0.3, 0.55, 1.0);
uniform vec3 city_col = vec3(1.0, 0.75, 0.4);
uniform float sea_level = 0.52;
uniform float cloud_amt = 0.6;
uniform float city_amt = 1.0;
uniform float seed = 1.0;
uniform float time = 0.0;

varying vec3 opos;
varying vec3 wnorm;

void vertex() {
	opos = VERTEX;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = normalize(opos);
	float h = fbm3(p * 2.2 + seed);
	float land = smoothstep(sea_level - 0.012, sea_level + 0.012, h);
	vec3 terr = mix(land_a, land_b, smoothstep(sea_level, sea_level + 0.25, h));
	vec3 base = mix(ocean_col, terr, land);
	float cl = fbm3(p * 3.6 + vec3(time * 0.03, 0.0, seed * 2.0));
	float clouds = smoothstep(0.5, 0.78, cl) * cloud_amt;
	base = mix(base, vec3(1.0), clouds);

	vec3 n = normalize(wnorm);
	float ndl = dot(n, normalize(sun_dir));
	float day = smoothstep(-0.06, 0.35, ndl);
	vec3 c = base * (0.035 + day * 1.2);

	float night = 1.0 - smoothstep(-0.18, 0.04, ndl);
	float cities = step(0.7, fbm3(p * 14.0 + seed)) * land * (1.0 - clouds) * city_amt;
	c += city_col * cities * night * 0.9;

	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	c += atmos_col * fres * (0.12 + 1.0 * clamp(ndl + 0.35, 0.0, 1.0));
	ALBEDO = c;
}
