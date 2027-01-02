class_name FinHistoire
extends RefCounted
## Les trois fins : chacun revient dire ce que les choix du joueur ont change pour lui. c : choix gardes dans la partie.
static func lignes(f: String, c: Dictionary) -> Array:
	var o := []; var v := func(k: String, x) -> bool: return c.has(k) and str(c[k]) == str(x)
	# ce que la chute de Si Kader a laisse
	match str(c.get("chute", "")):
		"noms": o.append(["hakim", "قريت 43 اسم قدّام الناس كامل. واحد ما رجع يخاف من بعد", "Tu as lu 43 noms devant tout le monde. Plus personne n’a eu peur ensuite"])
		"dossier": o.append(["adel", "القاضي قال: ملف كيما هاذا ما شافوش من عشر سنين", "Le juge a dit qu’il n’avait pas vu un dossier pareil depuis dix ans"])
		"course": o.append(["reda", "ربحتو في الطريق، قدّام ناسو. من داك النهار حتى واحد ما سمع بالنمر", "Tu l’as battu sur la route, devant ses hommes. Depuis, plus personne n’a entendu parler du Tigre"])
	if v.call("carnet_va", "quartier"): o.append(["zohra", "الدفتر الأحمر راهو في المحل تاعي، مفتوح. باش ما ينساو والو", "Le carnet rouge est dans ma boutique, ouvert. Pour que personne n’oublie"])
	elif v.call("carnet_va", "police"): o.append(["agent", "الدفتر الأحمر رجع دليل رقم 1. كل عايلة راح ترجع حقها", "Le carnet rouge est la pièce numéro 1. Chaque famille va récupérer son dû"])
	elif c.has("carnet_va"): o.append(["moi", "خبّيت الدفتر الأحمر تحت السرج حتى نهار القاضي. ما رقدتش مليح داك الشهر", "J’ai caché le carnet rouge sous la selle jusqu’au jour du juge. J’ai mal dormi ce mois-là"])
	# les proches
	if v.call("hichem_fin", "atelier"): o.append(["hichem", "أول خلصة نظيفة في حياتي. شريت بيها سبّاط لأمين، راهو قدّ 45", "Ma première paie propre. J’ai acheté des chaussures à Amine, il chausse du 45"])
	elif v.call("hichem_fin", "temoin"): o.append(["hichem", "قلت كلش. نخرج في الصيف... خلّيلي بلاصة في الورشة", "J’ai tout dit. Je sors cet été… garde-moi une place à l’atelier"])
	if v.call("ami_ou_contrat", "ami"): o.append(["yacine", "خلّيت الكونترا باش ترفدني للسبيطار. هاذي ما تتخلّصش يا خويا", "Tu as lâché un contrat pour m’emmener à l’hôpital. Ça, ça ne se rembourse pas, mon frère"])
	elif v.call("ami_ou_contrat", "contrat"): o.append(["yacine", "نهار تجرحت رحت للكونترا... زعفت عليك شهر. ومن بعد فهمت: بيه خلّصت السبيطار", "Le jour où j’ai été blessé, tu as choisi le contrat… Je t’en ai voulu un mois. Puis j’ai compris : il a payé l’hôpital"])
	if v.call("celia_libre", 1): o.append(["celia", "حلّيت الحلويات تاعي، باسمي أنا. أول بابوشة ليك باطل", "J’ai ouvert ma pâtisserie, à mon nom. Le premier croissant est pour toi, gratuit"])
	match f:
		"quart": o.append_array([["zohra", "شوفو! هذا ولد الحومة اللي وقف مع كل واحد فينا", "Regardez ! C’est l’enfant du quartier qui a aidé chacun de nous"], ["mere", "شعلو الضوّ في الزنقة كامل. ما شفتهاش هاكا من صغري", "Ils ont allumé toute la rue. Je ne l’avais pas vue ainsi depuis mon enfance"],
			["pere", "ما ربحتش غير الدراهم يا وليدي، ربحت الناس", "Tu n’as pas gagné que de l’argent, mon fils, tu as gagné les gens"]])
		"ent": o.append_array([["nadia", "ستة حوانت، 12 عامل، وحتى ظرف. هاذي أول مرة في الحومة هاذي", "Six boutiques, douze employés, et pas une enveloppe. C’est une première dans ce quartier"], ["adel", "من CUXi قديمة لمشروع تخدم فيه الناس. هذا هو البزنس", "D’une vieille CUXi à une entreprise qui emploie. Ça, c’est du commerce"],
			["pere", "وليدي مول مشروع... كنت نعرف", "Mon fils patron… je le savais"]])
		_: o.append_array([["reda", "ما كاينش كيفك في الساحة. ملك الطريق وصلك التاج" if not v.call("rival", "moquerie") else "ضحكت عليا أول مرة، وعندك الحق. ما كاينش كيفك في الطريق", "Personne ne roule comme toi à la cour. La couronne est à toi" if not v.call("rival", "moquerie") else "Tu t’es moqué de moi la première fois, et tu avais raison. Personne ne roule comme toi"], ["amine", "البطل تاعنا! قتلكم من الأول", "Notre champion ! Je vous l’avais dit dès le début"],
			["pere", "سوق كيما تحب يا وليدي... بصح البس الكاسك", "Roule comme tu veux, mon fils… mais mets ton casque"]])
	# dernier appel
	if f == "quart": o.append(["kader", "...43 كرسي. ما نسيتهمش. سلّم على باباك", "…43 chaises. Je ne les oublie pas. Salue ton père"])
	elif f == "ent": o.append(["kader", "كان لازم نخدّمك، ماشي نهدّدك. هاذا هو الغلط تاعي", "J’aurais dû t’embaucher, pas te menacer. C’était mon erreur"])
	else: o.append(["nmer", "كي نخرج، نديرو كورصة واحدة. بلا دراهم وبلا دفتر", "Quand je sortirai, on fera une course. Sans argent et sans carnet"])
	return o
