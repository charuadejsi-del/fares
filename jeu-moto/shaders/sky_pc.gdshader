shader_type sky;
// Ciel photographique ; la lumiere ambiante qu'il renvoie est moins saturee (sinon les ombres virent au bleu)
uniform sampler2D pano : source_color, filter_linear, repeat_enable;
uniform sampler2D pano2 : source_color, filter_linear, repeat_enable;      // ciel couvert
uniform float nu = 0.0;
uniform float amb_sat = 0.35;
uniform float amb_gain = 1.0;
uniform vec3 amb_tint : source_color = vec3(1.0);
uniform float gain = 1.0;
uniform float disc = 1.0;
void sky() {
	vec3 c = texture(pano, SKY_COORDS).rgb; if (nu > 0.0) c = mix(c, texture(pano2, SKY_COORDS).rgb, nu);
	if (AT_CUBEMAP_PASS) { float l = dot(c, vec3(0.25, 0.60, 0.15)); COLOR = mix(vec3(l), c, amb_sat) * amb_tint * amb_gain; }
	else {
		c *= gain;
		if (LIGHT0_ENABLED && disc > 0.0) { float d = acos(clamp(dot(EYEDIR, LIGHT0_DIRECTION), -1.0, 1.0)); float up = smoothstep(-0.02, 0.03, EYEDIR.y); c += LIGHT0_COLOR * disc * up * (smoothstep(0.0125, 0.009, d) * 14.0 + 0.55 * exp(-d * 22.0) + 0.16 * exp(-d * 5.0)); }
		COLOR = c;
	}
}
