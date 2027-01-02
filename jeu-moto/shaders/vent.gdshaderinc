// Le vent passe par rafales sur la ville : le tronc plie avec la hauteur, les branches suivent, les feuilles fremissent.
global uniform float pluie;
float rafale(vec2 o) { float d = dot(o, vec2(0.876, 0.482)); float a = sin(d * 0.034 - TIME * 0.62) * 0.5 + 0.5, b = sin(d * 0.011 + o.x * 0.006 - TIME * 0.23) * 0.5 + 0.5; return (0.22 + 0.95 * a * a * b) * (1.0 + 1.1 * pluie); }
// deplacement dans le monde d'un point a la hauteur h au-dessus du pied de l'arbre
vec3 plie(vec2 o, float h) { float g = rafale(o); float q = min(h * h * 0.0021, 0.34); float s = 0.72 + 0.28 * sin(TIME * 1.7 + o.x * 0.9 + o.y * 0.7); return vec3(0.876, 0.0, 0.482) * q * g * s + vec3(-0.482, 0.0, 0.876) * q * g * 0.30 * sin(TIME * 1.1 + o.x); }
