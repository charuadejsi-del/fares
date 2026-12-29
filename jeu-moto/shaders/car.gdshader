shader_type spatial;
global uniform float night;
uniform sampler2D tex : source_color, filter_linear;
uniform sampler2D mat : filter_linear;
// UV2 > 0 : sommet de roue, (hauteur, position) de son axe ; INSTANCE_CUSTOM.x = angle de rotation
void vertex() {
	if (UV2.x > 0.01) {
		float a = INSTANCE_CUSTOM.x; float c = cos(a); float s = sin(a);
		vec2 d = VERTEX.yz - UV2;
		VERTEX.yz = UV2 + vec2(d.x * c - d.y * s, d.x * s + d.y * c);
		NORMAL.yz = vec2(NORMAL.y * c - NORMAL.z * s, NORMAL.y * s + NORMAL.z * c);
	}
}
void fragment() {
	vec3 t = texture(tex, UV).rgb;
	vec3 m = texture(mat, UV).rgb;
	ALBEDO = mix(t, t * COLOR.rgb, m.r);
	ROUGHNESS = m.g;
	SPECULAR = 0.5;
	CLEARCOAT = m.r * 0.45;
	CLEARCOAT_ROUGHNESS = 0.1;
	EMISSION = t * m.b * mix(0.12, 2.0, night);
}
