shader_type spatial;
global uniform float wet;
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float dark = 1.0;
uniform float flat_mix = 0.0;       // attenue le contraste des gros grains
uniform vec3 mean_col : source_color = vec3(0.3);
uniform float depth = 0.55;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = mix(texture(tex, UV).rgb, mean_col, flat_mix);
	float n = texture(noise, wp.xz * 0.021).r;
	float n2 = texture(noise, wp.zx * 0.11 + 0.3).r;
	c *= mix(0.72, 1.12, n) * mix(0.9, 1.08, n2) * dark;
	float a = 1.0;
	if (UV2.y > 0.0) {                                                                       // UV2 = (ecart a l'axe, demi-largeur) en metres
		float l = abs(UV2.x), lane = UV2.y * 0.5;
		float track = exp(-pow((abs(l - lane) - 0.72) / 0.30, 2.0));
		float oil = exp(-pow((l - lane) / 0.34, 2.0));
		c *= 1.0 + 0.07 * track - 0.13 * oil * mix(0.5, 1.4, n2);
		float e = smoothstep(UV2.y - 1.0, UV2.y - 0.05, l + (n2 - 0.5) * 0.5);                // poussiere au bord
		c = mix(c, vec3(0.235, 0.205, 0.165) * mix(0.7, 1.2, n2), e * 0.55);
		a = 1.0 - 0.45 * smoothstep(UV2.y - 0.30, UV2.y, l);
	}
	float puddle = smoothstep(0.52, 0.66, n * 0.75 + n2 * 0.25) * wet;
	ALBEDO = c * mix(1.0, 0.42, max(wet * 0.8, puddle)) * COLOR.rgb;
	AO = a; AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = mix(mix(0.90, 0.34, wet), 0.04, puddle);
	SPECULAR = mix(0.32, 0.8, wet);
	NORMAL_MAP = mix(texture(nrm, UV).rgb, vec3(0.5, 0.5, 1.0), puddle);
	NORMAL_MAP_DEPTH = mix(depth, 0.35, wet);
}
