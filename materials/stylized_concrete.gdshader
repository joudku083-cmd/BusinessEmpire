shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 concrete_color : source_color = vec4(0.64, 0.66, 0.62, 1.0);
uniform float grain_strength : hint_range(0.0, 0.08) = 0.018;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

float noise21(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 uv = UV * 280.0;
	float pores = hash21(floor(uv * 2.4));
	float aggregate = hash21(floor(uv * 0.72));
	float broad = noise21(UV * 26.0);
	float mottling = (broad - 0.5) * 0.045;
	float micro_detail = ((pores - 0.5) * 0.72 + (aggregate - 0.5) * 0.28) * grain_strength;
	ALBEDO = max(concrete_color.rgb + vec3(mottling + micro_detail), vec3(0.0));
	ROUGHNESS = 0.94 + (broad - 0.5) * 0.035;
	METALLIC = 0.0;
}
