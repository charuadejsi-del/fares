shader_type spatial;
global uniform float night;
global uniform float wet;
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D msk : repeat_enable, filter_linear_mipmap;
uniform vec2 cells = vec2(5.0, 3.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float m = texture(msk, UV).r;
	vec2 id = floor(UV * cells + 0.001) + UV2;
	float r = h(id);
	ALBEDO = c * COLOR.rgb * mix(1.0, 0.82, wet * (1.0 - m));
	NORMAL_MAP = texture(nrm, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = mix(mix(0.9, 0.6, wet), 0.12, m);
	SPECULAR = mix(0.25, 0.7, m);
	vec3 warm = mix(vec3(1.0, 0.62, 0.28), vec3(0.85, 0.9, 1.0), step(0.86, h(id + 7.0)));
	EMISSION = warm * (0.25 + c * 1.6) * m * step(0.52, r) * (0.5 + r) * night * 1.1;
}
