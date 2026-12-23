/**
 * Compréhension d'une demande écrite en français, arabe, darija ou anglais. Fonctions pures, sans IA :
 * réponse instantanée et prévisible. Ce qui reste incompris est rendu dans « unknown » pour être confié au modèle de langage.
 */

/** Notion anglaise (celle que SAM 3 comprend) → façons de la dire. Les mots de plusieurs termes sont permis. */
export const WORDS = {
  person: 'personne personnage homme femme fille garcon enfant bebe mec gars dame monsieur joueur gens individu man woman people boy girl child kid baby guy player character human رجل راجل امراه مراه بنت ولد طفل شخص ناس لاعب شخصيه دري دريه',
  face: 'visage figure face tete head وجه راس',
  hair: 'cheveux cheveu chevelure meche hair شعر',
  beard: 'barbe moustache beard mustache لحيه شارب',
  hand: 'main doigt hand finger يد ايد',
  tattoo: 'tatouage tattoo وشم',
  sunglasses: 'lunette glasses sunglasses shades نظاره نظارات نضاره نضارات ظاضر',
  hat: 'chapeau casquette bonnet beret hat cap beanie قبعه قبعات كاسكيط كسكيطه كاسكيطه طاقيه شاشيه كاسكيته',
  helmet: 'casque helmet خوذه كاسك',
  headphones: 'ecouteur headphone headset earphone سماعه سماعات',
  mask: 'masque cagoule mask قناع ماسك كمامه',
  clothing: 'vetement habit tenue costume manteau veste blouson pull hoodie jacket coat clothes clothing outfit suit ملابس حوايج لباس جاكيط معطف',
  shirt: 'chemise maillot tshirt tee shirt jersey قميص تيشيرت تيشرت تريكو قميجه',
  trousers: 'pantalon jean short trousers pants jeans shorts سروال بنطلون سراويل',
  dress: 'robe jupe dress skirt فستان كسوه تنوره',
  shoe: 'chaussure basket soulier botte sandale talon sneaker shoe boot sandal حذاء احذيه صباط سباط سبرديله حذيه',
  glove: 'gant glove قفاز',
  scarf: 'echarpe foulard voile hijab scarf veil حجاب وشاح شال فولار',
  belt: 'ceinture belt حزام سمطه',
  tie: 'cravate noeud tie bowtie ربطه كرافاط',
  bag: 'sac sacoche valise bag backpack handbag suitcase حقيبه شنطه صاك ساك',
  watch: 'montre watch wristwatch ساعه مكانه',
  necklace: 'collier chaine pendentif necklace chain pendant سلسله قلاده عقد سنسله',
  jewelry: 'bijou bijoux bague bracelet boucle jewelry jewellery ring bracelet earring مجوهرات خاتم سوار اقراط',
  umbrella: 'parapluie parasol umbrella مظله شمسيه',
  animal: 'animal animaux bete animal beast حيوان حيوانات',
  dog: 'chien chiot dog puppy كلب جرو',
  cat: 'chat chaton cat kitten قط قطه مش',
  lion: 'lion lionne lion اسد سبع',
  tiger: 'tigre panthere leopard tiger panther leopard نمر فهد',
  wolf: 'loup renard wolf fox ذئب ديب ثعلب',
  horse: 'cheval jument horse حصان عود خيل',
  bird: 'oiseau aigle faucon pigeon colombe bird eagle hawk dove طائر طير نسر صقر حمامه عصفور',
  butterfly: 'papillon butterfly فراشه',
  snake: 'serpent snake ثعبان حنش افعى',
  fish: 'poisson requin fish shark سمك حوت قرش',
  bear: 'ours ourson bear دب',
  rabbit: 'lapin rabbit bunny ارنب قنيه',
  dragon: 'dragon dinosaure dragon dinosaur تنين ديناصور',
  toy: 'jouet peluche poupee toy doll plush لعبه دميه',
  robot: 'robot robot روبوت',
  car: 'voiture auto automobile bagnole tire_voiture car سياره طوموبيل كرهبه',
  motorcycle: 'moto motos becane scooter mobylette motorcycle motorbike دراجه_ناريه موطور موتور',
  bicycle: 'velo bicyclette bicycle bike دراجه بيسكليت بسكليت',
  truck: 'camion bus truck شاحنه كاميو حافله',
  airplane: 'avion helicoptere fusee airplane plane helicopter rocket طائره طياره صاروخ',
  boat: 'bateau navire voilier boat ship سفينه قارب باطو فلوكه',
  wheel: 'roue pneu jante wheel tire عجله رويضه',
  weapon: 'arme fusil pistolet couteau epee sabre weapon gun rifle pistol knife sword سلاح سيف مسدس بندقيه سكين موس',
  shield: 'bouclier blason ecusson embleme shield crest emblem درع شعار_النبالة',
  'musical instrument': 'instrument guitare piano violon tambour instrument guitar violin drum اله قيثاره كيتاره بيانو طبل عود_موسيقي',
  microphone: 'micro microphone microphone mic ميكروفون ميكرو',
  ball: 'ballon balle ball كره كوره بالون',
  trophy: 'trophee coupe medaille trophy cup medal كاس ميداليه',
  basket: 'panier hoop سله',
  phone: 'telephone portable smartphone phone cellphone هاتف تلفون تيليفون بورطابل',
  computer: 'ordinateur ordi ecran clavier computer laptop screen keyboard حاسوب كمبيوتر شاشه',
  camera: 'camera appareil camera كاميرا مصوره',
  'game controller': 'manette controller gamepad joystick مانيط يد_التحكم',
  book: 'livre cahier book كتاب دفتر',
  pen: 'stylo crayon pen pencil قلم ستيلو',
  money: 'argent billet monnaie money cash banknote مال فلوس نقود دراهم',
  bottle: 'bouteille flacon bottle قنينه قرعه زجاجه',
  cup: 'tasse verre mug gobelet mug glass كوب فنجان طاسه كاس_شاي',
  cigarette: 'cigarette cigare cigarette cigar سيجاره سجاره كارو',
  food: 'nourriture plat gateau pizza burger food cake اكل طعام ماكله حلوى كعكه',
  fruit: 'fruit pomme fraise banane fruit apple فاكهه تفاحه موز',
  flower: 'fleur bouquet rose flower ورده زهره ورود زهور نوار',
  leaf: 'feuille leaf leaves ورقه اوراق_شجر',
  tree: 'arbre palmier sapin tree palm شجره نخله شجر',
  plant: 'plante herbe cactus plant grass نبات نبته عشب',
  mountain: 'montagne colline mountain hill جبل جبال',
  building: 'batiment immeuble maison tour ville building house tower city مبنى عماره دار بيت برج مدينه',
  mosque: 'mosquee minaret mosque مسجد جامع صومعه',
  bridge: 'pont bridge جسر قنطره',
  road: 'route rue sol road street ground طريق شارع ارض',
  sun: 'soleil sun شمس',
  moon: 'lune croissant moon crescent قمر هلال',
  sky: 'ciel sky سماء سما',
  cloud: 'nuage cloud سحابه غيمه سحاب',
  water: 'eau mer vague goutte water sea wave ماء بحر موجه',
  flame: 'feu flamme fire flame نار لهب عافيه_نار',
  smoke: 'fumee brume smoke fog دخان ضباب',
  lightning: 'eclair foudre lightning برق رعد',
  splash: 'eclaboussure tache splash splatter paint رشه رذاذ بقعه',
  star: 'etoile star نجمه نجوم نجم',
  heart: 'coeur heart قلب قلوب',
  crown: 'couronne crown tiara تاج',
  skull: 'crane squelette skull skeleton جمجمه هيكل',
  wing: 'aile wing wings جناح اجنحه',
  angel: 'ange angel ملاك',
  statue: 'statue sculpture statue sculpture تمثال',
  flag: 'drapeau flag علم رايه دربو',
  frame: 'cadre bordure frame border اطار كادر',
  sticker: 'autocollant sticker sticker ملصق ستيكر',
  logo: 'logo marque logo brand لوغو لوكو شعار ماركه',
  arrow: 'fleche arrow سهم اسهم',
  chair: 'chaise fauteuil canape banc chair sofa bench كرسي كنبه اريكه',
  table: 'table bureau table desk طاوله طبله مكتب',
  furniture: 'meuble furniture اثاث',
  bed: 'lit bed سرير',
  door: 'porte door باب',
  window: 'fenetre window نافذه شرجم شباك',
  lamp: 'lampe lumiere lamp light مصباح لامبه ضوء',
  text: 'texte ecriture ecrit lettre mot phrase titre nom filigrane slogan numero text writing letter word title name watermark number caption نص كتابه كلام حروف كلمه اسم عنوان رقم كتيبه',
  signature: 'signature autographe paraphe signature autograph توقيع امضاء اوتوغراف سينياتور',
  shadow: 'ombre shadow ظل خيال',
  // Corps et personnages
  woman: 'femme meuf nana gonzesse dame madame demoiselle woman lady girlfriend امراه مراه سيده بنت_كبيره',
  man: 'homme mec keum type monsieur bonhomme man guy dude gentleman رجل راجل سيد',
  child: 'enfant gosse gamin mome bebe garcon fille child kid baby toddler طفل طفله ولد دري دريه رضيع برهوش',
  crowd: 'foule public spectateur supporter crowd audience fans جمهور حشد',
  arm: 'bras coude arm elbow ذراع', leg: 'jambe pied genou leg foot knee رجل_القدم قدم ساق', eye: 'oeil yeux regard eye عين عيون', mouth: 'bouche levre dent sourire mouth lips teeth smile فم شفاه اسنان',
  soldier: 'soldat militaire guerrier samourai chevalier ninja soldier warrior samurai knight جندي محارب عسكري', superhero: 'superheros heros superhero hero بطل', clown: 'clown joker مهرج', ghost: 'fantome monstre demon diable ghost monster demon devil شبح وحش شيطان', alien: 'extraterrestre alien فضايي', astronaut: 'astronaute cosmonaute astronaut رايد_فضاء', princess: 'princesse reine roi prince princess queen king اميره ملكه ملك امير', mermaid: 'sirene mermaid حوريه', unicorn: 'licorne unicorn يونيكورن',
  // Animaux
  cow: 'vache taureau veau boeuf cow bull بقره ثور عجل', sheep: 'mouton agneau brebis belier sheep lamb خروف حولي كبش نعجه', goat: 'chevre bouc goat معزه عنزه جدي', camel: 'chameau dromadaire camel جمل ناقه', donkey: 'ane mule donkey حمار بغل', pig: 'cochon porc sanglier pig boar خنزير حلوف', monkey: 'singe gorille chimpanze monkey gorilla ape قرد غوريلا', elephant: 'elephant elephant فيل', giraffe: 'girafe giraffe زرافه', deer: 'cerf biche gazelle deer stag غزال غزاله ايل', mouse: 'souris rat mouse rat فار فاره طوبه', chicken: 'poule poulet coq poussin chicken rooster hen دجاجه دجاج فروج ديك', duck: 'canard oie cygne duck goose swan بطه وزه', owl: 'hibou chouette owl بومه', penguin: 'pingouin manchot penguin بطريق', bee: 'abeille guepe bee wasp نحله نحل', spider: 'araignee spider عنكبوت رتيله', insect: 'insecte mouche fourmi scarabee insect fly ant beetle حشره ذبابه نمله', scorpion: 'scorpion scorpion عقرب', crocodile: 'crocodile alligator crocodile تمساح', turtle: 'tortue turtle tortoise سلحفاه فكرون', frog: 'grenouille crapaud frog ضفدع جرانه', whale: 'baleine dauphin orque whale dolphin دلفين', octopus: 'pieuvre poulpe octopus اخطبوط', dinosaur: 'dinosaure dino dinosaur ديناصور', panda: 'panda panda باندا', feather: 'plume feather ريشه ريش', paw: 'patte griffe paw claw مخلب', horn: 'corne horn قرن',
  // Vêtements et accessoires
  jacket: 'veste blouson manteau doudoune jacket coat جاكيط جاكيت معطف كبوط', hoodie: 'hoodie capuche sweat pull hoodie sweater هودي كابتشو', turban: 'turban cheche turban عمامه رزه', sock: 'chaussette sock تقشيره جورب تقاشر', ring: 'bague alliance anneau ring خاتم', earring: 'boucle_oreille earring حلقه اقراط', perfume: 'parfum perfume عطر ريحه', lipstick: 'rouge_a_levres maquillage lipstick makeup حمره مكياج', wallet: 'portefeuille wallet بزطام محفظه', fan: 'eventail ventilateur fan مروحه',
  // Véhicules
  van: 'camionnette fourgon van minibus', scooter: 'trottinette scooter تروتينيت سكوتر', 'tuk-tuk': 'tuktuk tuk-tuk rickshaw توكتوك', tractor: 'tracteur tractor جرار تراكتور', train: 'train tramway metro train tram قطار تران', 'hot air balloon': 'montgolfiere منطاد', balloon: 'ballon_gonflable balloon نفاخه', skateboard: 'skate skateboard planche سكيت', drone: 'drone drone درون', engine: 'moteur engine motor محرك', helicopter: 'helicoptere helicopter هليكوبتر مروحيه', rocket: 'fusee rocket صاروخ', anchor: 'ancre anchor مرساه', 'steering wheel': 'volant فولون',
  // Outils, maison, technique
  tool: 'outil marteau tournevis cle_anglaise perceuse tool hammer screwdriver wrench drill اداه مطرقه مفك مثقاب', chainsaw: 'tronconneuse scie chainsaw saw منشار', axe: 'hache axe فاس شاقور', key: 'cle clef key مفتاح ساروت', lock: 'cadenas serrure lock padlock قفل', scissors: 'ciseaux ciseau scissors مقص', rope: 'corde rope حبل', chain: 'chaines chain سلاسل', box: 'boite carton caisse colis box carton package علبه صندوق كرطونه', gift: 'cadeau gift present هديه كادو', clock: 'horloge pendule reveil clock منبه', candle: 'bougie candle شمعه', lantern: 'lanterne fanous lantern فانوس', mirror: 'miroir mirror مرايه مرايا', carpet: 'tapis moquette carpet rug زربيه سجاده بساط', curtain: 'rideau curtain ستاره خاميه', pillow: 'coussin oreiller pillow cushion مخده وساده', tent: 'tente tent خيمه قيطون', broom: 'balai broom مكنسه شطابه', bucket: 'seau bucket سطل', ladder: 'echelle ladder سلوم سلم', fence: 'cloture barriere grillage fence barrier سياج حاجز', wall: 'mur wall حايط جدار', brick: 'brique brick ياجور', stairs: 'escalier marche stairs درج دروج', television: 'tele television televiseur tv تلفاز تلفزه', speaker: 'enceinte haut_parleur speaker مكبر_الصوت بافل', cassette: 'cassette cassette كاسيت', 'vinyl record': 'vinyle disque cd record vinyl disc اسطوانه', battery: 'pile batterie_electrique battery بطاريه بيل', cable: 'cable fil cable wire سلك كابل خيط', dice: 'de_a_jouer dice نرد', 'playing card': 'carte cartes card كارطه ورق_اللعب', chess: 'echecs chess شطرنج', puzzle: 'puzzle puzzle بازل',
  // Cuisine et nourriture
  teapot: 'theiere bouilloire teapot kettle براد ابريق مقراج', plate: 'assiette soucoupe plate dish saucer طبق صحن طبسيل', spoon: 'cuillere spoon ملعقه معلقه', fork: 'fourchette fork شوكه فورشيطه', pot: 'marmite casserole tajine cocotte pot pan tagine طنجره طاجين كوكوت قدر', 'frying pan': 'poele مقلاه مقله', grill: 'barbecue grill شوايه', coffee: 'cafe expresso coffee espresso قهوه', tea: 'infusion menthe tea اتاي شاي', 'coffee filter': 'filtre فلتر', 'soda can': 'canette كانيط', glass: 'verre glass زجاج', wine: 'vin biere alcool wine beer خمر بيره', bread: 'pain baguette croissant_pain bread خبز كومير', cake: 'gateau patisserie cupcake cake طرطه كيكه', pizza: 'pizza pizza بيتزا', burger: 'burger hamburger sandwich tacos burger sandwich برغر سندويش', fries: 'frites frite fries بطاطا_مقليه فريط', 'ice cream': 'glace sorbet ايسكريم مثلجات', candy: 'bonbon sucette chocolat candy lollipop chocolate حلويات شكلاط شوكولاته', egg: 'oeuf egg بيضه بيضات', cheese: 'fromage cheese جبن فرماج', apple: 'pomme apple تفاح', orange: 'orange_fruit mandarine clementine', lemon: 'citron lemon lime حامض ليمون', banana: 'banane banana موزه', strawberry: 'fraise cerise strawberry cherry فراوله فريز حب_الملوك', watermelon: 'pasteque melon watermelon دلاح دلاحه بطيخ', grapes: 'raisin grapes عنب', pineapple: 'ananas pineapple اناناس', avocado: 'avocat avocado لافوكا افوكادو', date: 'datte dates تمر', olive: 'olive olive زيتون', tomato: 'tomate tomato طماطم مطيشه', pepper: 'piment poivron chili pepper فلفل', carrot: 'carotte carrot جزر خيزو', corn: 'epi_mais corn ذره كبال', mushroom: 'champignon mushroom فطر شامبينيون', vegetable: 'legume salade vegetable خضر خضره', honey: 'miel honey عسل', 'shisha hookah': 'narguile chicha shisha hookah شيشه نرجيله', lighter: 'briquet lighter بريكيه ولاعه', pipe: 'pipe سبسي غليون',
  // Sport
  'soccer goal': 'goal مرمى', racket: 'raquette racket مضرب', 'baseball bat': 'batte bat', 'boxing glove': 'boxe boxing ملاكمه', dumbbell: 'haltere musculation poids dumbbell barbell weights حديد_الرياضه', medal: 'medaille medal ميداليه', whistle: 'sifflet whistle صفاره', surfboard: 'surf surfboard سيرف', ski: 'ski ski تزلج',
  // Nature et ciel
  'palm tree': 'palmier cocotier palm نخله نخيل', rose: 'rose rose روز_ورده', sunflower: 'tournesol sunflower عباد_الشمس', cactus: 'cactus صبار', grass: 'herbe gazon pelouse grass lawn عشب ربيع', branch: 'branche rameau branch غصن', rock: 'rocher pierre caillou rock stone صخره حجر حجره', sand: 'sable dune sand رمل رمله', desert: 'desert desert صحراء', beach: 'plage beach شاطيء بلاج', island: 'ile island جزيره', forest: 'foret forest غابه', river: 'riviere fleuve lac river lake نهر واد بحيره', waterfall: 'cascade waterfall شلال', volcano: 'volcan volcano بركان', snow: 'neige flocon snow snowflake ثلج', rain: 'pluie rain مطر شتا', rainbow: 'arc_en_ciel rainbow قوس_قزح', planet: 'planete terre globe planet earth globe كوكب', galaxy: 'galaxie espace cosmos galaxy space مجره فضاء', explosion: 'explosion bombe explosion bomb انفجار قنبله', dust: 'poussiere dust غبار', bubble: 'bulle bubble فقاعه', 'light beam': 'rayon faisceau laser beam اشعه شعاع', firework: 'feu_d_artifice petard firework العاب_ناريه',
  // Bâtiments et symboles
  castle: 'chateau palais castle palace قصر قلعه', tower: 'tour gratte_ciel tower skyscraper برج_عالي', lighthouse: 'phare lighthouse مناره', church: 'eglise cathedrale church كنيسه', kaaba: 'kaaba mecque kaaba mecca كعبه مكه', pyramid: 'pyramide pyramid هرم اهرام', 'eiffel tower': 'eiffel ايفل', windmill: 'moulin eolienne windmill طاحونه', 'traffic sign': 'panneau pancarte sign signpost لافته بلاكه', 'traffic light': 'feux_tricolores', cross: 'croix cross صليب', 'crescent moon': 'croissant_lune', 'hamsa hand': 'khamsa hamsa خمسه خميسه', eagle: 'aigle eagle نسر', target: 'cible target هدف', 'speech bubble': 'bulle_bd', emoji: 'emoji smiley emoticone emoji smiley ايموجي سمايلي', 'QR code': 'qrcode qr', barcode: 'codebarre barcode', number: 'chiffre number ارقام', ribbon: 'ruban noeud ribbon bow شريط فيونكه', circle: 'cercle rond circle دايره', triangle: 'triangle triangle مثلث', square: 'carre rectangle square rectangle مربع مستطيل', line: 'ligne trait rayure line stripe خط خطوط', diamond: 'diamant losange gemme diamond gem ماس الماس', coin: 'piece_monnaie coin قطعه_نقديه', scroll: 'parchemin rouleau scroll مخطوطه', map: 'carte_geo plan_ville map خريطه', newspaper: 'journal magazine newspaper magazine جريده مجله', envelope: 'enveloppe courrier envelope mail ظرف', painting: 'tableau peinture painting لوحه', brush: 'pinceau brosse brush فرشاه', mannequin: 'mannequin mannequin مانيكان', wheelchair: 'fauteuil_roulant wheelchair', syringe: 'seringue syringe حقنه', pill: 'pilule medicament comprime pill medicine دواء حبه_دواء', stethoscope: 'stethoscope سماعه_طبيب', coffin: 'tombe cercueil tombstone coffin قبر', bone: 'os bone عظم عظام', blood: 'sang blood دم', brain: 'cerveau brain دماغ', gear: 'engrenage rouage gear cog ترس', hourglass: 'sablier hourglass',
  background: 'fond fon fonds arriere_plan arriereplan background backgroud backround bg decor خلفيه الخلفيه خلفيات باكراوند ارضيه',
};
const COLOURS = {
  black: 'noir noire black اسود سوداء سودا كحل كحله', white: 'blanc blanche white ابيض بيضاء بيض بيضا', red: 'rouge red احمر حمراء حمر حمرا', blue: 'bleu bleue blue ازرق زرقاء زرق زرقا',
  green: 'vert verte green اخضر خضراء خضر خضرا', yellow: 'jaune yellow اصفر صفراء صفر صفرا', orange: 'orange برتقالي ليموني', pink: 'rose pink وردي روز', purple: 'violet violette mauve purple بنفسجي موف',
  brown: 'marron brun brune brown بني قهوي', grey: 'gris grise gray grey رمادي رمادي_اللون', gold: 'dore doree gold golden ذهبي ذهب', beige: 'beige beige بيج',
};
const PLACES = { left: 'gauche left يسار ليسر شمال', right: 'droite right يمين ليمن', top: 'haut top upper فوق اعلى', bottom: 'bas bottom lower تحت اسفل', middle: 'milieu centre center middle وسط نص_الصورة' };
const REMOVE = 'supprime supprimer supprimes suprime suprimer enleve enlever enleves retire retirer retires efface effacer vire virer degage degager elimine eliminer sans remove removing delete erase without transparent transparente transparence احذف حذف امسح مسح ازل ازاله نحي نحيلي نحيه حيد حيدلي زول زولي شيل بدون بلا شفاف شفافه';
/** « Détoure le chien » : le chien est ce qu'on veut, le reste s'en va. */
const CUTOUT = 'detoure detourer detourez detourage decoupe decouper isole isoler extrait extraire cut cutout isolate extract crop قص قصلي افصل عزل';
const KEEP = 'garde garder gardes gardez conserve conserver laisse laisser laissez preserve preserver protege proteger attention respecte respecter porte portant remets remet remettre restaure restaurer rajoute keep keeping preserve protect leave restore wearing رجع رجعلي خلي خليلي خلى اترك ترك احتفظ حافظ احفظ ابق يلبس لابس';
const TOUCH = 'touche toucher touches touchez abime abimer change changer modifie modifier coupe couper touch damage change تلمس تمس تقيس تقيسش تقيسوش المس لمس تغير تبدل';
const ONLY = 'seulement uniquement juste seul seule que only just فقط غير برك بس';
const EXCEPT = 'sauf excepte hormis except besides الا ماعدا سوى ماسوى غير_ان';
const NOT = 'pas ne n jamais not dont never don لا ما ولا وما ماشي بلاش بدون_ان';
const MORE = '4k 4 hd uhd haute qualite optimise optimiser optimize optimized optimisation agrandi agrandir agrandis agrandissement upscale enhance ameliore ameliorer net nette nettete resolution definition clair clean propre quality sharp sharper bigger enlarge improve جوده دقه وضوح كبر تكبير حسن تحسين نقي صفي واضح ارفع رفع';
const MOST = 'max maximum maximal 6k 8k اقصى قصوى';
const UNDO = 'annule annuler undo تراجع الغاء';
const PRINT = 'dtf impression imprimer imprimante print printing طباعه طبع برنت';
const CLOTH = 'textile tissu tissus t-shirt tshirt tee-shirt teeshirt sweat hoodie support fabric garment قماش ثوب تيشيرت تيشرت تريكو';
const FOR = 'pour sur for on على ل لل ف في';
/** Verbes qui décrivent la scène : « l'homme porte un chapeau » n'est pas un ordre, donc rien à supprimer. */
const SCENE = 'porte portent portant tient tiennent tenant met monte montre regarde a ont wearing wears holding holds has يلبس لابس حامل يحمل شاد راكب';
/** Ce qui suit situe l'objet déjà nommé (« la moto derrière l'homme ») : ce n'est pas un nouvel objet. */
const BESIDE = 'de du d of derriere devant sous dessous dessus sur cote autour entre pres dans avec behind under near beside around in on over next with وراء ورا امام قدام تحت فوق جنب حول مع ديال تاع نتاع';
/** « Le loup reste », « القميص مهم » : à garder, même après un verbe de suppression. */
const STAY = 'reste restent rester important importante importants stay stays remain important مهم مهمه يبقي تبقي يبقاو';
const ARTICLE = 'un une des le la les l the an';
const ALL = 'tout toute tous reste everything all rest كل كلش كامل كلشي الباقي باقي';
const STOP = `le la les l un une des de du d et ou a au aux en dans ce cet cette ces mon ma mes son sa ses leur je j tu il elle on nous vous ils elles me te se moi toi lui y qui quoi dont est es sont etre etait ete ai as avons avez ont avoir veux veut voudrais voulais peux peut pouvez pourrais faire fais fait faites mets met mettre merci svp stp s il plait bonjour salut plus moins ajoute ajouter envoie voici deux trois quatre cinq six two three four اثنين جوج ثلاثه tres bien bon sujet sujets premier plan_avant doivent doit rester reste_intact intact intacts intacte lisse lisses vite rapide rapidement dehors out فضلك برا joli jolie beau belle parfait parfaite vrai vraie vraiment propre_ment type_image stp svp juste_ca dessous derriere truc trucs machin bonne aussi puis apres avant comme si mais donc alors ici la-bas photo image dessin design visuel logiciel application resultat fichier png jpg dpi 300 cm mm largeur large hauteur taille format grand grande petit petite direct directement exactement partie parties objet objets element elements chose choses couleur couleurs fois meme autour derriere devant arriere plan dessus dessous cote coin entre fin fine original originale normal svp ca cela celui bord bords contour contours detail details besoin faut doit entier entiere complet complete soit rien
the a an of and or to in at by from this that these those my your his her its i you he she it we they me him us them is are be was were am do does want need please thanks make made can could would should will very well also then after before as if but so here picture pic image photo file size width height big small part parts object objects thing things colour color same around behind front edge edges detail details hello hi intact untouched
من الى عن هذا هذه هاد هادي داك ديك ذلك تلك التي الذي اللي لي ديال ديالي تاع نتاع متاع و او ثم انا انت هو هي نحن اريد بغيت بغيتك نبغي حاب ممكن عافاك شكرا سلام مرحبا صوره صورتي الصوره تصويره رسم تصميم ملف حجم عرض طول سم كبير صغير جدا بزاف مزيان لون نفس حول وراء امام قدام شي شيء اشياء حاجه حوايج_اخرى كيفاش هنا يكون تكون كان عندها عنده فيها فيه عليها عليه منها منه معا دير ديرلي اعمل اجعل بشكل كما هي ان ش`;

const AR = /[\u0600-\u06ff]/;
export function normalise(text) {
  return text.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').normalize('NFC')
    .replace(/[\u064b-\u0652\u0640]/g, '').replace(/[أإآٱ]/g, 'ا').replace(/ة/g, 'ه').replace(/ى(?=\s|$|[^\u0600-\u06ff])/g, 'ي').replace(/ؤ/g, 'و').replace(/ئ/g, 'ي')
    .replace(/[٠-٩]/g, d => '٠١٢٣٤٥٦٧٨٩'.indexOf(d)).replace(/œ/g, 'oe').replace(/don['’]?t/g, 'dont').replace(/(?<![a-z])l?\s?ar+i?er+e?[\s-]*pla(n|ns)(?![a-z])/g, 'arriereplan').replace(/ما\s+(?=عدا|سوى)/g, 'ما').replace(/دراجه\s+ناريه/g, 'موطور').replace(/cut\s+out/g, 'cutout').replace(/back\s+ground/g, 'background').replace(/t[\s-]shirts?/g, 'tshirt').replace(/tee[\s-]shirts?/g, 'tshirt');
}
/** Un mot présent deux fois prend le sens le plus précis, écrit en dernier. */
const table = map => { const out = new Map(); for (const [key, list] of Object.entries(map)) for (const word of list.split(' ')) out.set(normalise(word).replace(/_/g, ' '), key); return out; };
const set = list => new Set(list.split(/\s+/).map(normalise));
const NOUN = table(WORDS), TINT = table(COLOURS), PLACE = table(PLACES);
const V = { remove: set(REMOVE), cutout: set(CUTOUT), keep: set(KEEP), touch: set(TOUCH), only: set(ONLY), except: set(EXCEPT), not: set(NOT), more: set(MORE), most: set(MOST), undo: set(UNDO), print: set(PRINT), cloth: set(CLOTH), for: set(FOR), scene: set(SCENE), beside: set(BESIDE), article: set(ARTICLE), stay: set(STAY), all: set(ALL), stop: set(STOP) };

/** Formes possibles d'un mot : sans article collé, sans pluriel, sans préfixe arabe. */
function forms(token) {
  const list = [token];
  if (AR.test(token)) {
    let t = token;
    for (const p of ['و', 'ب', 'ل', 'ف', 'ك']) if (t.startsWith(p) && t.length > 3) list.push(t.slice(1));
    if (t.startsWith('عال') && t.length > 5) list.push(t.slice(3));
    for (const x of [...list]) if (x.startsWith('ال') && x.length > 3) list.push(x.slice(2)); else if (x.startsWith('لل') && x.length > 4) list.push(x.slice(2)); else if (x.startsWith('ل') && x.length > 4) list.push(x.slice(1));
    for (const x of [...list]) { if (x.endsWith('ات') && x.length > 4) list.push(x.slice(0, -2) + 'ه', x.slice(0, -2)); if (x.endsWith('ش') && x.length > 3) list.push(x.slice(0, -1)); }
  } else {
    if (/^[ldnsjmtc][aeiouyh]/.test(token) && token.length > 4) list.push(token.slice(1));
    for (const x of [...list]) { if (/[sx]$/.test(x) && x.length > 3) list.push(x.slice(0, -1)); if (/(ches|shes|xes|sses)$/.test(x)) list.push(x.slice(0, -2)); if (/ies$/.test(x)) list.push(x.slice(0, -3) + 'y'); }
  }
  return list;
}
const find = (map, token) => { for (const f of forms(token)) if (map.has(f)) return map instanceof Map ? map.get(f) : true; return null; };
const exact = (s, token) => s.has(token) || forms(token).some(f => s.has(f));

export const language = text => AR.test(text) ? 'ar' : /\b(the|and|please|with|without|from|only|my|this|it)\b/i.test(text) && !/\b(le|la|les|et|pas|garde|enl[eè]ve|supprime|fond|une?|des)\b/i.test(text) ? 'en' : 'fr';

const ALL_WORDS = [...NOUN.keys(), ...TINT.keys(), ...PLACE.keys(), ...Object.values(V).flatMap(s => [...s])].filter(w => w.length >= 4 && !/[ _]/.test(w));
const known = t => NOUN.has(t) || forms(t).some(f => NOUN.has(f) || TINT.has(f) || PLACE.has(f) || Object.values(V).some(s => s.has(f)));
/** Une faute (deux dans les mots longs) : lettre en trop, oubliée, changée ou inversée. */
function near(a, b, max) {
  if (Math.abs(a.length - b.length) > max) return 9;
  let p2 = [], p = Array.from({ length: b.length + 1 }, (_, i) => i);
  for (let i = 1; i <= a.length; i++) {
    const c = [i];
    for (let j = 1; j <= b.length; j++) {
      c[j] = Math.min(p[j] + 1, c[j - 1] + 1, p[j - 1] + (a[i - 1] !== b[j - 1]));
      if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1]) c[j] = Math.min(c[j], p2[j - 2] + 1);
    }
    p2 = p; p = c;
  }
  return p[b.length];
}
export function correct(token) {
  if (token.length < 5 || /\d/.test(token)) return token;
  let best = token, score = 9;
  for (const form of forms(token)) if (form.length >= 5) for (const w of ALL_WORDS) {
    const max = Math.max(form.length, w.length) >= 8 ? 2 : 1, d = near(form, w, max) + (form[0] === w[0] ? 0 : 0.5);
    if (d <= max && d < score) { best = w; score = d; }
  }
  return best;
}

/**
 * @returns {{ background: 'remove'|'keep', enlarge: '4k'|'max'|'none', steps: { do: 'remove'|'keep'|'only', what: string, said: string, colour?: string, place?: string }[], fabric: 'black'|'light'|null, width_cm: number|null, unknown: string[], empty: boolean }}
 */
export function understand(text) {
  const plain = normalise(text), out = { background: null, enlarge: 'none', steps: [], fabric: null, width_cm: null, unknown: [], undo: false, finish: {}, mode: null, aboutBackground: false, empty: !plain.trim() };
  if (out.empty) return { ...out, background: 'remove', enlarge: '4k' };
  const cm = plain.match(/(\d+(?:[.,]\d+)?)\s*(?:cm|centim\w*|سم|سنتي\S*)/);
  if (cm) out.width_cm = parseFloat(cm[1].replace(',', '.'));
  // Finition : lue à part, puis retirée de la phrase (« contour noir » n'est pas un objet noir).
  const no = '(sans|pas de|enle?ve\\w*|enlver|retire\\w*|supprim\\w*|vire[rz]?|efface[rz]?|ote[rz]?|no|without|remove|بدون|بلا|حيد|نحي|شيل|احذف|ازل|امسح)\\s+(moi\\s+)?(les?|la|the|un|une|tous les|tout les)?\\s*', dark = 'noirs?|noire|black|dark|(?:ال|بال)?(?:اسود|سودا\\S*|كحل|كحلا)', pale = 'blancs?|blanche|white|(?:ال|بال)?(?:ابيض|بيضا\\S*|بيض)';
  const edge = '(cou?nto?ure?s?|outlines?|strokes?|bordures?|lisere|(?:ال)?كونتور|(?:ال)?حدود)(?![a-z\\u0600-\\u06ff])', put = '(ajoute[rz]?|mets?|mettre|fais|faire|avec|add|with|put|زيد|ضيف|اضف|دير|ضع|مع)\\s+(moi\\s+)?(un|une|le|a|an|the|des)?\\s*';
  const back = '(remets?|remettre|garde[rz]?|laisse[rz]?|keep|restore|رجع|خلي)\\s+(moi\\s+)?(les?|the)?\\s*', words = '(\\s+(d.?\\s*origine|original|(des?|du|sur|autour|of|from|around|on|تاع|ديال|على)(\\s+(des|du|de|les|la|le|the))?\\s+(lettres?|ecritures?|textes?|mots?|titres?|noms?|chiffres?|numeros?|letters?|text|title|words?|حروف|كتابه|نص|اسم)))?';
  const ink = c => `(${edge}\\s+(en\\s+)?(${c})|(${c})\\s+${edge})(?![\\u0600-\\u06ffa-z])`;
  let rest = plain; const take = (pattern, apply) => { const m = rest.match(new RegExp(pattern)); if (m) { apply(m); rest = rest.replace(m[0], ' '); } };
  // Mode de qualité, par son nom.
  const of = '(en\\s+|le\\s+|the\\s+|in\\s+)*(mode|وضع|الوضع|مود)\\s+(ال)?(dtf\\s+)?(4k\\s+)?';
  for (const [name, words] of [['premium', 'premium|sticker|بريميوم|ممتاز\\S*'], ['clean', 'propre|clean|نظيف'], ['faithful', 'fidel\\w*|original\\w*|faithful|وفي|اصلي\\S*'], ['pro', 'pro(?![a-z])|احترافي\\S*']]) take(`${of}(${words})(\\s+(4k|enhance|fidelity))*|(dtf|original|premium)\\s+(4k\\s+)?(${{ premium: 'enhance', clean: 'clean|propre', faithful: 'fidelity', pro: 'pro(?![a-z])' }[name]})`, () => { out.mode = name; });
  const hues = '(couleurs?|colou?rs?|teintes?|الالوان|الوان)';
  take(`(${hues}\\s+(d.?\\s*origine|originales?|naturelles?|normales?)|(garde[rz]?|laisse[rz]?|keep|sans toucher|(ne\\s+)?touche[rz]? pas)\\s+(a\\s+|aux?\\s+)?(les\\s+|the\\s+)?(original\\s+)?${hues}|original\\s+${hues})`, () => { out.finish.vivid = false; });
  take(`((optimise|renforce|ravive|booste?|ameliore|rends?|mets?|make|boost|improve)[rz]?\\s+)?(les\\s+|des\\s+|the\\s+|avec des\\s+)?${hues}\\s+(plus\\s+|bien\\s+|tres\\s+|more\\s+)?(vives?|vivantes?|eclatantes?|fortes?|flashy|vivid|vibrant|brighter|زاهيه|قويه|حيه)|(optimise|renforce|ravive|booste?|ameliore|boost|improve)[rz]?\\s+(les\\s+|the\\s+)?${hues}|(vivid|vibrant|bright)\\s+${hues}`, () => { out.finish.vivid = true; });
  // Signature et contours déjà présents dans l'image, à distinguer du contour ajouté.
  const sign = '(signat\\w*|autographe?|(ال)?توقيع|(ال)?امضاء?)';
  if (new RegExp(`(touche\\w*\\s+(pas|rien)|not touch|t touch|لا تلمس|ما تقيس\\S*)\\s+(a\\s+)?(la\\s+|the\\s+)?${sign}`).test(plain)) out.finish.signature = false;
  take(`${sign}\\s+(d.?\\s*origine|originale?|normale?|comme (elle est|avant)|(en\\s+)?(${dark}))|${no}${sign}\\s+(en\\s+)?(${pale})`, () => { out.finish.signature = false; });
  take(`(${put}|la\\s+|the\\s+)?(${sign}\\s+((je|veux|voudrais|que|qu.?elle|elle|la|met\\w*|soit|reste|restent?|doit|etre|tout|toute|entierement|completement|en|is|be|in|all|ب)\\s+)*(${pale})|(${pale})\\s+${sign})(?![\\u0600-\\u06ffa-z])`, () => { out.finish.signature = true; });
  take(`${no}(aucun\\s+)?(tous? les\\s+)?${edge}(\\s+(en\\s+)?(${pale})\\s*(et aussi|et meme|meme|aussi|et|and|و|ou|ni|\\+|,)\\s*(les?\\s+|the\\s+)?(${edge}\\s+)?(en\\s+)?(${dark})|\\s+(en\\s+)?(${dark})\\s*(et aussi|et meme|meme|aussi|et|and|و|ou|ni|\\+|,)\\s*(les?\\s+|the\\s+)?(${edge}\\s+)?(en\\s+)?(${pale}))(?![\\u0600-\\u06ffa-z])${words}`, () => { Object.assign(out.finish, { stripWhite: true, stripBlack: true, contour: '' }); });
  take(`${back}${ink(pale)}${words}`, () => { out.finish.stripWhite = false; });
  take(`${back}${ink(dark)}${words}`, () => { out.finish.stripBlack = false; });
  const after = '(\\s+\\S+){0,3}?\\s+(les\\s+|le\\s+|l.)?(enle?v\\w*|enlver|retir\\w*|supprim\\w*|remove)(\\s+(les?|moi))*'; // « le contour noir, enlève-le »
  take(`${no}${ink(pale)}${words}`, () => { out.finish.stripWhite = true; });
  take(`${no}${ink(dark)}${words}`, () => { out.finish.stripBlack = true; });
  if (/^\s*(meme |aussi |et )*(les? |the )?(cou?nto|noir|blanc)/.test(rest)) for (const [c, k] of [[pale, 'stripWhite'], [dark, 'stripBlack']]) take(`${ink(c)}${words}${after}`, () => { out.finish[k] = true; });
  take(`${no}${edge}${words}`, m => { out.finish.contour = ''; if (/tou[st] /.test(m[0]) || m[0].match(new RegExp(`${edge}${words}`))[2]) Object.assign(out.finish, { stripWhite: true, stripBlack: true }); });
  take(`(${put})?${edge}\\s+(en\\s+)?(${pale})\\s*(et|and|و|\\+)\\s*(${dark})`, () => { out.finish.contour = 'both'; });
  take(`(${put})?${edge}\\s+(en\\s+)?(${dark})(?![\\u0600-\\u06ffa-z])|(${put})?(${dark})\\s+${edge}`, () => { out.finish.contour = 'black'; });
  take(`(${put})?${edge}\\s+(en\\s+)?(${pale})(?![\\u0600-\\u06ffa-z])|(${put})?(${pale})\\s+${edge}`, () => { out.finish.contour = 'white'; });
  take(`${put}${edge}(?!\\s+(nets?|propres?|lisses?|precis|clean|smooth))`, () => { out.finish.contour = 'black'; });
  take(`${no}(relief|3d|effet 3d)`, () => { out.finish.relief = false; });
  take('((texte|lettres?|text|letters?|الحروف|الكتابه)\\s+)?(en\\s+|effet\\s+)?(relief|3d|bevel|emboss\\w*|بارز\\S*|ثلاثي الابعاد)', () => { out.finish.relief = true; });
  take(`${no}(finition|finish|effets?)(\\s+pro\\S*)?|(بدون|بلا)\\s+(تشطيب|فينيسيون)`, () => { out.finish = { contour: '', relief: false, line: false, signature: false, stripWhite: false, stripBlack: false, vivid: false }; });
  take('(finition|finish|style|effet|look)\\s+(pro\\S*|autocollant|sticker)|finition|(تشطيب|فينيسيون)\\s*(احترافي\\S*)?|بشكل احترافي', () => { out.finish = { contour: 'black', relief: true, line: true, ...out.finish }; });
  const raw = rest.replace(/(\d+(?:[.,]\d+)?)\s*(?:cm|centim\w*|سم|سنتي\S*)/g, ' ').replace(/\d+\s*(?:dpi|ppp)/g, ' ').split(/[\s'’"«»()]+|(?<=[,;.!?:،؛\n])|(?=[,;.!?:،؛\n])/).filter(Boolean).map(t => t.length < 5 || known(t) ? t : correct(t));

  // Pour répondre avec les mots de l'utilisateur, tels qu'il les a écrits.
  const written = new Map();
  for (const w of text.split(/[\s'’"«»(),;.!?:،؛]+/)) if (w) { const k = normalise(w); written.set(k, w); written.set(correct(k), w); }
  const spell = t => { const w = written.get(t) || t; return /^و/.test(w) && !NOUN.has(normalise(w)) ? w.slice(1) : w; };
  let action = null, negated = false, only = false, print = false, last = null, touching = false, everything = false, named = false, aside = false, justNamed = -9, once = false, ordered = false, ahead = null, onBackground = false;
  const add = (what, said, described) => {
    let act = action || (what === 'background' ? 'remove' : 'keep');
    if (act === 'cutout') act = what === 'background' ? 'remove' : 'only';
    if (touching || described) act = 'keep';
    if (only && act === 'keep' && what !== 'background') act = 'only';
    onBackground = what === 'background';
    if (onBackground) { out.background = act === 'remove' ? 'remove' : 'keep'; last = null; return; }
    last = { do: act, what, said: spell(said) }; out.steps.push(last);
    if (ahead) { last.colour = ahead[0]; last.said = `${spell(ahead[1])} ${last.said}`; ahead = null; }
  };
  for (let i = 0; i < raw.length; i++) {
    const t = raw[i], next = raw[i + 1] || '';
    if (exact(V.remove, t) || exact(V.keep, t) || exact(V.touch, t)) named = aside = onBackground = false;
    const isColour = i && justNamed === i - 1 && find(TINT, t); // « chapeau rose »
    const isA = t === 'a' && !V.article.has(next); // « à » (filtre à café) et non « a » (l'homme a un chapeau)
    if (/^[,;.!?:،؛]$/.test(t)) { last = null; named = aside = false; if (once) { action = null; once = false; } if (/[.!?;؛]/.test(t)) { action = null; negated = touching = only = false; } continue; }
    // Support d'impression : « pour t-shirt noir ». Sans « pour/sur », le t-shirt est un objet de l'image.
    if (exact(V.cloth, t) && (raw.slice(Math.max(0, i - 2), i).some(x => V.for.has(x)) || /^(ل|لل|ع)/.test(t) || (AR.test(t) && find(TINT, next)) || !find(NOUN, t) || (find(TINT, next) && !action))) {
      const tint = find(TINT, next) || find(TINT, raw[i + 2] || '') || find(TINT, raw[i - 1] || '');
      if (tint) out.fabric = tint === 'black' ? 'black' : 'light';
      if (find(TINT, next)) i++;
      print = true; continue;
    }
    if (V.not.has(t)) {
      negated = true;
      // « touche pas » : la négation suit le verbe.
      if (last === null && !touching && i && (V.remove.has(raw[i - 1]) || (raw[i - 1] && V.remove.has(raw[i - 1])))) { action = 'keep'; negated = false; }
      continue;
    }
    const arabicNot = AR.test(t) && /^(ما|لا)./.test(t) && (exact(V.remove, t.slice(2)) || exact(V.touch, t.slice(2)) || /^تحيد|^تنحي|^تحذف|^تمسح|^تشيل|^تزول/.test(t.slice(2)));
    const arabicForm = AR.test(t) && /^(ت|ن|ي)(حيد|نحي|حذف|مسح|شيل|زول|زيل)/.test(t);
    if (exact(V.remove, t) || arabicForm || arabicNot) {
      const sans = t === 'sans' || t === 'without' || t === 'بدون' || t === 'بلا';
      action = (negated || arabicNot) && !sans ? 'keep' : 'remove'; touching = false; once = sans; ordered = true; only = false; negated = false; last = null;
      if (sans && [1, 2].some(d => exact(V.touch, raw[i + d] || '') || exact(V.remove, raw[i + d] || ''))) { action = 'keep'; touching = true; while (i + 1 < raw.length && !exact(V.touch, raw[i + 1]) && !exact(V.remove, raw[i + 1])) i++; i++; }
      if (/^transparen|^شفاف/.test(t)) { out.background = 'remove'; action = null; }
      continue;
    }
    if (exact(V.cutout, t)) { action = negated ? 'keep' : 'cutout'; touching = only = negated = named = aside = false; last = null; continue; }
    if (exact(V.touch, t)) { touching = true; action = 'keep'; negated = false; last = null; continue; }
    if (exact(V.keep, t)) { action = 'keep'; touching = false; last = null; if (negated) { action = 'remove'; negated = false; } continue; }
    if (exact(V.except, t)) { action = 'keep'; only = everything; touching = false; last = null; named = aside = false; continue; }
    if (V.only.has(t)) { if (action !== 'remove') only = true; else if (everything) { action = 'keep'; only = true; } continue; }
    if (exact(V.all, t)) { // « tout le reste », mais pas « tout le fond »
      if (action !== 'keep' && !find(NOUN, next) && !(V.article.has(next) && find(NOUN, raw[i + 2] || ''))) { everything = true; named = true; }
      continue;
    }
    if (exact(V.most, t)) { out.enlarge = 'max'; continue; }
    if (exact(V.more, t)) { if (out.enlarge !== 'max') out.enlarge = '4k'; if (!action) only = false; continue; }
    if (exact(V.print, t)) { print = true; continue; }
    if (exact(V.undo, t)) { out.undo = true; continue; }
    if (['et', 'and', 'و'].includes(t)) { aside = named = false; continue; }
    const spot = find(PLACE, t) && !find(NOUN, next) && !(V.article.has(next) && find(NOUN, raw[i + 2] || ''));
    if (named && !spot && (V.beside.has(t) || isA) && !find(PLACE, next)) { aside = true; continue; }
    const tint = find(TINT, t);
    if (tint && (isColour || !NOUN.has(t))) {
      if (isColour && !last) continue; if (aside && find(NOUN, next)) continue; if (last && !aside) { last.colour = tint; last.said += ` ${spell(t)}`; } else if (find(NOUN, next) && !onBackground) ahead = [tint, t]; continue; }
    const place = find(PLACE, t);
    if (place) { if (last) last.place = place; continue; }
    const noun = find(NOUN, t);
    if (noun) {
      justNamed = i;
      if (aside) { aside = false; last = null; continue; }
      const told = [next, raw[i + 2] || ''].some((x, d) => V.stay.has(x) && (!d || find(TINT, next))) || V.scene.has(next) && !(next === 'a' && !V.article.has(raw[i + 2] || ''));
      add(noun, t, told || (negated && action === 'remove')); named = true;
      if (told) action = 'keep';
      continue;
    }
    if (V.scene.has(t) && t !== 'a' && action === 'remove') action = 'keep'; // « elle porte… »
    if (V.scene.has(t) || V.for.has(t) || V.beside.has(t) || V.stay.has(t)) continue;
    if (V.stop.has(t) || forms(t).some(f => V.stop.has(f)) || t.length < 2 || /^\d+$/.test(t)) continue;
    out.unknown.push(t);
  }
  // « supprime tout sauf le chien », « je veux que le chien »
  if (everything && (ordered || /dehors|\bout\b|برا/.test(plain))) { out.steps = out.steps.filter(s => s.do !== 'remove'); out.steps.forEach(s => { s.do = 'only'; }); out.background = 'remove'; }
  if (out.steps.some(s => s.do === 'only')) { out.steps.forEach(s => { if (s.do === 'keep') s.do = 'only'; }); out.background = out.background || 'remove'; }
  out.aboutBackground = !!out.background;
  // Ne citer que des choses à protéger n'a de sens que si le fond s'en va.
  if (!out.background) out.background = print || out.mode || out.finish.contour || out.finish.signature || out.finish.stripWhite || out.finish.stripBlack || out.finish.vivid || (out.steps.length && out.steps.every(s => s.do === 'keep')) || (everything && out.steps.some(s => s.do === 'only')) ? 'remove' : 'keep';
  out.steps = out.steps.filter((s, i) => !out.steps.some((o, j) => j > i && o.what === s.what && o.do === s.do && (o.colour || !s.colour) && (o.place || !s.place)));
  if (print && out.enlarge === 'none') out.enlarge = '4k';
  return out;
}
