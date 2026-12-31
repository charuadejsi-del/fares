shader_type spatial;
render_mode cull_disabled;
// Linge aux balcons : une piece par instance, elle ondule. CUSTOM = largeur, hauteur, teinte, dessin.
global uniform float wet;
varying flat vec4 cu;
void vertex() { cu = INSTANCE_CUSTOM; float ph = MODEL_MATRIX[3].x * 3.1 + MODEL_MATRIX[3].y; float k = -VERTEX.y; float s = sin(TIME * 1.6 + ph + VERTEX.x * 2.0) * 0.5 + sin(TIME * 2.9 + ph * 1.7 + k * 3.0) * 0.35;
	VERTEX = vec3(VERTEX.x * cu.x * (1.0 - 0.05 * k), VERTEX.y * cu.y, VERTEX.z + (0.03 + s * 0.07) * k * k + 0.02 * sin(VERTEX.x * 14.0 + ph) * k); }
void fragment() {
	float t = cu.z; vec3 a = t < 0.5 ? vec3(0.72, 0.70, 0.66) : t < 1.5 ? vec3(0.42, 0.05, 0.10) : t < 2.5 ? vec3(0.05, 0.10, 0.28) : t < 3.5 ? vec3(0.045, 0.045, 0.05) : t < 4.5 ? vec3(0.60, 0.36, 0.08) : t < 5.5 ? vec3(0.10, 0.32, 0.34) : vec3(0.55, 0.22, 0.30);
	vec2 u = UV * cu.xy; float m = cu.w < 0.5 ? 0.0 : cu.w < 1.5 ? step(0.5, fract(u.x * 7.0)) : cu.w < 2.5 ? step(length(fract(u * 6.0) - 0.5), 0.22) : step(0.86, max(abs(UV.x - 0.5), abs(UV.y - 0.5)) * 2.0);
	vec3 c = mix(a, mix(vec3(0.75), a * 0.35 + 0.35, step(0.55, a.r)), m * 0.8); ALBEDO = c * mix(1.0, 0.72, wet); ROUGHNESS = 0.95; SPECULAR = 0.1; BACKLIGHT = c * 0.6; if (!FRONT_FACING) NORMAL = -NORMAL;
}
