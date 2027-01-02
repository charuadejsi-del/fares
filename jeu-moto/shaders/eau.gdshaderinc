#include "res://shaders/lueurs.gdshaderinc"
// eau sur la chaussee : abri sous les ponts et tunnels, sechage irregulier, flaques, impacts, reflets des feux
global uniform float wet;      // humidite accumulee de la chaussee
global uniform float pluie;    // intensite de l'averse
global uniform float flaque;   // niveau des flaques
global uniform float horloge;  // temps de simulation : gyrophares, impacts et reflets avancent ensemble
uniform sampler2D couvert : filter_nearest, repeat_disable;      // altitude de ce qui couvre le sol (0 : ciel libre)
uniform vec4 couv = vec4(0.0);      // x0, z0, largeur, longueur ; largeur 0 : ville sans ouvrage couvrant
uniform int src_n = 0;
uniform vec4 src_p[16];      // position, force
uniform vec4 src_c[16];      // couleur, rayon apparent
float couvre(ivec2 i, float y) { float h = texelFetch(couvert, clamp(i, ivec2(0), textureSize(couvert, 0) - 1), 0).r * 255.0; return h > 0.5 && y + 1.8 < (h - 1.0) * 1.35 ? 1.0 : 0.0; }
// 1 : ciel libre, 0 : abrite. pas : etalement en cases de 2 m
float ciel(vec3 p, int pas) {
	if (couv.z <= 0.0) return 1.0;
	vec2 u = (p.xz - couv.xy) / couv.zw * vec2(textureSize(couvert, 0)) / float(pas) - 0.5; vec2 f = fract(u); ivec2 i = ivec2(floor(u)) * pas + pas / 2;
	return 1.0 - mix(mix(couvre(i, p.y), couvre(i + ivec2(pas, 0), p.y), f.x), mix(couvre(i + ivec2(0, pas), p.y), couvre(i + ivec2(pas, pas), p.y), f.x), f.y);
}
// x : film d'eau, y : flaque, z : ciel libre. n, n2 : bruits de la chaussee, plat : 1 sur le plat, bord : 1 dans le caniveau
vec3 eau(vec3 p, float n, float n2, float plat, float bord) {
	if (wet + flaque < 0.004) return vec3(0.0, 0.0, 1.0);
	float c = ciel(p, 1); float l = mix(ciel(p, 3), c, 0.35);      // l'humidite entre de quelques metres sous l'abri
	float w = smoothstep(0.0, 1.0, wet * 1.55 - 0.30 * (1.0 - n2) - 0.25 * (1.0 - bord) * (1.0 - n)) * l;
	float s = mix(0.86, 0.455, flaque) - 0.10 * bord; float q = smoothstep(s, s + mix(0.05, 0.14, flaque), n * 0.75 + n2 * 0.25) * step(0.02, flaque) * plat * smoothstep(0.25, 0.8, l);
	return vec3(max(w, q), q, c);
}
float hs(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
// ronds des gouttes dans l'eau : pente de la surface
vec2 ronds(vec2 p, float net) {
	vec2 g = vec2(0.0); if (pluie * net < 0.01) return g;
	for (int k = 0; k < 2; k++) {
		vec2 u = p * (3.1 + 1.7 * float(k)) + float(k) * 7.7; vec2 id = floor(u); float h = hs(id); float t = horloge * (1.3 + 0.5 * h) + h * 17.0; float ph = fract(t); if (hs(id + floor(t) * 3.1) > 0.25 + 0.75 * pluie) continue;
		vec2 c = fract(u) - 0.5 - (vec2(hs(id + 5.3 + floor(t)), hs(id + 9.1 + floor(t))) - 0.5) * 0.4; float r = length(c); float a = ph * 0.42;
		g += c / max(r, 0.001) * sin((r - a) * 70.0) * smoothstep(0.09, 0.0, abs(r - a)) * (1.0 - ph) * smoothstep(0.5, 0.4, r);
	}
	return g * net;
}
// reflet speculaire de chaque source proche, etire par l'incidence rasante et brise par le grain
vec3 reflets(vec3 p, vec3 n, vec3 v, float rug) {
	vec3 o = vec3(0.0); float a = max(rug * rug, 0.012); float nv = max(dot(n, v), 0.02);
	for (int i = 0; i < src_n; i++) {
		vec3 d = src_p[i].xyz - p; float d2 = dot(d, d); if (d2 > 9000.0 || d.y < 0.05 || d.y > 14.0) continue;      // jamais a travers une dalle
		vec3 l = d * inversesqrt(d2); float nl = dot(n, l); if (nl <= 0.0) continue;
		vec3 h = normalize(l + v); float nh = max(dot(n, h), 0.0); float a2 = min(a + src_c[i].w * inversesqrt(d2) * 0.5, 1.0); a2 *= a2; float q = nh * nh * (a2 - 1.0) + 1.0; float D = a2 / (3.1416 * q * q);
		float F = 0.02 + 0.98 * pow(1.0 - max(dot(h, v), 0.0), 5.0); float k = a * 0.5; float G = 1.0 / ((nv * (1.0 - k) + k) * (nl * (1.0 - k) + k) * 4.0);
		o += src_c[i].rgb * (src_p[i].w * min(D * F * G, 60.0) * nl / (d2 + 0.6));
	}
	return min(o, vec3(6.0));
}

// rides de l'eau : le vent sur les flaques, le courant dans le caniveau (pente de la surface)
vec2 vagues(vec2 p, sampler2D no, float bord, float net) {
	vec2 a = textureLod(no, p * 0.55 + vec2(horloge * 0.050, horloge * 0.031), 0.0).rg - textureLod(no, p * 0.55 + vec2(0.012, 0.0) + vec2(horloge * 0.050, horloge * 0.031), 0.0).rg;
	vec2 b = textureLod(no, p.yx * 1.3 - vec2(horloge * 0.071, -horloge * 0.043), 0.0).rg - textureLod(no, p.yx * 1.3 + vec2(0.0, 0.012) - vec2(horloge * 0.071, -horloge * 0.043), 0.0).rg;
	return (vec2(a.x, b.x) * mix(1.2, 2.6, pluie) + vec2(b.x, a.x) * bord * 3.0) * net;
}
// crepitement de l'averse sur l'eau, la ou les ronds ne se distinguent plus
float crepite(vec2 p, float loin) { if (pluie * loin < 0.02) return 0.0; vec2 c = floor(p * 7.0); return step(1.0 - 0.075 * pluie, hs(c + mod(floor(horloge * 15.0), 611.0) * 1.7)) * loin; }
