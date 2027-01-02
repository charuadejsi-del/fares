shader_type spatial;
#include "res://shaders/auto.gdshaderinc"
uniform vec3 pot_a = vec3(0.0); uniform vec3 pot_b = vec3(0.0); uniform float pot_s = 0.0;      // sorties d'echappement d'origine : boite a effacer (pot_s : 1 des deux cotes, 2 un seul)
void vertex() { ly = VERTEX.y; mp = VERTEX; mn = NORMAL; cd = UV2.x > 0.01 ? 0.0 : floor(UV2.y + 0.5); DECODE(true); ROULE ORIGINE }
void fragment() {
	if (pot_s > 0.5 && cd < 0.5) { vec3 q_ = mp; if (pot_s < 1.5) q_.x = abs(q_.x); if (all(greaterThan(q_, pot_a)) && all(lessThan(q_, pot_b))) discard; }
	vec3 c = lin(COLOR.rgb); float d = dirt(NORMAL) * 0.6; float r = UV.x; float m = UV.y; float dist = -VERTEX.z; float k = fold(NORMAL);
	if (cd > 0.5 && cd < 3.5 && dist < 3.2) { float fa = smoothstep(3.2, 1.0, dist); float h = relief(plan(mp, mn), cd); NORMAL = normalize(mix(NORMAL, bosse(NORMAL, VERTEX, h), fa)); r = mix(r, cd < 1.5 ? 0.52 : 0.92, fa * (cd < 2.5 ? 1.0 : 0.0)); if (cd > 1.5 && cd < 2.5) c *= mix(1.0, 0.75 + 0.5 * tissu(plan(mp, mn)), fa); }
	ALBEDO = mix(c, vec3(0.085, 0.075, 0.062), d * 0.6); ROUGHNESS = mix(r, 0.85, d * 0.7); METALLIC = m * (1.0 - d * 0.5); SPECULAR = 0.5 * mix(0.30, 1.0, smoothstep(0.35, 0.90, COLOR.a));      // a l'abri du toit, le ciel ne se reflete presque plus
	float no_ = 0.0; RAPE(ALBEDO, ROUGHNESS, no_, vec3(0.05))
	ROUGHNESS = soft(ROUGHNESS, k); LOIN(ROUGHNESS)
	float cr_ = poudre(mp, mn, 0.0); ALBEDO = mix(ALBEDO, TERRE, cr_ * 0.80); ROUGHNESS = mix(ROUGHNESS, 0.93, cr_); METALLIC *= 1.0 - cr_; SPECULAR *= 1.0 - 0.6 * cr_;
	AO = COLOR.a * mix(1.0, 0.55, smoothstep(0.55, 0.05, ly)); AO_LIGHT_AFFECT = UV2.x > 0.01 ? 0.12 : 0.40;
	if (cd > 4.5 && cd < 5.5) EMISSION = vec3(1.0, 1.0, 1.06) * (1.5 + 9.0 * phare) * step(mp.z, 0.0);
	else if (cd > 5.5 && cd < 6.5) EMISSION = c * step(0.0, mp.z) * (0.25 + 2.4 * phare + 9.0 * frein);
	else if (cd > 7.5) EMISSION = vec3(1.0, 0.92, 0.78) * 6.5 * phare * smoothstep(0.2, 0.8, -mn.z + 0.35);
	else if (cd > 6.5) EMISSION = vec3(1.0, 0.32, 0.01) * 7.0 * step(0.5, clign * sign(mp.x));
}
