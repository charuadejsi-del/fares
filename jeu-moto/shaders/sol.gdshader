shader_type spatial;
// Sol de la ville : asphalte, herbe et dallage choisis dans la carte des sols (R distance a la bordure x 20, G herbe, B dallage).
#include "res://shaders/eau.gdshaderinc"
global uniform float night;
uniform sampler2D carte : filter_linear, repeat_disable;
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dal : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dal_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D her : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D her_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec4 zone = vec4(-4480.0, -3200.0, 9760.0, 6400.0);
uniform sampler2D usure : source_color, repeat_disable, filter_linear_mipmap_anisotropic;      // fissures, reprises, plaques (assets/decals.png)
uniform float roche = 0.0;      // 1 : les pentes raides deviennent de la roche (Constantine)
uniform sampler2D roc : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float clair = 0.98;      // clarte de l'enrobe
uniform float detail_ = 0.0;      // version PC
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
vec4 h4(vec2 p) { vec4 q = fract(vec4(p.xyxy) * vec4(0.1031, 0.1030, 0.0973, 0.1099)); q += dot(q, q.wzxy + 33.33); return fract((q.xxyz + q.yzzw) * q.zywx); }
// une usure au plus par case de `cell` metres, orientee au hasard
vec4 trace(vec2 p, vec2 dx, vec2 dy, float cell, float prob, int kind) {
	vec2 id = floor(p / cell); vec4 h = h4(id + float(kind) * 37.0); if (h.x > prob) return vec4(0.0);
	float a = h.y * 6.283, ca = cos(a), sa = sin(a); mat2 R = mat2(vec2(ca, sa), vec2(-sa, ca)); vec2 q = R * ((fract(p / cell) - 0.5 - (h.zw - 0.5) * 0.22) * cell);
	vec2 sz; int c; float k = fract(h.x * 91.7 + h.w * 13.1);
	if (kind == 0) { int L[6] = { 0, 1, 14, 3, 2, 9 }; c = L[int(k * 5.99)]; sz = vec2(mix(2.0, 4.2, h.z), mix(2.6, 5.0, h.w)); }
	else if (kind == 1) { int L[4] = { 4, 5, 15, 9 }; c = L[int(k * 3.99)]; sz = vec2(mix(1.6, 3.6, h.z), mix(2.0, 5.4, h.w)); }
	else { c = k < 0.75 ? 6 : 7; sz = vec2(k < 0.75 ? 0.92 : 1.3); }
	vec2 u = q / sz + 0.5; if (min(u.x, u.y) < 0.01 || max(u.x, u.y) > 0.99) return vec4(0.0);
	vec4 t = textureGrad(usure, (u + vec2(float(c % 4), float(c / 4))) * 0.25, R * dx / sz * 0.25, R * dy / sz * 0.25); t.a *= kind == 2 ? 1.0 : mix(0.55, 0.95, h.z); return t;
}
void fragment() {
	vec3 k = texture(carte, (wp.xz - zone.xy) / zone.zw).rgb; float d = k.r * 12.75;
	float n = texture(noise, wp.xz * 0.021).r, n2 = texture(noise, wp.zx * 0.11 + 0.3).r, n3 = texture(noise, wp.xz * 0.47).r;
	float g = smoothstep(0.35, 0.65, k.g + (n2 - 0.5) * 0.35), p = smoothstep(0.45, 0.55, k.b);
	vec3 c = mix(texture(tex, wp.xz * 0.34).rgb, vec3(0.133, 0.133, 0.136), 0.45) * mix(0.70, 1.12, n) * mix(0.9, 1.08, n2) * clair;
	float tr = exp(-pow((d - 1.05) / 0.26, 2.0)) + exp(-pow((d - 2.45) / 0.26, 2.0)), oil = exp(-pow((d - 1.75) / 0.32, 2.0));      // passages de roues paralleles aux trottoirs
	c *= 1.0 + (0.07 * tr - 0.15 * oil * mix(0.4, 1.4, n2));
	if (detail_ > 0.5) {      // grandes nappes de ton, et cordons de bitume sur les fissures reparees
		c *= mix(0.86, 1.07, texture(noise, wp.xz * 0.0043).r);
		float co = (1.0 - smoothstep(0.0035, 0.0095, abs(texture(noise, wp.xz * 0.035 + 0.17).r - 0.47))) * smoothstep(0.60, 0.68, n) * smoothstep(0.35, 0.8, d); c = mix(c, c * 0.45, co * 0.55);
	}
	float patch_ = smoothstep(0.60, 0.62, texture(noise, floor(wp.xz / vec2(3.1, 4.7)) * 0.173).r) * step(0.5, n); c *= 1.0 - 0.16 * patch_;          // reprises d'enrobe
	float e = 1.0 - smoothstep(0.05, 1.0, d + (n2 - 0.5) * 0.6); c = mix(c, vec3(0.0455, 0.0365, 0.025) * mix(0.9, 2.1, n2), e * 0.55);
	if (d > 0.45 && p < 0.5 && g < 0.5) {
		vec2 dx = dFdx(wp.xz), dy = dFdy(wp.xz); vec4 a = trace(wp.xz, dx, dy, 7.0, 0.26, 1); c = mix(c, c * clamp(a.rgb * 6.0, 0.50, 1.04), a.a * 0.85); a = trace(wp.xz + 3.7, dx, dy, 6.3, 0.42, 0); c = mix(c, a.rgb, a.a * 0.85); a = trace(wp.xz, dx, dy, 23.0, d > 1.6 ? 0.6 : 0.0, 2); c = mix(c, a.rgb, a.a);
	}
	vec3 nn = texture(nrm, wp.xz * 0.34).rgb; float dep = 0.42;
	if (p > 0.01) { c = mix(c, texture(dal, wp.xz * 0.3).rgb * mix(0.72, 1.1, n) * 0.53, p); nn = mix(nn, texture(dal_n, wp.xz * 0.3).rgb, p); dep = mix(dep, 0.8, p); }
	if (g > 0.01) { vec3 h = texture(her, wp.xz * 0.15).rgb * vec3(0.52, 0.62, 0.42) * mix(0.62, 1.25, n) * mix(0.75, 1.15, n3); h = mix(h, vec3(0.19, 0.145, 0.085) * mix(0.7, 1.2, n3), smoothstep(0.55, 0.75, n2) * 0.65); c = mix(c, h, g); nn = mix(nn, texture(her_n, wp.xz * 0.15).rgb, g); dep = mix(dep, 1.0, g); }
	if (roche > 0.5) {      // falaises et talus raides : calcaire
		float rk = smoothstep(0.86, 0.66, normalize(wn).y + (n2 - 0.5) * 0.12) * (1.0 - smoothstep(0.2, 1.2, d) * (1.0 - g) * (1.0 - p));
		if (rk > 0.01) { vec3 an = abs(normalize(wn)); vec3 r1 = texture(roc, vec2(wp.x + wp.z, wp.y) * 0.07).rgb; vec3 r2 = texture(roc, wp.xz * 0.05).rgb; vec3 rc = mix(r1, r2, smoothstep(0.5, 0.8, an.y)) * mix(0.75, 1.1, n) * vec3(0.92, 0.84, 0.70); c = mix(c, rc, rk); g *= 1.0 - rk; dep = mix(dep, 1.0, rk); }
		if (g > 0.01) c = mix(c, c * vec3(1.12, 1.02, 0.80), 0.5 * g);      // herbe seche
	}
	vec3 up = normalize(wn); vec3 ea = eau(wp, n, n2, smoothstep(0.975, 0.997, up.y) * (1.0 - g), 1.0 - smoothstep(0.15, 1.0, d)); float w = ea.x; float puddle = ea.y;
	ALBEDO = c * mix(1.0, 0.27, max(w * 0.9, puddle)); AO = 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.3, d)) * (1.0 - g); AO_LIGHT_AFFECT = 0.3;
	float dist_ = -VERTEX.z; float nuit_ = night; float ru = mix(mix(0.90, mix(mix(0.20, 0.10, wet), mix(0.36, 0.20, wet), n3), w), 0.02, puddle); vec3 nm = mix(nn, vec3(0.5, 0.5, 1.0), puddle); dep = mix(dep, 0.22, w);
	if (w > 0.02) {
		vec2 ro = ronds(wp.xz, clamp(1.4 - max(fwidth(wp.x), fwidth(wp.z)) * 26.0, 0.0, 1.0) * ea.z * mix(0.25, 1.0, puddle)); nm.xy += ro * 0.16; dep = mix(dep, 1.0, step(0.001, abs(ro.x) + abs(ro.y)) * puddle);
		float bo = 1.0 - smoothstep(0.15, 0.8, d); vec2 va = vagues(wp.xz, noise, bo, max(puddle, bo * w) * clamp(1.0 - dist_ / 38.0, 0.0, 1.0)); nm.xy += va * 0.55; if (puddle > 0.3) dep = max(dep, 0.8);
		EMISSION += vec3(0.055, 0.060, 0.066) * crepite(wp.xz, smoothstep(9.0, 20.0, dist_) * smoothstep(70.0, 34.0, dist_)) * w * ea.z * (1.0 - 0.75 * nuit_) * 1.3;
		if (src_n > 0) { vec3 nW = normalize(up + vec3(nm.x * 2.0 - 1.0, 0.0, nm.y * 2.0 - 1.0) * dep * 0.55); vec3 vW = normalize(CAMERA_POSITION_WORLD - wp); EMISSION += reflets(wp, nW, vW, mix(ru, 0.13, puddle)) * w * (1.0 - g * 0.9); }
	}
	EMISSION += ALBEDO * AO * (lueur(wp, up, 0.0, dist_) + vec3(1.0, 0.60, 0.31) * 0.34 * min(lueur_o.w, 1.0) * exp(-d * 0.20) * (0.4 + 1.0 * n2) * (1.0 - g));      // lampadaires, puis la lumiere des boutiques et des portes le long des trottoirs
	ROUGHNESS = ru; SPECULAR = mix(0.32, 0.95, w); NORMAL_MAP = nm; NORMAL_MAP_DEPTH = dep;
}
