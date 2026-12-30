shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Itineraire peint sur la chaussee : chevrons lumineux qui avancent. UV.x = -1..1 en largeur, UV.y = metres jusqu'a l'arrivee, COLOR.a = fondu.
uniform vec3 teinte : source_color = vec3(1.0, 0.66, 0.12);
void fragment() {
	float u = abs(UV.x), s = UV.y + TIME * 2.2 - u * 0.95; float f = fract(s / 3.2); float w = fwidth(s / 3.2) + 0.004;
	float ch = smoothstep(0.0, w, f - 0.02) * (1.0 - smoothstep(0.40, 0.40 + w, f)); float ed = 1.0 - smoothstep(0.80, 0.94, u);
	float rail = smoothstep(0.90, 0.93, u) * (1.0 - smoothstep(0.965, 1.0, u));
	ALBEDO = teinte * mix(0.95, 1.35, ch); ALPHA = clamp((0.16 + 0.70 * ch) * ed + rail * 0.55, 0.0, 1.0) * COLOR.a * 0.92;
}
