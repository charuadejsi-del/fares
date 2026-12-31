shader_type spatial;
// Enveloppe des immeubles : pignons (avec leurs fenetres), toit, acrotere, corniche, soubassement. CUSTOM0 = decalage en metres, UV2.x = matiere, UV2.y = part du soubassement.
global uniform float wet;
global uniform float night;
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
const float GR = 4.35, FL = 3.25;      // rez-de-chaussee et etage, comme en facade
varying vec3 wp;
varying vec3 wn;
varying flat float kind;
varying float ph;
varying flat vec3 bs;      // largeur du mur, etages, tirage de l'immeuble
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	float L = length(MODEL_MATRIX[0].xyz), H = length(MODEL_MATRIX[1].xyz), D = length(MODEL_MATRIX[2].xyz); vec3 o = CUSTOM0.xyz;
	bs = vec3(abs(NORMAL.x) > 0.5 ? D : L, INSTANCE_CUSTOM.y, h1(floor(MODEL_MATRIX[3].xz * 3.0) + NORMAL.xz * 7.0));
	o.y -= UV2.y * COLOR.a; ph = VERTEX.y * H + o.y; VERTEX += o / vec3(L, H, D); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); kind = UV2.x;
}
void fragment() {
	vec2 uv = abs(wn.y) > 0.6 ? wp.xz : vec2(dot(wp.xz, vec2(-wn.z, wn.x)), wp.y);
	vec3 t = texture(tex, uv * 0.22).rgb; float g = texture(noise, uv * vec2(0.045, 0.03)).r, s = texture(noise, vec2(uv.x * 0.42, uv.y * 0.028)).r;
	vec3 base = kind < 0.5 ? vec3(0.66, 0.62, 0.54) : kind < 1.5 ? vec3(0.40, 0.365, 0.33) : kind < 2.5 ? vec3(0.72, 0.69, 0.63) : vec3(0.43, 0.41, 0.375);   // pignon, toit, corniche, soubassement
	vec3 c = base * mix(0.78, 1.16, t.g) * mix(0.78, 1.08, g) * (1.0 - 0.17 * smoothstep(0.50, 0.75, s) * float(abs(wn.y) < 0.6));
	if (kind > 2.5) {      // soubassement en pierre de taille : bossages, bandeau, soupiraux grilles
		c = vec3(0.52, 0.485, 0.42) * mix(0.80, 1.14, t.g) * mix(0.74, 1.06, g); vec2 q = vec2(uv.x / 1.15 + floor(-ph / 0.46) * 0.5, -ph / 0.46); vec2 f = (0.5 - abs(fract(q) - 0.5)) * vec2(1.15, 0.46); float jt = min(f.x, f.y); float px = max(fwidth(uv.x), fwidth(ph));
		c *= mix(1.0, 0.42 + 0.58 * smoothstep(0.008, 0.026 + px, jt), clamp(1.6 - px * 28.0, 0.0, 1.0)) * mix(0.90, 1.08, h1(floor(q)));
		if (ph > -0.17) c *= ph > -0.145 ? 1.16 : 0.55;
		vec2 e = vec2(abs(fract(uv.x / 3.45) - 0.5) * 3.45, abs(ph + 0.66)); float d = max(e.x - 0.42, e.y - 0.20);
		if (d < 0.11) { c = mix(c, vec3(0.60, 0.57, 0.50) * mix(0.85, 1.1, t.g), 1.0 - smoothstep(0.09, 0.10 + px, d)); float b = smoothstep(0.014 + px, 0.010, abs(fract(uv.x / 0.11) - 0.5) * 0.11); c = mix(c, mix(vec3(0.012), vec3(0.055, 0.052, 0.05), max(b, smoothstep(0.02 + px, 0.012, e.y))), 1.0 - smoothstep(0.0, 0.006 + px, d)); }
		c *= mix(0.70, 1.0, smoothstep(0.35, 0.65, texture(noise, vec2(uv.x * 0.10, ph * 0.06)).r + 0.25));
	}
	float ro = mix(0.92, 0.5, wet), sp = 0.25; vec3 em = vec3(0.0); c *= COLOR.rgb;
	if (kind < 0.5) {
		float top = GR + bs.y * FL;
		// bandeau a chaque etage, descente d'eau pluviale
		float ry = (ph - GR) / FL; float px = max(fwidth(ph), 0.002); float bn = abs(fract(ry + 0.5) - 0.5) * FL; if (ph > GR - 0.2 && ph < top + 0.2) c *= 1.0 + 0.10 * (1.0 - smoothstep(0.07, 0.07 + px, bn)) - 0.20 * (1.0 - smoothstep(0.02, 0.05 + px, abs(bn - 0.10)));
		float n = floor((bs.x - 1.4) / 3.3);
		if (n >= 1.0 && ph > GR && ph < top && bs.z > 0.12) {
			float pi = (bs.x - 1.4) / n; float cx = (UV.x * bs.x - 0.7) / pi; vec2 id = vec2(floor(cx), floor(ry)); vec2 q = vec2((fract(cx) - 0.5) * pi, fract(ry) * FL - 1.72);      // repere centre sur la fenetre
			float r = h1(id + bs.z * 91.0), r2 = h1(id * 1.7 + bs.z * 37.0); bool ok = id.x >= 0.0 && id.x < n && r > 0.10;
			bool small = h1(vec2(id.x, bs.z * 53.0)) < 0.28; vec2 hs = small ? vec2(0.34, 0.42) : vec2(0.52, 0.80); if (small) q.y -= 0.36;      // cage d'escalier et salles d'eau : petites baies
			if (ok) {
				vec2 e = abs(q) - hs; float d = max(e.x, e.y); float aa = max(fwidth(q.y), fwidth(q.x)) + 0.004;
				float fr = 1.0 - smoothstep(0.10, 0.10 + aa, d); c = mix(c, vec3(0.74, 0.71, 0.65) * mix(0.85, 1.05, t.g), fr);      // encadrement
				float sill = (1.0 - smoothstep(0.0, aa, abs(q.y + hs.y + 0.10) - 0.045)) * (1.0 - smoothstep(0.0, aa, abs(q.x) - hs.x - 0.16)); c = mix(c, vec3(0.62, 0.60, 0.56), sill);
				float below = smoothstep(-hs.y - 1.3, -hs.y - 0.15, q.y) * step(q.y, -hs.y - 0.14) * (1.0 - smoothstep(hs.x * 0.7, hs.x + 0.2, abs(q.x))); c *= 1.0 - 0.13 * below;
				float gl = 1.0 - smoothstep(0.0, aa, d);
				if (gl > 0.0) {
					vec3 vc = bs.z < 0.35 ? vec3(0.035, 0.12, 0.085) : bs.z < 0.6 ? vec3(0.20, 0.13, 0.075) : bs.z < 0.8 ? vec3(0.05, 0.13, 0.22) : vec3(0.42, 0.40, 0.36);
					float sh = small ? 0.0 : r2 < 0.42 ? 1.0 : r2 < 0.60 ? step(0.05, q.y) : 0.0;      // persiennes fermees, a demi, ouvertes
					float la = mix(0.5 + 0.5 * sin(q.y * 95.0), 0.5, smoothstep(0.01, 0.05, aa)); vec3 a = vc * mix(0.55, 1.15, la) * (1.0 - 0.5 * (1.0 - smoothstep(0.0, 0.012 + aa, abs(q.x))));
					float bar = max(1.0 - smoothstep(0.018, 0.018 + aa, abs(q.x)), 1.0 - smoothstep(0.03, 0.03 + aa, -d)); vec3 v = mix(vec3(0.022, 0.028, 0.034) + 0.05 * r * smoothstep(-0.4, 0.8, q.y), vec3(0.60, 0.59, 0.56), bar * 0.9);
					vec3 w = mix(v, a, sh); w *= mix(0.35, 1.0, smoothstep(0.0, 0.16, hs.y - q.y)) * mix(0.6, 1.0, smoothstep(0.0, 0.08, hs.x - q.x));      // ombre du tableau
					c = mix(c, w, gl); ro = mix(ro, mix(0.10, 0.6, max(sh, bar)), gl); sp = mix(sp, 0.55, gl * (1.0 - sh));
					em = vec3(1.0, 0.72, 0.38) * step(0.66, h1(id * 2.3 + bs.z)) * (1.0 - sh) * (1.0 - bar) * night * gl * 1.3;
				}
			}
		}
		float dp = abs(UV.x * bs.x - 0.32) - 0.055; float da = max(fwidth(UV.x * bs.x), 0.004); if (bs.z > 0.3) c = mix(c, vec3(0.50, 0.49, 0.46), (1.0 - smoothstep(0.0, da, dp)) * 0.85);
	}
	ALBEDO = c * mix(1.0, 0.7, wet); ROUGHNESS = ro; SPECULAR = sp; EMISSION = em;
	AO = mix(0.6, 1.0, smoothstep(-0.2, 1.4, ph)); AO_LIGHT_AFFECT = 0.2;
}
