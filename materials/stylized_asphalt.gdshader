shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 asphalt_color : source_color = vec4(0.16, 0.19, 0.21, 1.0);
uniform float grain_strength : hint_range(0.0, 0.12) = 0.035;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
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
	vec2 uv = UV * vec2(220.0, 80.0);
	float aggregate = hash21(floor(uv * 2.8));
	float fine_grain = hash21(floor(uv * 8.5));
	float broad = noise21(UV * vec2(18.0, 7.0));
	float mottling = (broad - 0.5) * 0.055;
	float grain = ((aggregate - 0.5) * 0.65 + (fine_grain - 0.5) * 0.35) * grain_strength;
	ALBEDO = max(asphalt_color.rgb * (0.97 + mottling) + vec3(grain), vec3(0.0));
	ROUGHNESS = 0.97;
	METALLIC = 0.0;
}
