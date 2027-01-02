shader_type spatial;
render_mode skip_vertex_transform, depth_draw_never, shadows_disabled;
// Marquage au sol. CUSTOM.x : 0 tirets, 1 ligne, 2 passage pieton, 3 tirets longs. Rapproche de la camera le long du rayon : jamais enterre par le relief.
#include "res://shaders/eau.gdshaderinc"
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
varying vec2 q;
varying flat float k;
varying flat float wd;
void vertex() {
	float L = length(MODEL_MATRIX[0].xyz); wd = length(MODEL_MATRIX[2].xyz); q = vec2(VERTEX.x * L + INSTANCE_CUSTOM.y, VERTEX.z * wd); k = INSTANCE_CUSTOM.x;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.9955; NORMAL = normalize((VIEW_MATRIX * vec4(normalize(cross(MODEL_MATRIX[2].xyz, MODEL_MATRIX[0].xyz)), 0.0)).xyz);
}
void fragment() {
	float a = 1.0; float fx = max(fwidth(q.x), 0.001);
	if (k < 0.5) a = clamp((1.3 - abs(mod(q.x, 5.2) - 2.6)) / fx + 0.5, 0.0, 1.0);
	else if (k > 2.5) a = clamp((1.5 - abs(mod(q.x, 9.0) - 4.5)) / fx + 0.5, 0.0, 1.0);
	else if (k > 1.5) { float fy = max(fwidth(q.y), 0.001); a = mix(clamp((0.25 - abs(mod(q.y, 1.0) - 0.5)) / fy + 0.5, 0.0, 1.0), 0.5, smoothstep(0.4, 1.2, fy)); }
	float n = texture(noise, wp.xz * 0.31).r, n2 = texture(noise, wp.xz * 1.7).r; a *= smoothstep(0.30, 0.52, n * 0.55 + n2 * 0.62 + 0.10) * 0.88;
	float w = wet * ciel(wp, 2); ALBEDO = vec3(0.60, 0.59, 0.55) * mix(0.82, 1.05, n2) * mix(1.0, 0.7, w); ALPHA = a * mix(1.0, 0.82, w); EMISSION = ALBEDO * lueur(wp, vec3(0.0, 1.0, 0.0), 0.0, -VERTEX.z); ROUGHNESS = mix(0.78, 0.22, w);      // la peinture mouillee est lisse SPECULAR = 0.3;
}
