shader_type spatial;
render_mode skip_vertex_transform, depth_draw_never, shadows_disabled;
// Decalques de chaussee. INSTANCE_CUSTOM : case de l'atlas (0 trou, 1 gravier, 2 plaque, 3 rustine), teinte. Le trou se remplit d'eau.
#include "res://shaders/eau.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rel : filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 wp;
varying flat float k;
varying flat float te;
void vertex() {
	k = INSTANCE_CUSTOM.x; te = INSTANCE_CUSTOM.y; UV = (UV * 0.985 + 0.0075 + vec2(mod(k, 2.0), floor(k * 0.5 + 0.01))) * 0.5;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.9962;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(MODEL_MATRIX[1].xyz), 0.0)).xyz); TANGENT = normalize((VIEW_MATRIX * vec4(normalize(MODEL_MATRIX[0].xyz), 0.0)).xyz); BINORMAL = normalize((VIEW_MATRIX * vec4(normalize(-MODEL_MATRIX[2].xyz), 0.0)).xyz);
}
void fragment() {
	vec4 t = texture(tex, UV); vec3 h = texture(rel, UV).xyz; float c = ciel(wp, 2); float w = wet * c;
	float e = k < 0.5 ? smoothstep(0.50, 0.36, h.b) * smoothstep(0.15, 0.55, w) : 0.0;      // le trou garde l'eau
	float fd = clamp(1.0 - length(VERTEX) / 95.0, 0.0, 1.0);
	ALBEDO = mix(t.rgb * mix(0.80, 1.15, te) * mix(1.0, 0.55, w), vec3(0.018, 0.020, 0.021), e); ALPHA = t.a * smoothstep(0.0, 0.22, fd);
	vec3 n = vec3(mix(h.xy, vec2(0.5), e), 1.0); NORMAL_MAP = n; NORMAL_MAP_DEPTH = mix(1.0, 0.0, e);
	if (e > 0.3) { vec2 q = ronds(wp.xz, 1.0); NORMAL_MAP = vec3(0.5 + q * 0.4, 1.0); NORMAL_MAP_DEPTH = 0.6; }
	METALLIC = k > 1.5 && k < 2.5 ? 0.55 : 0.0; ROUGHNESS = mix(k > 1.5 && k < 2.5 ? 0.48 : 0.92, k > 1.5 && k < 2.5 ? 0.18 : 0.42, w); ROUGHNESS = mix(ROUGHNESS, 0.03, e); SPECULAR = 0.4;
}
