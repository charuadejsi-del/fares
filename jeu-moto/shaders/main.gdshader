shader_type spatial;
// Mains et manches vues de la place du conducteur (tools/pc/mains.py). COLOR.rgb : teinte ; COLOR.a : occlusion ; UV.x : 0 peau (jusqu'a 1 : ongle), manche : 1 cuir, 2 tricot
uniform bool peau = true;
uniform vec3 teint = vec3(0.70, 0.62, 0.56);
uniform vec3 drap = vec3(0.036, 0.040, 0.029);      // la manche a la couleur du blouson du personnage
varying vec3 mp; varying vec3 mn;
float h21(vec2 p) { vec3 a = fract(vec3(p.xyx) * 0.1031); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }
vec2 h22(vec2 p) { return vec2(h21(p), h21(p + 17.3)); }
float cell(vec2 p) { vec2 i = floor(p); float d1 = 9.0; float d2 = 9.0; for (int y = -1; y < 2; y++) for (int x = -1; x < 2; x++) { vec2 o = vec2(float(x), float(y)); vec2 q = o + h22(i + o) - fract(p); float d = dot(q, q); if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) d2 = d; } return sqrt(d2) - sqrt(d1); }
vec3 bosse(vec3 n, vec3 v, float h) { vec3 px = dFdx(v); vec3 py = dFdy(v); vec3 r1 = cross(py, n); vec3 r2 = cross(n, px); float de = dot(px, r1); vec3 g = sign(de) * (dFdx(h) * r1 + dFdy(h) * r2); return normalize(abs(de) * n - g); }
float tri(vec3 p, vec3 n, float s) { vec3 w = pow(abs(n), vec3(4.0)); w /= w.x + w.y + w.z; return cell(p.yz * s) * w.x + cell(p.zx * s) * w.y + cell(p.xy * s) * w.z; }
void vertex() { mp = VERTEX; mn = NORMAL; }
void fragment() {
	float pr = smoothstep(1.6, 0.35, -VERTEX.z);
	if (peau) {
		if (mp.z > 0.106) discard;      // le poignet s'arrete dans la manche
		float o = UV.x; float g = tri(mp, mn, 1100.0); float ta = h21(floor(mp.xy * 900.0) + floor(mp.z * 900.0));
		ALBEDO = COLOR.rgb * teint * (1.0 - 0.10 * (1.0 - g) * pr * (1.0 - o)) * mix(1.0, 0.97 + 0.06 * ta, pr * (1.0 - o)); NORMAL = normalize(mix(NORMAL, bosse(NORMAL, VERTEX, g * 0.000055), pr * (1.0 - o)));
		ROUGHNESS = mix(0.50, 0.26, o); SPECULAR = mix(0.42, 0.55, o); SSS_STRENGTH = 0.20; BACKLIGHT = vec3(0.10, 0.025, 0.012);
	} else if (UV.x > 1.5) { ALBEDO = COLOR.rgb * (0.85 + 0.3 * h21(floor(mp.xy * 1400.0))); ROUGHNESS = 0.94; SPECULAR = 0.2; RIM = 0.25; RIM_TINT = 0.8; }
	else {      // toile epaisse : trame croisee, un peu delavee sur les plis
		float tr = sin(mp.x * 5200.0 + mp.y * 900.0) * sin(mp.z * 5200.0 + mp.y * 900.0); float u = h21(floor(mp.xz * 260.0) + floor(mp.y * 260.0)); ALBEDO = drap * (0.92 + 0.16 * u + 0.16 * tr * pr) * mix(0.85, 1.25, COLOR.a); NORMAL = normalize(mix(NORMAL, bosse(NORMAL, VERTEX, tr * 0.00005), pr)); ROUGHNESS = 0.88; SPECULAR = 0.3; RIM = 0.15; RIM_TINT = 0.7; }
	AO = COLOR.a; AO_LIGHT_AFFECT = 0.45;
}
