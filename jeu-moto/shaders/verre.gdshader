shader_type spatial;
render_mode cull_disabled;
// bulle et glaces des motos : teinte, rayures, fissures
#include "res://shaders/degats.gdshaderinc"
uniform vec4 teinte : source_color = vec4(0.05, 0.058, 0.07, 0.5);
varying vec3 lp; varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	vec3 n = normalize(ln); vec2 u = max(usure(lp, n), usure(lp, -n)); float f = felure(lp); float b = max(f, u.x * 0.75);
	ALBEDO = mix(teinte.rgb, vec3(0.80), b); ALPHA = clamp(teinte.a + b * 0.55, 0.0, 1.0); ROUGHNESS = mix(0.04, 0.55, b); SPECULAR = 0.9;
}
