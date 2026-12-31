// Balcons en vrai relief : une instance = un balcon. CUSTOM.x largeur, y hauteur du garde-corps, z epaisseur de dalle, w = style + 8 * teinte ; COLOR.a = ecart au milieu de la travee.
global uniform float wet;
const float PROCHE = 76.0;      // au-dela : balcon peint de la facade
const float DB = 0.52;
varying vec3 wp;
varying flat vec4 cu;
varying vec3 loc;
void vertex() {
	cu = INSTANCE_CUSTOM; float w = cu.x, st = mod(cu.w, 8.0), r = st < 0.5 ? min(0.42, w * 0.3) : 0.03; vec3 p = VERTEX; vec3 c = CUSTOM0.xyz;
	vec3 q; if (UV2.x > 0.5) { q.x = p.x * w + (w < 2.4 ? (p.x < 0.5 ? 0.12 : -0.12) * step(0.2, abs(p.x - 0.5)) : 0.0) + c.x; q.z = c.z; if (w < 2.4 && abs(p.x - 0.5) < 0.2) q = vec3(w * 0.5, 0.0, 0.0); }      // consoles
	else { q.x = p.x * w + (p.x < 0.5 ? r : -r) + c.x * (r + c.z); q.z = p.z > 0.5 ? DB - r + c.y * (r + c.z) : -0.04; }
	q.y = p.y < 0.0 ? max(p.y * cu.z, -cu.z * 1.0) + min(p.y + 1.0, 0.0) : p.y * cu.y + (p.y > 1.0 ? (p.y - 1.0) * (1.0 - cu.y) : 0.0);
	loc = vec3(p.x < 0.5 ? q.x + q.z : q.x + 2.0 * DB - q.z, q.y, p.y);
	vec2 mil = MODEL_MATRIX[3].xz + normalize(MODEL_MATRIX[0].xyz).xz * COLOR.a; vec2 cam = (MAIN_CAM_INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
	if (distance(mil, cam) > PROCHE) q = vec3(0.0);
	VERTEX = q; wp = (MODEL_MATRIX * vec4(q, 1.0)).xyz;
}
