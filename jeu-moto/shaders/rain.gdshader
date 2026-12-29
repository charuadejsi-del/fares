shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled, shadows_disabled;
uniform float amount = 0.0;
float h(float p) { return fract(sin(p * 127.1) * 43758.5); }
void fragment() {
	float n = 620.0; float c = floor(UV.x * n); float f = fract(UV.x * n);
	float r = h(c);
	float y = fract(UV.y * 1.6 - TIME * (2.3 + r) + r * 9.0);
	float s = smoothstep(0.84, 1.0, y) * smoothstep(0.5, 0.1, abs(f - 0.5)) * step(0.72, h(c + 3.0));
	ALBEDO = vec3(0.6, 0.68, 0.78);
	ALPHA = s * 0.34 * amount * smoothstep(0.0, 0.2, UV.y) * smoothstep(1.0, 0.8, UV.y);
}
