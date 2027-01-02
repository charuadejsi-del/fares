shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Garage : la lumiere (directe et rebonds) est calculee d'avance, en deux familles de lampes que l'animation d'allumage dose.
// genre 0 : grandes surfaces, textures de lumiere ; 1 : petits objets, lumiere aux sommets ; 2 : ce qui brille ; 3 : lumiere uniforme (volet)
uniform int genre = 0;
uniform int motif = 0;      // 1 sol poli, 2 lames de bois, 3 beton, 4 plan de bois, 5 gomme, 6 metal brosse
uniform vec3 teinte = vec3(0.5); uniform float rug = 0.5; uniform float metal = 0.0; uniform vec3 lueur = vec3(0.0);
uniform sampler2D froid : filter_linear_mipmap, repeat_disable; uniform sampler2D chaud : filter_linear_mipmap, repeat_disable;
uniform float kf = 1.0; uniform float kc = 1.0;
varying vec3 lf; varying vec3 lc; varying vec3 P; varying flat vec3 NO;
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yzx + 33.33); return fract((p.x + p.y) * p.z); }
float bruit(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y), mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() {
	P = VERTEX; NO = NORMAL;
	if (genre == 1) { lf = CUSTOM0.rgb * CUSTOM0.rgb * 16.0; lc = CUSTOM1.rgb * CUSTOM1.rgb * 16.0; }
}
void fragment() {
	if (genre == 2) { ALBEDO = vec3(0.0); ROUGHNESS = 1.0; SPECULAR = 0.0; EMISSION = lueur; }
	else {
		vec3 a = teinte; float r = rug; vec3 L = genre == 0 ? texture(froid, UV).rgb * kf + texture(chaud, UV).rgb * kc : genre == 3 ? vec3(0.30, 0.31, 0.33) * kf : lf * kf + lc * kc;
		if (motif == 1) {      // resine grise : nuages larges, passages un peu plus mats
			float n = bruit(P * vec3(0.55, 1.0, 0.55)) * 0.6 + bruit(P * vec3(2.1, 1.0, 2.1)) * 0.28 + bruit(P * vec3(9.0, 1.0, 9.0)) * 0.12; a *= 0.72 + 0.56 * n; r = clamp(r + (n - 0.5) * 0.14 + 0.02 * bruit(P * vec3(34.0, 1.0, 34.0)), 0.04, 1.0);
		} else if (motif == 2 || motif == 4) {
			vec3 q = motif == 2 ? P * vec3(38.0, 2.1, 20.0) : P * vec3(1.9, 20.0, 42.0); float id = motif == 2 ? floor(P.x / 0.15) : floor(P.x / 1.4); float n = bruit(q + id * 7.3); float v = bruit(q * vec3(2.9, 1.0, 2.9) + id * 3.1); a *= (0.62 + 0.55 * n + 0.22 * v) * (0.82 + 0.36 * h3(vec3(id, 3.0, 1.0))); r += 0.16 * (v - 0.5);
		} else if (motif == 3) { float n = bruit(P * 1.3) * 0.6 + bruit(P * 5.7) * 0.3 + bruit(P * 31.0) * 0.1; a *= 0.80 + 0.40 * n; }
		else if (motif == 6) r += 0.10 * (bruit(P * vec3(4.0, 160.0, 160.0)) - 0.5);
		ALBEDO = a; ROUGHNESS = r; METALLIC = metal; SPECULAR = motif == 5 || motif == 3 ? 0.25 : 0.5;
		EMISSION = a * L * mix(1.0, 0.45, metal);
		AO = clamp(dot(L, vec3(1.1)) + 0.10, 0.0, 1.0); AO_LIGHT_AFFECT = 0.0;      // un recoin sombre ne renvoie pas le plafond
	}
}
