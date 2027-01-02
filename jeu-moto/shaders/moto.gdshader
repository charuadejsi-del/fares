shader_type spatial;
render_mode cull_disabled;
// Motos : couleur par sommet ou texture, peinture au choix, vernis, feux
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float use_tex = 0.0;
uniform float use_n = 0.0;
uniform float use_paint = 0.0;
uniform vec3 paint : source_color = vec3(0.1);
uniform float rough = 0.5;
uniform float metal = 0.0;
uniform float coat = 0.0;
uniform float lamp = 0.0;      // 1 : feux (avant blanc, arriere rouge)
uniform float cut = 0.0;       // 1 : texture percee (disques)
uniform float y0 = 0.0;        // hauteur du noeud (roues) : l'ombre du sol depend de la hauteur reelle
uniform float head_e = 0.4;
uniform float tail_e = 0.7;
global uniform float wet;
uniform float jan = 0.0;       // jante rapee par les trottoirs et les chocs
#include "res://shaders/degats.gdshaderinc"
// preparation au garage : jante (signature rugosite, metal de la piece) et echappement (boite et signatures)
uniform float jt = 0.0; uniform vec3 jc : source_color = vec3(0.5); uniform int jf = 0; uniform vec4 sj = vec4(0.0);
uniform int pot = 0; uniform vec3 pa = vec3(0.0); uniform vec3 pb = vec3(0.0); uniform vec4 sp = vec4(0.0); uniform vec4 sp2 = vec4(-9.0);
bool sig(vec2 u, vec2 q) { return abs(u.x - q.x) + abs(u.y - q.y) < 0.025; }
varying vec3 lp;
varying vec3 ln;
float fold(vec3 n) { vec3 a = dFdx(n); vec3 b = dFdy(n); return min(dot(a, a) + dot(b, b), 1.0); }
float soft(float r, float k) { float a = r * r; return sqrt(sqrt(a * a + min(k * 0.55, 0.20))); }
void vertex() { lp = VERTEX; ln = NORMAL; if (mk_n > 0) VERTEX += creux(VERTEX); }
void fragment() {
	vec4 t = texture(tex, UV); vec3 vc = pow(COLOR.rgb, vec3(2.2));
	if (cut > 0.5 && t.a < 0.4) discard;
	vec3 c = mix(vc, t.rgb, use_tex); float r = mix(UV.x, rough, use_tex); float m = mix(UV.y, metal * smoothstep(0.10, 0.42, dot(t.rgb, vec3(0.333))), use_tex);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	c = mix(c, mix(paint, paint * 1.3 + 0.006, fr * 0.5), use_paint);
	float co = coat;
	if (jt > 0.5 && (use_tex > 0.5 || sig(UV, sj.xy) || sig(UV, sj.zw))) {      // 0 laque, 1 mat, 2 face polie, 3 chrome
		float g = use_tex > 0.5 ? clamp(dot(t.rgb, vec3(0.333)) * 2.0 + 0.82, 0.8, 1.25) : 1.0; float fa = smoothstep(0.55, 0.85, abs(normalize(ln).x));
		c = jc * g; m = jf == 3 ? 1.0 : 0.25; r = jf == 1 ? 0.55 : jf == 3 ? 0.07 : 0.22; co = jf == 1 || jf == 3 ? 0.0 : 0.7; if (jf == 2) { c = mix(c, vec3(0.62), fa); m = mix(m, 1.0, fa); r = mix(r, 0.18, fa); co *= 1.0 - fa; }
	}
	if (pot > 0 && all(greaterThan(lp, pa)) && all(lessThan(lp, pb)) && (use_tex > 0.5 || sig(UV, sp.xy) || sig(UV, sp.zw) || sig(UV, sp2.xy) || sig(UV, sp2.zw))) {
		co = 0.0; m = 1.0; r = 0.10; c = vec3(0.80, 0.81, 0.83);
		if (pot == 2) { float h = clamp((lp.z - pa.z) / max(pb.z - pa.z, 0.01), 0.0, 1.0); vec3 ti = vec3(0.50, 0.47, 0.44); c = mix(ti, vec3(0.10, 0.16, 0.52), smoothstep(0.62, 0.80, h)); c = mix(c, vec3(0.42, 0.14, 0.44), smoothstep(0.80, 0.90, h) * 0.7); c = mix(c, vec3(0.70, 0.45, 0.16), smoothstep(0.90, 1.0, h) * 0.8); r = 0.26; }
		if (pot == 3) { vec2 w = vec2(atan(lp.y - (pa.y + pb.y) * 0.5, lp.x - (pa.x + pb.x) * 0.5) * 9.0, lp.z * 130.0); float k2 = step(0.5, fract((w.x + w.y) * 0.5)) ; c = mix(vec3(0.012), vec3(0.055, 0.057, 0.062), k2); m = 0.0; r = mix(0.38, 0.26, k2); co = 0.9; }
		if (pot == 4) { c = vec3(0.022, 0.022, 0.024); m = 0.25; r = 0.48; }
	}
	vec2 u = mk_n > 0 ? usure(lp, normalize(ln)) : vec2(0.0);
	if (jan > 0.0) { float rj = length(lp.yz) / max(y0, 0.01); float an = atan(lp.y, lp.z); u.x = max(u.x, smoothstep(0.50, 0.60, rj) * (1.0 - smoothstep(0.80, 0.84, rj)) * (1.0 - smoothstep(0.66, 0.78, r)) * smoothstep(1.0 - jan * 0.75, 1.06 - jan * 0.6, dn(vec2(an * 5.0, 2.0)) * 0.6 + dn(vec2(an * 70.0, lp.x * 300.0)) * 0.4)); u.y = u.x; }
	if (u.x > 0.0) {      // peinture : blanchie puis plastique nu ; metal : rayure claire ; plastique noir : blanchi
		float me = smoothstep(0.4, 0.7, m); vec3 dessous = mix(mix(vec3(0.42), vec3(0.030), u.y), vec3(0.62, 0.62, 0.64), me); if (use_paint < 0.5 && dot(c, vec3(0.333)) < 0.05) dessous = mix(vec3(0.115), vec3(0.62, 0.62, 0.64), me);
		c = mix(c, dessous, u.x * 0.92); r = mix(r, mix(0.80, 0.42, me), u.x); co *= 1.0 - u.x;
	}
	if (fel > 0.0 && dot(normalize(ln), fel_n) > 0.35) { float f = felure(lp); c = mix(c, vec3(0.75), f); r = mix(r, 0.6, f); m *= 1.0 - f; }
	float y = lp.y + y0; float d = smoothstep(0.40, 0.05, y) * 0.08; float k = fold(NORMAL);
	ALBEDO = mix(c, vec3(0.10, 0.09, 0.075), d); METALLIC = m * (1.0 - d); SPECULAR = mix(0.5, 0.12, smoothstep(0.45, 0.85, r)) * (1.0 - 0.5 * u.x); AO = mix(1.0, 0.30, smoothstep(0.75, 0.05, y)); AO_LIGHT_AFFECT = 0.25;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ROUGHNESS = soft(r * mix(1.0, 0.7, wet), k); float ct = co * (1.0 - smoothstep(0.05, 0.5, k)); CLEARCOAT = ct; CLEARCOAT_ROUGHNESS = soft(0.05, k);
#else
	ROUGHNESS = soft(mix(r * mix(1.0, 0.7, wet), 0.04, co), k); METALLIC *= 1.0 - co; SPECULAR = mix(SPECULAR, 0.58, co); CLEARCOAT = 0.6 * co; CLEARCOAT_ROUGHNESS = 0.40;      // vernis en premier : il renvoie la rue
#endif
	if (use_n > 0.5) NORMAL_MAP = texture(nrm, UV).xyz;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	if (mk_n > 0) { float h = u.x * 0.00045; vec3 px = dFdx(VERTEX); vec3 py = dFdy(VERTEX); vec3 r1 = cross(py, NORMAL); vec3 r2 = cross(NORMAL, px); float de = dot(px, r1); vec3 g = sign(de) * (dFdx(h) * r1 + dFdy(h) * r2); NORMAL = normalize(abs(de) * NORMAL + g); }      // creux des rayures
	float red = step(0.0, lp.z);
	EMISSION = lamp * mix(c * head_e, vec3(1.0, 0.05, 0.03) * max(c.r, 0.25) * tail_e, red);
	if (fel > 0.0 && lamp > 0.5) EMISSION *= (1.0 - 0.96 * smoothstep(1.0 - fel * 0.95, 1.06 - fel * 0.9, dn(lp.xy * 55.0) * 0.7 + 0.15)) * (1.0 - 0.8 * felure(lp));      // diodes mortes et verre fendu
}
