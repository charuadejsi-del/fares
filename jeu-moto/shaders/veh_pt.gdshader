shader_type spatial;
#include "res://shaders/veh.gdshaderinc"
void vertex() { ly = VERTEX.y; DECODE(false); }
void fragment() {
	float d = dirt(NORMAL);
	ALBEDO = mix(paint, vec3(0.085, 0.075, 0.062), d * 0.8);
	ROUGHNESS = mix(0.38, 0.8, d); METALLIC = 0.18 * (1.0 - d); SPECULAR = 0.5;
	float vc_ = 1.0; RAPE(ALBEDO, ROUGHNESS, vc_, vec3(0.09, 0.085, 0.08)) float k = fold(NORMAL); ROUGHNESS = soft(ROUGHNESS, k); CLEARCOAT = vc_ * (1.0 - d) * (1.0 - smoothstep(0.03, 0.40, k)); CLEARCOAT_ROUGHNESS = soft(0.05 + d * 0.5, k);
	AO = mix(1.0, 0.5, smoothstep(0.55, 0.05, ly)); AO_LIGHT_AFFECT = 0.25;
}
