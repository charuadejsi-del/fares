shader_type spatial;
global uniform float night;
global uniform float wet;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D mat : filter_linear_mipmap;
varying float ly;
// UV2 > 0 : sommet de roue, (hauteur, position) de son axe ; INSTANCE_CUSTOM.x = angle de rotation
void vertex() {
	ly = VERTEX.y;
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
	vec3 c = mix(t, t * COLOR.rgb, m.r);
	float low = smoothstep(0.75, 0.16, ly);                       // bas de caisse : poussiere et ombre du sol
	c = mix(c, vec3(0.16, 0.14, 0.115), low * 0.40 * (1.0 - 0.5 * wet));
	ALBEDO = c;
	ROUGHNESS = mix(m.g, min(m.g, 0.24), m.r) + low * 0.35;
	SPECULAR = mix(0.5, 0.62, m.r);
	METALLIC = m.r * 0.12;
	AO = mix(1.0, 0.35, smoothstep(0.62, 0.10, ly)); AO_LIGHT_AFFECT = 0.35;
	EMISSION = t * m.b * mix(0.12, 2.0, night);
}
