shader_type spatial;
render_mode cull_back;
// Passants photographies. UV2 : x = amplitude du balancement, y = hauteur du pivot.
// INSTANCE_CUSTOM : phase du pas, choix du pantalon, choix du foulard. COLOR : couleur du haut.
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D msk : filter_linear_mipmap;      // R = haut, V = pantalon, B = foulard
varying vec3 c_top;
varying vec3 c_pants;
varying vec3 c_scarf;
vec3 pick(float t, vec3 a, vec3 b, vec3 c, vec3 d) { return t < 0.25 ? a : (t < 0.5 ? b : (t < 0.75 ? c : d)); }
void vertex() {
	float pv = UV2.y;
	float ph = INSTANCE_CUSTOM.x * 6.283 + TIME * 6.6;
	float a = sin(ph) * UV2.x * 0.8;
	vec3 p = VERTEX; p.y -= pv;
	float knee = max(0.0, -cos(ph) * sign(UV2.x)) * step(0.45, abs(UV2.x)) * step(p.y, -0.42) * 0.7;
	if (knee > 0.0) { float q = p.y + 0.42; p.y = -0.42 + q * cos(knee); p.z += -q * sin(knee); }
	float c = cos(a), s = sin(a);
	if (abs(UV2.x) > 0.001) { p.yz = vec2(p.y * c - p.z * s, p.y * s + p.z * c); NORMAL.yz = vec2(NORMAL.y * c - NORMAL.z * s, NORMAL.y * s + NORMAL.z * c); }
	p.y += pv + abs(cos(ph)) * 0.025;
	VERTEX = p;
	c_top = COLOR.rgb;
	c_pants = pick(INSTANCE_CUSTOM.y, vec3(0.045, 0.075, 0.14), vec3(0.008, 0.008, 0.01), vec3(0.30, 0.25, 0.17), vec3(0.07, 0.072, 0.08));
	c_scarf = pick(INSTANCE_CUSTOM.z, vec3(0.11, 0.17, 0.28), vec3(0.66, 0.63, 0.55), vec3(0.01, 0.01, 0.012), vec3(0.48, 0.2, 0.25));
}
void fragment() {
	vec3 t = texture(tex, UV).rgb;
	vec3 m = texture(msk, UV).rgb;
	float ms = m.r + m.g + m.b;
	vec3 tint = (c_top * m.r + c_pants * m.g + c_scarf * m.b) / max(ms, 0.001);
	// dans les zones recolorees la texture ne garde que les plis (gris moyen = 0.214 en lineaire)
	ALBEDO = mix(t, tint * min(t.g / 0.214, 2.2), clamp(ms, 0.0, 1.0)) * 0.9;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
