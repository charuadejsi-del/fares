shader_type spatial;
// Dallage des trottoirs (instances).
global uniform float wet;
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
#include "res://shaders/trot.gdshaderinc"
void fragment() {
	vec2 uv = q * 0.3; vec3 c = mix(texture(tex, uv).rgb, vec3(0.32, 0.275, 0.215), 0.12);
	float n = texture(noise, wp.xz * 0.021).r, n2 = texture(noise, wp.zx * 0.11 + 0.3).r;
	c *= mix(0.72, 1.12, n) * mix(0.88, 1.08, n2) * 0.60;
	float puddle = smoothstep(0.52, 0.66, n * 0.75 + n2 * 0.25) * wet;
	ALBEDO = c * mix(1.0, 0.45, max(wet * 0.8, puddle)); ROUGHNESS = mix(mix(0.90, 0.34, wet), 0.04, puddle); SPECULAR = mix(0.32, 0.8, wet);
	NORMAL_MAP = mix(texture(nrm, uv).rgb, vec3(0.5, 0.5, 1.0), puddle); NORMAL_MAP_DEPTH = mix(0.8, 0.35, wet);
}
