shader_type spatial;
render_mode cull_disabled;
// Passant reel : positions et normales de chaque image de la marche dans deux textures.
// INSTANCE_CUSTOM = (phase 0..1, 0 = marche / 1 = debout, variation, -)
uniform sampler2D pos : filter_nearest, repeat_disable;
uniform sampler2D nrm : filter_nearest, repeat_disable;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bmp : hint_normal, filter_linear_mipmap;
uniform int rows = 5;
uniform int walk = 16;
uniform int idle = 6;
uniform bool hair = false;
varying float vr;
void vertex() {
	vr = INSTANCE_CUSTOM.z;
	bool st = INSTANCE_CUSTOM.y > 0.5; int n = st ? idle : walk; int o = st ? walk : 0;
	float f = fract(INSTANCE_CUSTOM.x) * float(n); int a = int(f) % n; int b = (a + 1) % n; float k = fract(f);
	ivec2 c = ivec2(UV2 + 0.5);
	ivec2 pa = ivec2(c.x, c.y + (a + o) * rows); ivec2 pb = ivec2(c.x, c.y + (b + o) * rows);
	VERTEX = mix(texelFetch(pos, pa, 0).xyz, texelFetch(pos, pb, 0).xyz, k);
	NORMAL = normalize(mix(texelFetch(nrm, pa, 0).xyz, texelFetch(nrm, pb, 0).xyz, k) * 2.0 - 1.004);
	TANGENT = normalize(TANGENT - NORMAL * dot(NORMAL, TANGENT) + vec3(0.0001, 0.0, 0.0));
	BINORMAL = cross(NORMAL, TANGENT);
}
void fragment() {
	vec4 t = texture(tex, UV);
	if (hair) { if (t.a < 0.42) discard; }
	ALBEDO = t.rgb * mix(0.86, 1.06, vr);
	NORMAL_MAP = texture(bmp, UV).xyz; NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = 0.78; SPECULAR = 0.3;
}
