shader_type spatial;
// Bordure peinte rouge et blanche. UV en metres : x = le long, y = deroule (0 = caniveau, 0.16 = arete, 0.41 = trottoir).
global uniform float wet;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float len = 1.2;
void fragment() {
	float k = UV.x / len; float cell = floor(k); float f = abs(fract(k) - 0.5) * 2.0;
	vec3 t = texture(tex, vec2(UV.x * 0.27 + cell * 0.137, UV.y * 1.05)).rgb;
	float rnd = fract(sin(cell * 91.7) * 4375.5);
	vec3 paint = mod(cell, 2.0) < 0.5 ? vec3(0.62, 0.585, 0.53) : vec3(0.36, 0.035, 0.03);
	paint *= mix(0.78, 1.08, rnd) * mix(0.72, 1.18, t.b);
	vec3 stone = vec3(0.30, 0.27, 0.235) * mix(0.6, 1.3, t.b);
	float wear = t.r - 0.42 * exp(-pow((UV.y - 0.16) / 0.022, 2.0)) * (0.5 + t.g) - 0.25 * rnd * step(0.6, rnd);
	vec3 c = mix(stone, paint, smoothstep(0.30, 0.55, wear));
	c *= 1.0 - 0.62 * smoothstep(0.955, 1.0, f);                                             // joint entre deux blocs
	c = mix(c, c * vec3(0.42, 0.39, 0.35), clamp(exp(-UV.y * 16.0) * 1.05 + (t.g - 0.45) * 0.45, 0.0, 0.85));
	ALBEDO = c * COLOR.rgb * mix(1.0, 0.65, wet);
	AO = mix(0.5, 1.0, smoothstep(0.0, 0.13, UV.y)); AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = mix(0.82, 0.35, wet); SPECULAR = 0.35;
}
