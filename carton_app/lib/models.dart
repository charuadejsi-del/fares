import 'dart:convert';

/// Les modèles de boîtes rigides de l'atelier.
enum BoxModel { magnetic, lidBase, suitcase, drawer, shoulder }

const Map<BoxModel, String> modelAr = {
  BoxModel.magnetic: 'علبة مغناطيسية (كتاب)',
  BoxModel.lidBase: 'علبة بقاعدة وغطاء',
  BoxModel.suitcase: 'حقيبة كرتونية',
  BoxModel.drawer: 'علبة بدرج منزلق',
  BoxModel.shoulder: 'علبة برقبة داخلية',
};

const Map<BoxModel, String> modelShortAr = {
  BoxModel.magnetic: 'مغناطيسية',
  BoxModel.lidBase: 'قاعدة وغطاء',
  BoxModel.drawer: 'درج منزلق',
  BoxModel.shoulder: 'رقبة داخلية',
  BoxModel.suitcase: 'حقيبة',
};

const Map<BoxModel, String> modelFr = {
  BoxModel.magnetic: 'Coffret rigide aimanté (type livre)',
  BoxModel.lidBase: 'Boîte rigide fond + couvercle',
  BoxModel.suitcase: 'Valise en carton rigide',
  BoxModel.drawer: 'Boîte rigide à tiroir (fourreau coulissant)',
  BoxModel.shoulder: 'Boîte rigide à gorge (fond, gorge et couvercle)',
};

/// Difficulté de découpe de la mousse.
enum FoamCut { none, simple, medium, complex }

const Map<FoamCut, String> foamCutAr = {
  FoamCut.none: 'بدون إسفنج',
  FoamCut.simple: 'قص بسيط (خانات مستقيمة)',
  FoamCut.medium: 'قص متوسط (خانات كثيرة أو مدورة)',
  FoamCut.complex: 'قص معقد (على شكل المنتج)',
};

const Map<FoamCut, String> foamCutFr = {
  FoamCut.none: '',
  FoamCut.simple: 'Calage mousse, découpe simple',
  FoamCut.medium: 'Calage mousse, découpe moyenne',
  FoamCut.complex: 'Calage mousse, découpe à la forme du produit',
};

/// Marquage du logo.
enum Finish { none, goldFoil, silverFoil, whitePrint }

const Map<Finish, String> finishAr = {
  Finish.none: 'بدون طباعة',
  Finish.goldFoil: 'طباعة ذهبية (hot foil)',
  Finish.silverFoil: 'طباعة فضية (hot foil)',
  Finish.whitePrint: 'طباعة بيضاء (sérigraphie)',
};

const Map<Finish, String> finishFr = {
  Finish.none: '',
  Finish.goldFoil: 'Logo en marquage à chaud or',
  Finish.silverFoil: 'Logo en marquage à chaud argent',
  Finish.whitePrint: 'Logo en sérigraphie blanche',
};

/// Fixation des angles de la boîte.
enum CornerMethod { glue, tape, machine }

const Map<CornerMethod, String> cornerAr = {
  CornerMethod.glue: 'بالغراء',
  CornerMethod.tape: 'بالشريط اللاصق',
  CornerMethod.machine: 'بالآلة',
};

/// Moment de la dorure : sur le papier avant l'habillage, ou sur la boîte finie.
enum FoilWhen { before, after }

const Map<FoilWhen, String> foilWhenAr = {
  FoilWhen.before: 'على الورق قبل التغليف',
  FoilWhen.after: 'على العلبة بعد التغليف',
};

class MaterialOpt {
  final String key;
  final String ar;
  final String fr;
  final double thickness; // cm (carton gris uniquement)
  const MaterialOpt(this.key, this.ar, this.fr, [this.thickness = 0]);
}

const List<MaterialOpt> boards = [
  MaterialOpt('board_2', 'كرتون رمادي 2 مم', 'carton gris 2 mm', 0.2),
  MaterialOpt('board_2_5', 'كرتون رمادي 2.5 مم', 'carton gris 2,5 mm', 0.25),
  MaterialOpt('board_3', 'كرتون رمادي 3 مم', 'carton gris 3 mm', 0.3),
];

const List<MaterialOpt> covers = [
  MaterialOpt('cover_paper', 'ورق ملون مطفي', 'papier couleur mat'),
  MaterialOpt('cover_texture', 'ورق محبب', 'papier texturé'),
  MaterialOpt('cover_velvet', 'قماش مخملي', 'velours'),
  MaterialOpt('cover_leather', 'جلد صناعي', 'simili cuir'),
];

MaterialOpt boardOf(String key) =>
    boards.firstWhere((b) => b.key == key, orElse: () => boards.first);
MaterialOpt coverOf(String key) =>
    covers.firstWhere((c) => c.key == key, orElse: () => covers.first);

/// Un prix modifiable dans les réglages.
class PriceField {
  final String key;
  final String label;
  final String unit;
  final double def;
  final String section;
  const PriceField(this.key, this.label, this.unit, this.def, this.section);
}

/// Prix par défaut (indicatifs, en DA) — tous modifiables dans الإعدادات.
const List<PriceField> priceFields = [
  PriceField('board_2', 'كرتون رمادي 2 مم', 'دج/م²', 450, 'الكرتون'),
  PriceField('board_2_5', 'كرتون رمادي 2.5 مم', 'دج/م²', 550, 'الكرتون'),
  PriceField('board_3', 'كرتون رمادي 3 مم', 'دج/م²', 650, 'الكرتون'),
  PriceField('cover_paper', 'ورق ملون مطفي', 'دج/م²', 180, 'التغليف'),
  PriceField('cover_texture', 'ورق محبب', 'دج/م²', 400, 'التغليف'),
  PriceField('cover_velvet', 'قماش مخملي', 'دج/م²', 900, 'التغليف'),
  PriceField('cover_leather', 'جلد صناعي', 'دج/م²', 1200, 'التغليف'),
  PriceField('lining_paper', 'ورق البطانة الداخلية', 'دج/م²', 150, 'التغليف'),
  PriceField('glue_pct', 'الغراء والمواد الصغيرة', '% من المواد', 5, 'التغليف'),
  PriceField('foam_m2', 'إسفنج سُمك 2 سم', 'دج/م²', 1500, 'الإسفنج'),
  PriceField('cut_simple', 'قص بسيط', 'دج/قطعة', 50, 'الإسفنج'),
  PriceField('cut_medium', 'قص متوسط', 'دج/قطعة', 120, 'الإسفنج'),
  PriceField('cut_complex', 'قص معقد', 'دج/قطعة', 250, 'الإسفنج'),
  PriceField('foil_setup', 'قالب الطباعة الذهبية/الفضية', 'دج/طلبية', 3000, 'الطباعة'),
  PriceField('foil_piece', 'طباعة ذهبية/فضية', 'دج/قطعة', 30, 'الطباعة'),
  PriceField('print_setup', 'شاشة السيريغرافي', 'دج/طلبية', 2500, 'الطباعة'),
  PriceField('print_piece', 'طباعة سيريغرافي', 'دج/قطعة', 20, 'الطباعة'),
  PriceField('magnet_pair', 'زوج مغناطيس', 'دج/زوج', 25, 'الإكسسوارات'),
  PriceField('hinge', 'مفصلة', 'دج/قطعة', 150, 'الإكسسوارات'),
  PriceField('wheel', 'عجلة', 'دج/قطعة', 200, 'الإكسسوارات'),
  PriceField('clasp', 'قفل', 'دج/قطعة', 180, 'الإكسسوارات'),
  PriceField('handle', 'مقبض', 'دج/قطعة', 250, 'الإكسسوارات'),
  PriceField('ribbon', 'شريط السحب', 'دج/قطعة', 30, 'الإكسسوارات'),
  PriceField('labor_magnetic', 'يد عاملة: علبة مغناطيسية', 'دج/علبة', 250, 'اليد العاملة'),
  PriceField('labor_lidBase', 'يد عاملة: علبة بقاعدة وغطاء', 'دج/علبة', 200, 'اليد العاملة'),
  PriceField('labor_suitcase', 'يد عاملة: حقيبة', 'دج/علبة', 1500, 'اليد العاملة'),
  PriceField('labor_drawer', 'يد عاملة: علبة بدرج', 'دج/علبة', 300, 'اليد العاملة'),
  PriceField('labor_shoulder', 'يد عاملة: علبة برقبة', 'دج/علبة', 350, 'اليد العاملة'),
  PriceField('glue_gsm', 'استهلاك الغراء (لحساب الكمية)', 'غ/م²', 150, 'التغليف'),
  PriceField('waste_pct', 'نسبة الضياع في المواد', '%', 15, 'الربح'),
  PriceField('margin_pct', 'هامش الربح', '%', 30, 'الربح'),
  PriceField('sheet_board_w', 'ورقة الكرتون: الطول', 'سم', 100, 'القص بالليزر (مقاسات الأوراق)'),
  PriceField('sheet_board_h', 'ورقة الكرتون: العرض', 'سم', 50, 'القص بالليزر (مقاسات الأوراق)'),
  PriceField('sheet_cover_w', 'ورقة التغليف والبطانة: الطول', 'سم', 100, 'القص بالليزر (مقاسات الأوراق)'),
  PriceField('sheet_cover_h', 'ورقة التغليف والبطانة: العرض', 'سم', 70, 'القص بالليزر (مقاسات الأوراق)'),
  PriceField('sheet_foam_w', 'ورقة الإسفنج: الطول', 'سم', 100, 'القص بالليزر (مقاسات الأوراق)'),
  PriceField('sheet_foam_h', 'ورقة الإسفنج: العرض', 'سم', 50, 'القص بالليزر (مقاسات الأوراق)'),
  PriceField('roll_w', 'عرض لفّة القماش أو الورق', 'سم', 140, 'القص بالليزر (مقاسات الأوراق)'),
  PriceField('roll_cut', 'طول القطعة التي تقصها من اللفّة', 'سم', 100, 'القص بالليزر (مقاسات الأوراق)'),
  PriceField('laser_gap', 'المسافة بين القطع', 'سم', 0.3, 'القص بالليزر (مقاسات الأوراق)'),
  PriceField('sheet_margin', 'الهامش حول الورقة', 'سم', 0.5, 'القص بالليزر (مقاسات الأوراق)'),
];

class Prices {
  final Map<String, double> values;
  Prices(this.values);

  factory Prices.defaults() =>
      Prices({for (final f in priceFields) f.key: f.def});

  double operator [](String key) {
    final v = values[key];
    if (v != null) return v;
    for (final f in priceFields) {
      if (f.key == key) return f.def;
    }
    return 0;
  }

  String toJson() => jsonEncode(values);

  factory Prices.fromJson(String s) {
    final p = Prices.defaults();
    try {
      final m = jsonDecode(s) as Map<String, dynamic>;
      m.forEach((k, v) {
        if (v is num) p.values[k] = v.toDouble();
      });
    } catch (_) {}
    return p;
  }
}

class Workshop {
  String name;
  String phone;
  String address;
  Workshop({this.name = 'Atelier de cartonnage', this.phone = '', this.address = 'Béjaïa'});

  String toJson() => jsonEncode({'name': name, 'phone': phone, 'address': address});

  factory Workshop.fromJson(String s) {
    try {
      final m = jsonDecode(s) as Map<String, dynamic>;
      return Workshop(
        name: (m['name'] ?? '') as String,
        phone: (m['phone'] ?? '') as String,
        address: (m['address'] ?? '') as String,
      );
    } catch (_) {
      return Workshop();
    }
  }
}

/// Description complète d'une boîte à chiffrer. Mesures intérieures en cm.
class BoxSpec {
  BoxModel model;
  double l; // longueur (largeur pour la valise)
  double w; // largeur (profondeur pour la valise)
  double h; // hauteur
  double lidH; // hauteur du couvercle (fond + couvercle)
  String boardKey;
  String coverKey;
  int coverColor;
  bool lining;
  int liningColor;
  FoamCut foamCut;
  double foamThk; // cm
  int slotsX;
  int slotsY;
  Finish finish;
  FoilWhen foilWhen;
  CornerMethod cornerMethod;
  String logo;
  String logoImage; // PNG en base64 (réduit), vide = texte
  int magnets;
  int hinges;
  int wheels;
  int clasps;
  int handles;
  int ribbon;
  int qty;
  String client;
  String clientPhone;

  BoxSpec({
    required this.model,
    required this.l,
    required this.w,
    required this.h,
    required this.lidH,
    this.boardKey = 'board_2',
    this.coverKey = 'cover_paper',
    this.coverColor = 0xFF111111,
    this.lining = true,
    this.liningColor = 0xFF1C1C1C,
    this.foamCut = FoamCut.none,
    this.foamThk = 2,
    this.slotsX = 2,
    this.slotsY = 1,
    this.finish = Finish.goldFoil,
    this.foilWhen = FoilWhen.before,
    this.cornerMethod = CornerMethod.tape,
    this.logo = 'LOGO',
    this.logoImage = '',
    this.magnets = 0,
    this.hinges = 0,
    this.wheels = 0,
    this.clasps = 0,
    this.handles = 0,
    this.ribbon = 0,
    this.qty = 100,
    this.client = '',
    this.clientPhone = '',
  });

  factory BoxSpec.defaults(BoxModel m) {
    final s = BoxSpec(model: m, l: 12, w: 9, h: 8, lidH: 3);
    s.applyModelDefaults();
    return s;
  }

  /// Mesures et accessoires par défaut quand on change de modèle.
  void applyModelDefaults() {
    ribbon = 0;
    switch (model) {
      case BoxModel.magnetic:
        l = 12; w = 9; h = 8; lidH = 3;
        magnets = 1; hinges = 0; wheels = 0; clasps = 0; handles = 0;
        coverKey = 'cover_velvet'; coverColor = 0xFF111111;
        finish = Finish.goldFoil; foamCut = FoamCut.complex;
        qty = 100;
      case BoxModel.lidBase:
        l = 30; w = 25; h = 12; lidH = 5;
        magnets = 0; hinges = 0; wheels = 0; clasps = 2; handles = 0;
        coverKey = 'cover_paper'; coverColor = 0xFFE8541E;
        finish = Finish.whitePrint; foamCut = FoamCut.none;
        qty = 50;
      case BoxModel.suitcase:
        l = 40; w = 12; h = 45; lidH = 6;
        magnets = 0; hinges = 2; wheels = 4; clasps = 2; handles = 0;
        coverKey = 'cover_paper'; coverColor = 0xFFE8541E;
        finish = Finish.whitePrint; foamCut = FoamCut.none;
        qty = 10;
      case BoxModel.drawer:
        l = 16; w = 11; h = 5; lidH = 3; ribbon = 1;
        magnets = 0; hinges = 0; wheels = 0; clasps = 0; handles = 0;
        coverKey = 'cover_paper'; coverColor = 0xFF0F5132;
        finish = Finish.goldFoil; foamCut = FoamCut.none;
        qty = 100;
      case BoxModel.shoulder:
        l = 14; w = 14; h = 9; lidH = 4;
        magnets = 0; hinges = 0; wheels = 0; clasps = 0; handles = 0;
        coverKey = 'cover_paper'; coverColor = 0xFF1B3A6B;
        finish = Finish.silverFoil; foamCut = FoamCut.none;
        qty = 100;
    }
  }

  Map<String, dynamic> toMap() => {
        'model': model.name,
        'l': l, 'w': w, 'h': h, 'lidH': lidH,
        'boardKey': boardKey, 'coverKey': coverKey,
        'coverColor': coverColor, 'lining': lining, 'liningColor': liningColor,
        'foamCut': foamCut.name, 'foamThk': foamThk,
        'slotsX': slotsX, 'slotsY': slotsY,
        'finish': finish.name, 'logo': logo,
        'foilWhen': foilWhen.name, 'cornerMethod': cornerMethod.name, 'logoImage': logoImage,
        'magnets': magnets, 'hinges': hinges, 'wheels': wheels,
        'clasps': clasps, 'handles': handles, 'ribbon': ribbon,
        'qty': qty, 'client': client, 'clientPhone': clientPhone,
      };

  factory BoxSpec.fromMap(Map<String, dynamic> m) {
    double d(String k, double def) => (m[k] is num) ? (m[k] as num).toDouble() : def;
    int i(String k, int def) => (m[k] is num) ? (m[k] as num).toInt() : def;
    T e<T extends Enum>(List<T> vals, String k, T def) =>
        vals.firstWhere((v) => v.name == m[k], orElse: () => def);
    return BoxSpec(
      model: e(BoxModel.values, 'model', BoxModel.magnetic),
      l: d('l', 12), w: d('w', 9), h: d('h', 8), lidH: d('lidH', 3),
      boardKey: (m['boardKey'] ?? 'board_2') as String,
      coverKey: (m['coverKey'] ?? 'cover_paper') as String,
      coverColor: i('coverColor', 0xFF111111),
      lining: m['lining'] != false,
      liningColor: i('liningColor', 0xFF1C1C1C),
      foamCut: e(FoamCut.values, 'foamCut', FoamCut.none),
      foamThk: d('foamThk', 2),
      slotsX: i('slotsX', 2), slotsY: i('slotsY', 1),
      finish: e(Finish.values, 'finish', Finish.none),
      logo: (m['logo'] ?? '') as String,
      foilWhen: e(FoilWhen.values, 'foilWhen', FoilWhen.before),
      cornerMethod: e(CornerMethod.values, 'cornerMethod', CornerMethod.tape),
      logoImage: (m['logoImage'] ?? '') as String,
      magnets: i('magnets', 0), hinges: i('hinges', 0), wheels: i('wheels', 0),
      clasps: i('clasps', 0), handles: i('handles', 0), ribbon: i('ribbon', 0),
      qty: i('qty', 1),
      client: (m['client'] ?? '') as String,
      clientPhone: (m['clientPhone'] ?? '') as String,
    );
  }

  BoxSpec clone() => BoxSpec.fromMap(toMap());
}

/// Devis enregistré dans l'historique.
class QuoteRecord {
  final String number;
  final DateTime date;
  final String client;
  final String summary;
  final int qty;
  final double unitPrice;
  final double total;
  final Map<String, dynamic> spec;

  QuoteRecord({
    required this.number,
    required this.date,
    required this.client,
    required this.summary,
    required this.qty,
    required this.unitPrice,
    required this.total,
    required this.spec,
  });

  Map<String, dynamic> toMap() => {
        'number': number,
        'date': date.toIso8601String(),
        'client': client,
        'summary': summary,
        'qty': qty,
        'unitPrice': unitPrice,
        'total': total,
        'spec': spec,
      };

  factory QuoteRecord.fromMap(Map<String, dynamic> m) => QuoteRecord(
        number: (m['number'] ?? '') as String,
        date: DateTime.tryParse((m['date'] ?? '') as String) ?? DateTime.now(),
        client: (m['client'] ?? '') as String,
        summary: (m['summary'] ?? '') as String,
        qty: (m['qty'] as num?)?.toInt() ?? 0,
        unitPrice: (m['unitPrice'] as num?)?.toDouble() ?? 0,
        total: (m['total'] as num?)?.toDouble() ?? 0,
        spec: (m['spec'] as Map?)?.cast<String, dynamic>() ?? {},
      );
}

/// Format « 12 345 » pour les montants en DA. L'espace insécable garde l'ordre
/// des chiffres dans un texte arabe (sinon « 1 045 » s'affiche « 045 1 »).
String fmtDA(double v) {
  final n = v.round();
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('\u00A0');
    b.write(s[i]);
  }
  return '${n < 0 ? '-' : ''}$b';
}

String fmtNum(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
