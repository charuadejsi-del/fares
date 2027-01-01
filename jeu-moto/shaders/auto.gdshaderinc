// Voiture du joueur, vue de tout pres : feux qui s'allument vraiment, grain des matieres, occlusion par sommet (COLOR.a)
// UV2.y (hors roues) : 1 cuir, 2 tissu, 3 plastique graine, 5 optique blanche, 6 feu rouge, 7 clignotant
#include "res://shaders/veh.gdshaderinc"
uniform float frein = 0.0;      // pedale de frein
uniform float phare = 0.0;      // projecteurs
uniform float clign = 0.0;      // -1 gauche, 1 droite, deja cadence
varying vec3 mp; varying vec3 mn; varying flat float cd;
float h21(vec2 p) { vec3 a = fract(vec3(p.xyx) * 0.1031); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }
vec2 h22(vec2 p) { return vec2(h21(p), h21(p + 17.3)); }
float n21(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y); }
// plan le plus proche de la surface : pas de coutures visibles sur les petites pieces
vec2 plan(vec3 p, vec3 n) { vec3 a = abs(n); return a.y > a.x && a.y > a.z ? p.xz : a.x > a.z ? p.zy : p.xy; }
float cuir(vec2 p) { p *= 420.0; vec2 i = floor(p); float d1 = 9.0; float d2 = 9.0; for (int y = -1; y < 2; y++) for (int x = -1; x < 2; x++) { vec2 o = vec2(float(x), float(y)); vec2 q = o + h22(i + o) - fract(p); float d = dot(q, q); if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) d2 = d; } return smoothstep(0.0, 0.28, sqrt(d2) - sqrt(d1)); }
float tissu(vec2 p) { p *= 700.0; float a = step(0.5, fract((floor(p.x) + floor(p.y)) * 0.5)); vec2 f = fract(p) - 0.5; return 1.0 - (a > 0.5 ? f.x * f.x : f.y * f.y) * 3.2; }
float relief(vec2 p, float c) { return c < 1.5 ? cuir(p) * 0.00010 : c < 2.5 ? tissu(p) * 0.00018 : n21(p * 900.0) * 0.00014; }
vec3 bosse(vec3 n, vec3 v, float h) { vec3 px = dFdx(v); vec3 py = dFdy(v); vec3 r1 = cross(py, n); vec3 r2 = cross(n, px); float de = dot(px, r1); vec3 g = sign(de) * (dFdx(h) * r1 + dFdy(h) * r2); return normalize(abs(de) * n - g); }
