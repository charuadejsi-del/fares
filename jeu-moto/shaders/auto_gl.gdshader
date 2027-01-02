shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_disabled;      // dans certains modeles, une facette sur deux est a l'envers : on dessine les deux sens
#include "res://shaders/auto.gdshaderinc"
uniform float fume = 0.0;      // film des vitres laterales et arriere, 0 a 1
uniform float dedans = 0.0;      // vu de la place du conducteur, le verre renvoie peu
uniform vec4 vitre = vec4(-1.0, 0.0, 0.0, 0.0);      // cote, z avant, z arriere, ouverture
// essuie-glaces : temps ecoule depuis le passage du balai a cet endroit (es_t : tours du mecanisme, negatif quand il est arrete)
uniform vec3 es_p1 = vec3(0.0); uniform vec3 es_p2 = vec3(0.0); uniform vec3 es_n = vec3(0.0, 1.0, 0.0); uniform vec2 es_l = vec2(0.0); uniform float es_t = -1.0; uniform float es_d = 1.5;
float balai(vec3 p, vec3 o, float l, vec3 u) {
	vec3 d = p - o; vec2 q = vec2(d.x, dot(d, u)); float r = length(q); float th = atan(q.y, q.x); if (r < 0.10 || r > l || th < -0.03 || th > 1.64 || abs(dot(d, es_n)) > 0.16) return 1.0;
	float a = acos(1.0 - 2.0 * clamp(th / 1.62, 0.0, 1.0)) / 6.2831853; return smoothstep(0.03, 2.6, min(fract(es_t - a), fract(es_t + a)) * es_d);
}
float net(vec3 p, vec3 o, float l, vec3 u) { vec3 d = p - o; vec2 q = vec2(d.x, dot(d, u)); float r = length(q); float th = atan(q.y, q.x); return r > 0.10 && r < l && th > -0.03 && th < 1.64 && abs(dot(d, es_n)) < 0.16 ? 1.0 : 0.0; }      // la ou passent les balais, le pare-brise reste propre
void vertex() { ly = VERTEX.y; mp = VERTEX; mn = NORMAL; cd = floor(UV2.y + 0.5); DECODE(false); }
void fragment() {
	if (vitre.w > 0.001 && mp.x * vitre.x > 0.42 && abs(mn.x) > 0.55 && mp.y > 0.86 && mp.z > vitre.y && mp.z < vitre.z && mp.y > mix(1.50, 0.88, vitre.w)) discard;      // vitre baissee
	if (dot(NORMAL, VIEW) < 0.0) NORMAL = -NORMAL;      // et la normale regarde toujours l'oeil
	vec3 c = lin(COLOR.rgb); float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = c; ROUGHNESS = 0.02; SPECULAR = 0.62; METALLIC = 0.0;
	float no_ = 0.0; float ro_ = 0.03; RAPE(ALBEDO, ro_, no_, vec3(0.6)) ROUGHNESS = ro_;
	#if ETAT
	float ep_ = 1.0; if (es_t >= 0.0 && mn.z < -0.2 && mp.y > 0.8) { vec3 u_ = normalize(cross(vec3(1.0, 0.0, 0.0), es_n)); ep_ = min(balai(mp, es_p1, es_l.x, u_), balai(mp, es_p2, es_l.y, u_)); }
	if (ep_ > 0.5) { PERLES(ALBEDO, ROUGHNESS) }
	else if (ep_ > 0.02) { vec3 n0_ = NORMAL; vec3 a0_ = ALBEDO; PERLES(ALBEDO, ROUGHNESS) NORMAL = normalize(mix(n0_, NORMAL, ep_ * 2.0)); ALBEDO = mix(a0_, ALBEDO, ep_ * 2.0); }      // les gouttes reviennent peu a peu apres le balai
	#endif
	ROUGHNESS = max(ROUGHNESS, 0.04); LOIN(ROUGHNESS)
	ALPHA = clamp(COLOR.a + f * 0.6, 0.0, 1.0); ALPHA = min(ALPHA, mix(1.0, mp.z < 0.3 ? 0.13 : 0.34, dedans));
	if (fume > 0.0 && cd < 0.5 && mp.y > 0.80 && !(mp.z > 1.50 && mp.y < 1.03) && COLOR.r < COLOR.g * 2.0 && !(mn.z < -0.22 && mp.z < 0.25 && abs(mn.x) < 0.62)) { ALBEDO = mix(ALBEDO, vec3(0.004), fume); ALPHA = mix(ALPHA, mix(0.985, 0.72, dedans), fume); }      // jamais sur le pare-brise, ni sur les feux
	      // assis au volant, le pare-brise est presque transparent
	if (crasse > 0.001) { float cr_ = crasse * (0.55 + 0.45 * n21(mp.xy * 26.0 + mp.z * 9.0)) * (0.55 + 0.45 * smoothstep(1.35, 0.95, mp.y)); if (es_l.x > 0.0 && mn.z < -0.2 && mp.y > 0.8) { vec3 v_ = normalize(cross(vec3(1.0, 0.0, 0.0), es_n)); cr_ *= 1.0 - 0.85 * max(net(mp, es_p1, es_l.x, v_), net(mp, es_p2, es_l.y, v_)); } ALBEDO = mix(ALBEDO, TERRE * 1.3, cr_ * 0.8); ROUGHNESS = mix(ROUGHNESS, 0.7, cr_); ALPHA = clamp(ALPHA + cr_ * 0.30, 0.0, 1.0); }
	if (cd > 5.5 && cd < 6.5) EMISSION = c * step(0.0, mp.z) * (0.06 + 1.6 * phare + 6.5 * frein);
	else if (cd > 7.5) { if (mp.z < 0.0) { EMISSION = vec3(1.0, 1.0, 1.06) * (1.1 + 7.0 * phare); ALPHA = 0.80; } }      // feux de jour derriere leur verre
	else if (cd > 6.5) EMISSION = vec3(1.0, 0.30, 0.01) * 5.0 * step(0.5, clign * sign(mp.x));
	SPECULAR *= mix(1.15, 0.22, dedans); ALBEDO *= ALPHA;      // le verre n'attenue pas son propre reflet : de dos, de face ou de cote, la vitre se voit
}
