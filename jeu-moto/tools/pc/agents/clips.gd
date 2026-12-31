extends SceneTree
# extrait marche, attente et position assise (Rocketbox) : rotations locales par os, position du bassin
func _init() -> void:
	var out := {}
	for q in [["marche", "m_walk_neutral_01.max.fbx", 30.0, 99.0], ["attente", "m_idle_neutral_01.max.fbx", 10.0, 6.0], ["assis", "m_sit_chair_idle_neutral_01.max.fbx", 10.0, 0.05]]:
		var s: Node = (load("res://a/" + q[1]) as PackedScene).instantiate(); var a: Animation = null
		for p in s.find_children("*", "AnimationPlayer", true, false): a = p.get_animation(p.get_animation_list()[0])
		var n := maxi(1, int(minf(a.length, q[3]) * q[2])); var c := {fps = q[2], n = n, os = {}, pos = PackedVector3Array()}
		for t in a.get_track_count():
			var b := str(a.track_get_path(t)).get_slice(":", 1).replace("Bip01 ", "").replace("Bip01", "Racine")
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D and b == "Racine": for i in n: c.pos.append(a.position_track_interpolate(t, i / q[2]))
			if a.track_get_type(t) != Animation.TYPE_ROTATION_3D or b.contains("Finger") and q[0] != "marche" and false or b.contains("Eye") or b.contains("Lip") or b.contains("lip") or b.contains("Mouth") or b.contains("Cheek") or b.contains("Caninus") or b.contains("Masseter") or b.contains("Tongue") or b.contains("Jaw") or b.contains("Nose") or b.contains("brow") or b.contains("Nub") or b.contains("Prop") or b.contains("Footsteps"): continue
			var r := PackedFloat32Array(); for i in n: var k := a.rotation_track_interpolate(t, i / q[2]); r.append_array([k.x, k.y, k.z, k.w])
			c.os[b] = r
		out[q[0]] = c; print(q[0], " duree ", a.length, " images ", n, " os ", c.os.size(), " racine ", c.pos[0], " -> ", c.pos[-1], " ", c.os.keys().slice(0, 60))
	var f := FileAccess.open("/home/claude/pc/models/agents/gestes.bin", FileAccess.WRITE); var by := var_to_bytes(out); f.store_32(by.size()); f.store_buffer(by.compress(FileAccess.COMPRESSION_ZSTD)); f.close(); print(by.size()); quit()
