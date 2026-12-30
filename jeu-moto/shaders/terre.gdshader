shader_type spatial;
// Relief vu de loin, efface sous les tuiles chargees.
uniform sampler2D carte : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D charge : filter_nearest, repeat_disable;
uniform vec4 zone = vec4(-4480.0, -3200.0, 9760.0, 6400.0);
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec2 u = (wp.xz - zone.xy) / 160.0; float m = 0.0;
	if (u.x > -1.0 && u.y > -1.0 && u.x < 62.0 && u.y < 41.0) for (int a = 0; a < 2; a++) for (int b = 0; b < 2; b++) { ivec2 i = ivec2(floor(u + vec2(float(a), float(b)) * 0.5 - 0.25)); if (i.x >= 0 && i.y >= 0 && i.x < 61 && i.y < 40) m = max(m, texelFetch(charge, i, 0).r); }
	VERTEX.y -= m > 0.5 ? 14.0 : 0.4;
}
void fragment() {
	vec2 u = (wp.xz - zone.xy) / zone.zw; vec3 k = texture(carte, clamp(u, 0.0, 1.0)).rgb; float n = texture(noise, wp.xz * 0.004).r, n2 = texture(noise, wp.xz * 0.021).r; bool inz = u.x > 0.0 && u.y > 0.0 && u.x < 1.0 && u.y < 1.0;
	vec3 c = inz ? mix(vec3(0.16, 0.152, 0.142), vec3(0.075, 0.105, 0.04), smoothstep(0.3, 0.6, k.g)) : mix(vec3(0.115, 0.115, 0.055), vec3(0.24, 0.205, 0.14), smoothstep(0.35, 0.7, n)); c = mix(c, vec3(0.34, 0.30, 0.23), inz ? smoothstep(0.4, 0.6, k.b) : 0.0);
	ALBEDO = c * mix(0.75, 1.2, n2); ROUGHNESS = 0.95; SPECULAR = 0.15;
}
