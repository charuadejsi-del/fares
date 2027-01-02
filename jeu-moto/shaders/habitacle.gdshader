shader_type spatial;
render_mode cull_disabled;
// Habitacles greffes (tools/pc/greffe.py) : matieres du modele d'origine, avec l'ombre de la cabine. COLOR.a : occlusion calculee a l'avance
uniform sampler2D tc : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D tn : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tr : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D tm : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 c = vec3(0.1); uniform float ro = 0.6; uniform float me = 0.0; uniform float rel = 0.0; uniform float cut = 0.0; uniform float lum = 0.0; uniform float grain = 0.0; uniform float rmin = 0.08;
varying vec3 mp; varying vec3 mn;
float h31(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
void vertex() { mp = VERTEX; mn = NORMAL; }
void fragment() {
	vec4 t = texture(tc, UV); if (cut > 0.5 && t.a < 0.45) discard;
	float ao = COLOR.a; ALBEDO = max(t.rgb * c, vec3(0.006)); METALLIC = me * texture(tm, UV).r; ROUGHNESS = clamp(ro * texture(tr, UV).r, mix(rmin, 0.12, METALLIC), 1.0);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	if (rel > 0.0) { NORMAL_MAP = texture(tn, UV).xyz; NORMAL_MAP_DEPTH = rel; }
	if (grain > 0.0) {      // grain fin du plastique et du cuir, quand la texture d'origine est trop floue de pres
		float pr = smoothstep(1.3, 0.3, -VERTEX.z) * grain * (1.0 - METALLIC); float g = h31(floor(mp * 1700.0)) - 0.5; ALBEDO *= 1.0 + 0.22 * g * pr; ROUGHNESS = clamp(ROUGHNESS + 0.16 * g * pr, 0.08, 1.0); }
	AO = ao; AO_LIGHT_AFFECT = 0.45; SPECULAR = 0.5 * mix(0.30, 1.0, ao);      // dans la cabine, le ciel ne se reflete pas partout
	EMISSION = t.rgb * lum * 0.45;
}
