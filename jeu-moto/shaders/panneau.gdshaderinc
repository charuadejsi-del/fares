// Panneau de verre : un seul quadrilatere par panneau. UV = distance au centre, COLOR = (demi-largeur, demi-hauteur, rayon, 2 * style + opacite).
varying flat vec4 q;
varying vec2 pp;
void vertex() { q = COLOR; pp = UV; COLOR = vec4(1.0); }
float sd(vec2 p, vec2 b, float r) { vec2 d = abs(p) - b + r; return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - r; }
float dedans(float d, float a) { return clamp(0.5 - d / a, 0.0, 1.0); }
void fragment() {
	vec2 b = q.xy; float r = min(q.z, min(b.x, b.y)); float st = floor(q.w * 0.5 + 0.002); float al = clamp(q.w - 2.0 * st, 0.0, 1.0);
	float d = sd(pp, b, r); float a = max(fwidth(pp.x), 0.0001); float i = dedans(d, a);
	float hv = dedans(sd(pp - vec2(0.0, 1.5), b, r), a); float bv = dedans(sd(pp + vec2(0.0, 1.5), b, r), a);
	float haut = i * (1.0 - hv); float bas = i * (1.0 - bv); float bord = i * clamp(1.0 + d / a + 0.5, 0.0, 1.0);
	vec2 dir = vec2(0.342, 0.940); float t = clamp(dot(pp, dir) / (2.0 * (b.x * dir.x + b.y * dir.y)) + 0.5, 0.0, 1.0); float yy = clamp(pp.y / (2.0 * b.y) + 0.5, 0.0, 1.0);
	vec3 c = vec3(0.0); float o = 0.0; float om = 0.0; vec3 oc = vec3(0.0); float force = 0.34;
	if (st < 0.5 || st > 3.5) {
		float w = mix(mix(0.20, 0.05, smoothstep(0.0, 0.38, t)), 0.09, smoothstep(0.38, 1.0, t)); vec3 teinte = vec3(0.055, 0.082, 0.122); float k = 0.50;
#ifdef FLOU
		// le fond, flou ; pres du bord il est devie vers l'interieur, comme a travers une lentille
		vec2 n = normalize(vec2(sd(pp + vec2(0.5, 0.0), b, r) - sd(pp - vec2(0.5, 0.0), b, r), sd(pp + vec2(0.0, 0.5), b, r) - sd(pp - vec2(0.0, 0.5), b, r)) + vec2(0.00001));
		float pr = clamp(1.0 + d / 16.0, 0.0, 1.0); vec2 px = SCREEN_PIXEL_SIZE / a; vec2 u0 = SCREEN_UV - n * pr * pr * 15.0 * px; float lod = 2.6 + log2(1.0 / a); vec3 f = textureLod(ecran, u0, lod).rgb * 2.0;
		for (int j = 0; j < 8; j++) { float g = float(j) * 0.7854 + 0.3; f += textureLod(ecran, u0 + vec2(cos(g), sin(g)) * (j % 2 == 0 ? 11.0 : 20.0) * px, lod).rgb; }
		f *= 0.1; float lu = dot(f, vec3(0.2126, 0.7152, 0.0722)); f = max(mix(vec3(lu), f, 1.75), vec3(0.0)); k = mix(0.48, 0.66, smoothstep(0.30, 0.85, lu));
		if (st > 3.5) { teinte = vec3(0.62, 0.13, 0.11); k = 0.62; }
		c = mix(mix(f, teinte, k), vec3(1.0), w); o = 1.0;
#else
		k = 0.66; if (st > 3.5) { teinte = vec3(0.62, 0.13, 0.11); }
		o = w + k * (1.0 - w); c = (vec3(w) + teinte * k * (1.0 - w)) / o;
#endif
		float l = clamp(haut * 0.50 + bas * 0.13 + bord * 0.13, 0.0, 0.8); c = mix(c, vec3(1.0), l); o = max(o, l);
		om = min(26.0, b.y * 0.9);
	} else if (st < 1.5) {
		float l = clamp(haut * 0.30 + bord * 0.12, 0.0, 0.6); c = vec3(1.0); o = 0.11 + l;
	} else if (st < 2.5) {
		c = mix(mix(vec3(0.925, 1.0, 0.651), vec3(0.863, 1.0, 0.439), smoothstep(0.0, 0.45, yy)), vec3(0.776, 0.925, 0.322), smoothstep(0.45, 1.0, yy)); c = mix(c, vec3(1.0), haut * 0.85); o = 1.0; om = 18.0; oc = vec3(0.62, 0.80, 0.22); force = 0.30;
	} else {
		c = vec3(1.0); o = mix(0.98, 0.86, yy); om = 9.0; force = 0.30;
	}
	o *= i; float s = 0.0;
	if (om > 0.0) { float z = clamp(1.0 - (sd(pp - vec2(0.0, om * 0.42), b, r) + om * 0.4) / (om * 1.4), 0.0, 1.0); s = z * z * force * (1.0 - i); }
	float ao = o + s * (1.0 - o); COLOR = vec4((c * o + oc * s * (1.0 - o)) / max(ao, 0.0001), ao * al);
}
