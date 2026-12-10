part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  💳 الباقات (v3.6) — مستويات × مدد، تُدار من تطبيق الإدارة بلا تحديث
//
//  المصدر: feeds/plans.json على موقعنا (تنشره الإدارة من «الباقات»)، وإلا الافتراضي أدناه.
//  كل مستوى (4K · HD · جوال …): اسم · شارة «أفضل قيمة» · مزايا ✓/✗ · بطولات · سعر لكل مدة.
//  البطولات تُعرض بشعاراتها وألوانها من خلاصة المباريات نفسها (logos/l<id>.png).
//
//  الطلب يحمل plan = معرّف المدة (monthly/yearly — نفس ما تفهمه الإدارة لحساب الأيام)
//  + tier = المستوى + days.
// ════════════════════════════════════════════════════════════════════
class PlanPeriod {
  final String id, label, unit, note;
  final int days, months;
  const PlanPeriod(this.id, this.label, this.unit, this.days, this.months, [this.note = '']);
}

class PlanTier {
  final String id, name, badge, sports, quality;
  final bool highlight;
  final List<(String, bool)> features;
  final List<int> leagues;
  final bool showLeagues;
  final Map<String, int> prices;
  /// ★ v3.6.1: الأسعار بالدولار لخارج العراق
  final Map<String, int> pricesUsd;
  final int devices;
  const PlanTier({required this.id, required this.name, this.badge = '', this.sports = '', this.quality = '',
      this.highlight = false, this.features = const [], this.leagues = const [], this.showLeagues = true,
      this.prices = const {}, this.pricesUsd = const {}, this.devices = 1});

  factory PlanTier.from(Map d) {
    int n(Object? v) => (v as num?)?.toInt() ?? int.tryParse('${v ?? ''}'.replaceAll(RegExp(r'[^\d]'), '')) ?? 0;
    final f = <(String, bool)>[];
    for (final e in (d['features'] is List ? d['features'] as List : const [])) {
      if (e is Map && '${e['t'] ?? ''}'.trim().isNotEmpty) f.add(('${e['t']}'.trim(), e['ok'] != false));
      if (e is String && e.trim().isNotEmpty) f.add((e.trim(), true));
    }
    final pr = <String, int>{};
    if (d['prices'] is Map) (d['prices'] as Map).forEach((k, v) { final x = n(v); if (x > 0) pr['$k'] = x; });
    final pu = <String, int>{};
    if (d['prices_usd'] is Map) (d['prices_usd'] as Map).forEach((k, v) { final x = n(v); if (x > 0) pu['$k'] = x; });
    return PlanTier(
      id: '${d['id'] ?? ''}'.trim(), name: '${d['name'] ?? ''}'.trim(), badge: '${d['badge'] ?? ''}'.trim(),
      sports: '${d['sports'] ?? ''}'.trim(), quality: '${d['quality'] ?? ''}'.trim(),
      highlight: d['highlight'] == true, features: f,
      leagues: [for (final x in (d['leagues'] is List ? d['leagues'] as List : const [])) if (n(x) > 0) n(x)],
      showLeagues: d['show_leagues'] != false, prices: pr, pricesUsd: pu, devices: n(d['devices']) == 0 ? 1 : n(d['devices']),
    );
  }
}

class PlanCatalog {
  PlanCatalog._();
  static const _defPeriods = [
    PlanPeriod('monthly', 'شهر', 'شهرياً', 30, 1),
    PlanPeriod('quarterly', '3 أشهر', 'كل 3 أشهر', 90, 3),
    PlanPeriod('semiannual', '6 أشهر', 'كل 6 أشهر', 180, 6),
    PlanPeriod('yearly', 'سنة', 'سنوياً', 365, 12),
  ];
  // ⚠️ أسعار افتراضية فقط — عدّلها من تطبيق الإدارة ← «الباقات» (تُنشر فوراً بلا تحديث)
  static const _defTiers = [
    PlanTier(id: 'max', name: 'TOTV+ 4K', badge: 'أفضل قيمة', highlight: true, quality: '4K', devices: 2,
        features: [('بدقة 4K لمحتوى مختار', true), ('جهازان', true), ('التلفاز، الويب، الجوال', true)],
        sports: 'EPL • UCL • F1 • التنس وأكثر',
        prices: {'monthly': 8000, 'quarterly': 21000, 'semiannual': 40000, 'yearly': 75000},
        pricesUsd: {'monthly': 8, 'quarterly': 21, 'semiannual': 40, 'yearly': 70}),
    PlanTier(id: 'hd', name: 'TOTV+ HD', quality: 'FHD', devices: 2,
        features: [('جودة Full HD 1080p', true), ('جهازان', true), ('التلفاز، الويب، الجوال', true)],
        sports: 'EPL • UCL • F1 • التنس وأكثر',
        prices: {'monthly': 5000, 'quarterly': 13000, 'semiannual': 25000, 'yearly': 45000},
        pricesUsd: {'monthly': 5, 'quarterly': 13, 'semiannual': 25, 'yearly': 45}),
    PlanTier(id: 'mobile', name: 'TOTV+ Mobile', quality: 'HD', devices: 1, showLeagues: false,
        features: [('جودة HD', true), ('جهاز واحد', true), ('بدون التلفاز أو الويب', false)],
        sports: 'EPL • UCL • F1 • التنس وأكثر',
        prices: {'monthly': 3000, 'quarterly': 8000, 'semiannual': 15000, 'yearly': 27000},
        pricesUsd: {'monthly': 3, 'quarterly': 8, 'semiannual': 15, 'yearly': 27}),
  ];

  static List<PlanPeriod> periods = List.of(_defPeriods);
  static List<PlanTier> tiers = List.of(_defTiers);
  static String defaultPeriod = 'yearly';
  static final ValueNotifier<int> rev = ValueNotifier(0);
  static DateTime? _at;
  static const _k = 'plans_json_v1';

  static Future<void> load() async {
    if (_at != null && DateTime.now().difference(_at!).inMinutes < 10) return;
    _at = DateTime.now();
    try {
      final raw = (await SPref.i).getString(_k) ?? '';
      if (raw.isNotEmpty) _apply(jsonDecode(raw));
    } catch (_) {}
    final t = await Cdn.text('feeds/plans.json', bustMinutes: 5);
    if (t == null) return;
    try {
      final j = jsonDecode(t.$1);
      if (_apply(j)) await (await SPref.i).setString(_k, t.$1);
    } catch (e) { debugPrint('[plans] $e'); }
  }

  static bool _apply(dynamic j) {
    if (j is! Map) return false;
    final ps = <PlanPeriod>[];
    for (final e in (j['periods'] is List ? j['periods'] as List : const [])) {
      if (e is! Map) continue;
      final id = '${e['id'] ?? ''}'.trim();
      final days = (e['days'] as num?)?.toInt() ?? 0;
      if (id.isEmpty || days <= 0) continue;
      ps.add(PlanPeriod(id, '${e['label'] ?? id}', '${e['unit'] ?? e['label'] ?? ''}', days,
          (e['months'] as num?)?.toInt() ?? (days / 30).round().clamp(1, 36), '${e['note'] ?? ''}'));
    }
    final ts = <PlanTier>[];
    for (final e in (j['tiers'] is List ? j['tiers'] as List : const [])) {
      if (e is! Map || e['enabled'] == false) continue;
      var t = PlanTier.from(e);
      // باقات منشورة قبل إضافة الدولار ⇐ أسعار الدولار الافتراضية لنفس المستوى
      if (t.pricesUsd.isEmpty) {
        final d = _defTiers.where((x) => x.id == t.id).toList();
        if (d.isNotEmpty) {
          t = PlanTier(id: t.id, name: t.name, badge: t.badge, sports: t.sports, quality: t.quality, highlight: t.highlight,
              features: t.features, leagues: t.leagues, showLeagues: t.showLeagues, prices: t.prices,
              pricesUsd: d.first.pricesUsd, devices: t.devices);
        }
      }
      if (t.id.isNotEmpty && t.name.isNotEmpty && t.prices.isNotEmpty) ts.add(t);
    }
    if (ps.isEmpty || ts.isEmpty) return false;
    periods = ps; tiers = ts;
    final dp = '${j['default_period'] ?? ''}';
    defaultPeriod = ps.any((p) => p.id == dp) ? dp : ps.last.id;
    rev.value++;
    return true;
  }

  /// ★ v3.6.1: خارج العراق ⇐ الدولار (إن ضُبطت أسعاره)
  static bool get usd => !UserCountry.isIraq && tiers.any((t) => t.pricesUsd.isNotEmpty);
  static Map<String, int> priceMap(PlanTier t) => usd && t.pricesUsd.isNotEmpty ? t.pricesUsd : t.prices;
  static String get cur => usd ? '\$' : 'IQD';
  static String get curAr => usd ? '\$' : 'د.ع';

  static PlanPeriod period(String id) => periods.firstWhere((p) => p.id == id, orElse: () => periods.first);

  /// «شهران مجاناً» أو «وفّر 13%» تلقائياً من مقارنة سعر المدة بالسعر الشهري × عدد الأشهر
  ///   (لباقة بعينها، أو أفضل توفير بين الباقات إن لم تُحدَّد)
  static String freeNote(PlanPeriod p, [PlanTier? only]) {
    if (p.note.isNotEmpty) return p.note;
    if (p.months <= 1) return '';
    double free = 0, save = 0;
    for (final t in only == null ? tiers : [only]) {
      final m = priceMap(t)['monthly'] ?? 0, y = priceMap(t)[p.id] ?? 0;
      if (m <= 0 || y <= 0) continue;
      free = math.max(free, p.months - y / m);
      save = math.max(save, 100 - y * 100 / (m * p.months));
    }
    final f = free.floor();
    if (f >= 1) return f == 1 ? 'شهر مجاناً' : f == 2 ? 'شهران مجاناً' : '$f أشهر مجاناً';
    if (save >= 5) return 'وفّر ${save.round()}%';
    return '';
  }

  static String fmt(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

  /// الباقة المختارة بصيغة الطلب القديمة (PayPlan) ⇐ بقية خطوات الدفع والإدارة كما هي
  static PayPlan toPay(PlanTier t, PlanPeriod p) {
    final price = priceMap(t)[p.id] ?? 0;
    return PayPlan(
      id: p.id, title: '${t.name} · ${p.label}', price: fmt(price), priceNum: price, currency: curAr,
      period: '/${p.unit}', devices: t.devices, badge: t.badge, accent: 0xFFFFD740, quality: t.quality,
      features: [for (final f in t.features) if (f.$2) f.$1], tier: t.id, days: p.days,
    );
  }

  /// بطولات البطاقة: المحددة في الباقة، وإلا أهم البطولات من خلاصة المباريات
  static List<FxLeague> leaguesOf(PlanTier t, {int max = 7}) {
    final all = SportsFeed.leagues;
    final l = t.leagues.isNotEmpty
        ? [for (final id in t.leagues) if (all[id] != null && all[id]!.logo.isNotEmpty) all[id]!]
        : (all.values.where((x) => x.logo.isNotEmpty).toList()..sort((a, b) => a.order.compareTo(b.order)));
    return l.take(max).toList();
  }
}
