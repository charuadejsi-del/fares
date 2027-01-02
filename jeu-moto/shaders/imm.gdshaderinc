// Immeubles : une instance = une facade. 6 etages courants x 6 rez-de-chaussee, etages tires au hasard, volets de couleurs variees.
global uniform float night;
global uniform float wet;
global uniform vec3 sun_dir;
#include "res://shaders/lueurs.gdshaderinc"
uniform sampler2DArray tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray nrm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray hgt : repeat_enable, filter_nearest;       // R profondeur, G vitre
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
const float GR = 4.35, FL = 3.25, CO = 1.0, LW = 8.6, DMAX = 0.75;
#ifdef RELIEF
// garde-corps peints (haut, bas, en part de l'etage) et leurs emprises : de pres, le vrai balcon les remplace
const vec2 BR[24] = { vec2(0.5127, 0.7099), vec2(0.5513, 0.7308), vec2(0.5607, 0.7494), vec2(0.5767, 0.7619), vec2(0.6623, 0.9169), vec2(0.6597, 0.9241), vec2(0.6514, 0.9059), vec2(0.6607, 0.9184), vec2(0.6454, 0.8980), vec2(0.6199, 0.8868), vec2(0.6293, 0.8853), vec2(0.6369, 0.8997), vec2(0.6575, 0.9309), vec2(0.6545, 0.9298), vec2(0.6579, 0.9211), vec2(0.6559, 0.9247), vec2(0.6380, 0.9199), vec2(0.6467, 0.9049), vec2(0.6505, 0.9086), vec2(0.6514, 0.9135), vec2(0.7066, 0.9439), vec2(0.6535, 0.9155), vec2(0.6514, 0.9054), vec2(0.6556, 0.9174) };
const mat3 BX[24] = { mat3(vec3(0.0000, 0.4632, 0.0), vec3(0.6249, 0.9927, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0000, 0.4632, 0.0), vec3(0.6249, 0.9927, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0000, 0.4632, 0.0), vec3(0.6249, 0.9927, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0000, 0.4632, 0.0), vec3(0.6249, 0.9927, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0385, 0.9743, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0385, 0.9743, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0385, 0.9743, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0385, 0.9743, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.3794, 0.6423, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.3794, 0.6423, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.3794, 0.6423, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.3794, 0.6423, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0178, 0.9645, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0178, 0.9645, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0178, 0.9645, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0178, 0.9645, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0375, 0.9783, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0375, 0.9783, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0375, 0.9783, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0375, 0.9783, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0848, 0.3067, 0.0), vec3(0.3511, 0.6785, 0.0), vec3(0.7239, 0.9458, 0.0)), mat3(vec3(0.0651, 0.3146, 0.0), vec3(0.3659, 0.6637, 0.0), vec3(0.7160, 0.9645, 0.0)), mat3(vec3(0.0404, 0.9822, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)), mat3(vec3(0.0582, 0.9753, 0.0), vec3(2.0000, 2.0000, 0.0), vec3(2.0000, 2.0000, 0.0)) };
varying flat vec2 oeil;      // camera du joueur
varying flat vec4 org;      // pied de la facade (x, z) et direction
#endif
float tirage(float sd, float bay, float k) { int s = int(sd + 0.5) * 131 + int(bay + 0.5) * 71 + int(k + 0.5) * 37; s = s ^ (s >> 3); return float(((s * 1103 + 12345) >> 7) % 3); }
varying flat vec4 cu;
varying vec2 m;          // x : travees de 8,6 m ; y : metres depuis le trottoir
varying vec3 wp;
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	cu = INSTANCE_CUSTOM; float w = cu.w; float sd = cu.z;
	m.x = sd > 999.5 ? (w < 0.42 ? (mod(cu.x, 8.0) < 0.5 ? 0.255 : 0.5) + (VERTEX.x - 0.5) * w : 0.5 + (VERTEX.x - 0.5) * w) : VERTEX.x * w;
	m.y = VERTEX.y * (GR + cu.y * FL + CO);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef RELIEF
	org = vec4(MODEL_MATRIX[3].xz, MODEL_MATRIX[0].xz); oeil = (MAIN_CAM_INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
#endif
}
