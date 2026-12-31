shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled, shadows_disabled;
// rideaux de gouttes autour de la camera ; rien ne tombe sous un pont ou dans un tunnel
#include "res://shaders/eau.gdshaderinc"
global uniform float night;
uniform float amount = 1.0;
uniform float pente = 0.0;      // inclinaison des gouttes avec la vitesse
varying vec3 wp;
float h(float p) { return fract(sin(p * 127.1) * 43758.5); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = 1900.0; float u = UV.x * n + UV.y * pente; float c = floor(u); float f = fract(u);
	float r = h(c);
	float y = fract(UV.y * 1.6 - horloge * (2.3 + r) + r * 9.0);
	float lg = mix(0.955, 0.90, h(c + 11.0)); float fx = fwidth(u); float s = smoothstep(lg, 1.0, y) * smoothstep(0.5, 0.15, abs(f - 0.5)) * step(mix(0.95, 0.45, pluie), h(c + 3.0)) * clamp(1.0 / max(fx, 0.6), 0.35, 1.0);
	ALBEDO = vec3(0.6, 0.68, 0.78) * mix(1.0, 0.55, night);
	ALPHA = s * mix(0.26, 0.42, pluie) * amount * smoothstep(0.0, 0.2, UV.y) * smoothstep(1.0, 0.8, UV.y) * ciel(wp - vec3(0.0, 1.7, 0.0), 1);
}
