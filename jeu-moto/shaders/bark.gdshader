shader_type spatial;
// Ecorce ; bas du tronc blanchi a la chaux pour les arbres de rue
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap;
#include "res://shaders/vent.gdshaderinc"
uniform float tige = 0.0;
uniform float lime = 0.0;
uniform vec3 tint : source_color = vec3(1.0);
varying float ly;
varying vec2 buv;
void vertex() { ly = VERTEX.y; buv = vec2(UV.x * 1.5, (VERTEX.y + length(VERTEX.xz) * 0.9) * 0.85); if (tige > 0.5) { float h = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - MODEL_MATRIX[3].y; VERTEX += inverse(mat3(MODEL_MATRIX)) * plie(MODEL_MATRIX[3].xz, max(0.0, h)); } }
void fragment() {
	vec3 c = texture(tex, buv).rgb * tint; float l = dot(c, vec3(0.33)); float k = step(ly, lime + (l - 0.2) * 0.12) * step(0.01, lime);
	ALBEDO = mix(c, vec3(0.66, 0.64, 0.58) * mix(0.75, 1.1, clamp(l * 3.0, 0.0, 1.0)) * mix(0.55, 1.0, smoothstep(0.0, 0.3, ly)), k) * COLOR.rgb;
	NORMAL_MAP = texture(nrm, buv).xyz; NORMAL_MAP_DEPTH = 1.2; ROUGHNESS = 0.92; SPECULAR = 0.2;
}
