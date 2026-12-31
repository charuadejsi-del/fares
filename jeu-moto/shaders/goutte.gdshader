shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled, skip_vertex_transform;
// Gouttes de pluie : chacune tombe vraiment dans le monde, dans un volume qui suit la camera. Le trait s'allonge avec la vitesse relative,
// brille a contre-jour dans les phares et les lampadaires, et rien ne tombe sous un pont.
#include "res://shaders/eau.gdshaderinc"
global uniform float night;
uniform vec3 boite = vec3(16.0, 10.0, 16.0);
uniform vec3 oeil = vec3(0.0);
uniform vec3 vcam = vec3(0.0);
uniform vec3 vent = vec3(0.0);
uniform float large = 0.0035;
uniform float expo = 0.020;      // temps de pose : longueur du trait
uniform float force = 0.5;
uniform vec3 lum = vec3(0.6, 0.66, 0.74);
uniform vec4 phare = vec4(0.0);      // direction du phare de la moto, intensite
uniform vec3 phare_p = vec3(0.0);
varying float al;
varying vec3 co;
vec3 h3(float n) { vec3 p = fract(vec3(n) * vec3(0.1031, 0.11369, 0.13787)); p += dot(p, p.yzx + 19.19); return fract((p.xxy + p.yzz) * p.zyx); }
void vertex() {
	vec3 r = h3(float(INSTANCE_ID) + 1.0); vec3 r2 = h3(float(INSTANCE_ID) * 1.7 + 311.0); float vit = mix(7.2, 9.6, r2.x);
	vec3 v = vec3(vent.x * mix(0.8, 1.2, r2.y), -vit, vent.z * mix(0.8, 1.2, r2.y)); vec3 rel = mod(r * boite + mod(v * horloge, boite) - oeil + boite * 0.5, boite) - boite * 0.5; vec3 w = oeil + rel;
	vec3 d = v - vcam; float L = length(d); vec3 dir = d / max(L, 0.001); vec3 toC = oeil - w; float dist = length(toC); toC /= max(dist, 0.001);
	vec3 side = normalize(cross(dir, toC) + vec3(0.0001)); float la = large * mix(0.7, 1.3, r2.z) * max(1.0, dist * 0.16);      // jamais plus fin qu'un pixel
	vec3 pos = w + side * VERTEX.x * la + dir * VERTEX.y * clamp(L * expo, 0.05, 1.3);
	al = step(r2.y, pluie * 1.05) * smoothstep(0.35, 1.1, dist) * (1.0 - smoothstep(0.36, 0.5, length(rel.xz / boite.xz))) * smoothstep(0.5, 0.42, abs(rel.y / boite.y));
	if (al > 0.0) al *= ciel(w - vec3(0.0, 1.7, 0.0), 1);
	co = lum;
	if (al > 0.0 && night > 0.05) {
		for (int i = 0; i < src_n; i++) { vec3 e = src_p[i].xyz - w; float d2 = dot(e, e); if (d2 > 700.0) continue; float ph = 0.25 + 2.6 * pow(max(dot(normalize(-e), toC), 0.0), 6.0); co += src_c[i].rgb * src_p[i].w * ph * 0.16 / (d2 + 3.0); }
		vec3 q = w - phare_p; float dq = length(q); float cn = smoothstep(0.80, 0.97, dot(q / max(dq, 0.01), phare.xyz)); co += vec3(1.0, 0.95, 0.86) * phare.w * cn * 9.0 / (dq * dq + 9.0);
	}
	VERTEX = al > 0.0 ? (VIEW_MATRIX * vec4(pos, 1.0)).xyz : vec3(0.0, 0.0, 9.0);
}
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0; float a = (1.0 - x * x) * smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.65, UV.y);
	ALBEDO = co; ALPHA = clamp(a * al * force, 0.0, 1.0);
}
