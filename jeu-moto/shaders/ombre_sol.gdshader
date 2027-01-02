shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled;
// ombre douce sous un vehicule pose : rectangle arrondi, plus sombre au centre et sous les pneus
uniform vec2 demi = vec2(0.9, 2.1); uniform float force = 0.9; uniform float bord = 0.55; uniform vec4 roues = vec4(0.72, -1.3, 1.3, 0.0);      // ecart, avant, arriere, 0 deux roues
varying vec2 q;
void vertex() { q = VERTEX.xz; }
void fragment() {
	vec2 d = abs(q) - demi + 0.30; float s = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - 0.30; float o = 1.0 - smoothstep(-bord, bord * 0.75, s); o *= o * 0.55 + 0.45;
	float w = 0.0; for (int i = 0; i < 2; i++) { float z = i == 0 ? roues.y : roues.z; vec2 e = vec2(roues.w > 0.5 ? abs(q.x) - roues.x : q.x, q.y - z) / vec2(roues.w > 0.5 ? 0.17 : 0.11, 0.24); w = max(w, exp(-dot(e, e) * 1.3)); }
	ALBEDO = vec3(1.0 - clamp(o * force + w * 0.45 * (1.0 - o * force), 0.0, 0.985));
}
