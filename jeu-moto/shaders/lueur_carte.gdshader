shader_type canvas_item;
render_mode unshaded, blend_add;
// une tache par lampadaire, additionnee dans la carte (1 pixel = ech metres)
uniform float ech = 1.0;
varying vec2 p;
varying flat float f;
void vertex() { p = VERTEX * ech; f = INSTANCE_CUSTOM.x; }
void fragment() {
	float r = length(p), d2 = r * r + 25.0; float w = f * 25.0 / d2 * smoothstep(27.0, 13.0, r);
	COLOR = vec4((0.5 - 0.5 * p / sqrt(d2)) * w, w, 1.0);
}
