shader_type spatial;
render_mode cull_disabled;
// Habitant avec squelette : memes vetements que le passant de la foule qu'il remplace (pedv.gdshader)
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bmp : hint_normal, filter_linear_mipmap;
uniform vec4 zone = vec4(0.0, 0.0, 1.0, 1.0);
uniform float vr = 0.5;
uniform bool hair = false;
vec3 tsv(vec3 c) { vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0); vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g)); vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r)); float d = q.x - min(q.w, q.y); return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-6)), d / (q.x + 1e-6), q.x); }
vec3 rvb(vec3 c) { vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0); return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y); }
void fragment() {
	vec2 uv = zone.xy + UV * zone.zw; vec4 t = texture(tex, uv);
	if (hair) { if (t.a < 0.42) discard; }
	vec3 h = tsv(sqrt(t.rgb)); float peau = smoothstep(0.13, 0.095, abs(h.x - 0.055) + max(0.0, 0.14 - h.y)) * step(0.10, h.y);
	float v1 = fract(vr * 7.31), v2 = fract(vr * 13.7); vec3 k = h; k.x = fract(k.x + (v1 - 0.5) * 0.9); k.y = clamp(k.y * mix(0.45, 1.15, v2), 0.0, 1.0); k.z = clamp(k.z * mix(0.78, 1.14, fract(vr * 3.7)), 0.0, 1.0); vec3 g = rvb(k);
	if (!hair) t.rgb = mix(g * g, t.rgb, peau);
	ALBEDO = t.rgb * mix(0.90, 1.05, vr); NORMAL_MAP = texture(bmp, uv).xyz; NORMAL_MAP_DEPTH = 0.9; ROUGHNESS = mix(0.82, 0.62, peau); SPECULAR = mix(0.25, 0.38, peau);
}
