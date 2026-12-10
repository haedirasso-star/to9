part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  📢 إعلانات المشغّل (v3.5) — إعلان فيديو قبل الفيلم/الحلقة/القناة
//
//  الأدمن يرفعه من تطبيق الإدارة («الريلز ← رفع ← النوع: إعلان في المشغّل») ويحدد:
//    الجمهور (غير المشتركين · المشتركين · الجميع) · مكان الظهور (أفلام ومسلسلات · بث مباشر · الكل)
//    التخطي بعد N ثانية · أقل مدة بين ظهوره مرتين (بالدقائق) · رابط وزر اختياريان
//  المصدر: RC.adsFeed (افتراضياً دالة push ‎/ads‎) — قابل للتغيير بلا تحديث.
// ════════════════════════════════════════════════════════════════════
class PlayerAd {
  final String id, title, video, poster, link, linkLabel, aud, place;
  final int skip, cap;
  // ★ v3.9: الحملة الممولة (للعدّادات الدقيقة) · نوع الزر · اسم المعلن
  final int cid;
  final String cta, brand;
  const PlayerAd({required this.id, required this.title, required this.video, required this.poster,
      required this.link, required this.linkLabel, required this.aud, required this.place,
      required this.skip, required this.cap, this.cid = 0, this.cta = '', this.brand = ''});

  factory PlayerAd.from(Map d) {
    int n(Object? v, int def) => (v as num?)?.toInt() ?? int.tryParse('${v ?? ''}') ?? def;
    String s(String k) => '${d[k] ?? ''}'.trim();
    return PlayerAd(id: s('id'), title: s('title'), video: s('video'), poster: s('poster'), link: s('link'),
        linkLabel: s('link_label'), aud: s('aud').isEmpty ? 'free' : s('aud'),
        place: s('place').isEmpty ? 'all' : s('place'), skip: n(d['skip'], 5), cap: n(d['cap'], 30),
        cid: n(d['cid'], 0), cta: s('cta'), brand: s('brand'));
  }

  bool get hasLink => link.startsWith('http') || link.startsWith('totv://');
}

class PlayerAds {
  PlayerAds._();
  static List<PlayerAd> _list = [];
  static DateTime? _at;
  static const _kShown = 'player_ads_shown_v1';
  static Map<String, dynamic> _shown = {};
  static bool _shownLoaded = false;
  static DateTime? _lastAny;

  /// ★ v3.6.1: تحميل مسبق عند فتح التطبيق ⇐ المشغّل لا ينتظر الشبكة
  static Future<void> warm() => _load();

  static Future<void> _load() async {
    if (_at != null && DateTime.now().difference(_at!).inMinutes < 10) return;
    _at = DateTime.now();
    try {
      final r = await Dio(BaseOptions(connectTimeout: const Duration(seconds: 4), receiveTimeout: const Duration(seconds: 6),
          responseType: ResponseType.plain, validateStatus: (s) => s == 200))
          .get(RC.adsFeed, options: Options(headers: {'apikey': kSupaPublicKey}));
      final j = jsonDecode('${r.data}');
      if (j is Map && j['items'] is List) {
        _list = [for (final e in j['items'] as List) if (e is Map) PlayerAd.from(e)]
            .where((a) => a.video.startsWith('http')).toList();
      }
    } catch (e) { debugPrint('[ads] $e'); }
    if (!_shownLoaded) {
      _shownLoaded = true;
      try {
        final raw = (await SPref.i).getString(_kShown) ?? '';
        if (raw.isNotEmpty) _shown = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      } catch (_) {}
    }
  }

  /// إعلان مناسب الآن أو null (يحترم الجمهور ومكان الظهور وحد التكرار)
  static Future<PlayerAd?> pick({required bool live}) async {
    await _load();
    if (_list.isEmpty) return null;
    // لا إعلانين خلال دقيقتين مهما كان (تنقّل سريع بين القنوات)
    if (_lastAny != null && DateTime.now().difference(_lastAny!).inSeconds < 120) return null;
    final paid = SubCompat.isPremium;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final ok = _list.where((a) {
      if (a.aud == 'free' && paid) return false;
      if (a.aud == 'premium' && !paid) return false;
      if (a.place == 'live' && !live) return false;
      if (a.place == 'vod' && live) return false;
      final last = ((_shown[a.id] ?? 0) as num).toInt();
      return now - last >= a.cap * 60;
    }).toList();
    if (ok.isEmpty) return null;
    // الأقل ظهوراً مؤخراً أولاً
    ok.sort((a, b) => ((_shown[a.id] ?? 0) as num).compareTo((_shown[b.id] ?? 0) as num));
    return ok.first;
  }

  static Future<void> markShown(PlayerAd a) async {
    _lastAny = DateTime.now();
    _shown[a.id] = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    try { await (await SPref.i).setString(_kShown, jsonEncode(_shown)); } catch (_) {}
  }
}

/// شاشة الإعلان داخل المشغّل: فيديو بملء الشاشة + «تخطَّ الإعلان» بعد N ثانية + زر الرابط
class PlayerAdOverlay extends StatefulWidget {
  final PlayerAd ad;
  final VoidCallback onDone;
  const PlayerAdOverlay({super.key, required this.ad, required this.onDone});
  @override State<PlayerAdOverlay> createState() => _PlayerAdOverlayState();
}

class _PlayerAdOverlayState extends State<PlayerAdOverlay> {
  VideoPlayerController? _c;
  Timer? _tick, _guard;
  int _left = 0;
  bool _done = false;
  // ★ v3.9: عدّادات دقيقة — ظهور · مشاهدة (5 ث) · إكمال · ضغطة · تخطٍّ · زمن المشاهدة
  bool _viewed = false, _completed = false;
  final Stopwatch _sw = Stopwatch();

  PlayerAd get a => widget.ad;

  @override
  void initState() {
    super.initState();
    _left = a.skip;
    PlayerAds.markShown(a);
    Trk.ev('i', a.id, cid: a.cid);
    final c = VideoPlayerController.networkUrl(Uri.parse(a.video),
        formatHint: a.video.toLowerCase().contains('.m3u8') ? VideoFormat.hls : null);
    _c = c;
    // إن لم يبدأ الإعلان خلال 6 ثوانٍ (إنترنت ضعيف) ⇐ نتخطاه ولا نؤخر المحتوى
    _guard = Timer(const Duration(seconds: 6), () { if (!(c.value.isInitialized)) _finish(); });
    c.initialize().then((_) {
      if (!mounted) return;
      _guard?.cancel();
      c.addListener(_onValue);
      c.play();
      _sw.start();
      setState(() {});
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (_left > 0) setState(() => _left--);
      });
    }).catchError((_) { _finish(); });
  }

  void _onValue() {
    final c = _c;
    if (c == null) return;
    final v = c.value;
    if (v.hasError) { _finish(); return; }
    if (!_viewed && (v.position >= const Duration(seconds: 5) ||
        (v.duration > Duration.zero && v.position >= v.duration * 0.95))) {
      _viewed = true;
      Trk.ev('v', a.id, cid: a.cid);
    }
    if (v.duration > Duration.zero && v.position >= v.duration - const Duration(milliseconds: 250)) {
      if (!_completed) { _completed = true; Trk.ev('q', a.id, cid: a.cid); }
      _finish();
    }
  }

  void _finish({bool skipped = false}) {
    if (_done) return;
    _done = true;
    _sw.stop();
    if (skipped && !_completed) Trk.ev('k', a.id, cid: a.cid);
    Trk.ev('w', a.id, cid: a.cid, ms: _sw.elapsedMilliseconds);
    _tick?.cancel();
    _guard?.cancel();
    _c?.pause();
    widget.onDone();
  }

  Future<void> _open() async {
    final l = a.link;
    Trk.ev('c', a.id, cid: a.cid);
    _c?.pause();
    if (l.startsWith('totv://subscribe')) { PayPlansSheet.show(context); return; }
    try { await launchUrl(Uri.parse(l), mode: LaunchMode.externalApplication); } catch (_) {}
  }

  @override
  void dispose() {
    _tick?.cancel();
    _guard?.cancel();
    _c?.removeListener(_onValue);
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final ready = c != null && c.value.isInitialized;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) { if (!did && _left <= 0) _finish(skipped: true); },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(fit: StackFit.expand, children: [
          if (!ready && a.poster.isNotEmpty)
            CachedNetworkImage(imageUrl: a.poster, fit: BoxFit.contain,
                errorWidget: (_, __, ___) => const SizedBox.shrink()),
          if (ready) Center(child: AspectRatio(aspectRatio: c!.value.aspectRatio, child: VideoPlayer(c))),
          if (!ready) const Center(child: CircularProgressIndicator(color: Colors.white54, strokeWidth: 2)),
          SafeArea(child: Directionality(textDirection: TextDirection.rtl, child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(4)),
                  child: Text('إعلان', style: T.cairo(s: 12, w: FontWeight.w900, c: Colors.black)),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(a.brand.isNotEmpty ? '${a.brand} · ${a.title}' : a.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: T.cairo(s: 14, w: FontWeight.w800, c: Colors.white))),
              ]),
              const Spacer(),
              Row(children: [
                if (a.hasLink) FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                  onPressed: _open,
                  icon: Icon(AdCta.iconFor(a.cta, a.link), size: 18),
                  label: Text(a.linkLabel.isNotEmpty ? a.linkLabel : 'اعرف المزيد',
                      style: T.cairo(s: 14, w: FontWeight.w900, c: Colors.black)),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: _left <= 0 ? () => _finish(skipped: true) : null,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(color: Colors.black.withOpacity(0.65), borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white38)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(_left > 0 ? 'يمكنك التخطي بعد $_left' : 'تخطَّ الإعلان',
                          style: T.cairo(s: 14, w: FontWeight.w800, c: Colors.white)),
                      if (_left <= 0) ...[const SizedBox(width: 6), const Icon(Icons.skip_next_rounded, color: Colors.white)],
                    ]),
                  ),
                ),
              ]),
            ]),
          ))),
        ]),
      ),
    );
  }
}
