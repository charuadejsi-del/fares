shader_type spatial;
global uniform float night;
global uniform float wet;
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D msk : repeat_enable, filter_linear_mipmap;
uniform vec2 cells = vec2(5.0, 3.0);
uniform float white = 0.0;       // 1 : enduit beige ramene au blanc casse
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float m = texture(msk, UV).r;
	float lu = dot(c, vec3(0.30, 0.55, 0.15));
	float wl = white * smoothstep(0.16, 0.42, lu) * smoothstep(-0.02, 0.05, c.r - c.b) * (1.0 - m);
	c = mix(c, pow(lu, 0.72) * vec3(0.90, 0.865, 0.81), wl);
	float g1 = texture(noise, vec2(wp.x + wp.z, wp.y * 0.35) * 0.045).r, g2 = texture(noise, vec2((wp.x + wp.z) * 0.42, wp.y * 0.03)).r;
	c *= mix(0.82, 1.06, g1) * (1.0 - 0.22 * smoothstep(0.55, 0.78, g2));                    // patine et coulures
	vec2 id = floor(UV * cells + 0.001) + UV2;
	float r = h(id);
	ALBEDO = c * COLOR.rgb * mix(1.0, 0.82, wet * (1.0 - m));
	NORMAL_MAP = texture(nrm, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = mix(mix(0.9, 0.6, wet), 0.12, m);
	SPECULAR = mix(0.25, 0.7, m);
	vec3 warm = mix(vec3(1.0, 0.62, 0.28), vec3(0.85, 0.9, 1.0), step(0.86, h(id + 7.0)));
	EMISSION = warm * (0.25 + c * 1.6) * m * step(0.52, r) * (0.5 + r) * night * 1.1;
}
