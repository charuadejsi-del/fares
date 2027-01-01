shader_type spatial;
// ecran allume : image nette, leger reflet du verre
render_mode cull_back;
uniform sampler2D img : source_color, filter_linear_mipmap_anisotropic;
uniform float force = 1.0;
void fragment() { vec3 c = texture(img, UV).rgb; ALBEDO = vec3(0.004); ROUGHNESS = 0.16; SPECULAR = 0.25; EMISSION = c * force * 1.15; }
