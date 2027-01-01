shader_type spatial;
render_mode depth_draw_never, cull_disabled;      // dans certains modeles, une facette sur deux est a l'envers : on dessine les deux sens
#include "res://shaders/auto.gdshaderinc"
uniform vec4 vitre = vec4(-1.0, 0.0, 0.0, 0.0);      // cote, z avant, z arriere, ouverture
void vertex() { ly = VERTEX.y; mp = VERTEX; mn = NORMAL; cd = floor(UV2.y + 0.5); DECODE(false); }
void fragment() {
	if (vitre.w > 0.001 && mp.x * vitre.x > 0.42 && abs(mn.x) > 0.55 && mp.y > 0.86 && mp.z > vitre.y && mp.z < vitre.z && mp.y > mix(1.50, 0.88, vitre.w)) discard;      // vitre baissee
	if (dot(NORMAL, VIEW) < 0.0) NORMAL = -NORMAL;      // et la normale regarde toujours l'oeil
	vec3 c = lin(COLOR.rgb); float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = c; ROUGHNESS = 0.02; SPECULAR = 0.62; METALLIC = 0.0;
	float no_ = 0.0; float ro_ = 0.03; RAPE(ALBEDO, ro_, no_, vec3(0.6)) ROUGHNESS = ro_;
	PERLES(ALBEDO, ROUGHNESS) ROUGHNESS = max(ROUGHNESS, 0.04); LOIN(ROUGHNESS)
	ALPHA = clamp(COLOR.a + f * 0.6, 0.0, 1.0);
	if (cd > 5.5 && cd < 6.5) EMISSION = c * step(0.0, mp.z) * (0.06 + 1.6 * phare + 6.5 * frein);
	else if (cd > 6.5) EMISSION = vec3(1.0, 0.30, 0.01) * 5.0 * step(0.5, clign * sign(mp.x));
}
