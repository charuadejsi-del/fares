shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// trace humide laissee par les pneus sur une portion seche ; s'efface avec le temps de simulation
global uniform float horloge;
varying flat vec2 k;
varying vec3 wp;
void vertex() { k = INSTANCE_CUSTOM.xy; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hs(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void fragment() {
	float a = k.y * clamp(1.0 - (horloge - k.x) / 16.0, 0.0, 1.0); float g = hs(floor(wp.xz * 70.0)); a *= smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x) * smoothstep(1.05 - a, 1.35 - a, g + 0.5);
	ALBEDO = vec3(0.018); ALPHA = a * 0.62; ROUGHNESS = 0.24; SPECULAR = 0.6;
}
