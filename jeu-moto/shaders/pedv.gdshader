shader_type spatial;
render_mode cull_disabled;
// Passant reel : positions et normales de chaque image de la marche dans deux textures.
// INSTANCE_CUSTOM = (phase du pas 0..1, 0 = marche / 1 = debout avec passage progressif, variation, phase au repos)
uniform sampler2D pos : filter_nearest, repeat_disable;
uniform sampler2D nrm : filter_nearest, repeat_disable;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bmp : hint_normal, filter_linear_mipmap;
uniform int rows = 5;
uniform int walk = 16;
uniform int idle = 6;
uniform bool hair = false;
uniform float cou = 0.0;      // hauteur du cou ; 0 : la tete suit le corps
varying flat float vr;
void image(ivec2 c, float ph, int n, int o, out vec3 p, out vec3 m) {
	float f = fract(ph) * float(n); int a = int(f) % n; int b = (a + 1) % n; float k = fract(f);
	ivec2 pa = ivec2(c.x, c.y + (a + o) * rows); ivec2 pb = ivec2(c.x, c.y + (b + o) * rows);
	p = mix(texelFetch(pos, pa, 0).xyz, texelFetch(pos, pb, 0).xyz, k); m = mix(texelFetch(nrm, pa, 0).xyz, texelFetch(nrm, pb, 0).xyz, k) * 2.0 - 1.004;
}
void vertex() {
	vr = INSTANCE_CUSTOM.z; float w = smoothstep(0.0, 1.0, INSTANCE_CUSTOM.y); ivec2 c = ivec2(UV2 + 0.5); vec3 p = vec3(0.0); vec3 n = vec3(0.0); vec3 q; vec3 m;
	if (w < 0.999) { image(c, INSTANCE_CUSTOM.x, walk, 0, q, m); p += q * (1.0 - w); n += m * (1.0 - w); }
	if (w > 0.001) { image(c, INSTANCE_CUSTOM.w, idle, walk, q, m); p += q * w; n += m * w; }
	if (cou > 0.5) {      // COLOR.rg : lacet et tangage du regard
		float kc = smoothstep(cou - 0.06, cou + 0.05, p.y); vec2 rg = (COLOR.rg - 0.5) / vec2(0.3, 0.5);
		if (kc > 0.0) { float a = rg.x * kc, t = rg.y * kc; vec3 c0 = vec3(0.0, cou, -0.035); p -= c0; float ct = cos(t), st = sin(t); p = vec3(p.x, p.y * ct - p.z * st, p.y * st + p.z * ct); n = vec3(n.x, n.y * ct - n.z * st, n.y * st + n.z * ct); float ca = cos(a), sa = sin(a); p = vec3(p.x * ca + p.z * sa, p.y, -p.x * sa + p.z * ca) + c0; n = vec3(n.x * ca + n.z * sa, n.y, -n.x * sa + n.z * ca); }
	}
	VERTEX = p; NORMAL = normalize(n); TANGENT = normalize(TANGENT - NORMAL * dot(NORMAL, TANGENT) + vec3(0.0001, 0.0, 0.0)); BINORMAL = cross(NORMAL, TANGENT);
}
vec3 tsv(vec3 c) { vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0); vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g)); vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r)); float d = q.x - min(q.w, q.y); return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-6)), d / (q.x + 1e-6), q.x); }
vec3 rvb(vec3 c) { vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0); return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y); }
void fragment() {
	vec4 t = texture(tex, UV);
	if (hair) { if (t.a < 0.42) discard; }
	vec3 h = tsv(sqrt(t.rgb)); float peau = smoothstep(0.13, 0.095, abs(h.x - 0.055) + max(0.0, 0.14 - h.y)) * step(0.10, h.y);      // la peau garde sa couleur, les vetements changent d'une personne a l'autre
	float v1 = fract(vr * 7.31), v2 = fract(vr * 13.7); vec3 k = h; k.x = fract(k.x + (v1 - 0.5) * 0.9); k.y = clamp(k.y * mix(0.45, 1.15, v2), 0.0, 1.0); k.z = clamp(k.z * mix(0.78, 1.14, fract(vr * 3.7)), 0.0, 1.0); vec3 g = rvb(k);
	if (!hair) t.rgb = mix(g * g, t.rgb, peau);
	ALBEDO = t.rgb * mix(0.90, 1.05, vr);
	NORMAL_MAP = texture(bmp, UV).xyz; NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = mix(0.82, 0.56, peau); SPECULAR = mix(0.25, 0.40, peau);
	if (cou > 0.5) {      // de pres : la lumiere entre dans la peau, le tissu a du grain et un duvet sur les bords, les cheveux brillent en long
		SSS_STRENGTH = 0.22 * peau * (hair ? 0.0 : 1.0);
		if (hair) { ROUGHNESS = 0.46; SPECULAR = 0.5; ANISOTROPY = 0.55; }
		else { float fi = sin(UV.x * 2600.0) * sin(UV.y * 2600.0); float pr = smoothstep(5.0, 1.5, -VERTEX.z) * (1.0 - peau); ALBEDO *= 1.0 + 0.10 * fi * pr; RIM = 0.45 * (1.0 - peau); RIM_TINT = 0.6; }
	}
}
