shader_type spatial;
// Balcons : dalle, moulure et consoles en pierre.
#include "res://shaders/balcon.gdshaderinc"
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void fragment() {
	float st = mod(cu.w, 8.0); vec3 b = st < 0.5 ? vec3(0.70, 0.69, 0.66) : st < 1.5 ? vec3(0.66, 0.58, 0.45) : st < 2.5 ? vec3(0.66, 0.60, 0.50) : vec3(0.67, 0.62, 0.53);
	vec2 uv = vec2(wp.x + wp.z, wp.y); float t = texture(tex, uv * 0.5).g, g = texture(noise, uv * vec2(0.4, 0.06)).r; float bas = clamp(-loc.y / max(cu.z, 0.05), 0.0, 1.0);
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 c = b * mix(0.82, 1.12, t) * (1.0 - 0.30 * smoothstep(0.42, 0.75, g) * bas) * mix(1.0, 0.72, smoothstep(0.5, 1.0, -wn.y)) * mix(1.0, 0.80, smoothstep(0.6, 1.0, wn.y));
	ALBEDO = c * COLOR.rgb * mix(1.0, 0.74, wet); ROUGHNESS = mix(0.9, 0.55, wet); SPECULAR = 0.25; AO = mix(1.0, 0.55, smoothstep(0.2, 1.0, -wn.y)); AO_LIGHT_AFFECT = 0.15;
}
