class_name MoteurSon
extends Node
## Voix du moteur : trois regimes enregistres, gaz coupes et gaz ouverts, fondus selon le regime reel.
## Scooters : variateur. Les autres motos ont six rapports : le regime monte, chute au passage de vitesse, remonte au retrogradage.
const RG := {cuxi = [1700.0, 4200.0, 7600.0], r15 = [1600.0, 5200.0, 9600.0], r3 = [1400.0, 5600.0, 10800.0], tmax = [1300.0, 3900.0, 7200.0], s1000 = [1300.0, 6200.0, 12200.0], vmax = [1050.0, 4000.0, 8200.0], a4 = [850.0, 3000.0, 6000.0], a3 = [900.0, 3000.0, 5800.0], a4t = [850.0, 3400.0, 6800.0], v6 = [800.0, 3400.0, 7000.0]}      # tours par minute des boucles (tools/moteurs.py)
const RAPPORTS := [0.27, 0.42, 0.56, 0.71, 0.86, 1.03]      # vitesse au regime maximal, en part de la vitesse de pointe
const FORCE := {cuxi = 0.80, r15 = 0.85, r3 = 0.95, tmax = 0.90, s1000 = 1.05, vmax = 1.10, a4 = 0.70, a3 = 0.66, a4t = 0.88, v6 = 1.0}
static func cle(b: Bike) -> String: return b.auto.D.voix if b.auto != null else b.modele      # une voix peut servir a plusieurs voitures
var L: Array = []; var V := PackedFloat32Array(); var modele := ""; var tr := 1500.0; var rap := 1; var rap_t := 0.0; var gaz := 0.0
func _init() -> void:
	for i in 6: var p := AudioStreamPlayer.new(); p.volume_db = -80.0; add_child(p); L.append(p); V.append(0.0)
func _charge(m: String) -> void:
	modele = m; rap = 1; tr = RG[m][0]
	for i in 3: for c in 2: var p: AudioStreamPlayer = L[i * 2 + c]; p.stream = Life.loop_wav("mot_%s_%d%s" % [m, i, "rc"[c]]); p.play()
func regime(b: Bike, dt: float) -> void:
	var R: Array = RG[cle(b)]; var v := absf(b.v); var mx: float = R[2]; var but: float; rap_t = maxf(0.0, rap_t - dt)
	if b.modele in ["cuxi", "tmax"]: but = lerpf(R[0], mx * 1.03, clampf((b.rpm - 0.16) / 0.86, 0.0, 1.0))
	else:
		var f := v / maxf(1.0, b.VMAX * RAPPORTS[rap - 1])
		if rap_t <= 0.0 and rap < 6 and f > 0.56 + 0.38 * b.thr: rap += 1; rap_t = 0.17
		elif rap_t <= 0.0 and rap > 1 and v / (b.VMAX * RAPPORTS[rap - 2]) < 0.44 + 0.22 * b.thr: rap -= 1; rap_t = 0.12
		f = v / maxf(1.0, b.VMAX * RAPPORTS[rap - 1]); but = maxf(R[0], f * mx)
		if rap == 1 and f < 0.42: but = maxf(but, R[0] + b.thr * 0.36 * (mx - R[0]))      # embrayage qui patine au depart
	but += b.skid_r * b.thr * 0.12 * mx; tr = lerpf(tr, but * (1.0 + 0.006 * sin(Time.get_ticks_msec() * 0.013)), 1.0 - exp(-dt * (16.0 if but < tr and rap_t > 0.0 else 9.0 if but > tr else 5.5)))
func joue(b: Bike, vol: float, dt: float, force_tr := -1.0, force_gaz := -1.0) -> void:
	if cle(b) != modele: _charge(cle(b))
	if force_tr >= 0.0: tr = lerpf(tr, lerpf(RG[modele][0], RG[modele][2], force_tr), 1.0 - exp(-dt * 7.0))
	else: regime(b, dt)
	var g := force_gaz if force_gaz >= 0.0 else clampf(b.load_e, 0.0, 1.0) * (0.25 if rap_t > 0.0 else 1.0); gaz = lerpf(gaz, g, 1.0 - exp(-dt * 13.0)); var R: Array = RG[modele]
	var a := clampf(log(tr / R[0]) / log(R[1] / R[0]), 0.0, 1.0) if tr < R[1] else 1.0 + clampf(log(tr / R[1]) / log(R[2] / R[1]), 0.0, 1.0); var h := clampf(tr / R[2], 0.0, 1.1); var nv: float = vol * FORCE[modele] * (0.20 + 0.20 * h + (0.10 + 0.16 * h) * gaz)
	for i in 3:
		var w := cos(clampf(absf(a - i), 0.0, 1.0) * PI * 0.5)
		for c in 2:
			var k := i * 2 + c; var x: float = nv * w * (sin(gaz * PI * 0.5) if c == 1 else cos(gaz * PI * 0.5)); V[k] = lerpf(V[k], x, 1.0 - exp(-dt * 18.0)); var p: AudioStreamPlayer = L[k]; p.volume_db = linear_to_db(maxf(V[k], 0.0001)); p.pitch_scale = clampf(tr / R[i], 0.4, 2.4)
