shader_type spatial;
#include "res://shaders/veh.gdshaderinc"
void vertex() { ly = VERTEX.y; DECODE(false); }
void fragment() {
	float d = dirt(NORMAL);
	float vc_ = 1.0; float k = fold(NORMAL);
#if ETAT
	// le vernis est la couche principale : c'est lui qui renvoie la rue, les facades et le ciel ; la base donne le reflet large de la peinture
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0); float lum = dot(paint, vec3(0.333)); vec3 c = paint * mix(1.0, mix(0.72, 1.10, pow(nv, 0.8)), 0.75 * smoothstep(0.62, 0.25, lum)) * mix(0.64, 0.86, smoothstep(0.22, 0.70, lum));
	ALBEDO = mix(c, vec3(0.085, 0.075, 0.062), d * 0.8); ROUGHNESS = mix(0.045, 0.75, d); METALLIC = 0.0; SPECULAR = 0.84;
	RAPE(ALBEDO, ROUGHNESS, vc_, vec3(0.09, 0.085, 0.08)) ROUGHNESS = soft(ROUGHNESS, k); CLEARCOAT = 0.55 * vc_ * (1.0 - d); CLEARCOAT_ROUGHNESS = 0.42;
#else
	ALBEDO = mix(paint, vec3(0.085, 0.075, 0.062), d * 0.8); ROUGHNESS = mix(0.38, 0.8, d); METALLIC = 0.18 * (1.0 - d); SPECULAR = 0.5;
	ROUGHNESS = soft(ROUGHNESS, k); CLEARCOAT = vc_ * (1.0 - d) * (1.0 - smoothstep(0.03, 0.40, k)); CLEARCOAT_ROUGHNESS = soft(0.05 + d * 0.5, k);
#endif
	PERLES(ALBEDO, ROUGHNESS) LOIN(ROUGHNESS)
	AO = mix(1.0, 0.5, smoothstep(0.55, 0.05, ly)); AO_LIGHT_AFFECT = 0.25;
}
