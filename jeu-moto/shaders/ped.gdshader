shader_type spatial;
render_mode cull_back;
uniform sampler2D tex : source_color, filter_linear_mipmap;
// UV2 : x=amplitude, y=hauteur du pivot + 10*type | INSTANCE_CUSTOM : phase, pantalon, peau, foulard
varying vec3 col;
varying float det;
void vertex() {
	float k = floor(UV2.y / 10.0 + 0.001); float pv = UV2.y - k * 10.0;
	float ph = INSTANCE_CUSTOM.x * 6.283 + TIME * 6.6;
	float a = sin(ph) * UV2.x;
	vec3 p = VERTEX; p.y -= pv;
	float knee = max(0.0, -cos(ph) * sign(UV2.x)) * step(0.45, abs(UV2.x)) * step(p.y, -0.42) * 0.7;
	if (knee > 0.0) { float q = p.y + 0.42; p.y = -0.42 + q * cos(knee); p.z += -q * sin(knee); }
	float c = cos(a), s = sin(a);
	if (abs(UV2.x) > 0.001) { p.yz = vec2(p.y * c - p.z * s, p.y * s + p.z * c); NORMAL.yz = vec2(NORMAL.y * c - NORMAL.z * s, NORMAL.y * s + NORMAL.z * c); }
	p.y += pv + abs(cos(ph)) * 0.025;
	VERTEX = p;
	vec3 top = COLOR.rgb;
	vec3 pants = mix(vec3(0.05, 0.06, 0.09), vec3(0.34, 0.31, 0.26), INSTANCE_CUSTOM.y);
	vec3 skin = mix(vec3(0.62, 0.42, 0.30), vec3(0.80, 0.58, 0.44), INSTANCE_CUSTOM.z);
	vec3 hair = INSTANCE_CUSTOM.w > 0.5 ? mix(vec3(0.75, 0.70, 0.62), top, 0.5) : vec3(0.035, 0.028, 0.024);
	col = k < 0.5 ? top : (k < 1.5 ? pants : (k < 2.5 ? skin : (k < 3.5 ? hair : vec3(0.05))));
	det = k < 1.5 ? 1.0 : 0.0;
}
void fragment() {
	float l = dot(texture(tex, UV).rgb, vec3(0.333));
	ALBEDO = col * mix(1.0, clamp(l * 11.0, 0.45, 1.5), det);
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
