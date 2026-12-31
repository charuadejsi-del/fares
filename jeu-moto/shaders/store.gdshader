shader_type spatial;
render_mode cull_disabled;
// Stores de boutique : toile rayee ou unie, lambrequin festonne, mouvement leger au vent. CUSTOM = largeur, avancee, teinte, rayures.
global uniform float wet;
global uniform float night;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying flat vec4 cu;
varying vec3 l;
void vertex() { cu = INSTANCE_CUSTOM; float w = cu.x; vec3 p = VERTEX; float s = sin(TIME * 1.7 + MODEL_MATRIX[3].x * 0.7 + p.x * 5.0) * 0.5 + sin(TIME * 3.1 + p.x * 9.0) * 0.3;
	l = vec3(p.x * w, UV.y, UV2.x); VERTEX = vec3(p.x * w, p.y + s * 0.010 * p.z, p.z * cu.y + (UV2.x > 0.5 ? s * 0.03 * (UV.y) : 0.0)); }
void fragment() {
	float t = cu.z; vec3 a = t < 0.5 ? vec3(0.035, 0.17, 0.12) : t < 1.5 ? vec3(0.36, 0.035, 0.035) : t < 2.5 ? vec3(0.03, 0.09, 0.22) : t < 3.5 ? vec3(0.52, 0.30, 0.05) : t < 4.5 ? vec3(0.05, 0.22, 0.27) : vec3(0.28, 0.07, 0.10);
	float px = max(fwidth(l.x), 0.002); float r = cu.w > 0.5 ? smoothstep(-px, px, abs(fract(l.x / 0.36) - 0.5) * 0.36 - 0.09) : 1.0; vec3 c = mix(vec3(0.72, 0.69, 0.62), a, r);
	if (l.z > 0.5 && l.y > 0.70 + 0.26 * sqrt(max(0.0, 1.0 - pow((fract(l.x / 0.18) - 0.5) * 2.0, 2.0)))) discard;      // festons
	float g = texture(noise, vec2(l.x * 0.12, l.y * 0.3 + cu.x)).r; c *= mix(0.72, 1.06, g) * (l.z < 0.5 ? 1.0 - 0.25 * smoothstep(0.86, 1.0, l.y) : 0.95);
	ALBEDO = c * mix(1.0, 0.7, wet); ROUGHNESS = mix(0.95, 0.6, wet); SPECULAR = 0.15; BACKLIGHT = c * 0.75; if (!FRONT_FACING) NORMAL = -NORMAL;
	EMISSION = FRONT_FACING ? vec3(0.0) : c * night * 0.22;
}
