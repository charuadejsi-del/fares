shader_type spatial;
render_mode cull_disabled;
// Scooter scanne : canal alpha = zones de peinture (couleur au choix, vernies)
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D rmt : filter_linear_mipmap;
uniform vec3 paint : source_color = vec3(0.05, 0.16, 0.42);
global uniform float wet;
varying float ly;
void vertex() { ly = VERTEX.y; }
void fragment() {
	vec4 t = texture(tex, UV); vec3 m = texture(rmt, UV).rgb;
	float d = smoothstep(0.55, 0.12, ly) * 0.25;
	vec3 c = mix(t.rgb, paint * (t.r / 0.604), t.a);
	ALBEDO = mix(c, vec3(0.10, 0.09, 0.075), d);
	ROUGHNESS = mix(mix(m.r, 0.34, t.a), 0.85, d) * mix(1.0, 0.6, wet); METALLIC = mix(m.g, 0.22, t.a) * (1.0 - d); SPECULAR = 0.45;
	CLEARCOAT = t.a; CLEARCOAT_ROUGHNESS = 0.06;
	AO = mix(1.0, 0.55, smoothstep(0.5, 0.1, ly)); AO_LIGHT_AFFECT = 0.2;
}
