shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled;
// faisceau des phares pose sur ce qui se trouve vraiment devant la voiture (route en pente, virage, trottoir) : la profondeur de l'image donne le point eclaire
uniform sampler2D prof : hint_depth_texture, filter_nearest, repeat_disable;
uniform float nuit = 0.0;
varying flat float f; varying flat vec2 g; varying flat vec3 rx; varying flat vec3 ry; varying flat vec3 rz; varying flat vec3 og;
void vertex() {
	int d = int(INSTANCE_CUSTOM.x + 0.5); f = nuit * 0.5; g = vec2(1.0 - smoothstep(0.5, 2.5, float(d & 3)), 1.0 - smoothstep(0.5, 2.5, float((d >> 2) & 3)));
	rx = MODEL_MATRIX[0].xyz; ry = MODEL_MATRIX[1].xyz; rz = MODEL_MATRIX[2].xyz; og = (MODEL_MATRIX * vec4(0.0, 0.0, -COLOR.r * 8.0, 1.0)).xyz;
	if (f < 0.01) VERTEX = vec3(0.0, -400.0, 0.0);
}
void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(prof, SCREEN_UV).r, 1.0); vec3 w = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz - og;
	vec3 p = vec3(dot(w, rx), dot(w, ry), -dot(w, rz)); float l = 0.30 + 0.26 * p.z; vec2 a = (vec2(p.x + 0.62, p.x - 0.62)) / l; vec2 k = exp(-a * a * 1.6) * g;
	float i = (k.x + k.y) * smoothstep(0.1, 1.2, p.z) * smoothstep(12.0, 5.0, p.z) / (1.0 + p.z * p.z * 0.045) * smoothstep(0.17 + 0.05 * p.z, 0.04 + 0.03 * p.z, p.y) * smoothstep(-2.0, -1.0, p.y);
	ALBEDO = vec3(1.0, 0.90, 0.74) * 0.25; ALPHA = clamp(i, 0.0, 1.4) * f;
}
