shader_type canvas_item;
render_mode unshaded;
// Verre avec le fond flou : ordinateur, et ecrans ou la ville est a l'arret (pause, carte).
uniform sampler2D ecran : hint_screen_texture, filter_linear_mipmap, repeat_disable;
#define FLOU
#include "panneau.gdshaderinc"
