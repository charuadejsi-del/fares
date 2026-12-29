shader_type spatial;
render_mode cull_back;
// Devantures decoupees dans shops.png. UV2.x = part de lumiere propre la nuit (vitrine eclairee, enseigne).
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
global uniform float night;
void fragment() {
	vec3 t = texture(tex, UV).rgb;
	ALBEDO = t * COLOR.rgb * 0.92;
	EMISSION = t * UV2.x * night * 1.4;
	ROUGHNESS = 0.75;
	SPECULAR = 0.3;
}
