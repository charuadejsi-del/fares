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
	if Gfx.PC: _bus()
	for i in 6: var p := AudioStreamPlayer.new(); p.volume_db = -80.0; p.bus = BUS if Gfx.PC else &"Master"; add_child(p); L.append(p); V.append(0.0)
## ---- echappement choisi au garage (PC) : graves, grain, volume et petarades au lacher de gaz ----
const BUS := &"Echappement"; var eq: AudioEffectEQ6; var gr: AudioEffectDistortion; var pour := ""; var X: Array = Perso.VOIX[0]; var pets: Array = []; var pet: AudioStreamPlayer; var salve := 0; var salve_t := 0.0; var haut := 0.0; var repos := 0.0
func _bus() -> void:
	var i := AudioServer.get_bus_index(BUS)
	if i < 0: i = AudioServer.bus_count; AudioServer.add_bus(i); AudioServer.set_bus_name(i, BUS); AudioServer.set_bus_send(i, &"Master")
	while AudioServer.get_bus_effect_count(i) > 0: AudioServer.remove_bus_effect(i, 0)
	eq = AudioEffectEQ6.new(); gr = AudioEffectDistortion.new(); gr.mode = AudioEffectDistortion.MODE_ATAN; gr.keep_hf_hz = 9000.0; var li := AudioEffectHardLimiter.new(); li.ceiling_db = -0.6
	AudioServer.add_bus_effect(i, eq); AudioServer.add_bus_effect(i, gr); AudioServer.add_bus_effect(i, li)
	for n in 3: pets.append(_petard(n))
	pet = AudioStreamPlayer.new(); pet.bus = BUS; pet.max_polyphony = 4; add_child(pet)
func _petard(n: int) -> AudioStreamWAV:      # coup sourd et souffle bref, calcules une fois
	var N := 5200; var D := PackedByteArray(); D.resize(N * 2); var r := RandomNumberGenerator.new(); r.seed = 31 + n; var b1 := 0.0; var b2 := 0.0
	for i in N:
		var t := i / 22050.0; var at := minf(1.0, t / 0.0012); b1 += (r.randf_range(-1, 1) - b1) * 0.42; b2 += (b1 - b2) * 0.30
		var x := at * (b2 * 2.1 * exp(-t * (30.0 + n * 9.0)) + 0.85 * sin(TAU * (74.0 + n * 17.0) * t * (1.0 + 1.3 * exp(-t * 60.0))) * exp(-t * 24.0) + b1 * 0.55 * exp(-t * 120.0)); D.encode_s16(i * 2, int(clampf(x / (1.0 + absf(x) * 0.35), -1, 1) * 30000.0))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = 22050; w.data = D; return w
func _accorde(b: Bike) -> void:
	var q := b.modele + str(Perso.lit(b.modele, "p")); if q == pour: return
	pour = q; X = Perso.voix(b); var g: float = X[1]; var d: float = X[2]; eq.set_band_gain_db(0, g * 0.8); eq.set_band_gain_db(1, g); eq.set_band_gain_db(2, g * 0.45); eq.set_band_gain_db(3, -g * 0.10); eq.set_band_gain_db(4, g * 0.20); eq.set_band_gain_db(5, -g * 0.25); gr.drive = d; gr.post_gain = -d * 9.0; gr.pre_gain = d * 6.0; salve = 0
func _petarade(dt: float, vol: float, h: float) -> void:
	repos -= dt; haut = maxf(haut - dt * 2.2, gaz)
	if haut > 0.62 and gaz < 0.16 and h > 0.42 and salve == 0 and repos <= 0.0 and vol > 0.05: haut = 0.0; repos = 0.8; if randf() < float(X[3]): salve = 2 + randi() % (2 + int(5.0 * float(X[3]))); salve_t = 0.05
	if salve <= 0: return
	salve_t -= dt; if salve_t > 0.0: return
	salve -= 1; salve_t = randf_range(0.045, 0.17); pet.stream = pets[randi() % 3]; pet.pitch_scale = randf_range(0.82, 1.25); pet.volume_db = linear_to_db(clampf(vol * randf_range(0.30, 0.62) * (0.6 + 0.6 * float(X[3])), 0.001, 1.0)); pet.play()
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
	if Gfx.PC: _accorde(b); vol *= float(X[0])
	if force_tr >= 0.0: tr = lerpf(tr, lerpf(RG[modele][0], RG[modele][2], force_tr), 1.0 - exp(-dt * 7.0))
	else: regime(b, dt)
	var g := force_gaz if force_gaz >= 0.0 else clampf(b.load_e, 0.0, 1.0) * (0.25 if rap_t > 0.0 else 1.0); gaz = lerpf(gaz, g, 1.0 - exp(-dt * 13.0)); var R: Array = RG[modele]
	var a := clampf(log(tr / R[0]) / log(R[1] / R[0]), 0.0, 1.0) if tr < R[1] else 1.0 + clampf(log(tr / R[1]) / log(R[2] / R[1]), 0.0, 1.0); var h := clampf(tr / R[2], 0.0, 1.1); var nv: float = vol * FORCE[modele] * (0.20 + 0.20 * h + (0.10 + 0.16 * h) * gaz)
	for i in 3:
		var w := cos(clampf(absf(a - i), 0.0, 1.0) * PI * 0.5)
		for c in 2:
			var k := i * 2 + c; var x: float = nv * w * (sin(gaz * PI * 0.5) if c == 1 else cos(gaz * PI * 0.5)); V[k] = lerpf(V[k], x, 1.0 - exp(-dt * 18.0)); var p: AudioStreamPlayer = L[k]; p.volume_db = linear_to_db(maxf(V[k], 0.0001)); p.pitch_scale = clampf(tr / R[i], 0.4, 2.4)
	if Gfx.PC: _petarade(dt, vol, h)
