// Vehicules : la roue tourne autour de son axe (UV2 = rayon, position z) ; INSTANCE_CUSTOM = (angle, peinture rgb)
global uniform float night;
global uniform float wet;
varying float ly;
varying vec3 paint;
void wheel(inout vec3 v, inout vec3 n, vec2 ax, float a) {
	if (ax.x > 0.01) {
		float c = cos(a); float s = sin(a); vec2 d = v.yz - ax;
		v.yz = ax + vec2(d.x * c - d.y * s, d.x * s + d.y * c);
		n.yz = vec2(n.y * c - n.z * s, n.y * s + n.z * c);
	}
}
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }
// plis et petites pieces : la normale varie vite d'un pixel a l'autre, le reflet s'etale au lieu de scintiller
float fold(vec3 n) { vec3 a = dFdx(n); vec3 b = dFdy(n); return min(dot(a, a) + dot(b, b), 1.0); }
float soft(float r, float k) { float a = r * r; return sqrt(sqrt(a * a + min(k * 0.55, 0.20))); }
// poussiere et salete pres du sol
float dirt(vec3 wn) { return smoothstep(0.62, 0.10, ly) * 0.30 * (1.0 - 0.55 * wet); }
