// Full-screen ray-marched black hole (Schwarzschild light bending approximation,
// units: event horizon radius = 1). Accretion disk lies in the y = 0 plane.
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, depth_draw_never;

#include "res://shaders/noise.gdshaderinc"

uniform float time = 0.0;
uniform float disk_in = 3.0;
uniform float disk_out = 11.0;
uniform float bright = 1.0;
uniform vec3 hot_col = vec3(1.0, 0.8, 0.5);
uniform vec3 cool_col = vec3(1.0, 0.3, 0.05);
uniform float exposure = 0.95;
uniform float star_cut = 0.93;

vec3 star_layer(vec3 d, float scale, float seed) {
	vec3 p = d * scale;
	vec3 id = floor(p);
	vec3 f = fract(p) - 0.5;
	float h = hash31(id + seed);
	if (h < star_cut) {
		return vec3(0.0);
	}
	vec3 off = (vec3(hash31(id + 1.3 + seed), hash31(id + 2.7 + seed), hash31(id + 4.1 + seed)) - 0.5) * 0.6;
	float dd = length(f - off);
	float b = smoothstep(0.14, 0.0, dd) * (h - star_cut) / (1.0 - star_cut);
	vec3 tint = mix(vec3(0.7, 0.82, 1.0), vec3(1.0, 0.86, 0.68), hash31(id + 9.1 + seed));
	return tint * b * 1.6;
}

vec3 background(vec3 d) {
	vec3 c = star_layer(d, 55.0, 0.0) + star_layer(d, 120.0, 11.0);
	float band = exp(-pow(d.y * 2.6 + 0.35 * sin(d.x * 2.4 + 1.0), 2.0));
	float cloud = fbm3(d * 3.0 + 4.0);
	c += vec3(0.10, 0.07, 0.14) * band * (0.4 + cloud);
	return c;
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec2 ndc = SCREEN_UV * 2.0 - 1.0;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(ndc, 1.0, 1.0);
	vec3 dv = normalize(vp.xyz / vp.w);
	vec3 rd = normalize((INV_VIEW_MATRIX * vec4(dv, 0.0)).xyz);
	vec3 ro = INV_VIEW_MATRIX[3].xyz;

	vec3 p = ro;
	vec3 v = rd;
	vec3 hv = cross(p, v);
	float h2 = dot(hv, hv);
	vec3 col = vec3(0.0);
	float trans = 1.0;
	bool absorbed = false;

	for (int i = 0; i < 130; i++) {
		float r = length(p);
		if (r < 1.0) {
			absorbed = true;
			break;
		}
		if (r > 70.0 && dot(p, v) > 0.0) {
			break;
		}
		float dt = clamp(0.045 * r, 0.025, 1.5);
		vec3 acc = -1.5 * h2 * p / pow(r, 5.0);
		v = normalize(v + acc * dt);
		vec3 np = p + v * dt;

		if (p.y * np.y < 0.0) {
			float f = p.y / (p.y - np.y);
			vec3 hp = mix(p, np, f);
			float hr = length(hp.xz);
			if (hr > disk_in * 0.85 && hr < disk_out) {
				float x = clamp((hr - disk_in) / (disk_out - disk_in), 0.0, 1.0);
				float omega = 7.0 / pow(max(hr, 1.0), 1.5);
				float ang = -time * omega * 0.35;
				float ca = cos(ang);
				float sa = sin(ang);
				vec2 q = vec2(ca * hp.x - sa * hp.z, sa * hp.x + ca * hp.z);
				float dens = fbm2(q * 1.25) * 0.85 + 0.25;
				float rings = 0.55 + 0.45 * sin(hr * 7.0 + fbm2(q * 0.8) * 5.0);
				dens *= rings;
				float inten = pow(1.0 - x, 2.0) * smoothstep(0.0, 0.05, x + (hr - disk_in * 0.85) / disk_in);
				inten *= 1.0 + 3.0 * exp(-x * 7.0);
				vec3 u = normalize(vec3(-hp.z, 0.0, hp.x));
				float dop = clamp(1.0 + 0.8 * dot(u, -v), 0.15, 2.2);
				vec3 base = mix(hot_col, cool_col, clamp(x * 1.3, 0.0, 1.0));
				vec3 em = base * inten * dens * pow(dop, 3.0) * 2.0 * bright;
				float a = clamp(dens * inten * 1.5, 0.0, 0.94);
				col += trans * a * em;
				trans *= (1.0 - a);
			}
		}
		p = np;
	}

	if (!absorbed) {
		col += trans * background(v);
	}
	col = vec3(1.0) - exp(-col * exposure);
	ALBEDO = col;
}
