shader_type spatial;
#include "res://shaders/veh.gdshaderinc"
void vertex() { ly = VERTEX.y; DECODE(true); }
void fragment() {
	vec3 c = lin(COLOR.rgb); float d = dirt(NORMAL);
	ALBEDO = mix(c, vec3(0.085, 0.075, 0.062), d * 0.6);
	ROUGHNESS = mix(UV.x, 0.85, d * 0.7); METALLIC = UV.y * (1.0 - d * 0.5); SPECULAR = 0.5;
	float no_ = 0.0; RAPE(ALBEDO, ROUGHNESS, no_, vec3(0.05))
	ROUGHNESS = soft(ROUGHNESS, fold(NORMAL)); LOIN(ROUGHNESS)
	AO = mix(1.0, 0.45, smoothstep(0.55, 0.05, ly)); AO_LIGHT_AFFECT = 0.25;
	float red = step(0.35, c.r - max(c.g, c.b) * 2.5) * step(0.4, ly); EMISSION = c * red * mix(0.05, 1.6, night);
}
