shader_type spatial;
render_mode cull_disabled;
// Drapeau au vent : UV.x = 0 a la hampe
uniform sampler2D tex : source_color, filter_linear_mipmap;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float a = UV.x * UV.x; float p = TIME * 5.2 - UV.x * 7.5 + w.y * 0.8;
	VERTEX += NORMAL * (sin(p) * 0.16 + sin(p * 1.9 + 1.0) * 0.05) * a * 1.6; VERTEX.y += sin(p * 0.7) * 0.06 * a;
	NORMAL = normalize(NORMAL + TANGENT * cos(p) * 0.55 * UV.x);
}
void fragment() { ALBEDO = texture(tex, UV).rgb * COLOR.rgb; ROUGHNESS = 0.75; SPECULAR = 0.25; BACKLIGHT = ALBEDO * 0.5; NORMAL = FRONT_FACING ? NORMAL : -NORMAL; }
