part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  🎬 الريلز (v3.5) — فيديوهات قصيرة عمودية بأسلوب تيك توك
//
//  المصدر (v3.6): ملف ثابت feeds/reels.json على Cloudflare R2 (RC.reelsFeed) تنشره دالة push
//  بعد كل رفع/تعديل ⇐ ملايين المشاهدات بلا أي استدعاء للخادم. الفيديو mp4 مضغوط 540p.
//
//  الفيديو نفسه على موزّع محتوى (Bunny Stream مثلاً): التطبيق لا يعرف المزوّد،
//  يكفيه الرابط ⇐ تغيير المزوّد لاحقاً لا يحتاج تحديث التطبيق.
//  الريلز مفتوحة للجميع (مشترك وغير مشترك) ⇐ واجهة جذب وإعلانات.
// ════════════════════════════════════════════════════════════════════
class Reel {
  final String id, title, desc, video, poster, link, linkLabel;
  final bool sponsored;
  final int views, likes, clicks, order, length;
  final List<String> tags;
  final DateTime? created;
  // ★ v3.9: الحملات الممولة
  final int cid, shares;
  final String cta, brand, aud, placement;
  const Reel({required this.id, required this.title, required this.desc, required this.video, required this.poster,
      required this.link, required this.linkLabel, required this.sponsored,
      required this.views, required this.likes, required this.clicks, required this.order,
      this.length = 0, this.tags = const [], this.created,
      this.cid = 0, this.shares = 0, this.cta = '', this.brand = '', this.aud = 'all', this.placement = ''});

  factory Reel.from(String id, Map<String, dynamic> d) {
    int n(Object? v) => (v as num?)?.toInt() ?? int.tryParse('${v ?? ''}') ?? 0;
    String s(String k) => '${d[k] ?? ''}'.trim();
    return Reel(id: id, title: s('title'), desc: s('desc'), video: s('video'), poster: s('poster'),
        link: s('link'), linkLabel: s('link_label'), sponsored: d['sponsored'] == true,
        views: n(d['views']), likes: n(d['likes']), clicks: n(d['clicks']), order: n(d['order']),
        length: n(d['length']), cid: n(d['cid']), shares: n(d['shares']), cta: s('cta'), brand: s('brand'),
        aud: s('aud').isEmpty ? 'all' : s('aud'), placement: s('placement'),
        tags: s('tags').split(RegExp(r'[,،#\s]+')).map((t) => t.trim().toLowerCase()).where((t) => t.isNotEmpty).toList(),
        created: DateTime.tryParse(s('created')));
  }

  bool get isHls => video.toLowerCase().contains('.m3u8');
  bool get isAd => sponsored || cid > 0;
  /// الحملة موجّهة لجمهور معيّن (مشترك/غير مشترك) — الريلز العادية للجميع
  bool get forMe {
    if (cid <= 0) return true;
    final paid = SubCompat.isPremium;
    if (aud == 'free' && paid) return false;
    if (aud == 'premium' && !paid) return false;
    return true;
  }
  bool get hasLink => link.startsWith('http') || link.startsWith('totv://');
}

class Reels {
  Reels._();
  /// الترتيب المعروض (مرتّب لكل مستخدم بالخوارزمية) — يكبر تلقائياً عند الوصول لنهايته
  static List<Reel> list = [];
  static List<Reel> _pool = [];
  static bool enabled = false, loading = false;
  static String title = 'ريلز';
  static DateTime? _at;
  static final ValueNotifier<int> rev = ValueNotifier(0);
  static final Set<String> _liked = {};
  static bool _likesLoaded = false;
  static bool muted = false;
  static const _cacheKey = 'reels_feed_v2';

  /// ★ v3.5: القائمة من Bunny مباشرة عبر دالة push (‎GET /reels‎ عامة ومخزّنة دقيقة)
  ///   — لا Firestore ولا قواعد أمان — وآخر قائمة محفوظة على الجهاز تظهر فوراً عند الفتح.
  static Future<void> load({bool force = false}) async {
    if (loading) return;
    if (!force && _at != null && DateTime.now().difference(_at!).inMinutes < 3) return;
    loading = true;
    await _loadLikes();
    await _loadSig();
    if (list.isEmpty) await _fromCache();
    try {
      final dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 8), receiveTimeout: const Duration(seconds: 15),
          validateStatus: (_) => true, responseType: ResponseType.plain));
      final r = await dio.get(RC.reelsFeed,
          options: Options(headers: {'apikey': kSupaPublicKey}));
      final raw = '${r.data ?? ''}';
      final j = raw.trim().startsWith('{') ? jsonDecode(raw) : null;
      if (j is Map && j['items'] is List) {
        _apply(j['items'] as List);
        _at = DateTime.now();
        try { await (await SPref.i).setString(_cacheKey, raw); } catch (_) {}
      }
    } catch (e) {
      debugPrint('[reels] $e');
    } finally {
      loading = false;
      rev.value++;
    }
  }

  static void _apply(List items) {
    final l = <Reel>[];
    for (final e in items) {
      if (e is! Map) continue;
      final r = Reel.from('${e['id'] ?? ''}', Map<String, dynamic>.from(e));
      if (r.id.isNotEmpty && r.video.startsWith('http') && r.forMe && !(kPlayer && ReelModeration.isHidden(r))) l.add(r);
    }
    _pool = l;
    // لا نعيد الترتيب أثناء المشاهدة إن لم تتغيّر الريلز (كي لا يقفز المحتوى تحت يد المستخدم)
    final same = list.isNotEmpty && list.map((r) => r.id).toSet().containsAll(l.map((r) => r.id)) &&
        l.map((r) => r.id).toSet().containsAll(list.map((r) => r.id).toSet());
    if (!same) {
      list = mode == 'new'
          ? (l.where((r) => !r.sponsored).toList()
              ..sort((a, b) => (b.created ?? DateTime(2000)).compareTo(a.created ?? DateTime(2000))))
          : _rank(l, round: 0);
    } else {
      final byId = {for (final r in l) r.id: r};
      list = [for (final r in list) byId[r.id] ?? r];   // بيانات محدّثة بنفس الترتيب
    }
    enabled = l.isNotEmpty;
  }

  // ══════════════════════════════════════════════════════════════════
  //  ★ الخوارزمية — «لك» بأسلوب تيك توك/يوتيوب شورتس (على الجهاز، بلا خادم)
  //  إشارات كل ريل: نسبة المشاهدة · مرات التكرار · التخطي السريع · الإعجاب · ضغط الرابط
  //  ⇐ اهتمام بكل وسم (tags) يكبر ويصغر حسب سلوك المستخدم.
  //  الترتيب = جديد لم يُشاهَد + حداثة + شعبية + اهتماماته + لمسة استكشاف عشوائية
  //  والإعلانات الممولة تتوزع (كل 6 ريلز) والقائمة لا تنتهي: بعد آخر ريل تبدأ جولة بالأفضل.
  // ══════════════════════════════════════════════════════════════════
  static const _sigKey = 'reels_sig_v1';
  static Map<String, dynamic> _sig = {};      // id ⇐ {s: مشاهدات, r: أفضل نسبة, k: تخطيات, o: تكرارات, t: آخر مشاهدة}
  static Map<String, double> _aff = {};       // وسم ⇐ اهتمام
  static bool _sigLoaded = false;
  static int _round = 0;

  static Future<void> _loadSig() async {
    if (_sigLoaded) return;
    _sigLoaded = true;
    try {
      final raw = (await SPref.i).getString(_sigKey) ?? '';
      if (raw.isEmpty) return;
      final j = jsonDecode(raw);
      if (j is Map) {
        _sig = Map<String, dynamic>.from(j['s'] as Map? ?? {});
        _aff = (j['a'] as Map? ?? {}).map((k, v) => MapEntry('$k', (v as num).toDouble()));
      }
    } catch (_) {}
  }

  static Timer? _saveT;
  static void _saveSig() {
    _saveT?.cancel();
    _saveT = Timer(const Duration(seconds: 2), () async {
      if (_sig.length > 500) {
        final ks = _sig.keys.toList()..sort((a, b) => ((_sig[a]['t'] ?? 0) as num).compareTo((_sig[b]['t'] ?? 0) as num));
        for (final k in ks.take(_sig.length - 400)) { _sig.remove(k); }
      }
      try { await (await SPref.i).setString(_sigKey, jsonEncode({'s': _sig, 'a': _aff})); } catch (_) {}
    });
  }

  static void _feel(Reel r, double w) {
    for (final t in r.tags) { _aff[t] = ((_aff[t] ?? 0) * 0.97 + w).clamp(-6.0, 12.0); }
  }

  /// تُستدعى عند مغادرة ريل: كم شاهد منه، وكم مرة تكرر
  static void watched(Reel r, Duration watched, Duration total, int loops) {
    final ms = watched.inMilliseconds;
    if (ms < 300) return;
    final len = total.inMilliseconds > 0 ? total.inMilliseconds : (r.length * 1000);
    final ratio = len > 0 ? (ms / len).clamp(0.0, 4.0) : 0.5;
    final s = Map<String, dynamic>.from(_sig[r.id] as Map? ?? {});
    s['s'] = ((s['s'] ?? 0) as num).toInt() + 1;
    s['t'] = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    s['r'] = math.max(((s['r'] ?? 0) as num).toDouble(), ratio);
    s['o'] = ((s['o'] ?? 0) as num).toInt() + loops;
    final skip = ms < 2000 && ratio < 0.25;
    if (skip) s['k'] = ((s['k'] ?? 0) as num).toInt() + 1;
    _sig[r.id] = s;
    // تخطٍّ سريع = لا يحب هذا النوع · مشاهدة كاملة/تكرار = يحبه كثيراً
    _feel(r, skip ? -1.2 : (ratio >= 0.9 ? 1.0 + math.min(loops, 3) * 0.6 : (ratio - 0.4) * 1.5));
    _saveSig();
    // ★ v3.9: عدّادات دقيقة — مشاهدة = 3 ثوانٍ فأكثر (أو إكمال الفيديو إن كان أقصر) مثل ميتا ويوتيوب
    final counted = ms >= 3000 || (len > 0 && ms >= len * 0.95);
    if (counted) Trk.ev('v', r.id, cid: r.cid);
    if (len > 0 && (ms >= len * 0.95 || loops > 0)) Trk.ev('q', r.id, cid: r.cid);
    Trk.ev('w', r.id, cid: r.cid, ms: math.min(ms, 600000));
  }

  // ── عدّادات المشاهدة/الإعجاب/الضغط: عيّنة 20% من الأجهزة × 5 ⇐ أرقام دقيقة بخُمس الطلبات ──
  static final Map<String, Map<String, int>> _st = {};
  static bool? _sample;
  static Timer? _stT;
  static Future<bool> _isSample() async {
    if (_sample != null) return _sample!;
    try {
      final p = await SPref.i;
      var v = p.getInt('reels_sample_v1');
      if (v == null) { v = math.Random().nextInt(100); await p.setInt('reels_sample_v1', v); }
      return _sample = v < 20;
    } catch (_) { return _sample = false; }
  }
  // ignore: unused_element
  static void _bump(String id, String k) {
    final m = _st.putIfAbsent(id, () => {});
    m[k] = (m[k] ?? 0) + 1;
    _stT ??= Timer(const Duration(minutes: 4), _flushSampled);
  }
  /// ★ v3.9: العدّادات الدقيقة (Trk) بدل العيّنة
  static Future<void> flushStats() => Trk.flush();
  static Future<void> _flushSampled() async {
    _stT?.cancel(); _stT = null;
    if (_st.isEmpty) return;
    final batch = Map<String, Map<String, int>>.from(_st);
    _st.clear();
    if (!await _isSample()) return;
    try {
      await Dio(BaseOptions(connectTimeout: const Duration(seconds: 6), receiveTimeout: const Duration(seconds: 8)))
          .post('$kSupaUrl/functions/v1/push', data: {'action': 'reel_stats', 'f': 5, 'p': batch},
              options: Options(headers: {'apikey': kSupaPublicKey}));
    } catch (e) { debugPrint('[reels] stats: $e'); }
  }

  static double _score(Reel r, math.Random rnd, int round) {
    final s = _sig[r.id] as Map?;
    final seen = ((s?['s'] ?? 0) as num).toInt();
    final best = ((s?['r'] ?? 0) as num).toDouble();
    final skips = ((s?['k'] ?? 0) as num).toInt();
    final loops = ((s?['o'] ?? 0) as num).toInt();
    final age = r.created == null ? 30.0 : DateTime.now().difference(r.created!).inHours / 24.0;
    var sc = 0.0;
    sc += seen == 0 ? 4.0 : -math.min(seen, 4) * 0.9;            // الجديد عليه أولاً
    sc += 2.4 * math.exp(-age / 6);                                // الأحدث نشراً
    sc += 0.55 * (math.log(r.views + 10) / math.ln10);            // الأكثر مشاهدة عند الجميع
    sc += 0.05 * r.order;                                          // ترتيب الأدمن (دفعة خفيفة)
    if (r.tags.isNotEmpty) {
      final a = r.tags.map((t) => _aff[t] ?? 0).reduce((x, y) => x + y) / r.tags.length;
      sc += a.clamp(-3.0, 5.0) * 0.8;                              // اهتماماته
    }
    if (_liked.contains(r.id)) sc += round > 0 ? 1.5 : -0.5;      // المحبوب يعود في الجولات التالية
    if (round > 0 && (best >= 0.9 || loops > 0)) sc += 1.2;
    sc -= skips * 1.5;
    sc += rnd.nextDouble() * 1.4;                                  // استكشاف
    return sc;
  }

  static List<Reel> _rank(List<Reel> pool, {required int round, Set<String> avoid = const {}}) {
    final rnd = math.Random(DateTime.now().millisecondsSinceEpoch ~/ 1000 + round * 7919);
    final org = pool.where((r) => !r.sponsored && !avoid.contains(r.id)).toList();
    // ★ v3.9: الإعلانات الأقرب لاهتمامات المستخدم أولاً (مع تنويع عشوائي)
    double adScore(Reel r) {
      var a = 0.0;
      for (final t in r.tags) { a += _aff[t] ?? 0; }
      return (r.tags.isEmpty ? 0 : a / r.tags.length).clamp(-3.0, 5.0) + rnd.nextDouble() * 2.5;
    }
    final ads = pool.where((r) => r.sponsored).toList();
    final adSc = {for (final r in ads) r.id: adScore(r)};
    ads.sort((a, b) => adSc[b.id]!.compareTo(adSc[a.id]!));
    final sc = {for (final r in org) r.id: _score(r, rnd, round)};
    org.sort((a, b) => sc[b.id]!.compareTo(sc[a.id]!));
    // تنويع: لا وسمان متطابقان متتاليان إن أمكن
    for (int i = 1; i < org.length - 1; i++) {
      if (org[i].tags.isNotEmpty && org[i].tags.first == (org[i - 1].tags.isEmpty ? '' : org[i - 1].tags.first)) {
        final j = org.indexWhere((x) => x.tags.isEmpty || x.tags.first != org[i].tags.first, i + 1);
        if (j > i && j - i <= 3) { final x = org.removeAt(j); org.insert(i, x); }
      }
    }
    final out = <Reel>[];
    var ai = 0;
    for (int i = 0; i < org.length; i++) {
      out.add(org[i]);
      if (ads.isNotEmpty && (i + 1) % 6 == 3) { out.add(ads[ai % ads.length]); ai++; }   // إعلان بعد 3 ثم كل 6
    }
    if (out.isEmpty) out.addAll(ads);
    return out;
  }

  /// قائمة لا تنتهي: عند الاقتراب من آخر ريل نضيف جولة جديدة مرتّبة بالأفضل
  /// ★ v3.6: «لك» (الخوارزمية) أو «الأحدث» (حسب وقت النشر) — مثل تبويبَي تيك توك
  static String mode = 'for';
  static void setMode(String m) {
    if (m == mode) return;
    mode = m;
    if (m == 'new') {
      final org = _pool.where((r) => !r.sponsored).toList()
        ..sort((a, b) => (b.created ?? DateTime(2000)).compareTo(a.created ?? DateTime(2000)));
      list = org.isEmpty ? List.of(_pool) : org;
    } else {
      list = _rank(_pool, round: 0);
    }
    rev.value++;
  }

  /// ★ v3.6.1: عند كل دخول لتبويب الريلز ⇐ ترتيب جديد بإشارات المستخدم الأخيرة
  ///   (ما لم يُشاهد أولاً · الوسوم التي أكملها وأعجبته · بعيداً عما تخطّاه) — كان الترتيب يثبت حتى تتغير القائمة
  static DateTime? _rankedAt;
  static void reshuffle() {
    if (mode != 'for' || _pool.length < 2) return;
    if (_rankedAt != null && DateTime.now().difference(_rankedAt!).inSeconds < 60) return;
    _rankedAt = DateTime.now();
    _round++;
    final ranked = _rank(_pool, round: _round);
    // آخر ريل شوهد لا يكون الأول مرة أخرى
    if (ranked.length > 1 && list.isNotEmpty && ranked.first.id == list.first.id) {
      ranked.add(ranked.removeAt(0));
    }
    list = ranked;
    rev.value++;
  }

  static void extend() {
    if (_pool.length < 2) return;
    _round++;
    final recent = list.reversed.take(math.min(3, _pool.length - 1)).map((r) => r.id).toSet();
    list = [...list, ..._rank(_pool, round: _round, avoid: recent)];
    rev.value++;
  }

  static Future<void> _fromCache() async {
    try {
      final raw = (await SPref.i).getString(_cacheKey) ?? '';
      if (raw.isEmpty) return;
      final j = jsonDecode(raw);
      if (j is Map && j['items'] is List) { _apply(j['items'] as List); rev.value++; }
    } catch (_) {}
  }

  static Future<void> _loadLikes() async {
    if (_likesLoaded) return;
    _likesLoaded = true;
    try {
      final p = await SPref.i;
      _liked.addAll(p.getStringList('reels_liked_v1') ?? const []);
      muted = p.getBool('reels_muted_v1') ?? false;
    } catch (_) {}
  }

  static bool liked(Reel r) => _liked.contains(r.id);

  static Future<bool> toggleLike(Reel r) async {
    final on = !_liked.contains(r.id);
    on ? _liked.add(r.id) : _liked.remove(r.id);
    _feel(r, on ? 2.5 : -2.0);
    _saveSig();
    if (on) Trk.ev('l', r.id, cid: r.cid);
    try { await (await SPref.i).setStringList('reels_liked_v1', _liked.toList()); } catch (_) {}
    return on;
  }

  static void view(Reel r) => Trk.ev('i', r.id, cid: r.cid);
  static void click(Reel r) { _feel(r, 2.0); _saveSig(); Trk.ev('c', r.id, cid: r.cid); }
  static void shared(Reel r) => Trk.ev('s', r.id, cid: r.cid);

  static Future<void> setMuted(bool v) async {
    muted = v;
    try { await (await SPref.i).setBool('reels_muted_v1', v); } catch (_) {}
  }
}


// ════════════════════════════════════════════════════════════════════
//  ★ v3.9.1 — كاش فيديوهات الريلز على الجهاز (مثل تيك توك)
//  الريلز التالية تُنزَّل كاملة في الخلفية أثناء مشاهدة الحالي ⇐ تبدأ فوراً من الملف بلا انتظار،
//  والرجوع لريل سابق لا يعيد التنزيل. حد أقصى 300 ملف · تُحذف بعد 7 أيام.
// ════════════════════════════════════════════════════════════════════
class ReelCache {
  ReelCache._();
  static final fcm.CacheManager _m = fcm.CacheManager(fcm.Config('totv_reels_v1',
      stalePeriod: const Duration(days: 7), maxNrOfCacheObjects: 300));
  static final Map<String, Future<io.File?>> _inflight = {};

  /// الملف إن كان محفوظاً مسبقاً (فوري) أو null
  static Future<io.File?> cached(String url) async {
    try { return (await _m.getFileFromCache(url))?.file; } catch (_) { return null; }
  }

  /// تنزيل في الخلفية (مرة واحدة لكل رابط)
  static Future<io.File?> fetch(String url) {
    return _inflight.putIfAbsent(url, () async {
      try { return await _m.getSingleFile(url).timeout(const Duration(seconds: 90)); }
      catch (_) { return null; }
      finally { Future.delayed(const Duration(seconds: 1), () => _inflight.remove(url)); }
    });
  }

  static bool busy(String url) => _inflight.containsKey(url);
}
