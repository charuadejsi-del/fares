shader_type spatial;
// Mur de pierre. UV en metres (x = le long, y = sous le couronnement). UV2.x = hauteur au-dessus du pied.
global uniform float wet;
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv = UV / 5.4;
	vec3 c = texture(tex, uv).rgb;
	float n = texture(noise, vec2(UV.x * 0.031, wp.y * 0.05)).r;
	float n2 = texture(noise, vec2(UV.x * 0.17, wp.y * 0.13) + 0.4).r;
	c *= mix(0.74, 1.14, n) * mix(0.90, 1.08, n2);
	c = mix(c, c * vec3(0.93, 0.97, 1.05), smoothstep(0.35, 0.75, n2) * 0.7);
	float streak = texture(noise, vec2(UV.x * 0.55, UV.y * 0.035)).r;                       // coulures sous le couronnement
	c *= 1.0 - 0.38 * smoothstep(0.50, 0.72, streak) * exp(-UV.y * 0.9);
	float foot = exp(-UV2.x * 3.4) * mix(0.6, 1.2, n2);                                      // salissure et mousse au pied
	c = mix(c, c * vec3(0.50, 0.52, 0.42), clamp(foot, 0.0, 0.85));
	ALBEDO = c * COLOR.rgb * mix(1.0, 0.62, wet);
	AO = mix(1.0, 0.45, exp(-UV2.x * 5.0)); AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = mix(0.94, 0.5, wet); SPECULAR = 0.25;
	NORMAL_MAP = texture(nrm, uv).rgb; NORMAL_MAP_DEPTH = 1.35;
}
