shader_type spatial;
// Moucharabieh de bronze : entrelacs d'etoiles a huit branches, vitrage sombre derriere, lueur doree la nuit.
global uniform float night;
uniform vec3 metal_c : source_color = vec3(0.62, 0.42, 0.20);
uniform float pas = 0.8;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
float carre(vec2 p, float r) { p = abs(p); return max(p.x, p.y) - r; }
float motif(vec2 q) {      // distance aux baguettes
	vec2 p = (fract(q) - 0.5); mat2 R = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071));
	float a = abs(carre(p, 0.27)), b = abs(carre(R * p, 0.27)), c = abs(carre(R * (abs(p) - 0.5), 0.11)); float d = min(min(a, b), c); vec2 h = abs(p); return min(d, min(max(h.x, 0.36 - h.y), max(h.y, 0.36 - h.x)));
}
void fragment() {
	vec2 u = abs(wn.y) > 0.7 ? wp.xz : abs(wn.x) > abs(wn.z) ? wp.zy : wp.xy; vec2 q = u / pas; float w = max(fwidth(q.x), fwidth(q.y)); float d = motif(q);
	float m = 1.0 - smoothstep(0.030, 0.030 + max(w, 0.012), d); m = mix(m, 0.42, smoothstep(0.10, 0.32, w));
	float s = motif(q - vec2(0.03, -0.03)); float ch = mix(clamp((s - d) * 14.0, -0.5, 0.5), 0.0, smoothstep(0.05, 0.2, w));
	ALBEDO = mix(vec3(0.030, 0.026, 0.022), metal_c * (0.95 + ch * 0.7), m); METALLIC = 0.45 * m; ROUGHNESS = mix(0.16, 0.42, m); SPECULAR = 0.5;
	EMISSION = vec3(1.0, 0.58, 0.22) * (1.0 - m) * night * 0.55;
}
