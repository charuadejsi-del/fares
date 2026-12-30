shader_type spatial;
// Tronc simplifie des arbres lointains ; efface quand le modele complet est affiche.
uniform vec3 tint : source_color = vec3(0.6, 0.55, 0.5);
uniform float hide = 0.0;
void vertex() { if (hide > 0.0 && distance(MODEL_MATRIX[3].xz, CAMERA_POSITION_WORLD.xz) < hide) VERTEX = vec3(0.0, -400.0, 0.0); }
void fragment() { ALBEDO = tint * COLOR.rgb * 0.6; ROUGHNESS = 0.9; SPECULAR = 0.2; }
