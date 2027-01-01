shader_type spatial;
// Trace de gomme : bande sombre, bords fondus, un peu irreguliere ; elle s'efface au bout d'une minute ou sous la pluie.
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;
global uniform float horloge;
global uniform float wet;
varying flat vec4 d;
void vertex() { d = INSTANCE_CUSTOM; }
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	float age = mod(horloge - d.x + 3600.0, 3600.0);
	float x = abs(UV.x - 0.5) * 2.0;
	float n = h1(floor(vec2(UV.x * 7.0, UV.y * 3.0) + d.z * 50.0));
	ALBEDO = vec3(0.012, 0.012, 0.013); ROUGHNESS = 0.85;
	ALPHA = d.y * 0.62 * smoothstep(1.0, 0.62, x) * mix(0.70, 1.0, n) * (1.0 - smoothstep(45.0, 75.0, age)) * (1.0 - 0.8 * smoothstep(0.2, 0.7, wet)) * step(0.0, d.x);
}
