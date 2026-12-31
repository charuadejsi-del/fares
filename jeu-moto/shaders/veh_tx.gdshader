shader_type spatial;
#include "res://shaders/veh.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rmt : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float rough = 0.3;
uniform float gloss = 1.0;      // vernis de carrosserie
uniform float use_m = 0.0;
uniform float use_n = 0.0;
uniform vec4 cadre = vec4(0.0);      // partie utile d'une texture recadree (le reste prend la couleur du bord)
uniform float sigle = 0.0;      // 1 : ecriture ou sigle decoupe par la transparence
uniform float glow = 0.0;       // afficheur lumineux
void vertex() { ly = VERTEX.y; DECODE(true); }
void fragment() {
	vec4 t;
	if (cadre.z > 0.0) { vec2 k = cadre.zw - cadre.xy; t = textureGrad(tex, clamp((fract(UV) - cadre.xy) / k, 0.01, 0.99), dFdx(UV) / k, dFdy(UV) / k); } else t = texture(tex, UV);
	if (sigle > 0.5) { if (t.a < 0.45) discard; t.a = 0.0; }
	float d = dirt(NORMAL);
	float pv = min(t.r / 0.604, 1.0); pv = mix(pv, 1.0, 0.6 * smoothstep(0.5, 1.0, pv));      // les reflets peints dans la texture ne font plus de taches claires sur les portes
	vec3 c = mix(t.rgb, paint * pv, t.a);
	vec3 m = texture(rmt, UV).rgb;
	float body = max(t.a, gloss);
	ALBEDO = mix(c, vec3(0.085, 0.075, 0.062), d * 0.75);
	ROUGHNESS = mix(mix(rough, mix(m.r, 0.38, t.a), use_m), 0.85, d); METALLIC = mix(0.0, m.g * mix(1.0, 0.25, t.a), use_m) * (1.0 - d); SPECULAR = 0.5;
	RAPE(ALBEDO, ROUGHNESS, body, vec3(0.08))
	float k = fold(NORMAL);
#if ETAT
	ROUGHNESS = soft(mix(ROUGHNESS, mix(0.045, 0.75, d), body), k); METALLIC *= 1.0 - body; SPECULAR = mix(0.5, 0.56, body); CLEARCOAT = 0.55 * body * (1.0 - d); CLEARCOAT_ROUGHNESS = 0.42;
#else
	ROUGHNESS = soft(ROUGHNESS, k); CLEARCOAT = body * (1.0 - d) * (1.0 - smoothstep(0.03, 0.40, k)); CLEARCOAT_ROUGHNESS = soft(0.05, k);
#endif
	if (use_n > 0.5) NORMAL_MAP = texture(nrm, UV).xyz;
	PERLES(ALBEDO, ROUGHNESS) LOIN(ROUGHNESS)
	AO = mix(1.0, 0.5, smoothstep(0.55, 0.05, ly)); AO_LIGHT_AFFECT = 0.25;
	float red = step(0.30, t.r - max(t.g, t.b) * 2.5) * step(0.4, ly);
	EMISSION = t.rgb * (red * mix(0.04, 1.6, night) * (1.0 - t.a) + glow * mix(1.5, 3.0, night));
}
