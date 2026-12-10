part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  📢 v3.9 — الإعلانات الممولة + عدّادات دقيقة
//
//  Trk: كل جهاز يرسل أحداثه دفعة واحدة كل دقيقة (أو عند الخروج) إلى دالة trk في القاعدة
//       ⇐ أرقام حقيقية لكل ريل وكل إعلان (لا عيّنة × 5) بلا ضغط على الخادم.
//       منع الغش والتكرار المدفوع يتم في الخادم (3 مشاهدات مدفوعة/جهاز/يوم · ضغطة واحدة).
//  AdsApi: طلب إعلان · رفع الفيديو · الدفع · «إعلاناتي» · «وصولاتي».
// ════════════════════════════════════════════════════════════════════
class Trk {
  Trk._();
  static final List<Map<String, dynamic>> _q = [];
  static Timer? _t;
  static String _dev = '';
  static bool _sending = false;
  // وصول فريد: الريلز التي شوهدت اليوم على هذا الجهاز
  static String _day = '';
  static Set<String> _seen = {};
  static bool _seenLoaded = false;

  static Future<void> _init() async {
    if (_dev.isEmpty) {
      try {
        final p = await SPref.i;
        _dev = p.getString('trk_dev_v1') ?? '';
        if (_dev.isEmpty) {
          final r = math.Random.secure();
          _dev = 'd${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}${List.generate(8, (_) => r.nextInt(36).toRadixString(36)).join()}';
          await p.setString('trk_dev_v1', _dev);
        }
      } catch (_) { _dev = 'd${DateTime.now().microsecondsSinceEpoch}'; }
    }
    if (!_seenLoaded) {
      _seenLoaded = true;
      try {
        final p = await SPref.i;
        _day = p.getString('trk_day_v1') ?? '';
        _seen = (p.getStringList('trk_seen_v1') ?? const []).toSet();
      } catch (_) {}
    }
  }

  static String get _today {
    final b = DateTime.now().toUtc().add(const Duration(hours: 3));   // توقيت بغداد
    return '${b.year}-${b.month}-${b.day}';
  }

  /// t: i ظهور · v مشاهدة · q إكمال · w زمن (ms) · l إعجاب · s مشاركة · c ضغطة · k تخطٍّ
  static void ev(String t, String reel, {int cid = 0, int ms = 0}) {
    if (reel.isEmpty) return;
    final e = <String, dynamic>{'t': t, 'r': reel};
    if (cid > 0) e['c'] = cid;
    if (t == 'w') { if (ms < 300) return; e['w'] = ms; }
    if (t == 'v') {
      final d = _today;
      if (d != _day) { _day = d; _seen = {}; }
      if (_seen.add(reel)) { e['u'] = 1; unawaited(_saveSeen()); }
    }
    _q.add(e);
    if (_q.length >= 120) { unawaited(flush()); return; }
    _t ??= Timer(const Duration(seconds: 90), () => unawaited(flush()));
  }

  static Future<void> _saveSeen() async {
    try {
      final p = await SPref.i;
      await p.setString('trk_day_v1', _day);
      await p.setStringList('trk_seen_v1', _seen.take(2000).toList());
    } catch (_) {}
  }

  static Future<void> flush() async {
    _t?.cancel(); _t = null;
    if (_q.isEmpty || _sending) return;
    _sending = true;
    await _init();
    final batch = List<Map<String, dynamic>>.from(_q.take(200));
    _q.removeRange(0, batch.length);
    try {
      final r = await Supa.rpc('trk', {'p': {'d': _dev, 'e': batch}}, timeout: const Duration(seconds: 12));
      if (r == null) {
        // بلا شبكة ⇐ نعيدها للطابور (بحد أقصى) لتُرسل لاحقاً
        if (_q.length < 600) _q.insertAll(0, batch);
      }
    } catch (_) {}
    _sending = false;
    if (_q.isNotEmpty) _t ??= Timer(const Duration(seconds: 90), () => unawaited(flush()));
  }

  static Future<void> warm() => _init();
}

// ── أنواع الأزرار ومكان الظهور ─────────────────────────────────────────
class AdCta {
  final String id, label, hint;
  final IconData icon;
  final bool phone;
  const AdCta(this.id, this.label, this.icon, this.hint, {this.phone = false});
  static const all = <AdCta>[
    AdCta('order', 'اطلب الآن', Icons.shopping_bag_rounded, 'رابط الطلب أو المتجر'),
    AdCta('web', 'زيارة الموقع', Icons.language_rounded, 'رابط موقعك — مثال example.com'),
    AdCta('call', 'اتصل الآن', Icons.call_rounded, 'رقم الهاتف', phone: true),
    AdCta('subscribe', 'اشترك الآن', Icons.notifications_active_rounded, 'رابط قناتك أو صفحتك'),
    AdCta('download', 'حمّل التطبيق', Icons.download_rounded, 'رابط تحميل التطبيق'),
    AdCta('telegram', 'تيليغرام', FontAwesomeIcons.telegram, 'معرّف القناة @name أو الرابط'),
    AdCta('instagram', 'إنستغرام', FontAwesomeIcons.instagram, 'اسم الحساب @name أو الرابط'),
  ];
  static AdCta? of(String id) { for (final c in all) { if (c.id == id) return c; } return null; }
  static IconData iconFor(String id, String link) {
    final c = of(id);
    if (c != null) return c.icon;
    if (link.startsWith('totv://subscribe')) return Icons.workspace_premium_rounded;
    if (link.contains('wa.me')) return Icons.chat_rounded;
    return Icons.open_in_new_rounded;
  }
}

const kAdPlaces = <(String, String, String, IconData)>[
  ('reels', 'ريلز ممول', 'بين فيديوهات الريلز مع زر كبير أسفل الفيديو — الأوسع انتشاراً', Icons.slow_motion_video_rounded),
  ('player', 'إعلان المشغّل', 'قبل الأفلام والمسلسلات والقنوات — ملء الشاشة وبالصوت', Icons.smart_display_rounded),
  ('both', 'إعلان عام', 'في الريلز وفي المشغّل معاً — أكبر وصول', Icons.campaign_rounded),
];
const kAdInterests = <(String, String)>[
  ('sport', 'رياضة وكرة قدم'), ('movies', 'أفلام'), ('series', 'مسلسلات'), ('kids', 'أطفال وعائلة'),
  ('tech', 'هواتف وتقنية'), ('food', 'مطاعم وأكل'), ('fashion', 'أزياء وجمال'), ('cars', 'سيارات'),
  ('games', 'ألعاب'), ('shop', 'تسوق وعروض'),
];

String adStatusLabel(String st, String pay) {
  switch (st) {
    case 'pending': return 'قيد المراجعة';
    case 'approved': return pay == 'paid' || pay == 'free' ? 'يبدأ قريباً' : (pay == 'submitted' ? 'نتحقق من الدفع' : 'بانتظار الدفع');
    case 'active': return 'يعمل الآن';
    case 'paused': return 'متوقف مؤقتاً';
    case 'done': return 'اكتمل';
    case 'rejected': return 'مرفوض';
    case 'cancelled': return 'ملغى';
    case 'uploading': return 'جارٍ الرفع';
  }
  return st;
}
Color adStatusColor(String st, String pay) {
  switch (st) {
    case 'active': return const Color(0xFF22C55E);
    case 'pending': return const Color(0xFFF59E0B);
    case 'approved': return pay == 'paid' || pay == 'free' ? const Color(0xFF38BDF8) : const Color(0xFFF59E0B);
    case 'done': return const Color(0xFFA78BFA);
    case 'rejected': case 'cancelled': return const Color(0xFFEF4444);
  }
  return Colors.white54;
}

String fmtN(num v) {
  final n = v.round();
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(n >= 10000000 ? 0 : 1)}M';
  if (n >= 10000) return '${(n / 1000).toStringAsFixed(0)}K';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
  return '$n';
}
String fmtIqd(num v) {
  final s = v.round().toString();
  final b = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '$b د.ع';
}

class AdRates {
  final Map<String, dynamic> m;
  const AdRates(this.m);
  int _i(String k, int d) => (m[k] as num?)?.toInt() ?? int.tryParse('${m[k] ?? ''}') ?? d;
  bool get enabled => m['enabled'] != false;
  int cpm(String place) => _i('cpm_${place == 'player' ? 'player' : place == 'both' ? 'both' : 'reels'}', place == 'player' ? 2500 : 1000);
  int cpc(String place) => _i('cpc_${place == 'player' ? 'player' : place == 'both' ? 'both' : 'reels'}', 150);
  int get minBudget => _i('min_budget', 10000);
  int get maxBudget => _i('max_budget', 5000000);
  int get bonusFirst => _i('bonus_first', 30);
  int get usd => _i('usd', 1450);
  int get maxLen => _i('max_len', 60);
  int get maxDays => _i('max_days', 60);
  List<Map<String, dynamic>> get packages => [
    for (final p in (m['packages'] as List? ?? const [])) if (p is Map) Map<String, dynamic>.from(p),
  ];
  int estimate(String place, String objective, int budget, int bonusPct) {
    final price = objective == 'clicks' ? cpc(place) : cpm(place);
    if (price <= 0) return 0;
    final base = objective == 'clicks' ? budget / price : budget * 1000 / price;
    return (base * (1 + bonusPct / 100)).floor();
  }
}

class AdsApi {
  AdsApi._();
  static AdRates? rates;
  static Map<String, dynamic> audience = {};
  static bool first = false;

  static Future<AdRates> loadRates() async {
    final r = await Engage.call('ad_rates');
    rates = AdRates(Map<String, dynamic>.from(r['rates'] as Map? ?? {}));
    audience = Map<String, dynamic>.from(r['audience'] as Map? ?? {});
    first = r['first'] == true;
    return rates!;
  }

  static Future<List<Map<String, dynamic>>> mine() async {
    final r = await Engage.call('ad_mine');
    return [for (final e in (r['items'] as List? ?? const [])) if (e is Map) Map<String, dynamic>.from(e)];
  }

  static Future<List<Map<String, dynamic>>> receipts() async {
    final r = await Engage.call('my_receipts');
    return [for (final e in (r['items'] as List? ?? const [])) if (e is Map) Map<String, dynamic>.from(e)];
  }
}
