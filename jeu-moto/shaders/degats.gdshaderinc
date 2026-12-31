// marques de choc et de frottement, reperees dans l'espace de la piece (jamais des autocollants)
#define MK 12
uniform int mk_n = 0;
uniform vec4 mk_p[MK];      // centre, demi-largeur
uniform vec4 mk_d[MK];      // sens du glissement, demi-longueur
uniform vec4 mk_q[MK];      // normale au contact, profondeur 0..1
uniform float fel = 0.0;    // verre ou miroir : 0 intact, 1 brise
uniform vec3 fel_c = vec3(0.0);
uniform vec3 fel_n = vec3(0.0, 0.0, 1.0);
float dh(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float dn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(dh(i), dh(i + vec2(1.0, 0.0)), f.x), mix(dh(i + vec2(0.0, 1.0)), dh(i + vec2(1.0, 1.0)), f.x), f.y); }
// x : part de surface usee, y : part mise a nu (matiere du dessous)
vec2 usure(vec3 p, vec3 n) {
	vec2 o = vec2(0.0); vec3 fp = fwidth(p); float net = clamp(1.6 - max(fp.x, max(fp.y, fp.z)) * 520.0, 0.0, 1.0);      // de loin les rayures se fondent au lieu de scintiller
	for (int i = 0; i < mk_n; i++) {
		vec3 d = p - mk_p[i].xyz; float R = mk_p[i].w; float L = mk_d[i].w; float dep = mk_q[i].w;
		if (dot(d, d) > (L + R * 1.6) * (L + R * 1.6) + 0.002) continue;
		float nn = dot(n, mk_q[i].xyz); if (nn < 0.08 || abs(dot(d, mk_q[i].xyz)) > 0.07) continue;
		float al = dot(d, mk_d[i].xyz); float tr = dot(d, cross(mk_q[i].xyz, mk_d[i].xyz)); float sd = float(i) * 7.31;
		float e = length(vec2(max(abs(al) - L, 0.0), tr)) / R; e += (dn(vec2(al * 34.0 + sd, tr * 60.0)) - 0.5) * 0.7;
		float m = (1.0 - smoothstep(0.55, 1.15, e)) * smoothstep(0.08, 0.35, nn);
		float st = dn(vec2(al * 9.0 + sd, tr * 420.0 + sd)) * 0.6 + dn(vec2(al * 26.0, tr * 950.0 + sd)) * 0.4; st = mix(0.40 + 0.35 * dn(vec2(al * 9.0 + sd, tr * 90.0)), st, net);      // rayures dans le sens du glissement
		float s = smoothstep(0.76 - dep * 0.60, 0.88 - dep * 0.54, st) * m;
		o.x = max(o.x, s); o.y = max(o.y, s * smoothstep(0.40, 0.95, dep) * smoothstep(0.50, 0.62, st));
	}
	return o;
}
// creux du metal ou du plastique autour d'un gros choc
vec3 creux(vec3 p) {
	vec3 o = vec3(0.0);
	for (int i = 0; i < mk_n; i++) { float dep = mk_q[i].w; if (dep < 0.62) continue; vec3 d = p - mk_p[i].xyz; float R = mk_p[i].w * 1.5; o -= mk_q[i].xyz * (dep - 0.6) * 0.045 * exp(-dot(d, d) / (R * R)); }
	return o;
}
// fissures en etoile autour du point d'impact
float felure(vec3 p) {
	if (fel <= 0.0) return 0.0;
	vec3 u = normalize(cross(abs(fel_n.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), fel_n)); vec3 w = cross(fel_n, u); vec3 d = p - fel_c; vec2 q = vec2(dot(d, u), dot(d, w)); float r = length(q);
	float a = atan(q.y, q.x) / 6.28318 + 0.5; float nb = 11.0; float s = a * nb + (dn(vec2(a * 40.0, r * 30.0)) - 0.5) * 0.25; float id = floor(s); float wd = 0.0010 + 0.0006 * fel;
	float ra = abs(fract(s) - 0.5 - (dh(vec2(id, 3.0)) - 0.5) * 0.6) * r * 6.28318 / nb; float reach = (0.03 + 0.25 * fel) * (0.5 + dh(vec2(id, 9.0)));
	float l1 = (1.0 - smoothstep(wd * 0.4, wd * 1.6, ra)) * (1.0 - smoothstep(reach * 0.7, reach, r));
	float rr = r * 34.0 + dh(vec2(id, 5.0)) * 0.8; float l2 = (1.0 - smoothstep(0.02, 0.07, abs(fract(rr) - 0.5))) * step(dh(vec2(id, floor(rr))), fel * 0.55) * step(r, reach);
	return clamp(max(l1, l2), 0.0, 1.0);
}
