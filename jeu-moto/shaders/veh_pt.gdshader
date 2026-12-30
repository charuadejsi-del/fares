shader_type spatial;
#include "res://shaders/veh.gdshaderinc"
void vertex() { ly = VERTEX.y; paint = INSTANCE_CUSTOM.yzw; }
void fragment() {
	float d = dirt(NORMAL);
	ALBEDO = mix(paint, vec3(0.085, 0.075, 0.062), d * 0.8);
	ROUGHNESS = mix(0.38, 0.8, d); METALLIC = 0.18 * (1.0 - d); SPECULAR = 0.5;
	CLEARCOAT = 1.0 - d; CLEARCOAT_ROUGHNESS = 0.04 + d * 0.5;
	AO = mix(1.0, 0.5, smoothstep(0.55, 0.05, ly)); AO_LIGHT_AFFECT = 0.25;
}
