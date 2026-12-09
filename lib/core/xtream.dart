part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  عميل Xtream Codes — يعمل مع أي سيرفر يدعم player_api.php
//  القوائم الكبيرة تُفك في خيط منفصل (compute) ⇐ الواجهة لا تتجمد أبداً
// ════════════════════════════════════════════════════════════════════

/// أدوات قراءة عناصر Xtream (حقولها تختلف قليلاً بين السيرفرات)
class XItem {
  static String s(Map m, String k) => m[k] == null ? '' : '${m[k]}'.trim();

  static String idOf(Map m, String type) => switch (type) {
        'series' => s(m, 'series_id'),
        'episode' => s(m, 'id'),
        _ => s(m, 'stream_id'),
      };

  static String name(Map m) {
    final n = s(m, 'name').isNotEmpty ? s(m, 'name') : s(m, 'title');
    return n.replaceAll(RegExp(r'^[A-Z]{2,3}\s*[|:\-]\s*'), '').trim();
  }

  static String poster(Map m) {
    for (final k in const ['stream_icon', 'cover', 'movie_image', 'cover_big']) {
      final v = s(m, k);
      if (v.startsWith('http')) return v;
    }
    return '';
  }

  static String backdrop(Map m) {
    final b = m['backdrop_path'];
    if (b is List && b.isNotEmpty && '${b.first}'.startsWith('http')) return '${b.first}';
    if (b is String && b.startsWith('http')) return b;
    return poster(m);
  }

  static double rating(Map m) {
    final r5 = double.tryParse(s(m, 'rating_5based'));
    if (r5 != null && r5 > 0) return r5 * 2;
    return double.tryParse(s(m, 'rating')) ?? 0;
  }

  static int added(Map m) => int.tryParse(s(m, 'added')) ?? int.tryParse(s(m, 'last_modified')) ?? 0;

  static String year(Map m) {
    for (final k in const ['year', 'releaseDate', 'release_date', 'releasedate']) {
      final v = s(m, k);
      if (v.length >= 4 && int.tryParse(v.substring(0, 4)) != null) return v.substring(0, 4);
    }
    final y = RegExp(r'\((19|20)\d{2}\)').firstMatch(name(m))?.group(0);
    return y == null ? '' : y.substring(1, 5);
  }
}

class XCat {
  final String id, name;
  const XCat(this.id, this.name);
}

/// نتيجة اختبار الحساب
class XAuth {
  final bool ok;
  final String message, status;
  final DateTime? expiry;
  final int maxCons;
  const XAuth({required this.ok, this.message = '', this.status = '', this.expiry, this.maxCons = 0});
}

List<dynamic> _decodeList(String raw) {
  try {
    final j = jsonDecode(raw);
    if (j is List) return j;
    if (j is Map) return j.values.toList();   // بعض السيرفرات ترجع خريطة بدل قائمة
  } catch (_) {}
  return const [];
}

class Xt {
  Xt._();
  static final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 12),
    receiveTimeout: const Duration(seconds: 60),
    responseType: ResponseType.plain,
    headers: {'User-Agent': 'TOTVPlayer/1.0 (iOS)'},
    validateStatus: (s) => s != null && s < 500,
  ));

  // ── الحالة المحمّلة للحساب الحالي ──
  static List<XCat> liveCats = [], vodCats = [], seriesCats = [];
  static List<Map<String, dynamic>> live = [], vod = [], series = [];
  static final ValueNotifier<int> rev = ValueNotifier(0);
  static final ValueNotifier<String> stage = ValueNotifier('');   // ما يُحمَّل الآن (للواجهة)
  static bool loaded = false, loading = false;
  static String error = '';
  static XAuth? auth;
  static int _gen = 0;

  static XAccount? get acc => Accounts.current.value;

  static void reset() {
    _gen++;
    liveCats = []; vodCats = []; seriesCats = [];
    live = []; vod = []; series = [];
    loaded = false; loading = false; error = ''; auth = null;
    _info.clear();
    rev.value++;
  }

  static String _api(XAccount a) => '${a.host}/player_api.php';

  static Future<String> _get(XAccount a, Map<String, String> q, {Duration? timeout}) async {
    final r = await _dio.get<String>(_api(a), queryParameters: {'username': a.user, 'password': a.pass, ...q},
        options: Options(receiveTimeout: timeout));
    if ((r.statusCode ?? 0) >= 400) throw Exception('HTTP ${r.statusCode}');
    return r.data ?? '';
  }

  /// اختبار بيانات الدخول (شاشة إضافة السيرفر)
  static Future<XAuth> login(XAccount a) async {
    try {
      final raw = await _get(a, const {}, timeout: const Duration(seconds: 20));
      final j = jsonDecode(raw);
      final u = j is Map ? j['user_info'] : null;
      if (u is! Map) return const XAuth(ok: false, message: 'السيرفر لا يدعم Xtream أو الرابط غير صحيح');
      final auth = '${u['auth']}' == '1';
      final st = '${u['status'] ?? ''}';
      final exp = int.tryParse('${u['exp_date'] ?? ''}');
      final expiry = exp == null || exp == 0 ? null : DateTime.fromMillisecondsSinceEpoch(exp * 1000);
      if (!auth) return XAuth(ok: false, message: '${u['message'] ?? ''}'.isNotEmpty ? '${u['message']}' : 'اسم المستخدم أو كلمة المرور غير صحيحة');
      if (st.isNotEmpty && st.toLowerCase() != 'active') {
        return XAuth(ok: false, status: st, expiry: expiry, message: st.toLowerCase() == 'expired' ? 'انتهت صلاحية هذا الحساب' : 'الحساب غير فعّال ($st)');
      }
      return XAuth(ok: true, status: st, expiry: expiry, maxCons: int.tryParse('${u['max_connections'] ?? ''}') ?? 0);
    } on DioException catch (e) {
      return XAuth(ok: false, message: e.type == DioExceptionType.connectionTimeout || e.type == DioExceptionType.receiveTimeout
          ? 'السيرفر لا يستجيب — تأكد من الرابط والمنفذ' : 'تعذّر الاتصال بالسيرفر — تأكد من الرابط');
    } catch (_) {
      return const XAuth(ok: false, message: 'رد غير متوقع من السيرفر — تأكد من الرابط');
    }
  }

  static List<XCat> _cats(List<dynamic> l) => [
        for (final c in l)
          if (c is Map) XCat('${c['category_id'] ?? ''}', '${c['category_name'] ?? ''}'.replaceAll(RegExp(r'^[A-Z]{2,3}\s*[|:\-]\s*'), '').trim()),
      ];

  static Future<List<Map<String, dynamic>>> _list(XAccount a, String action) async {
    final raw = await _get(a, {'action': action}, timeout: const Duration(seconds: 90));
    final l = await compute(_decodeList, raw);
    return [for (final e in l) if (e is Map) Map<String, dynamic>.from(e)];
  }

  /// تحميل كل المحتوى: التصنيفات أولاً ثم المباشر ثم الأفلام ثم المسلسلات — كل مرحلة تظهر فور وصولها
  static Future<void> loadAll({bool force = false}) async {
    final a = acc;
    if (a == null || loading || (loaded && !force)) return;
    final gen = ++_gen;
    loading = true; error = '';
    rev.value++;
    try {
      auth ??= await login(a);
      if (gen != _gen) return;
      stage.value = 'التصنيفات';
      final cats = await Future.wait([
        _get(a, {'action': 'get_live_categories'}).then((r) => _decodeList(r)).catchError((_) => <dynamic>[]),
        _get(a, {'action': 'get_vod_categories'}).then((r) => _decodeList(r)).catchError((_) => <dynamic>[]),
        _get(a, {'action': 'get_series_categories'}).then((r) => _decodeList(r)).catchError((_) => <dynamic>[]),
      ]);
      if (gen != _gen) return;
      liveCats = _cats(cats[0]); vodCats = _cats(cats[1]); seriesCats = _cats(cats[2]);
      rev.value++;

      stage.value = 'القنوات';
      live = await _list(a, 'get_live_streams').catchError((_) => <Map<String, dynamic>>[]);
      if (gen != _gen) return;
      rev.value++;

      stage.value = 'الأفلام';
      vod = await _list(a, 'get_vod_streams').catchError((_) => <Map<String, dynamic>>[]);
      if (gen != _gen) return;
      vod.sort((x, y) => XItem.added(y).compareTo(XItem.added(x)));
      rev.value++;

      stage.value = 'المسلسلات';
      series = await _list(a, 'get_series').catchError((_) => <Map<String, dynamic>>[]);
      if (gen != _gen) return;
      series.sort((x, y) => XItem.added(y).compareTo(XItem.added(x)));
      loaded = true;
      if (live.isEmpty && vod.isEmpty && series.isEmpty) error = 'لم يرجع السيرفر أي محتوى';
    } catch (e) {
      if (gen == _gen) error = 'تعذّر تحميل المحتوى — اسحب للتحديث';
    } finally {
      if (gen == _gen) { loading = false; stage.value = ''; rev.value++; }
    }
  }

  static String catName(String type, String id) {
    final l = type == 'live' ? liveCats : type == 'series' ? seriesCats : vodCats;
    for (final c in l) { if (c.id == id) return c.name; }
    return '';
  }

  static List<Map<String, dynamic>> listOf(String type) => type == 'live' ? live : type == 'series' ? series : vod;

  static List<Map<String, dynamic>> inCat(String type, String catId) =>
      [for (final e in listOf(type)) if ('${e['category_id'] ?? ''}' == catId) e];

  // ── التفاصيل (مخزّنة في الذاكرة) ──
  static final Map<String, Map<String, dynamic>> _info = {};

  static Future<Map<String, dynamic>> vodInfo(String id) async {
    final k = 'v$id';
    if (_info[k] != null) return _info[k]!;
    final a = acc;
    if (a == null) return {};
    try {
      final j = jsonDecode(await _get(a, {'action': 'get_vod_info', 'vod_id': id}));
      if (j is Map) return _info[k] = Map<String, dynamic>.from(j);
    } catch (_) {}
    return {};
  }

  static Future<Map<String, dynamic>> seriesInfo(String id) async {
    final k = 's$id';
    if (_info[k] != null) return _info[k]!;
    final a = acc;
    if (a == null) return {};
    try {
      final j = jsonDecode(await _get(a, {'action': 'get_series_info', 'series_id': id}));
      if (j is Map) return _info[k] = Map<String, dynamic>.from(j);
    } catch (_) {}
    return {};
  }

  /// البرنامج الحالي والتالي للقناة (إن كان السيرفر يوفّر الدليل)
  static Future<List<(String, DateTime?, DateTime?)>> shortEpg(String streamId) async {
    final a = acc;
    if (a == null) return const [];
    try {
      final j = jsonDecode(await _get(a, {'action': 'get_short_epg', 'stream_id': streamId, 'limit': '3'}));
      final l = j is Map ? j['epg_listings'] : null;
      if (l is! List) return const [];
      String dec(Object? v) {
        final s = '${v ?? ''}';
        try { return utf8.decode(base64.decode(s)); } catch (_) { return s; }
      }
      DateTime? ts(Object? v) {
        final n = int.tryParse('${v ?? ''}');
        return n == null ? null : DateTime.fromMillisecondsSinceEpoch(n * 1000);
      }
      return [for (final e in l) if (e is Map) (dec(e['title']), ts(e['start_timestamp']), ts(e['stop_timestamp']))];
    } catch (_) {
      return const [];
    }
  }

  // ── روابط التشغيل ──
  static String liveUrl(Map item, {String? ext}) {
    final a = acc!;
    final e = ext ?? (Settings.liveFormat == 'ts' ? 'ts' : 'm3u8');
    return '${a.host}/live/${Uri.encodeComponent(a.user)}/${Uri.encodeComponent(a.pass)}/${XItem.s(item, 'stream_id')}.$e';
  }

  /// روابط القناة بالترتيب المفضّل: HLS أولاً (مشغّل آبل) ثم TS (libmpv)
  static List<String> liveUrls(Map item) {
    final direct = XItem.s(item, 'direct_source');
    final out = <String>[];
    if (Settings.liveFormat == 'ts') {
      out.addAll([liveUrl(item, ext: 'ts'), liveUrl(item, ext: 'm3u8')]);
    } else {
      out.addAll([liveUrl(item, ext: 'm3u8'), liveUrl(item, ext: 'ts')]);
    }
    if (direct.startsWith('http')) out.add(direct);
    return out;
  }

  static String movieUrl(Map item) {
    final a = acc!;
    final ext = XItem.s(item, 'container_extension').isEmpty ? 'mp4' : XItem.s(item, 'container_extension');
    return '${a.host}/movie/${Uri.encodeComponent(a.user)}/${Uri.encodeComponent(a.pass)}/${XItem.s(item, 'stream_id')}.$ext';
  }

  static String episodeUrl(Map ep) {
    final a = acc!;
    final ext = XItem.s(ep, 'container_extension').isEmpty ? 'mp4' : XItem.s(ep, 'container_extension');
    return '${a.host}/series/${Uri.encodeComponent(a.user)}/${Uri.encodeComponent(a.pass)}/${XItem.s(ep, 'id')}.$ext';
  }

  /// بحث سريع في كل القوائم (بلا حساسية للتشكيل والهمزات)
  static String norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[ً-ْـ]'), '')
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
