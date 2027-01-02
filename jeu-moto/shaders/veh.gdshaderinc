// Vehicules : la roue tourne autour de son axe (UV2 = rayon, position z)
// INSTANCE_CUSTOM = (angle, peinture rgb). Sur ordinateur, les parties entieres portent l'etat de la voiture :
//   x : degats (2 bits par zone : avant g, avant d, arriere g, arriere d, flanc g, flanc d), y : braquage 0..63, w : demi-longueur en dm
global uniform float night;
global uniform float wet;
varying float ly;
varying vec3 paint;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define ETAT 0
#else
#define ETAT 1
varying flat int vd; varying flat float vl; varying vec3 vp; varying vec3 vn;
float vh(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vno(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(vh(i), vh(i + vec2(1.0, 0.0)), f.x), mix(vh(i + vec2(0.0, 1.0)), vh(i + vec2(1.0, 1.0)), f.x), f.y); }
// gravite 0..1 du choc a cet endroit de la carrosserie
float zone(vec3 p) {
	if (vd == 0) return 0.0;
	float av = smoothstep(vl - 0.95, vl - 0.35, -p.z); float ar = smoothstep(vl - 0.95, vl - 0.35, p.z); float g = smoothstep(0.25, -0.25, p.x); float fl = (1.0 - av) * (1.0 - ar) * smoothstep(vl * 0.75, vl * 0.35, abs(p.z)) * smoothstep(0.5, 0.75, abs(p.x));
	float o = max(max(av * g * float(vd & 3), av * (1.0 - g) * float((vd >> 2) & 3)), max(ar * g * float((vd >> 4) & 3), ar * (1.0 - g) * float((vd >> 6) & 3))); o = max(o, fl * (p.x < 0.0 ? float((vd >> 8) & 3) : float((vd >> 10) & 3)));
	return o / 3.0 * smoothstep(1.15, 0.85, p.y) * smoothstep(0.12, 0.25, p.y);
}
void froisse(inout vec3 v, vec3 n) { float k = zone(v); if (k > 0.0) { float b = vno(v.zy * 5.0 + v.x * 3.0) * 0.7 + vno(v.xy * 11.0) * 0.3; v -= normalize(vec3(sign(v.x) * 0.5, 0.0, v.z / vl)) * k * k * 0.24 * b; v.y -= k * k * 0.045 * b; } }
// x : peinture rapee, y : tole ou plastique nu
vec2 rape() {
	float k = zone(vp); if (k <= 0.0) return vec2(0.0);
	float w = max(fwidth(vp.y), fwidth(vp.z)); float st = mix(vno(vec2((abs(vn.x) > 0.6 ? vp.z : vp.x) * 7.0, vp.y * 130.0)), 0.5, clamp(w * 90.0 - 0.3, 0.0, 1.0)); float pl = vno(vp.zy * 4.0 + vp.x * 5.0);
	float s = smoothstep(1.02 - k * 0.42, 1.08 - k * 0.38, st * 0.62 + pl * 0.62); return vec2(s, s * smoothstep(0.5, 0.9, k));
}
#endif
void wheel(inout vec3 v, inout vec3 n, vec2 ax, float a, float br) {
	if (ax.x > 0.01) {
		if (ax.x > 5.0) { ax.x -= 10.0; a = 0.0; }      // etrier de frein : il braque avec la roue, il ne tourne pas
		float c = cos(a); float s = sin(a); vec2 d = v.yz - ax;
		v.yz = ax + vec2(d.x * c - d.y * s, d.x * s + d.y * c);
		n.yz = vec2(n.y * c - n.z * s, n.y * s + n.z * c);
		if (ax.y < 0.0 && abs(br) > 0.001) { float x0 = sign(v.x) * (ax.x > 0.42 ? 1.02 : 0.74); float cb = cos(br); float sb = sin(br); vec2 q = vec2(v.x - x0, v.z - ax.y); v.x = x0 + q.x * cb - q.y * sb; v.z = ax.y + q.x * sb + q.y * cb; n.xz = vec2(n.x * cb - n.z * sb, n.x * sb + n.z * cb); }      // roues directrices
	}
}
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }
// plis et petites pieces : la normale varie vite d'un pixel a l'autre, le reflet s'etale au lieu de scintiller
float fold(vec3 n) { vec3 a = dFdx(n); vec3 b = dFdy(n); return min(dot(a, a) + dot(b, b), 1.0); }
// de loin, le vernis s'etale : le soleil ne s'y allume plus en points blancs qui clignotent
#define LOIN(rr) rr = max(rr, 0.34 * smoothstep(9.0, 60.0, -VERTEX.z));
float soft(float r, float k) { float a = r * r; return sqrt(sqrt(a * a + min(k * 0.55, 0.20))); }
// poussiere et salete pres du sol
float dirt(vec3 wn) { return smoothstep(0.62, 0.10, ly) * 0.30 * (1.0 - 0.55 * wet); }
#if ETAT
global uniform float pluie;
global uniform float horloge;
float ph2(vec2 p) { vec3 a = fract(vec3(p.xyx) * 0.1031); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }
// relief de l'eau posee sur la tole : gouttes bombees sur le dessus, filets qui descendent sur les flancs
float perles(vec3 p, vec3 n, out float eauv) {
	eauv = 0.0; float w = max(wet * 0.9, pluie); if (w < 0.05) return 0.0; vec2 u = abs(n.y) > 0.55 ? p.xz : abs(n.x) > abs(n.z) ? p.zy : p.xy; float haut = smoothstep(0.35, 0.75, n.y); float o = 0.0;
	for (int k = 0; k < 2; k++) {
		float d = k == 0 ? 46.0 : 82.0; vec2 q = u * d; if (haut < 0.5) q.y += floor(horloge * (2.0 + float(k)) + ph2(vec2(floor(q.x), 3.0)) * 9.0) * 0.0 + horloge * 0.9 * step(0.72, ph2(vec2(floor(q.x), 7.0 + float(k)))) * pluie;
		vec2 id = floor(q); float h = ph2(id + float(k) * 17.0); if (h > 0.62 * w) continue; vec2 c = fract(q) - 0.5 - (vec2(ph2(id + 3.3), ph2(id + 6.1)) - 0.5) * 0.45; if (haut < 0.5) c.y *= 0.62; float r = 0.16 + 0.24 * ph2(id + 9.7); o = max(o, sqrt(max(0.0, 1.0 - dot(c, c) / (r * r))) * r);
	}
	eauv = o; return o * 0.010;
}
#define PERLES(cc, rr) if (-VERTEX.z < 13.0) { float ev_; float he_ = perles(vp, vn, ev_); if (ev_ > 0.0 || wet > 0.05) { float fa_ = smoothstep(13.0, 6.0, -VERTEX.z); vec3 px_ = dFdx(VERTEX); vec3 py_ = dFdy(VERTEX); vec3 r1_ = cross(py_, NORMAL); vec3 r2_ = cross(NORMAL, px_); float de_ = dot(px_, r1_); vec3 g_ = sign(de_) * (dFdx(he_) * r1_ + dFdy(he_) * r2_); NORMAL = normalize(abs(de_) * NORMAL - g_ * fa_ * 0.55); rr = mix(rr, 0.03, clamp(ev_ * 4.0, 0.0, 1.0) * fa_); cc *= 1.0 - 0.14 * clamp(ev_ * 3.0, 0.0, 1.0) * fa_; } }
#else
#define PERLES(cc, rr)
#endif
// la caisse bouge sur ses ressorts (plongee, roulis, debattement), les roues restent sur la chaussee ; y porte la plongee, z le roulis et le debattement
void caisse(inout vec3 v, inout vec3 n, float y, float z) {
	float di = (floor(y / 64.0) - 128.0) / 127.0 * 0.10; float rl = (mod(z, 256.0) - 128.0) / 127.0 * 0.12; float he = (floor(z / 256.0) - 64.0) / 63.0 * 0.08; if (abs(di) + abs(rl) + abs(he) < 0.0004) return;
	float c = cos(di), s = sin(di); v.yz = vec2(v.y * c - v.z * s, v.y * s + v.z * c); n.yz = vec2(n.y * c - n.z * s, n.y * s + n.z * c);
	c = cos(rl); s = sin(rl); v.xy = vec2(v.x * c - v.y * s, v.x * s + v.y * c); n.xy = vec2(n.x * c - n.y * s, n.x * s + n.y * c); v.y += he;
}
#if ETAT
#define DECODE(roue) float cy_ = floor(INSTANCE_CUSTOM.y); float cz_ = floor(INSTANCE_CUSTOM.z); float br_ = (mod(cy_, 64.0) - 32.0) / 32.0 * 0.62; paint = fract(INSTANCE_CUSTOM.yzw); vd = int(INSTANCE_CUSTOM.x / 6.2831853 + 0.0001); vl = max(floor(INSTANCE_CUSTOM.w) * 0.1, 1.5); vp = VERTEX; vn = NORMAL; if (roue && UV2.x > 0.01) vd = 0; if (vd > 0) froisse(VERTEX, NORMAL); if (!(roue && UV2.x > 0.01)) caisse(VERTEX, NORMAL, cy_, cz_); if (roue) wheel(VERTEX, NORMAL, UV2, INSTANCE_CUSTOM.x, br_)
#define RAPE(c, r, ct, nu) if (vd > 0) { vec2 u_ = rape(); c = mix(c, mix(vec3(0.30), nu, u_.y), u_.x * 0.9); r = mix(r, 0.75, u_.x); ct *= 1.0 - u_.x; }
#else
#define DECODE(roue) paint = INSTANCE_CUSTOM.yzw; if (roue) wheel(VERTEX, NORMAL, UV2, INSTANCE_CUSTOM.x, 0.0)
#define RAPE(c, r, ct, nu)
#endif
