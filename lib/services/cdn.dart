part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  🌐 Cdn (v3.6) — طبقة موحّدة لكل ما يقرؤه التطبيق من «موقعنا»
//
//  مكان واحد: Cloudflare R2 (cdn_base في remote_config) وإلا GitHub Pages (sports_feed).
//    config.json            إعدادات التطبيق (بدل قراءة Firestore عند كل فتح)
//    matches.json · logos/   المباريات وشعارات الفرق والبطولات
//    catalog/home.json       «الرئيسية» في ملف صغير — يظهر فوراً للمستخدم الجديد
//    catalog/*.json          القوائم الكاملة — تُنزَّل عند الحاجة فقط ومرة واحدة حتى تتغير
//    feeds/reels.json · ads.json · plans.json   الريلز والإعلانات والباقات
//
//  كل ملف كبير يُحفظ على الجهاز مع «نسخته» (index.json → ver):
//  إن لم تتغير النسخة لا يُنزَّل مرة ثانية ⇐ صفر استهلاك في الأيام التالية.
// ════════════════════════════════════════════════════════════════════
class Cdn {
  Cdn._();

  static String _trim(String s) => s.trim().replaceAll(RegExp(r'/+$'), '');

  /// القاعدة الأساسية (R2 إن ضُبط، وإلا GitHub Pages)
  static String get base {
    final c = _trim(RC.cdnBase);
    return c.isNotEmpty ? c : _trim(RC.sportsFeed);
  }

  /// القواعد بالترتيب: R2 ثم GitHub Pages احتياطاً (إن لم يُرفع الملف إلى R2 بعد)
  static List<String> get bases {
    final out = <String>[];
    for (final b in [RC.cdnBase, RC.sportsFeed]) {
      final t = _trim(b);
      if (t.isNotEmpty && !out.contains(t)) out.add(t);
    }
    return out;
  }

  /// مسار نسبي (catalog/img/x.webp) ⇐ رابط كامل على نفس القاعدة التي جاء منها الملف
  static String abs(String v, [String? from]) {
    if (v.isEmpty || v.startsWith('http')) return v;
    return '${from ?? base}/$v';
  }

  static final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 8), receiveTimeout: const Duration(seconds: 45),
    responseType: ResponseType.plain, validateStatus: (s) => s == 200,
  ));

  /// يجلب ملفاً نصياً من أول قاعدة تنجح ⇐ (المحتوى، القاعدة)
  static Future<(String, String)?> text(String path, {int bustMinutes = 10, Duration? timeout}) async {
    final bust = bustMinutes > 0 ? DateTime.now().millisecondsSinceEpoch ~/ (bustMinutes * 60000) : 0;
    for (final b in bases) {
      try {
        final r = await _dio.get('$b/$path', queryParameters: bust > 0 ? {'v': '$bust'} : null)
            .timeout(timeout ?? const Duration(seconds: 50));
        final body = '${r.data ?? ''}';
        if (body.isNotEmpty && !body.trimLeft().startsWith('<')) return (body, b);
      } catch (e) { debugPrint('[cdn] $b/$path: $e'); }
    }
    return null;
  }

  static Future<dynamic> json(String path, {int bustMinutes = 10}) async {
    final t = await text(path, bustMinutes: bustMinutes);
    if (t == null) return null;
    try { return await compute(_parseJsonAny, t.$1); } catch (_) { return null; }
  }

  // ── ملفات بنسخة (تُحفظ على الجهاز) ─────────────────────────────────
  static io.Directory? _dir;
  static Future<io.Directory> _cacheDir() async {
    final d = _dir ?? io.Directory('${(await getApplicationSupportDirectory()).path}/cdn');
    if (!d.existsSync()) d.createSync(recursive: true);
    return _dir = d;
  }
  static String _safe(String p) => p.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');

  /// المحتوى المحفوظ إن طابقت نسخته، وإلا يُنزَّل ويُحفظ ⇐ (المحتوى، القاعدة)
  static Future<(String, String)?> versioned(String path, String ver) async {
    // الويب: لا نظام ملفات ⇐ الرابط يحمل النسخة (?h=) فيحفظه عامل الخدمة ويعيده فوراً بلا شبكة حتى تتغير
    if (kIsWeb) return ver.isEmpty ? text(path) : text('$path?h=$ver', bustMinutes: 0);
    final p = await SPref.i;
    final k = 'cdn_ver_${_safe(path)}';
    final f = io.File('${(await _cacheDir()).path}/${_safe(path)}');
    if (ver.isNotEmpty && p.getString(k) == ver && f.existsSync()) {
      try { return (await f.readAsString(), p.getString('${k}_b') ?? base); } catch (_) {}
    }
    final t = await text(path, bustMinutes: 0);
    if (t == null) {
      // بلا إنترنت: آخر نسخة محفوظة أفضل من لا شيء
      if (f.existsSync()) { try { return (await f.readAsString(), p.getString('${k}_b') ?? base); } catch (_) {} }
      return null;
    }
    try {
      await f.writeAsString(t.$1, flush: true);
      await p.setString(k, ver.isNotEmpty ? ver : 'x${DateTime.now().millisecondsSinceEpoch}');
      await p.setString('${k}_b', t.$2);
    } catch (e) { debugPrint('[cdn] save $path: $e'); }
    return t;
  }

  // ── فهرس المحتوى (catalog/index.json) — صغير، يُفحص كل 30 دقيقة ─────
  static Map<String, String> _ver = {};
  static DateTime? _verAt;
  static Future<Map<String, String>> catalogVer() async {
    if (_verAt != null && DateTime.now().difference(_verAt!).inMinutes < 30 && _ver.isNotEmpty) return _ver;
    final j = await json('catalog/index.json', bustMinutes: 30);
    if (j is Map && j['ver'] is Map) {
      _ver = (j['ver'] as Map).map((k, v) => MapEntry('$k', '$v'));
      _verAt = DateTime.now();
    }
    return _ver;
  }

  // ══════════════════════════════════════════════════════════════════
  //  config.json — إعدادات التطبيق من موقعنا (تنشرها الإدارة فوراً عند كل حفظ)
  //  إن نجح: لا مستمعات Firestore دائمة لكل مستخدم ⇐ قراءات Firestore شبه صفرية.
  // ══════════════════════════════════════════════════════════════════
  static bool configOk = false;
  static DateTime? _cfgAt;
  static Map<String, dynamic> payment = {};
  static final ValueNotifier<int> cfgRev = ValueNotifier(0);

  static Future<bool> loadConfig({bool force = false}) async {
    if (_trim(RC.cdnBase).isEmpty) return false;          // config.json يوجد على R2 فقط
    if (!force && _cfgAt != null && DateTime.now().difference(_cfgAt!).inMinutes < 5) return configOk;
    _cfgAt = DateTime.now();
    try {
      final r = await _dio.get('${_trim(RC.cdnBase)}/config.json',
          queryParameters: {'v': '${DateTime.now().millisecondsSinceEpoch ~/ 60000}'})
          .timeout(const Duration(seconds: 6));
      final j = jsonDecode('${r.data}');
      if (j is! Map || j['v'] == null) return configOk;
      Map<String, dynamic> m(String k) => j[k] is Map ? Map<String, dynamic>.from(j[k] as Map) : <String, dynamic>{};
      RC._applyFromCdn(m('remote_config'), m('remote_control'), m('version'), m('settings'),
          j['notification'] is Map ? Map<String, dynamic>.from(j['notification'] as Map) : null);
      payment = m('payment_numbers');
      configOk = true;
      cfgRev.value++;
      try { await (await SPref.i).setString('cdn_config_v1', '${r.data}'); } catch (_) {}
      return true;
    } catch (e) {
      debugPrint('[cdn] config: $e');
      return configOk;
    }
  }

  /// آخر config.json محفوظ (فتح بلا إنترنت)
  static Future<void> loadConfigCache() async {
    try {
      final raw = (await SPref.i).getString('cdn_config_v1') ?? '';
      if (raw.isEmpty) return;
      final j = jsonDecode(raw);
      if (j is Map && j['payment_numbers'] is Map) payment = Map<String, dynamic>.from(j['payment_numbers'] as Map);
    } catch (_) {}
  }
}

// ════════════════════════════════════════════════════════════════════
//  📺 حلقات المسلسلات من فهرسنا (v3.9.9) — بلا سيرفر ولا خط
//  catalog/eps/index.json ⇐ {n: عدد الأجزاء, ver: {جزء: نسخة}}
//  catalog/eps/<id % n>.json ⇐ {series_id: {info, seasons, episodes}} بنفس شكل get_series_info
//  كل جزء يُحفظ على الجهاز بنسخته ⇐ لا يُنزَّل مرة ثانية حتى يتغيّر
// ════════════════════════════════════════════════════════════════════
class CatalogEps {
  CatalogEps._();
  static Map<String, dynamic>? _idx;
  static DateTime? _idxAt;
  static final Map<int, Map<String, dynamic>> _shards = {};
  static final Map<int, String> _shardVer = {};

  static Future<Map<String, dynamic>?> _index() async {
    if (_idx != null && _idxAt != null && DateTime.now().difference(_idxAt!).inMinutes < 10) return _idx;
    try {
      final j = await Cdn.json('catalog/eps/index.json');
      if (j is Map) { _idx = Map<String, dynamic>.from(j); _idxAt = DateTime.now(); }
    } catch (_) {}
    return _idx;
  }

  /// معلومات المسلسل وحلقاته من الفهرس، أو null إن لم تُنشر بعد
  static Future<Map<String, dynamic>?> of(String sid) async {
    final id = int.tryParse(sid);
    if (id == null) return null;
    final ix = await _index();
    if (ix == null) return null;
    final n = (ix['n'] as num?)?.toInt() ?? 64;
    if (n <= 0) return null;
    final k = id % n;
    final ver = '${(ix['ver'] as Map?)?['$k'] ?? ''}';
    if (ver.isEmpty) return null;
    var sh = _shards[k];
    if (sh == null || _shardVer[k] != ver) {
      final r = await Cdn.versioned('catalog/eps/$k.json', ver);
      if (r == null) return null;
      final j = await compute(_parseJsonAny, r.$1);
      if (j is! Map) return null;
      sh = Map<String, dynamic>.from(j);
      _shards[k] = sh;
      _shardVer[k] = ver;
    }
    final e = sh[sid];
    if (e is! Map || e['episodes'] == null) return null;
    return Map<String, dynamic>.from(e);
  }
}

// ════════════════════════════════════════════════════════════════════
//  📌 «الأحدث» من الإدارة (v3.9.9) — catalog/pins.json
//  الإدارة تختار أفلاماً/مسلسلات بأرقامها لتظهر أولاً في «أحدث الأفلام/المسلسلات»؛ وإلا تلقائي
// ════════════════════════════════════════════════════════════════════
class HomePins {
  HomePins._();
  static final rev = ValueNotifier<int>(0);
  static List<Map<String, dynamic>> movies = [], series = [];
  static bool autoMovies = true, autoSeries = true;
  static DateTime? _at;

  static Future<void> load({bool force = false}) async {
    if (kPlayer) return;   // ★ المشغّل: اختيارات فهرسنا لا تخص سيرفر المستخدم
    if (!force && _at != null && DateTime.now().difference(_at!).inMinutes < 10) return;
    _at = DateTime.now();
    try {
      final j = await Cdn.json('catalog/pins.json', bustMinutes: 5);
      if (j is! Map) return;
      List<Map<String, dynamic>> l(Object? v) => [for (final x in (v is List ? v : const [])) if (x is Map) Map<String, dynamic>.from(x)];
      movies = l(j['movies']);
      series = l(j['series']);
      autoMovies = j['auto_movies'] != false;
      autoSeries = j['auto_series'] != false;
      rev.value++;
    } catch (_) {}
  }

  /// يدمج المختار (بالترتيب) مع التلقائي بلا تكرار
  static List<dynamic> merge(List<Map<String, dynamic>> pins, List<dynamic> auto, String idKey,
      List<dynamic> all, {int take = 15, bool keepAuto = true}) {
    final byId = <String, dynamic>{for (final x in all) if (x is Map) '${x[idKey]}': x};
    final out = <dynamic>[];
    final seen = <String>{};
    for (final p in pins) {
      final id = '${p[idKey] ?? p['id'] ?? ''}';
      if (id.isEmpty || !seen.add(id)) continue;
      out.add(byId[id] ?? p);
    }
    if (keepAuto || out.isEmpty) {
      for (final x in auto) {
        if (out.length >= take + pins.length) break;
        final id = '${(x as Map)[idKey]}';
        if (seen.add(id)) out.add(x);
      }
    }
    return out;
  }
}
