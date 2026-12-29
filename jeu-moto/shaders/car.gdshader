shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D msk : filter_linear_mipmap;
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float p = texture(msk, UV).r;
	ALBEDO = mix(c, c * COLOR.rgb, p);
	float dk = 1.0 - smoothstep(0.02, 0.12, dot(c, vec3(0.333)));
	ROUGHNESS = mix(0.3, 0.1, dk);
	METALLIC = 0.0;
	SPECULAR = mix(0.6, 0.8, dk);
	CLEARCOAT = 0.6;
	CLEARCOAT_ROUGHNESS = 0.08;
}
