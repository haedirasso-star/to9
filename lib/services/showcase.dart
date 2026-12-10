part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  ★ v3.5 — واجهة كاملة لكل من يسجّل الدخول (مشترك أو جديد)
//
//  المشترك: المحتوى من سيرفر اشتراكه هو (كما كان).
//  غير المشترك: كان يرى شاشة «فعّل اشتراكك» فقط ⇐ الآن يرى رئيسية كاملة:
//  أفلام ومسلسلات رائجة (بوسترات وإعلانات من TMDB) + الرياضة وبطاقات المباريات
//  + التوقعات + زر الاشتراك. الضغط على أي عنوان يفتح صفحته مع الإعلان
//  وزر «اشتراك». لا يُحمَّل شيء من سيرفرات Xtream (صفر ضغط عليها).
// ════════════════════════════════════════════════════════════════════
class Showcase {
  Showcase._();
  static List<Map<String, dynamic>> movies = [], series = [], top = [];
  static bool loading = false, loaded = false;
  static final ValueNotifier<int> rev = ValueNotifier(0);
  static DateTime? _at;

  static bool get has => movies.isNotEmpty || series.isNotEmpty;

  /// يُستخدم حين لا يملك المستخدم سيرفراً (غير مشترك) ⇐ محتوى العرض
  static bool get active => !Sub.hasServer && AppState.allMovies.isEmpty && AppState.allSeries.isEmpty;

  static Future<void> load({bool force = false}) async {
    if (loading) return;
    if (!force && loaded && _at != null && DateTime.now().difference(_at!).inHours < 6 && has) return;
    loading = true;
    try {
      Future<List> get(String path, {int page = 1}) async {
        try {
          final r = await DioClient.tmdb.get('https://api.themoviedb.org/3/$path',
              queryParameters: {'api_key': TMDB._defaultKey, 'language': 'ar', 'page': page, 'region': 'IQ'})
              .timeout(const Duration(seconds: 12));
          final d = r.data;
          return d is Map ? (d['results'] as List? ?? const []) : const [];
        } catch (e) { debugPrint('[showcase] $path: $e'); return const []; }
      }
      // ★ v3.9.2: كاش على الجهاز 12 ساعة — كان يُعاد جلب 5 قوائم من TMDB عند كل فتح للتطبيق
      List<List> rs = const [];
      const kc = 'showcase_raw_v1';
      if (!force) {
        try {
          final raw = (await SPref.i).getString(kc) ?? '';
          if (raw.isNotEmpty) {
            final j = jsonDecode(raw) as Map;
            final at = (j['at'] as num?)?.toInt() ?? 0;
            if (DateTime.now().millisecondsSinceEpoch - at < 12 * 3600 * 1000) {
              rs = [for (final l in (j['rs'] as List)) List.from(l as List)];
            }
          }
        } catch (_) {}
      }
      if (rs.length != 5) {
        rs = await Future.wait([
          get('trending/movie/week'), get('trending/movie/week', page: 2),
          get('trending/tv/week'), get('trending/tv/week', page: 2),
          get('movie/top_rated'),
        ]);
        if (rs.every((l) => l.isNotEmpty)) {
          try { await (await SPref.i).setString(kc, jsonEncode({'at': DateTime.now().millisecondsSinceEpoch, 'rs': rs})); } catch (_) {}
        }
      }
      movies = _map([...rs[0], ...rs[1]], false);
      series = _map([...rs[2], ...rs[3]], true);
      top = _map(rs[4], false);
      loaded = true;
      _at = DateTime.now();
    } finally {
      loading = false;
      rev.value++;
    }
  }

  static List<Map<String, dynamic>> _map(List raw, bool tv) {
    final out = <Map<String, dynamic>>[];
    final seen = <int>{};
    for (final e in raw) {
      if (e is! Map) continue;
      final id = (e['id'] as num?)?.toInt() ?? 0;
      final poster = '${e['poster_path'] ?? ''}';
      if (id == 0 || poster.isEmpty || poster == 'null' || !seen.add(id)) continue;
      if (e['adult'] == true) continue;
      final title = '${e['title'] ?? e['name'] ?? ''}'.trim();
      if (title.isEmpty) continue;
      final bd = '${e['backdrop_path'] ?? ''}';
      final date = '${e['release_date'] ?? e['first_air_date'] ?? ''}';
      final year = date.length >= 4 ? date.substring(0, 4) : '';
      final rating = ((e['vote_average'] as num?)?.toDouble() ?? 0);
      final p = 'https://image.tmdb.org/t/p/w342$poster';
      final b = bd.isEmpty || bd == 'null' ? p : 'https://image.tmdb.org/t/p/w1280$bd';
      out.add({
        'name': title,
        'stream_icon': p, 'cover': p,
        'rating': rating.toStringAsFixed(1),
        'added': '${DateTime.tryParse(date)?.millisecondsSinceEpoch ?? 0}',
        '_showcase': true,
        '_tmdb': <String, String>{
          'tmdb_id': '$id', 'title': title, 'backdrop': b, 'poster': p, 'poster_sm': p,
          'overview': '${e['overview'] ?? ''}', 'rating': rating > 0 ? rating.toStringAsFixed(1) : '', 'year': year,
        },
      });
    }
    return out;
  }

  static Map<String, String>? tmdbOf(dynamic item) {
    if (item is Map && item['_showcase'] == true && item['_tmdb'] is Map) {
      return Map<String, String>.from((item['_tmdb'] as Map).map((k, v) => MapEntry('$k', '$v')));
    }
    return null;
  }
}

// ════════════════════════════════════════════════════════════════════
//  ★ v3.5 — دولة المستخدم (عند أول تسجيل دخول) ⇐ طرق دفع حسب الدولة
//  المصدر: عنوان الشبكة (خدمة مجانية بلا مفتاح) ثم لغة/منطقة الجهاز احتياطاً.
//  تُحفظ على الجهاز وفي users/{uid}.country ليراها الأدمن.
// ════════════════════════════════════════════════════════════════════
class UserCountry {
  UserCountry._();
  static const _k = 'user_country_v1';
  static String code = '';            // ISO-2: IQ, SA, TR …
  static String name = '';
  static final ValueNotifier<String> rev = ValueNotifier('');

  static const names = <String, String>{
    'IQ': 'العراق', 'SA': 'السعودية', 'AE': 'الإمارات', 'KW': 'الكويت', 'QA': 'قطر', 'BH': 'البحرين',
    'OM': 'عُمان', 'JO': 'الأردن', 'SY': 'سوريا', 'LB': 'لبنان', 'EG': 'مصر', 'LY': 'ليبيا', 'TN': 'تونس',
    'DZ': 'الجزائر', 'MA': 'المغرب', 'YE': 'اليمن', 'SD': 'السودان', 'PS': 'فلسطين', 'TR': 'تركيا', 'IR': 'إيران',
    'DE': 'ألمانيا', 'SE': 'السويد', 'NL': 'هولندا', 'GB': 'بريطانيا', 'US': 'أمريكا', 'CA': 'كندا', 'AU': 'أستراليا',
    'FR': 'فرنسا', 'BE': 'بلجيكا', 'DK': 'الدنمارك', 'NO': 'النرويج', 'FI': 'فنلندا', 'AT': 'النمسا',
  };

  static bool get isIraq => code.isEmpty || code == 'IQ';

  static Future<void> load() async {
    try {
      final p = await SPref.i;
      code = p.getString(_k) ?? '';
      name = names[code] ?? code;
    } catch (_) {}
  }

  /// يُستدعى بعد تسجيل الدخول — يكشف الدولة مرة واحدة فقط ثم يحفظها
  static Future<void> detect({bool force = false}) async {
    await load();
    if (code.isNotEmpty && !force) { unawaited(_saveRemote()); return; }
    var c = await _byIp();
    if (c.isEmpty) c = _byLocale();
    if (c.isEmpty) return;
    code = c;
    name = names[c] ?? c;
    rev.value = c;
    try { await (await SPref.i).setString(_k, c); } catch (_) {}
    unawaited(_saveRemote());
  }

  static Future<String> _byIp() async {
    final dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 6), receiveTimeout: const Duration(seconds: 6),
        validateStatus: (_) => true));
    // عدة خدمات مجانية — أول من يجيب
    for (final (url, key) in const [
      ('https://api.country.is/', 'country'),
      ('https://ipwho.is/?fields=country_code', 'country_code'),
      ('https://ipapi.co/json/', 'country_code'),
    ]) {
      try {
        final r = await dio.get(url);
        var d = r.data;
        if (d is String && d.trim().startsWith('{')) d = jsonDecode(d);
        if (d is Map) {
          final c = '${d[key] ?? ''}'.trim().toUpperCase();
          if (RegExp(r'^[A-Z]{2}$').hasMatch(c)) return c;
        }
      } catch (_) {}
    }
    return '';
  }

  static String _byLocale() {
    try {
      final l = io.Platform.localeName;   // ar_IQ / en_US
      final m = RegExp(r'[_-]([A-Za-z]{2})').firstMatch(l);
      return m == null ? '' : m.group(1)!.toUpperCase();
    } catch (_) { return ''; }
  }

  static Future<void> _saveRemote() async {
    if (!FsLite.writes) return;   // ★ v3.8: توفير حصة Firestore
    final u = FirebaseAuth.instance.currentUser;
    if (u == null || code.isEmpty) return;
    try {
      final p = await SPref.i;
      if (p.getString('${_k}_sent_${u.uid}') == code) return;
      await FirebaseFirestore.instance.collection('users').doc(u.uid).set({
        'country': code, 'country_name': names[code] ?? code, 'country_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      await p.setString('${_k}_sent_${u.uid}', code);
    } catch (e) { debugPrint('[country] $e'); }
  }

  /// هل طريقة الدفع متاحة لدولة المستخدم؟  countries: '' أو '*' = للجميع · 'IQ' · 'IQ,SA' · '!IQ' (الكل عدا العراق)
  static bool allows(String countries) {
    final c = countries.trim().toUpperCase();
    if (c.isEmpty || c == '*') return true;
    final mine = code.isEmpty ? 'IQ' : code;
    final list = c.split(RegExp(r'[,\s]+')).where((x) => x.isNotEmpty).toList();
    final neg = list.where((x) => x.startsWith('!')).map((x) => x.substring(1)).toSet();
    final pos = list.where((x) => !x.startsWith('!')).toSet();
    if (neg.contains(mine)) return false;
    if (pos.isEmpty) return true;
    return pos.contains(mine);
  }
}
