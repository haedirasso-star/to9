part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  الريلز — مقاطع قصيرة من صنّاع محتوى TOTV (ترفيه وأخبار)
//  • المصدر ملف ثابت على الـ CDN ⇐ سريع ومجاني ولا يحتاج حساباً
//  • متطلبات آبل للمحتوى المنشور: إبلاغ + إخفاء فوري + شروط الاستخدام
// ════════════════════════════════════════════════════════════════════
class Reel {
  final String id, title, desc, video, poster, author;
  final int likes, views;
  final DateTime? created;
  const Reel({required this.id, required this.title, required this.desc, required this.video, required this.poster,
      this.author = '', this.likes = 0, this.views = 0, this.created});

  factory Reel.from(Map m) {
    String s(String k) => '${m[k] ?? ''}'.trim();
    int n(String k) => (m[k] as num?)?.toInt() ?? int.tryParse(s(k)) ?? 0;
    return Reel(id: s('id'), title: s('title'), desc: s('desc'), video: s('video'), poster: s('poster'),
        author: s('brand').isNotEmpty ? s('brand') : s('author'), likes: n('likes'), views: n('views'),
        created: DateTime.tryParse(s('created')));
  }
}

class Reels {
  Reels._();
  /// مصادر القائمة بالترتيب (الأول الـ CDN، والثاني احتياطي)
  static const feeds = [
    'https://cdn.totv.app/feeds/reels.json',
    'https://hlmaksidfqdarwunedqj.supabase.co/functions/v1/push/reels',
  ];
  static const _apikey = 'sb_publishable_-lEvqrjoQgkXJdN4lZExxw_1cycMoEj';
  /// الإبلاغ عن مقطع ⇐ يصل لفريق المراجعة في TOTV
  static const reportUrls = ['https://api.totv.online/app/report', 'https://totv-brain.haedirasso.workers.dev/app/report'];
  static const _cache = 'reels_cache_v1', _likesK = 'reels_liked_v1';

  static List<Reel> list = [];
  static bool loading = false;
  static DateTime? _at;
  static final ValueNotifier<int> rev = ValueNotifier(0);
  static final Set<String> _liked = {};

  static final Dio _dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 8), receiveTimeout: const Duration(seconds: 20),
      responseType: ResponseType.plain, validateStatus: (s) => s == 200));

  static Future<void> load({bool force = false}) async {
    if (loading) return;
    if (!force && _at != null && DateTime.now().difference(_at!).inMinutes < 5) return;
    loading = true;
    if (_liked.isEmpty) _liked.addAll(Store.p.getStringList(_likesK) ?? const []);
    if (list.isEmpty) {
      final c = Store.p.getString(_cache);
      if (c != null) _apply(c);
    }
    for (final u in feeds) {
      try {
        final r = await _dio.get<String>(u, options: Options(headers: u.contains('supabase') ? {'apikey': _apikey} : null));
        final raw = r.data ?? '';
        if (_apply(raw)) {
          _at = DateTime.now();
          await Store.p.setString(_cache, raw);
          break;
        }
      } catch (_) {}
    }
    loading = false;
    rev.value++;
  }

  static bool _apply(String raw) {
    try {
      final j = jsonDecode(raw);
      final items = j is Map ? j['items'] : j;
      if (items is! List) return false;
      final l = <Reel>[];
      for (final e in items) {
        if (e is! Map) continue;
        if (e['sponsored'] == true || ((e['cid'] as num?) ?? 0) > 0) continue;   // لا إعلانات في هذا التطبيق
        final r = Reel.from(e);
        if (r.id.isNotEmpty && r.video.startsWith('http') && !Settings.hiddenReels.contains(r.id)
            && !(r.author.isNotEmpty && Settings.hiddenReels.contains('a:${r.author}'))) l.add(r);
      }
      // الأحدث أولاً مع لمسة خلط يومية ⇐ تجربة متجددة
      l.sort((a, b) => (b.created ?? DateTime(2000)).compareTo(a.created ?? DateTime(2000)));
      final fresh = l.take(12).toList(), rest = l.skip(12).toList()..shuffle(math.Random(DateTime.now().day));
      list = [...fresh, ...rest];
      return l.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static bool liked(Reel r) => _liked.contains(r.id);
  static Future<void> toggleLike(Reel r) async {
    if (!_liked.remove(r.id)) _liked.add(r.id);
    rev.value++;
    await Store.p.setStringList(_likesK, _liked.toList());
  }

  /// إبلاغ: يُخفى المقطع فوراً عند هذا المستخدم ويُرسل البلاغ لفريق المراجعة
  static Future<void> report(Reel r, String reason) async {
    await Settings.hideReel(r.id);
    list.removeWhere((x) => x.id == r.id);
    rev.value++;
    for (final u in reportUrls) {
      try {
        final res = await _dio.post<String>(u, data: jsonEncode({'reel': r.id, 'reason': reason, 'title': r.title}),
            options: Options(contentType: 'application/json', validateStatus: (_) => true));
        if ((res.statusCode ?? 500) < 300) break;
      } catch (_) {}
    }
  }

  /// حظر صانع محتوى: لا يظهر له أي مقطع بعد الآن
  static Future<void> blockAuthor(Reel r) async {
    if (r.author.isEmpty) return hide(r);
    await Settings.hideReel('a:${r.author}');
    list.removeWhere((x) => x.author == r.author);
    rev.value++;
  }

  static Future<void> hide(Reel r) async {
    await Settings.hideReel(r.id);
    list.removeWhere((x) => x.id == r.id);
    rev.value++;
  }
}
