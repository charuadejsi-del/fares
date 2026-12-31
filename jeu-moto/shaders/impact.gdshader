shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled, skip_vertex_transform;
// Impacts de la pluie sur le sol : une petite couronne et des gouttelettes qui rebondissent, a chaque goutte un endroit different
#include "res://shaders/eau.gdshaderinc"
global uniform float night;
uniform vec3 oeil = vec3(0.0);
uniform vec3 sol = vec3(0.0);      // hauteur du sol sous la camera, pente en x et en z
uniform float zone = 24.0;
uniform vec3 lum = vec3(0.6, 0.66, 0.74);
varying float al; varying float ph; varying vec3 co; varying float gr;
vec3 h3(float n) { vec3 p = fract(vec3(n) * vec3(0.1031, 0.11369, 0.13787)); p += dot(p, p.yzx + 19.19); return fract((p.xxy + p.yzz) * p.zyx); }
void vertex() {
	float id = float(INSTANCE_ID); vec3 r = h3(id + 7.0); float t = horloge * mix(3.4, 4.8, r.x) + r.y * 31.0; float k = floor(t); ph = fract(t); vec3 q = h3(id * 1.31 + mod(k, 977.0) * 3.7 + 53.0); gr = q.z;
	vec2 rel = mod(q.xy * zone - oeil.xz + zone * 0.5, zone) - zone * 0.5; vec3 w = vec3(oeil.x + rel.x, sol.x + dot(sol.yz, rel) + 0.006, oeil.z + rel.y);
	vec3 toC = oeil - w; float dist = length(toC); vec3 side = normalize(vec3(toC.z, 0.0, -toC.x) + vec3(0.0001)); float s = mix(0.055, 0.130, q.z) * mix(0.55, 1.0, ph);
	al = step(r.z, pluie) * (1.0 - smoothstep(0.33, 0.5, length(rel) / zone)) * smoothstep(0.4, 1.0, dist); if (al > 0.0) al *= ciel(w, 1);
	co = lum; if (al > 0.0 && night > 0.05) for (int i = 0; i < src_n; i++) { vec3 e = src_p[i].xyz - w; float d2 = dot(e, e); if (d2 > 500.0) continue; co += src_c[i].rgb * src_p[i].w * (0.3 + 1.6 * pow(max(dot(normalize(-e), toC / dist), 0.0), 4.0)) * 0.15 / (d2 + 3.0); }
	vec3 pos = w + side * VERTEX.x * s * 1.6 + vec3(0.0, (VERTEX.y + 0.5) * s, 0.0); VERTEX = al > 0.0 ? (VIEW_MATRIX * vec4(pos, 1.0)).xyz : vec3(0.0, 0.0, 9.0);
}
void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y); float a = 0.0;
	for (int i = 0; i < 7; i++) {      // gouttelettes : trajectoires en cloche
		float f = float(i) / 6.0 * 2.0 - 1.0; float w = fract(sin(float(i) * 41.7 + gr * 97.0) * 437.5); float h = (0.45 + 0.55 * w) * (1.0 - abs(f) * 0.45); vec2 c = vec2(f * (0.25 + 0.75 * ph) * (0.7 + 0.3 * w), 4.0 * h * ph * (1.0 - ph * (0.95 + 0.15 * w)));
		vec2 d = (p - c) * vec2(1.0, 0.8); a = max(a, smoothstep(0.085, 0.015, length(d)) * (0.75 - ph * 0.6));
	}
	float base = smoothstep(0.16, 0.0, p.y) * smoothstep(0.3 + 0.7 * ph, 0.1 + 0.5 * ph, abs(p.x)) * (1.0 - ph) * 0.95;      // couronne au ras du sol
	ALBEDO = co; ALPHA = clamp(max(a, base) * al * 0.62, 0.0, 1.0);
}
