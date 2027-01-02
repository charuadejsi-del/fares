shader_type spatial;
render_mode cull_disabled;
// Jantes, freins et sorties d'echappement du garage (tools/pc/jantes.py). UV.x : matiere, UV.y : occlusion
// 0 peinture, 1 bord, 2 fut, 3 vis, 4 cache, 5 disque, 6 etrier, 7 moyeu, 8 sortie chromee, 9 interieur, 10 titane, 11 carbone, 12 sortie noire
#include "res://shaders/auto.gdshaderinc"
uniform vec3 teinte : source_color = vec3(0.6);
uniform int fini = 0;      // 0 vernie, 1 mate, 2 face polie, 3 chromee
uniform vec3 pince : source_color = vec3(0.6, 0.02, 0.02);
uniform float bord_poli = 0.0;
varying flat float id; varying vec2 loc; varying float bout;
void vertex() {
	ly = VERTEX.y; mp = VERTEX; mn = NORMAL; id = floor(UV.x + 0.5); vec2 ax = UV2; if (ax.x > 5.0) ax.x -= 10.0; loc = ax.x > 0.01 ? (VERTEX.yz - ax) / ax.x : vec2(0.0); bout = UV2.y;
	DECODE(true); ROULE
}
float rayure(float r) { return n21(vec2(r * 900.0, 3.0)) * 0.5 + n21(vec2(r * 2600.0, 9.0)) * 0.5; }
void fragment() {
	float ra = length(loc); vec3 c = teinte; float r = 0.26; float m = 0.35; float co = 0.85; float ao = UV.y; float dist = -VERTEX.z; float face = smoothstep(0.90, 0.985, abs(mn.x));
	if (fini == 1) { r = 0.58; m = 0.10; co = 0.0; }
	else if (fini == 3) { c = vec3(0.86, 0.87, 0.89); r = 0.055; m = 1.0; co = 0.0; }
	if (id < 0.5) {
		if (fini == 2 && face > 0.0) { c = mix(c, vec3(0.78, 0.79, 0.81), face); r = mix(r, 0.17 + 0.10 * rayure(ra) * smoothstep(6.0, 1.5, dist), face); m = mix(m, 1.0, face); co *= 1.0 - 0.6 * face; }
	} else if (id < 1.5) { float po = fini == 2 || fini == 3 ? 1.0 : bord_poli; c = mix(c, vec3(0.84, 0.85, 0.87), po); r = mix(r, 0.07, po); m = mix(m, 1.0, po); co *= 1.0 - po; }
	else if (id < 2.5) { c = mix(c * 0.55, vec3(0.05), 0.35); r = 0.45; m = 0.5; co = 0.0; }
	else if (id < 3.5) { c = vec3(0.62); r = 0.22; m = 1.0; co = 0.0; }
	else if (id < 4.5) { float an = smoothstep(0.004, 0.0, abs(ra - 0.066) - 0.0035); c = mix(vec3(0.012), vec3(0.80, 0.81, 0.83), an); m = an; r = 0.12; co = 1.0; }
	else if (id < 5.5) {      // disque : frotte en cercles, perce
		float a = atan(loc.y, loc.x); float k = smoothstep(0.02, 0.06, ra); float tr = 0.0; float R_ = ra / 0.72;
		for (int i = 0; i < 3; i++) { float rr = 0.50 + 0.115 * float(i); float n = 18.0; float da = (fract((a + float(i) * 0.12) / 6.2831853 * n) - 0.5) / n * 6.2831853 * rr; tr = max(tr, smoothstep(0.016, 0.010, length(vec2(da, ra / 0.735 * 0.735 - rr * 0.735)))); }
		c = mix(vec3(0.46, 0.46, 0.47) * (0.86 + 0.22 * rayure(ra * 0.5)), vec3(0.02), tr * step(0.85, abs(mn.x))); r = 0.34; m = 1.0 - tr; co = 0.0; }
	else if (id < 6.5) { c = pince; r = 0.24; m = 0.0; co = 1.0; }
	else if (id < 7.5) { c = vec3(0.045); r = 0.55; m = 0.5; co = 0.0; }
	else if (id < 8.5) { c = vec3(0.84, 0.85, 0.87); r = 0.07; m = 1.0; co = 0.0; }
	else if (id < 9.5) { c = vec3(0.012); r = 0.85; m = 0.0; co = 0.0; }
	else if (id < 10.5) { float t = clamp(bout / 0.16, 0.0, 1.0); vec3 ti = vec3(0.55, 0.53, 0.50); c = mix(vec3(0.10, 0.20, 0.62), vec3(0.42, 0.16, 0.52), smoothstep(0.10, 0.30, t)); c = mix(c, vec3(0.72, 0.46, 0.16), smoothstep(0.30, 0.52, t)); c = mix(c, ti, smoothstep(0.52, 0.85, t)); r = 0.20; m = 1.0; co = 0.0; }      // titane bleui au bout
	else if (id < 11.5) { vec2 q = vec2(atan(mn.y, mn.x) * 9.0, bout * 130.0); vec2 g = floor(q); float s = mod(g.x + g.y, 4.0); vec2 f = fract(q) - 0.5; float w = s < 2.0 ? 1.0 - f.x * f.x * 2.0 : 0.45 - f.y * f.y * 0.6; c = vec3(0.016 + 0.040 * w); r = 0.35; m = 0.2; co = 1.0; }
	else { c = vec3(0.018); r = 0.30; m = 0.6; co = 0.4; }
	float d = id < 7.5 ? dirt(NORMAL) * 0.35 : 0.0; float k_ = fold(NORMAL);
	ALBEDO = mix(c, vec3(0.085, 0.075, 0.062), d); METALLIC = m * (1.0 - d); ROUGHNESS = soft(mix(r, 0.8, d), k_); SPECULAR = 0.5; CLEARCOAT = co * (1.0 - d); CLEARCOAT_ROUGHNESS = 0.06;
	float cr_ = poudre(mp, mn, 1.0) * (id > 7.5 ? 0.5 : 0.8); ALBEDO = mix(ALBEDO, TERRE, cr_ * 0.75); ROUGHNESS = mix(ROUGHNESS, 0.92, cr_); METALLIC *= 1.0 - cr_; CLEARCOAT *= 1.0 - cr_;
	PERLES(ALBEDO, ROUGHNESS) LOIN(ROUGHNESS)
	AO = ao * mix(1.0, 0.6, smoothstep(0.45, 0.02, ly)); AO_LIGHT_AFFECT = 0.55;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
