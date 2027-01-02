shader_type spatial;
// Dallage des trottoirs (instances).
#include "res://shaders/eau.gdshaderinc"
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
#include "res://shaders/trot.gdshaderinc"
void fragment() {
	vec2 uv = q * 0.3; vec3 c = mix(texture(tex, uv).rgb, vec3(0.32, 0.275, 0.215), 0.12);
	float n = texture(noise, wp.xz * 0.021).r, n2 = texture(noise, wp.zx * 0.11 + 0.3).r;
	c *= mix(0.72, 1.12, n) * mix(0.88, 1.08, n2) * 0.60;
	vec3 ea = eau(wp, n, n2, 0.85, 0.0); float w = ea.x; float puddle = ea.y; float ru = mix(mix(0.90, 0.36, w), 0.04, puddle); vec3 nm = mix(texture(nrm, uv).rgb, vec3(0.5, 0.5, 1.0), puddle); float dep = mix(0.8, 0.35, w);
	if (w > 0.02) { nm.xy += ronds(wp.xz, clamp(1.4 - max(fwidth(wp.x), fwidth(wp.z)) * 26.0, 0.0, 1.0) * ea.z * mix(0.2, 1.0, puddle)) * 0.16;
		if (src_n > 0) EMISSION = reflets(wp, normalize(vec3(0.0, 1.0, 0.0) + vec3(nm.x * 2.0 - 1.0, 0.0, nm.y * 2.0 - 1.0) * dep * 0.55), normalize(CAMERA_POSITION_WORLD - wp), mix(ru, 0.16, puddle)) * w; }
	ALBEDO = c * mix(1.0, 0.45, max(w * 0.8, puddle)); EMISSION += ALBEDO * lueur(wp, vec3(0.0, 1.0, 0.0), 0.0, -VERTEX.z);
	if (lueur_o.w > 0.0) { float dv = fract(sin(floor(q.x / 4.3) * 17.13) * 4375.5); EMISSION += ALBEDO * vec3(1.0, 0.72, 0.42) * 0.55 * min(lueur_o.w, 1.0) * step(0.34, dv) * smoothstep(0.4, 3.2, q.y) * smoothstep(0.0, 0.12, fract(q.x / 4.3)) * smoothstep(1.0, 0.88, fract(q.x / 4.3)); }      // la lumiere des vitrines tombe sur le trottoir
	ROUGHNESS = ru; SPECULAR = mix(0.32, 0.8, w); NORMAL_MAP = nm; NORMAL_MAP_DEPTH = dep;
}
