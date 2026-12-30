// Immeubles : une instance = une facade. 6 etages courants x 6 rez-de-chaussee, etages tires au hasard, volets de couleurs variees.
global uniform float night;
global uniform float wet;
global uniform vec3 sun_dir;
uniform sampler2DArray tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray nrm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray hgt : repeat_enable, filter_nearest;       // R profondeur, G vitre
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
const float GR = 4.35, FL = 3.25, CO = 1.0, LW = 8.6, DMAX = 0.75;
varying flat vec4 cu;
varying vec2 m;          // x : travees de 8,6 m ; y : metres depuis le trottoir
varying vec3 wp;
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	cu = INSTANCE_CUSTOM; float w = cu.w; float sd = cu.z;
	m.x = sd > 999.5 ? (w < 0.42 ? (mod(cu.x, 8.0) < 0.5 ? 0.255 : 0.5) + (VERTEX.x - 0.5) * w : 0.5 + (VERTEX.x - 0.5) * w) : VERTEX.x * w;
	m.y = VERTEX.y * (GR + cu.y * FL + CO);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
