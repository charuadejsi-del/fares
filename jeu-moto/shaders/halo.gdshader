shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, skip_vertex_transform, shadows_disabled;
// Flaque de lumiere sous les lampadaires lointains.
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float force = 0.0;
void vertex() { VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX + vec3(0.0, 0.03, 0.0), 1.0)).xyz * 0.994; NORMAL = vec3(0.0, 0.0, 1.0); }
void fragment() { vec4 t = texture(tex, UV); ALBEDO = vec3(1.0, 0.58, 0.24) * t.rgb; ALPHA = t.a * force * 0.55; }
