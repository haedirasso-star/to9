part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  🔴 محرّك البث المباشر (v3.9.8) — منفصل تماماً عن مشغّل الأفلام والمسلسلات
//  ──────────────────────────────────────────────────────────────────
//  • أندرويد: محرّكنا الأصلي LiveEngine.kt (Media3 مضبوط مثل يوتيوب):
//      مخزن 15–50 ث · تأخير ≈ 10 ث عن الحافة · تكيّف هادئ للجودة ·
//      يتذكّر سرعة نت المشاهد · إعادة محاولة صامتة داخل المحرّك
//  • آيفون/الويب: AVPlayer/المتصفح عبر video_player (تكيّفهما ممتاز أصلاً)
//  • واجهة واحدة LiveCtl يستخدمها مشغّل القناة وبطاقة المعاينة،
//    وتنتقل المعاينة نفسها إلى ملء الشاشة بلا اتصال جديد (مثل يوتيوب)
// ════════════════════════════════════════════════════════════════════

abstract class LiveCtl extends ChangeNotifier {
  static bool get native => !kIsWeb && Plat.isAndroid;
  static LiveCtl create({bool preview = false}) => native ? _NativeLive(preview) : _VpLive(preview);

  bool get ready;        // ظهرت أول صورة
  bool get buffering;
  bool get playing;
  bool get failed;       // فشل نهائي ⇐ يحتاج رابطاً جديداً أو مصدراً آخر
  bool get authFailed;   // انتهت صلاحية الرابط الموقّع
  double get aspect;
  int get quality;       // ارتفاع الجودة الحالية (0 = غير معروف)
  Duration get position;
  bool get canGoLive;    // يرجع للحافة بلا إعادة اتصال

  /// يبدأ التشغيل ويكتمل عند أول صورة (أو يرمي خطأ عند الفشل/المهلة)
  Future<void> start(String url, {bool hls = true, Duration timeout = const Duration(seconds: 15)});
  Future<void> play();
  Future<void> pause();
  Future<void> setVolume(double v);
  Future<void> goLive();
  Future<void> setPreview(bool on);
  Future<void> setMaxHeight(int h);
  Widget view({BoxFit fit = BoxFit.cover});
  /// إحصاءات للتشخيص (سرعة النت المقدّرة، المخزن، التأخير، الجودة) — null إن لم تتوفر
  Future<Map?> stats() async => null;
  /// آخر إحصاءات (تُحدَّث كل ثانيتين في الخلفية) — لرسائل الحالة
  Map? get lastStats => null;
}

/// يضبط فيديو بنسبة عرض/ارتفاع معيّنة داخل الصندوق (cover/contain) دون تشويه
class _LiveFit extends StatelessWidget {
  final double ar;
  final BoxFit fit;
  final Widget child;
  const _LiveFit(this.ar, this.fit, this.child);
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, bc) {
    final a = ar > 0 ? ar : 16 / 9;
    if (!bc.hasBoundedWidth || !bc.hasBoundedHeight) return AspectRatio(aspectRatio: a, child: child);
    final bw = bc.maxWidth, bh = bc.maxHeight;
    final wider = bh <= 0 || bw / bh > a;
    double w, h;
    if (fit == BoxFit.contain) {
      if (wider) { h = bh; w = bh * a; } else { w = bw; h = bw / a; }
    } else {
      if (wider) { w = bw; h = bw / a; } else { h = bh; w = bh * a; }
    }
    return ClipRect(child: OverflowBox(minWidth: w, maxWidth: w, minHeight: h, maxHeight: h,
        child: SizedBox(width: w, height: h, child: child)));
  });
}

// ── أندرويد: المحرّك الأصلي ─────────────────────────────────────────
class _NativeLive extends LiveCtl {
  static const _ch = MethodChannel('totv/live');
  _NativeLive(this._preview);
  bool _preview;
  int? _id;
  StreamSubscription? _sub;
  bool _ready = false, _buf = true, _play = false, _failed = false, _auth = false, _disposed = false;
  double _ar = 16 / 9;
  int _q = 0, _pos = 0;
  double? _vol;
  Completer<void>? _first;
  Timer? _posT;

  @override bool get ready => _ready;
  @override bool get buffering => _buf;
  @override bool get playing => _play;
  @override bool get failed => _failed;
  @override bool get authFailed => _auth;
  @override double get aspect => _ar;
  @override int get quality => _q;
  @override Duration get position => Duration(milliseconds: _pos);
  @override bool get canGoLive => true;

  Future<int?> _ensure() async {
    if (_id != null) return _id;
    final id = await _ch.invokeMethod<int>('create', {'preview': _preview});
    if (id == null) return null;
    if (_disposed) { unawaited(_ch.invokeMethod('dispose', {'id': id}).catchError((_) => null)); return null; }
    _id = id;
    _sub = EventChannel('totv/live/events/$id').receiveBroadcastStream().listen(_on, onError: (_) {});
    // موضع التشغيل (لكشف التجمّد) — طلب خفيف كل ثانيتين
    _posT = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
    return id;
  }

  Map? _last;
  @override Map? get lastStats => _last;

  Future<void> _poll() async {
    final m = await stats();
    if (m != null) { _last = m; _pos = (m['pos'] as num?)?.toInt() ?? _pos; }
  }

  @override
  Future<Map?> stats() async {
    final id = _id;
    if (id == null || _disposed) return null;
    try { return await _ch.invokeMethod<Map>('stats', {'id': id}); } catch (_) { return null; }
  }

  void _on(dynamic e) {
    if (e is! Map || _disposed) return;
    switch ('${e['e']}') {
      case 'first':
        _ready = true; _failed = false;
        if (!(_first?.isCompleted ?? true)) _first!.complete();
      case 'state':
        _buf = e['buf'] == true;
        _play = e['play'] == true;
        if (e['ready'] == true) { _failed = false; _auth = false; }
      case 'size':
        final w = (e['w'] as num?)?.toDouble() ?? 0, h = (e['h'] as num?)?.toDouble() ?? 0;
        final r = (e['r'] as num?)?.toDouble() ?? 1;
        if (w > 0 && h > 0) _ar = w * (r > 0 ? r : 1) / h;
      case 'q':
        _q = (e['h'] as num?)?.toInt() ?? _q;
      case 'err':
        if (e['fatal'] == true) {
          _failed = true;
          _auth = e['auth'] == true;
          if (!(_first?.isCompleted ?? true)) _first!.completeError('live: ${e['http'] ?? e['code']}');
        }
    }
    notifyListeners();
  }

  @override
  Future<void> start(String url, {bool hls = true, Duration timeout = const Duration(seconds: 15)}) async {
    final id = await _ensure();
    if (id == null) throw 'live: engine';
    _failed = false; _auth = false;
    final f = _first = Completer<void>();
    if (_vol != null) await _call('volume', {'v': _vol});      // كتم المعاينة قبل أول صوت
    await _ch.invokeMethod('open', {'id': id, 'url': url, 'hls': hls});
    await f.future.timeout(timeout);
  }

  Future<void> _call(String m, [Map<String, Object?> a = const {}]) async {
    final id = _id;
    if (id == null || _disposed) return;
    try { await _ch.invokeMethod(m, {'id': id, ...a}); } catch (_) {}
  }

  @override Future<void> play() => _call('play');
  @override Future<void> pause() => _call('pause');
  @override Future<void> setVolume(double v) { _vol = v; return _call('volume', {'v': v}); }
  @override Future<void> goLive() => _call('live');
  @override Future<void> setPreview(bool on) { _preview = on; return _call('preview', {'on': on}); }
  @override Future<void> setMaxHeight(int h) => _call('maxHeight', {'h': h});

  @override
  Widget view({BoxFit fit = BoxFit.cover}) {
    final id = _id;
    if (id == null) return const SizedBox.shrink();
    return _LiveFit(_ar, fit, Texture(textureId: id, filterQuality: FilterQuality.medium));
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _posT?.cancel();
    _sub?.cancel();
    final id = _id;
    _id = null;
    if (id != null) unawaited(_ch.invokeMethod('dispose', {'id': id}).catchError((_) => null));
    super.dispose();
  }
}

// ── آيفون/الويب: video_player ────────────────────────────────────────
class _VpLive extends LiveCtl {
  _VpLive(this._preview);
  final bool _preview;
  VideoPlayerController? _c;
  bool _disposed = false;
  double? _vol;

  VideoPlayerValue? get _v => _c?.value;
  @override bool get ready => _v?.isInitialized ?? false;
  @override bool get buffering => _v?.isBuffering ?? true;
  @override bool get playing => _v?.isPlaying ?? false;
  @override bool get failed => _v?.hasError ?? false;
  @override bool get authFailed => false;
  @override double get aspect { final s = _v?.size ?? Size.zero; return s.width > 0 && s.height > 0 ? s.width / s.height : 16 / 9; }
  @override int get quality => (_v?.size.height ?? 0).round();
  @override Duration get position => _v?.position ?? Duration.zero;
  @override bool get canGoLive => false;

  void _tick() { if (!_disposed) notifyListeners(); }

  @override
  Future<void> start(String url, {bool hls = true, Duration timeout = const Duration(seconds: 15)}) async {
    final c = VideoPlayerController.networkUrl(Uri.parse(url),
        formatHint: hls ? VideoFormat.hls : null,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: _preview));
    try {
      await c.initialize().timeout(timeout);
      if (_disposed) { await c.dispose(); return; }
      if (_vol != null) await c.setVolume(_vol!);
      await c.play();
      final old = _c;
      _c = c..addListener(_tick);
      old?.removeListener(_tick);
      await old?.dispose();
      notifyListeners();
    } catch (e) {
      await c.dispose();
      rethrow;
    }
  }

  @override Future<void> play() async => _c?.play();
  @override Future<void> pause() async => _c?.pause();
  @override Future<void> setVolume(double v) async { _vol = v; await _c?.setVolume(v); }
  @override Future<void> goLive() async => _c?.play();
  @override Future<void> setPreview(bool on) async {}
  @override Future<void> setMaxHeight(int h) async {}

  @override
  Widget view({BoxFit fit = BoxFit.cover}) {
    final c = _c;
    if (c == null || !c.value.isInitialized) return const SizedBox.shrink();
    return FitVideo(c, fit: fit);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final c = _c;
    _c = null;
    c?.removeListener(_tick);
    c?.dispose();
    super.dispose();
  }
}
