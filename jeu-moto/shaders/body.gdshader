shader_type spatial;
render_mode cull_back;
// Matiere PBR commune (scooter, pilote). COLOR.r = occlusion ambiante precalculee.
uniform vec3 albedo : source_color = vec3(0.02);
uniform float rough = 0.3;
uniform float metal = 0.0;
uniform float spec = 0.5;
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_e = 0.0;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec2 nrm_scale = vec2(1.0);
uniform float nrm_depth = 0.0;
uniform float dust = 0.0;
varying float ly;
void vertex() { ly = VERTEX.y; }
void fragment() {
	float a = COLOR.r;
	float d = dust * smoothstep(0.62, 0.12, ly);
	ALBEDO = mix(albedo, vec3(0.17, 0.145, 0.115), d) * mix(0.35, 1.0, a);
	ROUGHNESS = mix(rough, 0.9, d);
	METALLIC = metal;
	SPECULAR = spec * mix(0.25, 1.0, a);
	AO = a;
	AO_LIGHT_AFFECT = 0.25;
	NORMAL_MAP = texture(nrm, UV * nrm_scale).rgb;
	NORMAL_MAP_DEPTH = nrm_depth;
	EMISSION = glow * glow_e;
}
