shader_type spatial;
// Facades, version PC : relief par marche de rayon et ombre du soleil dans les creux.
#define RELIEF
#include "res://shaders/imm.gdshaderinc"
varying float shade;
void fragment() {
	float nf = cu.y, st = mod(cu.x, 8.0), gs = floor(cu.x / 8.0), sd = mod(cu.z, 1000.0), top = GR + nf * FL; float y = m.y; vec2 uv; float lay = st, cell = -1.0, mir = 1.0;
	vec2 dmx = dFdx(m), dmy = dFdy(m); float kv = 384.0 / 2048.0 / FL;
#ifdef RELIEF
	bool pres = cu.z < 999.5 && distance(org.xy + org.zw * (floor(m.x) + 0.5) / cu.w, oeil) < 76.0; float fx = fract(m.x);      // assez pres pour le vrai relief
#endif
	if (y < GR) { lay = gs; kv = 384.0 / 2048.0 / GR; float yy = y;
#ifdef RELIEF
		if (pres && gs > 3.5 && gs < 4.5 && y > 2.10 && y < 3.0 && ((fx > 0.018 && fx < 0.352) || (fx > 0.668 && fx < 0.99))) { yy = 4.20 - y; mir = -1.0; }      // le vrai store remplace le store peint
		if (pres && gs < 0.5 && y > 2.73 && y < 3.93 && fx > 0.11 && fx < 0.705) { yy = 5.46 - y; mir = -1.0; }
#endif
		uv = vec2(m.x, (1664.0 + (1.0 - yy / GR) * 384.0) / 2048.0); }
	else if (y < top) { float q = (y - GR) / FL, k = min(floor(q), nf - 1.0); cell = k; float src = k > nf - 1.5 ? 0.0 : 1.0 + tirage(sd, floor(m.x), k); float vv = 1.0 - (q - k);
#ifdef RELIEF
		if (pres) {
			int ix = int(st + 0.5) * 4 + int(src + 0.5); vec2 r = BR[ix]; mat3 bx = BX[ix];
			if (vv > r.x && ((fx > bx[0].x - 0.008 && fx < bx[0].y + 0.008) || (fx > bx[1].x - 0.008 && fx < bx[1].y + 0.008) || (fx > bx[2].x - 0.008 && fx < bx[2].y + 0.008))) { vv = 2.0 * r.x - min(vv, r.y); mir = -1.0; }
		}
#endif
		uv = vec2(m.x, (128.0 + (src + vv) * 384.0) / 2048.0); }
	else { kv = 128.0 / 2048.0 / CO; uv = vec2(m.x, clamp(1.0 - (y - top) / CO, 0.02, 0.98) * 128.0 / 2048.0); }
	vec2 dx = vec2(dmx.x, -dmx.y * kv), dy = vec2(dmy.x, -dmy.y * kv); float dist = -VERTEX.z; float side = 0.0, d = 0.66; vec2 u0 = uv;
#ifdef RELIEF
	shade = 1.0;
	if (dist < 110.0) {
		vec3 v = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.10));
		vec2 sc = vec2(1.0 / LW, kv) * DMAX; vec2 s1 = vec2(-v.x, v.y * mir) / v.z * sc;
		float n = mix(34.0, 10.0, smoothstep(14.0, 110.0, dist)); float s = 1.0 / n, z = 0.0, hv = textureLod(hgt, vec3(u0, lay), 0.0).r;
		for (int i = 0; i < 34 && z < hv; i++) { z += s; hv = textureLod(hgt, vec3(u0 + s1 * z, lay), 0.0).r; if (float(i) > n) break; }
		float a = max(z - s, 0.0), b = z;
		if (z > 0.0) for (int i = 0; i < 5; i++) { float q = (a + b) * 0.5; if (textureLod(hgt, vec3(u0 + s1 * q, lay), 0.0).r > q) a = q; else b = q; }
		d = min(a, 1.0); uv = u0 + s1 * d; side = z > 0.0 ? smoothstep(0.03, 0.06, b - textureLod(hgt, vec3(u0 + s1 * b, lay), 0.0).r) : 0.0;
		if (d > 0.02 && dist < 80.0) {
			vec3 L = (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz; vec3 l = vec3(dot(L, TANGENT), dot(L, BINORMAL), dot(L, NORMAL));
			if (l.z > 0.02) { vec2 ls = vec2(l.x, -l.y * mir) / l.z * sc; for (int i = 1; i <= 9; i++) { float k = d * (1.0 - float(i) / 9.5); if (textureLod(hgt, vec3(uv + ls * (d - k), lay), 0.0).r < k - 0.03) { shade = 0.0; break; } } }
		}
	}
#endif
	vec3 c = textureGrad(tex, vec3(uv, lay), dx, dy).rgb; vec4 hm = textureLod(hgt, vec3(uv, lay), 0.0); float glass = dist < 160.0 ? hm.g : 0.0;
	// volets, stores et devantures : teinte propre a chaque immeuble
	float mx = max(c.r, max(c.g, c.b)), mn = min(c.r, min(c.g, c.b)), sa = (mx - mn) / max(mx, 0.001); float cool = smoothstep(0.0, 0.04, max(c.b, c.g) - c.r) * smoothstep(0.16, 0.34, sa) * (y < GR ? 0.75 : 1.0) * step(0.5, abs(lay - 2.0));
	float r = h1(vec2(sd, 3.1)); vec3 pal = r < 0.30 ? c / max(mx, 0.001) : r < 0.48 ? vec3(0.30, 0.52, 0.86) : r < 0.64 ? vec3(0.30, 0.62, 0.42) : r < 0.78 ? vec3(0.62, 0.40, 0.24) : r < 0.90 ? vec3(0.80, 0.78, 0.72) : vec3(0.55, 0.20, 0.17);
	c = mix(c, pal * mx * (r < 0.30 ? 1.0 : 1.15), cool * (r < 0.30 ? 0.0 : 0.92));
	vec3 wall = lay < 0.5 ? vec3(0.62, 0.61, 0.58) : lay < 1.5 ? vec3(0.60, 0.53, 0.41) : vec3(0.60, 0.55, 0.46);
	c = mix(c, wall * mix(0.72, 1.0, texture(noise, vec2(wp.x + wp.z, wp.y) * 0.3).r), side);
	float g1 = texture(noise, vec2(wp.x + wp.z, wp.y * 0.35) * 0.045).r, g2 = texture(noise, vec2((wp.x + wp.z) * 0.42, wp.y * 0.03)).r;
	c *= mix(0.80, 1.06, g1) * (1.0 - 0.24 * smoothstep(0.55, 0.78, g2)) * mix(0.72, 1.0, smoothstep(0.0, 1.1, y));
	ALBEDO = c * COLOR.rgb * mix(1.0, 0.82, wet * (1.0 - glass));
	vec3 n3 = textureGrad(nrm, vec3(uv, lay), dx, dy).rgb; if (mir < 0.0) n3.y = 1.0 - n3.y; NORMAL_MAP = n3; NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = mix(mix(0.9, 0.6, wet), 0.10, glass); SPECULAR = mix(0.25, 0.75, glass);
	AO = 1.0 - 0.42 * smoothstep(0.55, 1.0, d) * float(dist < 110.0); AO_LIGHT_AFFECT = 0.0;
	// fenetres eclairees : par logement ; vitrines allumees
	vec2 id = vec2(floor(m.x * 3.0) + sd, cell); float rr = h1(id); vec3 warm = mix(vec3(1.0, 0.62, 0.28), vec3(0.85, 0.9, 1.0), step(0.86, h1(id + 7.0)));
	float on = cell < 0.0 ? step(0.30, h1(vec2(sd + floor(m.x), 5.0))) * 1.5 : step(0.56, rr) * (0.5 + rr); float gb = max(glass, dist < 160.0 ? 0.0 : textureLod(hgt, vec3(uv, lay), 2.0).g);
	EMISSION = warm * (0.22 + c * 1.7) * gb * on * night * 1.6 + ALBEDO * (lueur(wp, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), y, dist) + vec3(1.0, 0.60, 0.31) * 0.30 * min(lueur_o.w, 1.0) * smoothstep(8.5, 0.5, y)) * (1.0 - 0.7 * glass);
}
void light() {
	float nl = max(dot(NORMAL, LIGHT), 0.0); float sh = LIGHT_IS_DIRECTIONAL ? shade : 1.0;
	DIFFUSE_LIGHT += nl * ATTENUATION * sh * LIGHT_COLOR / PI;
	vec3 H = normalize(LIGHT + VIEW); float a = ROUGHNESS * ROUGHNESS; float nh = max(dot(NORMAL, H), 0.0); float dn = nh * nh * (a * a - 1.0) + 1.0;
	SPECULAR_LIGHT += min(a * a / (PI * dn * dn), 40.0) * 0.04 * nl * ATTENUATION * sh * LIGHT_COLOR * SPECULAR_AMOUNT;
}
