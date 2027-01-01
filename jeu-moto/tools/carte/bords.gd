extends SceneTree
## Mesure, pour chaque panneau d'atelier et chaque pompe de trottoir, l'ecart au bord de chaussee ou l'objet tient sur le trottoir : DZ_PC=1 godot --headless --path . --script res://tools/carte/bords.gd
## A lancer avec E_PAN et E_POMPE vides dans atelier.gd ; recopier ensuite les deux listes.
func _init() -> void: _go()
func _go() -> void:
	var g = load("res://main.tscn").instantiate(); root.add_child(g); await process_frame; var T := {pan = [], pompe = []}; var L := []
	for n in g.atelier.get_children(): if n.has_meta("pan"): L.append(["pan", n, 0.9, 0.12, 1.1])
	for i in range(4, g.city.distrib.size(), 2): L.append(["pompe", g.city.distrib[i].get_parent(), 1.6, 0.50, 1.0])
	for z in L:
		var n: Node3D = z[1]; var r3: Vector3 = n.global_basis.z; var r := Vector2(r3.x, r3.z).normalized(); var x := r.orthogonal(); var p := Vector2(n.global_position.x, n.global_position.z); g.city.stream(n.global_position, true); var mieux: float = z[4]; var trouve := false
		for mur: float in [0.45, 0.12]:
			var o := 0.4
			while o < 9.0 and not trouve:
				var bon := true
				for e in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1), Vector2(0, -1), Vector2(0, 1)]:
					var q: Vector2 = p + r * (o - float(z[4]) + z[3] * e.y) + x * z[2] * e.x; var C = g.city.cell(q); var dans := false
					for w in C[2]: if Geometry2D.is_point_in_polygon(q, w): dans = true
					for w in C[0]: if Geometry2D.get_closest_point_to_segment(q, w[0], w[1]).distance_to(q) < mur: dans = false
					bon = bon and dans
				if bon: mieux = o + 0.1; trouve = true
				o += 0.1
		T[z[0]].append(snappedf(mieux, 0.1)); print("BORDS ", z[0], " ", n.global_position.round(), " ecart ", snappedf(mieux, 0.1), " trouve ", trouve)
	print("BORDS const E_PAN := ", T.pan, "; const E_POMPE := ", T.pompe); quit()
