shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Feuillages : vent, lumiere a travers les feuilles, teinte propre a chaque arbre.
// UV2.x = force du vent, UV2.y = 0 : toute la carte bouge, 1 : le haut bouge, -1 : le bas bouge.
global uniform float night;
#include "res://shaders/vent.gdshaderinc"
uniform float tige = 0.0;      // 1 : arbre (le tronc plie aussi), 0 : buisson, drap de fleurs
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform float cut = 0.42;
uniform float vary = 1.0;
uniform float sway = 0.0;
uniform float sat = 0.80;
uniform float gain = 0.82;
uniform float hide = 0.0;       // carte lointaine : effacee en dessous de cette distance
varying vec3 tint;
void vertex() {
	if (hide > 0.0 && distance(MODEL_MATRIX[3].xz, CAMERA_POSITION_WORLD.xz) < hide) VERTEX = vec3(0.0, -400.0, 0.0);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec2 o = MODEL_MATRIX[3].xz;
	float f = UV2.y > 0.5 ? 1.0 - UV.y : (UV2.y < -0.5 ? UV.y : 1.0);
	float s = sin(TIME * 1.15 + w.x * 0.21 + w.z * 0.17) * 0.6 + sin(TIME * 2.3 + w.x * 0.5) * 0.25 + sin(TIME * 5.1 + dot(w, vec3(2.1, 1.7, 2.6))) * 0.16;
	float g = rafale(o); float a = (UV2.x + sway) * f * (0.45 + 1.25 * g); vec3 dep = vec3(s * a * 0.10, 0.0, s * a * 0.06);
	if (distance(w, CAMERA_POSITION_WORLD) < 45.0) dep += vec3(sin(TIME * 9.0 + dot(w, vec3(7.1, 5.3, 6.7))), 0.6 * sin(TIME * 11.0 + dot(w, vec3(4.3, 8.1, 3.9))), cos(TIME * 8.3 + dot(w, vec3(6.1, 3.7, 7.9)))) * 0.012 * a * (0.4 + g);
	if (tige > 0.5) dep += inverse(mat3(MODEL_MATRIX)) * plie(o, max(0.0, w.y - MODEL_MATRIX[3].y));
	VERTEX += dep;
	float h = fract(sin(dot(floor(o * 3.0), vec2(12.9898, 78.233))) * 43758.5453), k = fract(h * 57.3);
	tint = mix(vec3(1.0), mix(vec3(0.80, 0.90, 0.86), vec3(1.22, 1.06, 0.72), h) * mix(0.82, 1.12, k), vary);
}
void fragment() {
	vec4 t = texture(tex, UV);
	vec2 q = vec2(textureSize(tex, 0)); vec2 dx = dFdx(UV) * q, dy = dFdy(UV) * q;
	float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALPHA = t.a * (1.0 + mip * 0.22); ALPHA_SCISSOR_THRESHOLD = cut;                         // garde la densite au loin
	float lu = dot(t.rgb, vec3(0.3, 0.6, 0.1)); vec3 b = mix(vec3(lu), t.rgb, sat) * gain;
	ALBEDO = b * COLOR.rgb * tint;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.72; SPECULAR = 0.22;
	BACKLIGHT = b * tint * vec3(0.62, 0.70, 0.34) * (1.0 - 0.8 * night);
}
