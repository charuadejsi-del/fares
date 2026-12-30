shader_type spatial;
render_mode cull_disabled;
// Scooter : canal alpha = zones de peinture (couleur au choix, vernies) ; rmt = rugosite, metal, occlusion
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D rmt : filter_linear_mipmap_anisotropic;
uniform vec3 paint : source_color = vec3(0.05, 0.16, 0.42);
global uniform float wet;
varying float ly;
void vertex() { ly = VERTEX.y; }
void fragment() {
	vec4 t = texture(tex, UV); vec3 m = texture(rmt, UV).rgb;
	float d = smoothstep(0.50, 0.10, ly) * 0.16;      // poussiere du bas de caisse
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 pc = mix(paint, paint * 1.25 + 0.008, fr * 0.5);      // peinture nacree : plus claire sur les bords
	vec3 c = mix(t.rgb, pc, t.a);
	ALBEDO = mix(c, vec3(0.10, 0.09, 0.075), d) * mix(1.0, m.b, 0.35);
	ROUGHNESS = mix(m.r, 0.85, d) * mix(1.0, 0.6, wet); METALLIC = mix(m.g, 0.30, t.a) * (1.0 - d); SPECULAR = 0.5;
	CLEARCOAT = t.a; CLEARCOAT_ROUGHNESS = 0.05;
	AO = m.b; AO_LIGHT_AFFECT = 0.35;
}
