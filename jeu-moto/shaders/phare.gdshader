shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// halos des phares, feux stop et clignotants, toujours tournes vers l'oeil et eteints quand on les voit de dos.
// COLOR.r = coin (0 : sol, 1 avant gauche, 2 avant droit, 3 arriere gauche, 4 arriere droit) / 8 ; COLOR.g = rayon du halo (les 4 sommets sont au centre)
// INSTANCE_CUSTOM = (degats, frein 0/1, clignotants 1 gauche + 2 droite, 0)
uniform sampler2D tex : source_color;
uniform vec3 teinte = vec3(1.0);
uniform float genre = 0.0;      // 0 phare, 1 feu arriere, 2 clignotant
uniform float nuit = 0.0;
varying flat float f;
void vertex() {
	int id = int(COLOR.r * 8.0 + 0.5); int d = int(INSTANCE_CUSTOM.x + 0.5); float bon = id == 0 ? 1.0 : 1.0 - smoothstep(0.5, 2.5, float((d >> ((id - 1) * 2)) & 3));
	if (genre < 0.5) { if (id == 0) bon = 1.0 - 0.25 * smoothstep(0.5, 2.5, float(d & 3)) - 0.25 * smoothstep(0.5, 2.5, float((d >> 2) & 3)); f = 0.75 * nuit * bon; }
	else if (genre < 1.5) f = max(0.9 * nuit * 0.55, INSTANCE_CUSTOM.y * 0.85) * bon;
	else { int s = int(INSTANCE_CUSTOM.z + 0.5); bool g = id == 1 || id == 3; f = ((s & (g ? 1 : 2)) != 0) ? bon * 0.95 : 0.0; }
	if (id > 0) {
		mat3 M = mat3(MODEL_MATRIX); vec3 c = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 v = normalize(CAMERA_POSITION_WORLD - c);
		float face = smoothstep(-0.12, 0.60, dot(M * vec3(0.0, 0.0, id <= 2 ? -1.0 : 1.0), v)); f *= face; vec2 o = (UV - 0.5) * 2.0 * COLOR.g * mix(0.55, 1.0, face);
		VERTEX += transpose(M) * (INV_VIEW_MATRIX[0].xyz * o.x + INV_VIEW_MATRIX[1].xyz * o.y + v * 0.28);
	}
	if (f < 0.004) VERTEX = vec3(0.0, -400.0, 0.0);
}
void fragment() { vec4 t = texture(tex, UV); ALBEDO = teinte * t.rgb; ALPHA = t.a * f; }
