shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled;
// Glace de retroviseur : le rayon de l'oeil se reflete vraiment sur la glace, bombee ou plate, et va chercher sa couleur dans la vue arriere (miroirs.gd)
uniform sampler2D vue : filter_linear, repeat_disable;
uniform vec3 centre = vec3(0.0); uniform vec3 axe_m = vec3(0.0, 0.0, 1.0); uniform float courbe = 0.0; uniform vec2 champ = vec2(1.19, 0.45); uniform float teinte = 0.80;
varying vec3 pm; varying flat vec3 oeil;
void vertex() { pm = VERTEX; oeil = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; }
void fragment() {
	vec3 n = normalize(axe_m + (pm - centre) * courbe); vec3 r = reflect(normalize(pm - oeil), n); r.z = max(r.z, 0.05);
	vec2 uv = vec2(0.5 - 0.5 * r.x / r.z / champ.x, 0.5 - 0.5 * r.y / r.z / champ.y);
	ALBEDO = texture(vue, clamp(uv, vec2(0.003), vec2(0.997))).rgb * teinte;
}
