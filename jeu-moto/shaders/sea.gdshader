shader_type spatial;
global uniform float night;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.02, 0.13, 0.2);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 u = wp.xz;
	vec3 a = texture(nrm, u * 0.035 + TIME * vec2(0.012, 0.018)).rgb;
	vec3 b = texture(nrm, u * 0.011 - TIME * vec2(0.007, 0.004)).rgb;
	NORMAL_MAP = (a + b) * 0.5;
	ALBEDO = deep;
	// au loin les vagues ne se voient plus une a une : elles cassent le reflet du ciel
	float far = smoothstep(40.0, 900.0, length(VERTEX));
	NORMAL_MAP_DEPTH = mix(0.75, 0.35, far);
	ROUGHNESS = mix(0.09, 0.46, far);
	SPECULAR = mix(0.75, 0.42, far);
}
