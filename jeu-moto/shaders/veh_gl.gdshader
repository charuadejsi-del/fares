shader_type spatial;
render_mode depth_draw_opaque, cull_back;
#include "res://shaders/veh.gdshaderinc"
void vertex() { ly = VERTEX.y; DECODE(false); }
void fragment() {
	vec3 c = lin(COLOR.rgb); float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = c; ROUGHNESS = 0.02; SPECULAR = 0.62; METALLIC = 0.0;
	float no_ = 0.0; float ro_ = 0.03; RAPE(ALBEDO, ro_, no_, vec3(0.6)) ROUGHNESS = ro_;
	PERLES(ALBEDO, ROUGHNESS) ROUGHNESS = max(ROUGHNESS, 0.05); LOIN(ROUGHNESS)
	ALPHA = clamp(COLOR.a + f * 0.6, 0.0, 1.0);
	float red = step(0.3, c.r - max(c.g, c.b) * 2.0); EMISSION = c * red * mix(0.02, 2.2, night);
}
