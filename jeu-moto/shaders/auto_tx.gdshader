shader_type spatial;
#include "res://shaders/auto.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float use_n = 0.0; uniform float rough = 0.45; uniform float metal = 0.0;
uniform int genre = 0;      // 0 simple, 1 decoupe par la transparence, 2 ecran allume, 3 pneu deroule, 4 feu arriere, 5 pneu photographie
varying flat vec2 axe_;
void vertex() { ly = VERTEX.y; mp = VERTEX; mn = NORMAL; cd = UV2.x; axe_ = UV2; DECODE(true); ROULE if (genre != 3 && genre != 5 && genre != 6) { ORIGINE } }
void fragment() {
	vec4 t = texture(tex, UV); if (genre == 1 && t.a < 0.42) discard;
	float d = dirt(NORMAL) * (genre == 3 || genre == 5 ? 1.5 : 0.6); vec3 c = t.rgb; float lum = dot(c, vec3(0.333)); float r = rough; float m = metal;
	if (genre == 3) r = mix(0.92, 0.74, smoothstep(0.015, 0.04, lum));
	else if (genre == 5) { c = mix(vec3(0.018), c * 0.55, 0.6); r = 0.84; }
	else if (genre == 1) { m = smoothstep(0.25, 0.55, lum) * 0.6; r = mix(0.5, 0.2, m); }      // chiffres et sigles chromes, fond noir
	else if (genre == 0 && lum > 0.45 && cd < 0.01) { m = 0.8; r = 0.15; }      // reflecteurs peints
	else if (genre == 6) { float ray = length(mp.yz - axe_); if (cd > 0.01 && ray > axe_.x * 0.755) { c = mix(vec3(0.014), c * 0.60, 0.75); r = 0.86; } else { m = smoothstep(0.02, 0.10, lum) * 0.85; r = mix(0.55, 0.30, m); c *= 1.0 + m; } }      // pneu et disque dans la meme image
	else if (genre == 4) { r = 0.10; }
	else if (genre == 2) { r = 0.08; }
	float k = fold(NORMAL); ALBEDO = mix(c, vec3(0.085, 0.075, 0.062), d * 0.6); ROUGHNESS = mix(r, 0.85, d * 0.7); METALLIC = m; SPECULAR = 0.5;
	float no_ = 0.0; RAPE(ALBEDO, ROUGHNESS, no_, vec3(0.05)) ROUGHNESS = soft(ROUGHNESS, k); LOIN(ROUGHNESS)
	if (use_n > 0.5) { NORMAL_MAP = texture(nrm, UV).xyz; NORMAL_MAP_DEPTH = genre == 5 ? 1.6 : 1.0; }
	float cr_ = genre == 2 ? 0.0 : poudre(mp, mn, 0.0); ALBEDO = mix(ALBEDO, TERRE, cr_ * 0.75); ROUGHNESS = mix(ROUGHNESS, 0.93, cr_); METALLIC *= 1.0 - cr_;
	AO = COLOR.a * mix(1.0, 0.6, smoothstep(0.55, 0.05, ly)); AO_LIGHT_AFFECT = 0.4;
	if (genre == 2) { EMISSION = c * 2.2; ALBEDO *= 0.3; }
	float red = smoothstep(0.02, 0.15, c.r - max(c.g, c.b) * 2.0); if (genre == 4) EMISSION = c * red * (0.3 + 2.6 * phare + 9.0 * frein);
	if (genre == 0 && cd < 0.01 && mp.z < -1.0) EMISSION = c * smoothstep(0.55, 0.95, lum) * 2.4 * phare;
}
