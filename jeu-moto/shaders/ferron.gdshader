shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Balcons : garde-corps en fer (motif) et main courante (UV.x < 0).
#include "res://shaders/balcon.gdshaderinc"
uniform sampler2D fer : repeat_enable, filter_linear_mipmap_anisotropic;
void fragment() {
	float st = mod(cu.w, 8.0), tn = floor(cu.w / 8.0); float m = st < 0.5 ? 0.0 : st < 1.5 ? 1.0 : st < 3.5 ? 2.0 : 3.0;
	vec2 uv = vec2(loc.x / 2.4, (m + 1.0 - clamp(loc.z, 0.004, 0.996)) / 4.0);
	if (UV.x > -0.5) ALPHA = clamp(textureGrad(fer, uv, dFdx(vec2(loc.x / 2.4, -loc.z / 4.0)) * 0.7, dFdy(vec2(loc.x / 2.4, -loc.z / 4.0)) * 0.7).a * 1.25, 0.0, 1.0);
	vec3 c = tn < 0.5 ? vec3(0.018, 0.020, 0.022) : tn < 1.5 ? vec3(0.015, 0.045, 0.035) : tn < 2.5 ? vec3(0.02, 0.035, 0.07) : tn < 3.5 ? vec3(0.10, 0.055, 0.035) : vec3(0.42, 0.42, 0.40);
	ALBEDO = c; METALLIC = 0.0; ROUGHNESS = mix(0.45, 0.2, wet); SPECULAR = 0.5; if (!FRONT_FACING) NORMAL = -NORMAL;
}
