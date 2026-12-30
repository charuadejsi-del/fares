shader_type spatial;
// Conteneurs : tole ondulee, couleur et rouille par instance.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
varying flat vec2 cu;
varying flat float fc;
varying vec2 q;
void vertex() { cu = INSTANCE_CUSTOM.xy; fc = floor(UV2.x + 0.5); vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)); q = UV * vec2(fc > 1.5 && fc < 3.5 ? s.z : s.x, fc > 3.5 ? s.z : s.y); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 P[7] = { vec3(0.30, 0.035, 0.022), vec3(0.025, 0.09, 0.22), vec3(0.42, 0.20, 0.03), vec3(0.03, 0.14, 0.10), vec3(0.36, 0.36, 0.34), vec3(0.10, 0.11, 0.12), vec3(0.28, 0.07, 0.03) };
	float n = texture(noise, vec2(wp.x + wp.z, wp.y) * 0.21 + cu.y).r, n2 = texture(noise, vec2((wp.x + wp.z) * 0.9, wp.y * 0.08) + cu.y).r; vec3 c = P[int(cu.x)] * mix(0.75, 1.15, n);
	float aa = 1.0 - smoothstep(0.25, 0.9, fwidth(q.x) * 7.0); float w = sin(q.x * 22.0) * aa, e = smoothstep(0.0, 0.10, min(q.y, 2.59 - q.y)); float fr = fc < 3.5 ? e : 0.6;
	c = mix(c, vec3(0.13, 0.05, 0.02) * mix(0.6, 1.3, n2), smoothstep(0.62, 0.80, n * 0.6 + n2 * 0.5) * 0.8);
	ALBEDO = c * (1.0 - 0.28 * fr * smoothstep(0.1, -0.7, w)); NORMAL = normalize(NORMAL + TANGENT * cos(q.x * 22.0) * 0.42 * fr * aa); ROUGHNESS = 0.58; SPECULAR = 0.4;
}
