shader_type spatial;
render_mode unshaded, cull_disabled;
// Croix de pharmacie a diodes : anneaux verts animes.
global uniform float night;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0; float d = min(max(abs(p.x), abs(p.y) * 3.0), max(abs(p.y), abs(p.x) * 3.0)); float t = TIME * 0.6; float o = fract(d * 2.0 - t); vec2 g = fract(UV * 24.0) - 0.5; float px = fwidth(UV.x) * 24.0; float le = mix(smoothstep(0.42, 0.25, length(g)), 0.45, clamp(px * 1.4 - 0.3, 0.0, 1.0));
	float k = smoothstep(0.0, 0.2, o) * smoothstep(0.75, 0.45, o) * 0.8 + 0.25; ALBEDO = UV2.x > 0.5 ? vec3(0.02, 0.05, 0.035) : vec3(0.02, 1.0, 0.32) * k * le * mix(0.9, 2.2, night) + vec3(0.0, 0.03, 0.015);
}
