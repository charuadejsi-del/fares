shader_type spatial;
global uniform float wet;
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float dark = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float n = texture(noise, wp.xz * 0.021).r;
	float n2 = texture(noise, wp.zx * 0.11 + 0.3).r;
	c *= mix(0.72, 1.12, n) * mix(0.9, 1.08, n2) * dark;
	float puddle = smoothstep(0.52, 0.66, n * 0.75 + n2 * 0.25) * wet;
	ALBEDO = c * mix(1.0, 0.42, max(wet * 0.8, puddle)) * COLOR.rgb;
	ROUGHNESS = mix(mix(0.93, 0.34, wet), 0.04, puddle);
	SPECULAR = mix(0.3, 0.8, wet);
	NORMAL_MAP = mix(texture(nrm, UV).rgb, vec3(0.5, 0.5, 1.0), puddle);
	NORMAL_MAP_DEPTH = mix(0.55, 0.35, wet);
}
