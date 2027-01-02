shader_type spatial;
#include "res://shaders/auto.gdshaderinc"
uniform float mate = 0.0; uniform float nacre = 0.0;      // finitions du garage
uniform float flocon = 1.0;      // paillettes de la peinture metallisee, 0 : peinture unie
void vertex() { ly = VERTEX.y; mp = VERTEX; mn = NORMAL; DECODE(false); }
void fragment() {
	float d = dirt(NORMAL) * 0.7; float vc_ = 1.0; float k = fold(NORMAL); float dist = -VERTEX.z; vec3 pc;
#if ETAT
	pc = paint;
#else
	pc = paint;
#endif
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0); float lum = dot(pc, vec3(0.333)); vec2 q = plan(mp, mn);
	vec3 c = pc * mix(1.0, mix(0.62, 1.16, pow(nv, 0.9)), 0.85 * flocon * smoothstep(0.66, 0.25, lum));      // la teinte s'assombrit de biais
	c *= mix(0.60, 0.84, smoothstep(0.22, 0.70, lum));      // sous le vernis la teinte est profonde : c'est la rue et le ciel qui font briller la tole
	// paillettes : chaque grain a sa pente, il s'allume sous un angle precis
	vec2 g = q * 1500.0; vec2 fw = fwidth(g); float fp = smoothstep(1.3, 0.45, max(fw.x, fw.y)) * flocon; if (fp > 0.0) { vec2 i = floor(g); vec3 fn = normalize(vec3(h22(i) - 0.5, 0.55)); float s = fract(dot(fn, VIEW * 7.0 + NORMAL * 5.0) + h21(i + 5.1)); c *= 1.0 + fp * (s * s * s * 0.9 - 0.22); }
	if (nacre > 0.0) { float fn_ = pow(1.0 - nv, 1.4); vec3 t_ = 0.5 + 0.5 * cos(6.2831853 * (vec3(0.02, 0.36, 0.68) + fn_ * 0.9 + lum * 0.5)); c = mix(c, c * 0.55 + t_ * (0.10 + 0.55 * lum), nacre * (0.20 + 0.55 * fn_)); }      // la teinte vire selon l'angle
	// peau d'orange du vernis
	float po = smoothstep(4.0, 0.8, dist); if (po > 0.0) NORMAL = normalize(mix(NORMAL, bosse(NORMAL, VERTEX, (n21(q * 210.0) + 0.5 * n21(q * 430.0)) * 0.000016), po));
	ALBEDO = mix(c, vec3(0.085, 0.075, 0.062), d * 0.8); ROUGHNESS = mix(0.035, 0.75, d); METALLIC = 0.0; SPECULAR = 0.90;
	ROUGHNESS = mix(ROUGHNESS, 0.50, mate); SPECULAR = mix(SPECULAR, 0.42, mate);
	RAPE(ALBEDO, ROUGHNESS, vc_, vec3(0.09, 0.085, 0.08)) ROUGHNESS = soft(ROUGHNESS, k); CLEARCOAT = 0.6 * vc_ * (1.0 - d) * (1.0 - mate); CLEARCOAT_ROUGHNESS = mix(0.42, 0.34, flocon);
	float cr_ = poudre(mp, mn, 1.0); ALBEDO = mix(ALBEDO, TERRE, cr_ * 0.88); ROUGHNESS = mix(ROUGHNESS, 0.90, cr_); SPECULAR *= 1.0 - 0.6 * cr_; CLEARCOAT *= 1.0 - cr_;
	PERLES(ALBEDO, ROUGHNESS) LOIN(ROUGHNESS)
	AO = COLOR.a * mix(1.0, 0.6, smoothstep(0.55, 0.05, ly)); AO_LIGHT_AFFECT = 0.35;
}
