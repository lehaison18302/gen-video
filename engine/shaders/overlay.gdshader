// Vignette + film grain drawn on top of the 3D view.
shader_type canvas_item;

uniform float strength = 0.6;
uniform float time = 0.0;

void fragment() {
	vec2 uv = UV - 0.5;
	float d = length(uv * vec2(1.0, 0.72));
	float v = smoothstep(0.32, 0.95, d) * strength;
	float g = fract(sin(dot(UV * vec2(1234.5, 987.6) + time, vec2(12.9898, 78.233))) * 43758.5453);
	COLOR = vec4(vec3(g * 0.22), clamp(v + 0.045, 0.0, 1.0));
}
