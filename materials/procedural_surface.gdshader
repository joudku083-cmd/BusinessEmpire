shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.65, 0.66, 0.62, 1.0);
uniform float detail_scale : hint_range(1.0, 180.0) = 42.0;
uniform float grain_amount : hint_range(0.0, 0.12) = 0.025;
uniform float roughness_value : hint_range(0.35, 1.0) = 0.88;
uniform float variation_amount : hint_range(0.0, 0.18) = 0.055;

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 19.19);
    return fract(p.x * p.y);
}

float value_noise(vec2 p) {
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
    vec2 uv = UV * detail_scale;
    float broad = value_noise(uv * 0.16);
    float medium = value_noise(uv * 0.85);
    float fine = hash21(floor(uv * 3.2));
    float mottling = (broad - 0.5) * variation_amount;
    float pores = (medium - 0.5) * grain_amount;
    float grain = (fine - 0.5) * grain_amount * 0.38;
    float tone = 1.0 + mottling + pores + grain;
    ALBEDO = max(base_color.rgb * tone, vec3(0.0));
    ROUGHNESS = clamp(roughness_value + (medium - 0.5) * 0.08, 0.0, 1.0);
    METALLIC = 0.0;
}
