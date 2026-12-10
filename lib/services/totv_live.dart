part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  🔴 TOTV Live (v3.7) — قناتنا المحمية: الأسرع فتحاً والأقل تقطيعاً
//  ──────────────────────────────────────────────────────────────────
//  • الحالة العامة (ظاهرة/مباشر/العنوان/البوستر) من جدول live_channel — بلا روابط
//    (الروابط مخفية عمودياً عن المفتاح العام منذ 08_live_secure.sql)
//  • الرابط يُطلب عند الضغط فقط: live_play ⇐ للمشترك الفعّال ⇐ رابط موقّع مؤقت (6 س)
//    الرئيسي Bunny CDN + احتياطي سيرفرنا — لا يُحفظ ولا يُعرض في أي مكان
//  • غير المشترك: يرى البوستر والعنوان وعلامة «مباشر» ⇐ الضغط يفتح الاشتراك
//  • المشغّل: ExoPlayer بجودات متعددة (720/480/360/240) يتكيّف مع نت المشاهد،
//    مراقب لا يُخرج المستخدم أبداً: إعادة وصل صامتة ⇐ الاحتياطي ⇐ رابط جديد
//  • منع تصوير الشاشة داخل القناة + علامة مائية خفيفة بمعرّف المشاهد
// ════════════════════════════════════════════════════════════════════
class LiveChannel {
  final bool visible, onAir, subsOnly;
  final String name, title, subtitle, poster;
  final DateTime? startedAt;
  const LiveChannel({this.visible = false, this.onAir = false, this.subsOnly = true, this.name = 'TOTV Live',
      this.title = '', this.subtitle = '', this.poster = '', this.startedAt});

  static const off = LiveChannel();

  factory LiveChannel.fromMap(Map<String, dynamic> d) {
    String s(String k) => (d[k] ?? '').toString().trim();
    final st = d['started_at'];
    return LiveChannel(
      visible: d['visible'] == true,
      onAir: d['on_air'] == true,
      subsOnly: d['subs_only'] != false,
      name: s('name').isEmpty ? 'TOTV Live' : s('name'),
      title: s('title'),
      subtitle: s('subtitle'),
      poster: s('poster'),
      startedAt: st is String ? DateTime.tryParse(st)?.toLocal() : null,
    );
  }

  bool get live => visible && onAir;
  String get heading => title.isEmpty ? name : title;
}

class TotvLive {
  TotvLive._();
  static final state = ValueNotifier<LiveChannel>(LiveChannel.off);
  static const _kCache = 'totv_live_v3';
  static const _cols = 'id,visible,on_air,name,title,subtitle,poster,started_at,subs_only';
  static bool _started = false, _busy = false;
  static DateTime? _at;
  static final _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 8),
    receiveTimeout: const Duration(seconds: 8),
    responseType: ResponseType.plain,
  ));

  static void ensure() {
    if (_started) return;
    _started = true;
    SPref.i.then((p) {
      final raw = p.getString(_kCache);
      if (raw != null && state.value == LiveChannel.off) {
        try { state.value = LiveChannel.fromMap(Map<String, dynamic>.from(jsonDecode(raw) as Map)); } catch (_) {}
      }
    });
    WidgetsBinding.instance.addObserver(_Life());
    refresh(force: true);
  }

  static Future<void> refresh({bool force = false}) async {
    if (_busy || !kSupaReady) return;
    if (!force && _at != null && DateTime.now().difference(_at!).inSeconds < 60) return;
    _busy = true;
    try {
      final r = await _dio.get('$kSupaUrl/rest/v1/live_channel',
          queryParameters: {'id': 'eq.1', 'select': _cols},
          options: Options(headers: {'apikey': kSupaPublicKey,
            if (kSupaPublicKey.startsWith('eyJ')) 'Authorization': 'Bearer $kSupaPublicKey'}));
      final list = jsonDecode('${r.data}') as List;
      final row = list.isEmpty ? <String, dynamic>{} : Map<String, dynamic>.from(list.first as Map);
      _at = DateTime.now();
      state.value = LiveChannel.fromMap(row);
      (await SPref.i).setString(_kCache, jsonEncode(row));
    } catch (e) { debugPrint('[live] state'); }
    _busy = false;
  }

  static bool get canWatch => Sub.isActive || !state.value.subsOnly;

  /// ★ v3.9: القناة المجانية («للمشتركين فقط» مطفأ) تعمل حتى بلا تسجيل دخول
  static bool get openToAll => !state.value.subsOnly;
  static Future<Map<String, dynamic>> play() {
    if (FirebaseAuth.instance.currentUser == null) return Engage.pub('live_free');
    return Engage.call('live_play');
  }

  // ★ v3.9.8: «تذكرة» البث (الروابط الموقّعة + الاحتياطي) مخبّأة في الذاكرة فقط (لا تُحفظ على الجهاز)
  //   تشاركها البطاقة والمشغّل وتُجهَّز مسبقاً ⇐ الضغط على «شاهد» يشغّل فوراً بلا انتظار الخادم
  static Map<String, dynamic>? _tk;
  static int _tkExp = 0;
  static Future<Map<String, dynamic>>? _tkBusy;
  static Future<Map<String, dynamic>> ticket({bool fresh = false}) {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (!fresh && _tk != null && _tkExp - now > 900) return Future.value(_tk!);
    if (!fresh && _tkBusy != null) return _tkBusy!;
    final f = play().then((r) {
      if (r['ok'] == true) { _tk = r; _tkExp = (r['exp'] as num?)?.toInt() ?? 0; } else { _tk = null; _tkExp = 0; }
      return r;
    }).whenComplete(() => _tkBusy = null);
    return _tkBusy = f;
  }
  static List<String> urlsOf(Map<String, dynamic> r) =>
      [for (final u in (r['urls'] as List? ?? const [])) if (_playable('$u')) '$u'];
  static Future<List<String>?> signedUrls({bool fresh = false}) async {
    final r = await ticket(fresh: fresh);
    return r['ok'] == true ? urlsOf(r) : null;
  }
  /// تجهيز مسبق صامت (عند ظهور بطاقة القناة أثناء البث)
  static void prewarm() {
    final c = state.value;
    if (!c.live || !canWatch || (FirebaseAuth.instance.currentUser == null && !openToAll)) return;
    unawaited(ticket().catchError((_) => <String, dynamic>{}));
  }

  // معاينة البطاقة تنتقل كما هي إلى ملء الشاشة (بلا اتصال جديد ولا شاشة سوداء)
  static LiveCtl? _handoff;

  /// ★ الويب (آيفون): سفاري يمنع روابط http داخل صفحة https ⇐ نستخدم مصادر https فقط
  static bool _playable(String u) => kIsWeb ? u.startsWith('https://') : u.startsWith('http');

  /// فتح القناة: مشترك ⇐ المشغّل فوراً · غير مشترك ⇐ صفحة الاشتراك مع البوستر
  static void open([BuildContext? ctx]) {
    final c = state.value;
    final context = ctx ?? rootNavKey.currentContext;
    if (context == null) return;
    if (!c.live) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
        content: Text(c.visible ? 'البث لم يبدأ بعد — سيصلك إشعار عند انطلاقه 🔔' : 'القناة غير متاحة الآن',
            style: T.cairo(s: FS.md)),
        behavior: SnackBarBehavior.floating));
      return;
    }
    HapticFeedback.lightImpact();
    if ((FirebaseAuth.instance.currentUser == null && !openToAll) || !canWatch) {
      _handoff?.dispose(); _handoff = null;
      _gate(context, c);
      return;
    }
    if (_handoff == null) prewarm();
    Navigator.of(context, rootNavigator: true).push(PageRouteBuilder(
      opaque: true, transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, __, ___) => const TotvLivePlayer(),
      transitionsBuilder: (_, a, __, ch) => FadeTransition(opacity: a, child: ch),
    ));
  }

  /// غير المشترك: بوستر البث + «اشترك للمشاهدة»
  static void _gate(BuildContext context, LiveChannel c) {
    showModalBottomSheet(context: context, backgroundColor: const Color(0xFF111114), isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (s) => Directionality(textDirection: TextDirection.rtl, child: SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ClipRRect(borderRadius: BorderRadius.circular(14), child: AspectRatio(aspectRatio: 16 / 9, child: Stack(fit: StackFit.expand, children: [
            if (c.poster.isNotEmpty) CachedNetworkImage(imageUrl: c.poster, fit: BoxFit.cover,
                errorWidget: (_, __, ___) => const ColoredBox(color: Color(0xFF1A1A1F)))
            else const ColoredBox(color: Color(0xFF1A1A1F)),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter,
                end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xCC000000)]))),
            const PositionedDirectional(top: 10, start: 10, child: _LiveTag()),
            const Center(child: Icon(Icons.lock_rounded, color: Colors.white, size: 44)),
          ]))),
          const SizedBox(height: 14),
          Text(c.heading, textAlign: TextAlign.center, style: T.cairo(s: 19, w: FontWeight.w900, c: Colors.white)),
          const SizedBox(height: 4),
          Text('البث المباشر على ${c.name} للمشتركين — بجودة عالية وبلا تقطيع',
              textAlign: TextAlign.center, style: T.cairo(s: 13.5, w: FontWeight.w600, c: Colors.white60, h: 1.5)),
          const SizedBox(height: 16),
          SizedBox(height: 52, child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: C.gold, foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            onPressed: () { Navigator.pop(s); SubscribeFlowPage.open(context); },
            child: Text('اشترك وشاهد الآن', style: T.cairo(s: 17, w: FontWeight.w900, c: Colors.black)),
          )),
        ]),
      ))),
    );
  }
}

class _LiveTag extends StatelessWidget {
  final double s;
  const _LiveTag({this.s = 12.5});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(color: const Color(0xFFE50914), borderRadius: BorderRadius.circular(6)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 6, height: 6, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
      const SizedBox(width: 5),
      Text('مباشر', style: T.cairo(s: s, w: FontWeight.w900, c: Colors.white)),
    ]),
  );
}

// ════════════════════════════════════════════════════════════════════
//  ▶️ مشغّل القناة — مصمَّم ليبقى يعمل مهما ضعف النت
//
//  • ExoPlayer (Android) / AVPlayer (iOS): يقيس سرعة النت باستمرار وينتقل
//    بين 720 ⇄ 480 ⇄ 360 ⇄ 240 بلا توقف (قائمة HLS رئيسية واحدة)
//  • السيرفر يضع المشاهد ~14 ث خلف الحافة = مخزون أمان ضد التقطيع
//  • المراقب: تحميل أطول من 7 ث أو صورة متجمّدة ⇐ وصل جديد في الخلفية
//    (تبقى آخر صورة ظاهرة ثم يُبدَّل بلا شاشة سوداء) ⇐ الاحتياطي ⇐ رابط جديد من الخادم
//    لا يحتاج المستخدم للخروج والدخول أبداً
// ════════════════════════════════════════════════════════════════════
class TotvLivePlayer extends StatefulWidget {
  const TotvLivePlayer({super.key});
  @override State<TotvLivePlayer> createState() => _TotvLivePlayerState();
}

/// ★ v3.9.8: مشغّل البث المباشر — مستقل عن مشغّل الأفلام (ProPlayer) ومبني على LiveCtl
///   (أندرويد: محرّكنا الأصلي المضبوط مثل يوتيوب · آيفون: AVPlayer)
///   • فتح فوري: التذكرة جاهزة مسبقاً + المعاينة تنتقل كما هي لملء الشاشة
///   • لا إعادة وصل قاسية: التعثّر العابر يعالجه المحرّك بصمت، والتعليق الطويل
///     ⇐ رجوع للحافة أولاً، ثم وصل جديد فقط إن لم ينفع
///   • اختيار الجودة (تلقائي/1080/720/480/360) مثل يوتيوب
class _TotvLivePlayerState extends State<TotvLivePlayer> with WidgetsBindingObserver {
  static const _secure = MethodChannel('totv_secure');
  static int _savedMaxH = 0;          // اختيار الجودة يبقى طوال فتح التطبيق
  LiveCtl? _c;
  List<String> _urls = const [];
  int _ix = 0, _exp = 0, _fails = 0, _gen = 0, _q = 0;
  double _ar = 16 / 9;
  bool _ready = false, _switching = false, _ended = false, _ui = true, _cover = false, _paused = false;
  String _err = '';
  DateTime? _bufSince, _frozenSince, _healthySince, _nudgedAt;
  Duration _lastPos = Duration.zero;
  Timer? _wd, _hide, _wm, _probe;
  // ★ القناة الاحتياطية من سيرفر Xtream (على خط المشترك) — تعمل فقط حين يتعطّل مصدرنا نهائياً
  String _xt = '';
  bool _onXt = false;
  int _xtIx = 0, _probeSeq = -1, _probeOk = 0;
  int _watchSec = 0, _sentSec = 0;
  bool _startSent = false, _lastShowBuf = false;
  Alignment _wmPos = const Alignment(.7, -.6);
  // ضغطة مطوّلة ⇐ «إحصاءات البث» (مثل Stats for nerds في يوتيوب) لتشخيص التقطيع عند المشاهد
  Timer? _statT;
  Map? _st;
  int _rebuf = 0;
  bool _wasBuf = false;
  bool _userPaused = false;
  // ★ صورة داخل صورة + إيماءات الإضاءة/الصوت + القفل (مثل مشغّل الأفلام ويوتيوب)
  static const _pipCh = MethodChannel('totv_pip');
  bool _pip = false, _locked = false;
  int _drag = 0;            // 0 لا شيء · 1 إضاءة · 2 صوت
  double _bright = .5, _vol = .5;
  Timer? _hudT;
  bool _hud = false;
  late final String _wmText;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final u = FirebaseAuth.instance.currentUser;
    _wmText = (u?.uid ?? '').isEmpty ? 'TOTV' : 'TOTV · ${u!.uid.substring(0, math.min(6, u.uid.length)).toUpperCase()}';
    _setSecure(true);
    if (!kIsWeb) WakelockPlus.enable();
    SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky, overlays: []);
    TotvLive.state.addListener(_onState);
    _wd = Timer.periodic(const Duration(seconds: 1), (_) => _watch());
    _wm = Timer.periodic(const Duration(seconds: 25), (_) {
      final r = math.Random();
      if (mounted) setState(() => _wmPos = Alignment(r.nextDouble() * 1.6 - .8, r.nextDouble() * 1.6 - .8));
    });
    _autoHide();
    if (!kIsWeb && Plat.isAndroid) {
      _pipCh.setMethodCallHandler((call) async {
        if (call.method == 'pipStatusChanged' && mounted) setState(() => _pip = call.arguments == true);
      });
      _pipCh.invokeMethod('setAutoPiP', {'enable': true}).catchError((_) => null);
    }
    _initLevels();
    // المعاينة الجارية في البطاقة ⇐ نكمل بها مباشرة (صورة فورية بلا اتصال جديد)
    final h = TotvLive._handoff;
    TotvLive._handoff = null;
    if (h != null && h.ready && !h.failed) { _adopt(h); } else { h?.dispose(); }
    _boot();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    TotvLive.state.removeListener(_onState);
    _wd?.cancel(); _hide?.cancel(); _wm?.cancel(); _probe?.cancel(); _statT?.cancel(); _hudT?.cancel(); _toastT?.cancel();
    if (!kIsWeb && Plat.isAndroid) {
      _pipCh.invokeMethod('setAutoPiP', {'enable': false}).catchError((_) => null);
      _pipCh.setMethodCallHandler(null);
    }
    if (!kIsWeb) { try { ScreenBrightnessPlatform.instance.resetApplicationScreenBrightness(); } catch (_) {} }
    _flushWatch();
    final c = _c; _c = null;
    c?.removeListener(_onTick);
    c?.dispose();
    _setSecure(false);
    if (!kIsWeb) WakelockPlus.disable();
    Orient.restore();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky, overlays: []);
    super.dispose();
  }

  void _setSecure(bool on) {
    if (kIsWeb || !Plat.isAndroid) return;
    _secure.invokeMethod('setSecureFlag', {'enable': on}).catchError((_) => null);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused && !_pip) { _c?.pause(); _paused = true; _flushWatch(); }
    // العودة ⇐ إلى الحافة مباشرة: محرّكنا يقفز بلا إعادة اتصال · غيره وصل جديد
    if (s == AppLifecycleState.resumed && _paused) {
      _paused = false;
      final c = _c;
      if (c != null && c.canGoLive && !c.failed && !_onXt) { _bufSince = null; _frozenSince = null; c.goLive(); }
      else { _onXt ? _goXt() : _reconnect(sameSource: true); }
    }
  }

  void _onState() {
    final c = TotvLive.state.value;
    if (!c.onAir && !_ended && mounted) setState(() => _ended = true);
    if (c.onAir && _ended && mounted) { setState(() => _ended = false); _boot(); }
  }

  void _markStart() {
    if (!_startSent && FirebaseAuth.instance.currentUser != null) {
      _startSent = true;
      unawaited(Engage.call('live_watch', {'sec': 0, 'start': true}).catchError((_) => <String, dynamic>{}));
    }
  }

  void _adopt(LiveCtl c) {
    c.setPreview(false);
    c.setVolume(1);
    c.setMaxHeight(_savedMaxH);
    c.play();
    _c = c..addListener(_onTick);
    _ready = true;
    _healthySince = DateTime.now();
    _markStart();
  }

  // ── الرابط الموقّع (للمشترك/القناة المجانية) — من التذكرة المخبّأة ─────────
  Future<bool> _fetch({bool fresh = false}) async {
    try {
      final r = await TotvLive.ticket(fresh: fresh);
      if (r['ok'] != true) {
        final why = '${r['reason'] ?? ''}';
        if (!mounted) return false;
        if (why == 'sub') {
          Navigator.of(context).pop();
          final root = rootNavKey.currentContext;
          if (root != null) SubscribeFlowPage.open(root);
        } else {
          setState(() => _ended = true);
        }
        return false;
      }
      _urls = TotvLive.urlsOf(r);
      _exp = (r['exp'] as num?)?.toInt() ?? 0;
      _xt = '${r['xt'] ?? ''}'.trim();
      return _urls.isNotEmpty || _xtUrls.isNotEmpty;
    } catch (e) {
      if (mounted) setState(() => _err = 'تحقّق من الإنترنت — نعيد المحاولة تلقائياً');
      return false;
    }
  }

  Future<void> _boot() async {
    if (!await _fetch()) {
      if (!_ended && mounted) Future.delayed(const Duration(seconds: 3), () { if (mounted && !_ready) _boot(); });
      return;
    }
    if (_c != null && _ready) return;            // نكمل بالمعاينة المنقولة
    _ix = 0;
    if (_urls.isEmpty) { _goXt(); return; }
    await _open(_urls[0]);
  }

  // الاحتياطي من خط المشترك (http) لا يعمل داخل تطبيق الويب
  List<String> get _xtUrls => kIsWeb || _xt.isEmpty || !Sub.isActive ? const [] : [for (final u in Api.liveUrls({'stream_id': _xt})) Brain.swap(u)];

  /// مصدرنا متعطّل نهائياً ⇐ قناة Xtream فوراً + فحص مصدرنا كل 10 ث للرجوع إليه
  void _goXt() {
    final xs = _xtUrls;
    if (xs.isEmpty) { _reconnect(); return; }
    if (!_onXt) { _onXt = true; _probeSeq = -1; _probeOk = 0; }
    _probe ??= Timer.periodic(const Duration(seconds: 10), (_) => _probeOurs());
    final u = xs[_xtIx % xs.length];
    _open(u, hls: u.toLowerCase().contains('.m3u8'));
    if (mounted) setState(() {});
  }

  /// هل رجع بثنا ويتقدّم فعلاً؟ (مقاطع جديدة مرتين متتاليتين) ⇐ نرجع ونغلق اتصال Xtream
  Future<void> _probeOurs() async {
    if (!_onXt || !mounted || _switching || _ended) return;
    try {
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      if (_urls.isEmpty || (_exp > 0 && _exp - now < 600)) {
        final f = await TotvLive.signedUrls(fresh: true);
        if (f == null || f.isEmpty) return;
        _urls = f;
      }
      var u = _urls.first.replaceFirst(RegExp(r'master\.m3u8$'), '360/i.m3u8');
      var body = '${(await TotvLive._dio.get(u)).data}';
      // قائمة رئيسية (Cloudflare) ⇐ نفحص أول جودة فيها
      if (body.contains('#EXT-X-STREAM-INF')) {
        final v = body.split('\n').map((l) => l.trim()).firstWhere((l) => l.isNotEmpty && !l.startsWith('#'), orElse: () => '');
        if (v.isEmpty) { _probeOk = 0; return; }
        u = Uri.parse(u).resolve(v).toString();
        body = '${(await TotvLive._dio.get(u)).data}';
      }
      final seq = int.tryParse(RegExp(r'#EXT-X-MEDIA-SEQUENCE:(\d+)').firstMatch(body)?.group(1) ?? '') ?? -1;
      final segs = '#EXTINF'.allMatches(body).length;
      if (seq < 0 || segs < 2) { _probeOk = 0; return; }
      _probeOk = (_probeSeq >= 0 && seq > _probeSeq) ? _probeOk + 1 : 0;
      _probeSeq = seq;
      if (_probeOk >= 2) {
        _onXt = false; _fails = 0; _ix = 0;
        _probe?.cancel(); _probe = null;
        await _open(_urls[0]);        // عند أول صورة يُغلق مشغّل Xtream (اتصاله) تلقائياً
        if (mounted) setState(() {});
      }
    } catch (_) { _probeOk = 0; }
  }

  /// يفتح مصدراً في الخلفية ويبدّله بالحالي عند أول صورة (لا شاشة سوداء)
  Future<void> _open(String url, {bool hls = true}) async {
    final gen = ++_gen;
    _switching = true;
    final c = LiveCtl.create();
    try {
      await c.start(url, hls: hls);
      if (gen != _gen || !mounted) { c.dispose(); return; }
      c.setMaxHeight(_savedMaxH);
      final old = _c;
      _c = c..addListener(_onTick);
      old?.removeListener(_onTick);
      old?.dispose();
      _bufSince = null; _frozenSince = null; _healthySince = DateTime.now();
      _lastPos = Duration.zero;
      if (mounted) setState(() { _ready = true; _err = ''; });
      _markStart();
    } catch (_) {
      c.dispose();
      if (gen == _gen) { _switching = false; _fail(); }
    } finally {
      if (gen == _gen) _switching = false;
    }
  }

  void _onTick() {
    final c = _c;
    if (c == null) return;
    if (c.failed && !_switching) {
      // انتهت صلاحية الرابط ⇐ تذكرة جديدة فوراً · غير ذلك ⇐ مسار التعثّر
      if (c.authFailed) { _fails = 0; _reconnect(fresh: true); } else { _fail(); }
      return;
    }
    if (c.buffering) { _bufSince ??= DateTime.now(); } else { _bufSince = null; }
    if (c.buffering && !_wasBuf && c.ready) _rebuf++;
    _wasBuf = c.buffering;
    if (mounted && (c.quality != _q || (c.aspect - _ar).abs() > .01)) setState(() { _q = c.quality; _ar = c.aspect; });
  }

  /// كل ثانية: عدّاد المشاهدة + كشف التعليق/التجمّد (بهدوء — لا قطع للبث)
  void _watch() {
    final c = _c;
    if (c == null || !c.ready || _paused || _ended) return;
    final now = DateTime.now();
    final pos = c.position;
    final moving = pos != _lastPos;
    _lastPos = pos;
    if (c.playing && !c.buffering) {
      if (moving) _frozenSince = null; else _frozenSince ??= now;
      _watchSec++;
      if (_healthySince != null && now.difference(_healthySince!).inSeconds > 45) { _fails = 0; _nudgedAt = null; }
      if (_watchSec - _sentSec >= 300) _flushWatch();
    }
    if (!c.playing && !c.buffering && !_switching && !_userPaused) c.play();   // توقف غير مقصود ⇐ استئناف
    // محرّكنا يعالج التذبذب بنفسه ⇐ نتدخّل فقط بعد تعليق طويل فعلاً
    final bufLim = c.canGoLive ? 20 : 15, frozeLim = c.canGoLive ? 14 : 10;
    final stuck = (_bufSince != null && now.difference(_bufSince!).inSeconds >= bufLim) ||
        (_frozenSince != null && now.difference(_frozenSince!).inSeconds >= frozeLim);
    if (stuck && !_switching) {
      _bufSince = null; _frozenSince = null;
      final recent = _nudgedAt != null && now.difference(_nudgedAt!).inSeconds < 90;
      if (c.canGoLive && !recent) { _nudgedAt = now; c.goLive(); }   // ① رجوع للحافة بلا قطع
      else { _fail(); }                                              // ② وصل جديد
    }
    final sb = _showBuf;
    if (mounted && (sb != _lastShowBuf || _ui)) setState(() => _lastShowBuf = sb);   // _ui ⇐ عدّاد مدة البث
  }

  bool get _showBuf => _bufSince != null && DateTime.now().difference(_bufSince!).inMilliseconds > 1500;

  /// تعثّر نهائي ⇐ ① وصل جديد لنفس المصدر ② الاحتياطي ③ رابط جديد من الخادم
  void _fail() {
    if (_switching || !mounted || _ended) return;
    _fails++;
    _healthySince = null;
    if (_onXt) { _xtIx++; _goXt(); return; }                       // تعثّر Xtream نفسه ⇐ صيغته الأخرى
    if (_fails >= 2 && _xtUrls.isNotEmpty) { _goXt(); return; }
    _reconnect(sameSource: _fails == 1);
  }

  Future<void> _reconnect({bool sameSource = false, bool fresh = false}) async {
    if (!mounted || _ended) return;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (fresh || _urls.isEmpty || (_exp > 0 && _exp - now < 600) || _fails >= 4) {
      _fails = _fails >= 4 ? 1 : _fails;
      if (_fails >= 6) await Future.delayed(const Duration(seconds: 2));
      if (!await _fetch(fresh: true)) { Future.delayed(const Duration(seconds: 3), () { if (mounted && !_switching) _reconnect(); }); return; }
      _ix = 0;
    } else if (!sameSource && _urls.length > 1) {
      _ix = (_ix + 1) % _urls.length;
    }
    if (_urls.isEmpty) { _goXt(); return; }
    await _open(_urls[_ix % _urls.length]);
  }

  void _flushWatch() {
    final d = _watchSec - _sentSec;
    if (d <= 0) return;
    _sentSec = _watchSec;
    if (FirebaseAuth.instance.currentUser != null) unawaited(Engage.call('live_watch', {'sec': d}).catchError((_) => <String, dynamic>{}));
  }

  void _autoHide() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 4), () { if (mounted) setState(() => _ui = false); });
  }

  void _tap() { setState(() => _ui = !_ui); if (_ui) _autoHide(); }

  Widget _hudView() {
    final v = _drag == 1 ? _bright : _vol;
    final icon = _drag == 1 ? Icons.brightness_6_rounded
        : (v == 0 ? Icons.volume_off_rounded : v < .5 ? Icons.volume_down_rounded : Icons.volume_up_rounded);
    return IgnorePointer(child: Center(child: _glassBox(SizedBox(width: 200, child: Row(children: [
      Icon(icon, color: Colors.white, size: 22),
      const SizedBox(width: 12),
      Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(value: v, minHeight: 5, color: Colors.white, backgroundColor: const Color(0x33FFFFFF)))),
      const SizedBox(width: 10),
      SizedBox(width: 34, child: Text('${(v * 100).round()}', textAlign: TextAlign.end,
          style: T.cairo(s: 13, w: FontWeight.w800, c: Colors.white))),
    ])), pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 12))));
  }

  Future<void> _initLevels() async {
    if (kIsWeb) return;
    try { _bright = (await ScreenBrightnessPlatform.instance.application).clamp(0.0, 1.0); } catch (_) {}
    try {
      VolumeController.instance.showSystemUI = false;
      _vol = (await VolumeController.instance.getVolume()).clamp(0.0, 1.0);
    } catch (_) {}
  }

  Future<void> _enterPip() async {
    try {
      final ok = await _pipCh.invokeMethod('enterPiP');
      if (ok != true) _toast('صورة داخل صورة غير مدعومة على هذا الجهاز');
    } catch (_) { _toast('صورة داخل صورة غير مدعومة'); }
  }

  String _toastMsg = '';
  Timer? _toastT;
  void _toast(String m) {
    _toastT?.cancel();
    setState(() => _toastMsg = m);
    _toastT = Timer(const Duration(milliseconds: 1600), () { if (mounted) setState(() => _toastMsg = ''); });
  }

  // سحب عمودي: يسار الشاشة = الإضاءة · يمين = الصوت
  void _vStart(DragStartDetails d, double w) {
    if (_locked || kIsWeb) return;
    _drag = d.localPosition.dx < w / 2 ? 1 : 2;
  }
  void _vUpdate(DragUpdateDetails d, double h) {
    if (_drag == 0) return;
    final delta = -d.delta.dy / (h * .7);
    if (_drag == 1) {
      _bright = (_bright + delta).clamp(0.0, 1.0);
      try { ScreenBrightnessPlatform.instance.setApplicationScreenBrightness(_bright); } catch (_) {}
    } else {
      _vol = (_vol + delta).clamp(0.0, 1.0);
      try { VolumeController.instance.setVolume(_vol); } catch (_) {}
    }
    _hudT?.cancel();
    setState(() => _hud = true);
  }
  void _vEnd(DragEndDetails _) {
    _hudT?.cancel();
    _hudT = Timer(const Duration(milliseconds: 700), () { if (mounted) setState(() { _hud = false; _drag = 0; }); });
  }

  /// رسالة الحالة الحقيقية أثناء التحميل (بدل «نتكيّف…» الدائمة)
  String get _bufMsg {
    final m = _c?.lastStats;
    final bw = (m?['bw'] as num?)?.toDouble() ?? 0;
    if (bw > 0 && bw < 1.2e6) return 'اتصالك ضعيف الآن — خفّضنا الجودة لتستمر المشاهدة';
    if (_q >= 480 && bw > 0 && bw < 2.5e6) return 'نخفّض الجودة قليلاً لتجنّب التوقف…';
    return 'جارٍ التحميل…';
  }

  /// إيقاف/تشغيل — الاستئناف يرجع لحافة البث (مثل يوتيوب)
  void _togglePlay() {
    final c = _c;
    if (c == null) return;
    HapticFeedback.selectionClick();
    if (_userPaused) {
      _userPaused = false;
      c.canGoLive ? c.goLive() : c.play();
      _autoHide();
    } else {
      _userPaused = true;
      c.pause();
      _hide?.cancel();
    }
    setState(() {});
  }

  String _uptime(DateTime? at) {
    if (at == null) return '';
    final d = DateTime.now().difference(at);
    if (d.isNegative) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}' : '${two(d.inMinutes)}:${two(d.inSeconds % 60)}';
  }

  void _toggleStats() {
    HapticFeedback.selectionClick();
    if (_statT != null) { _statT!.cancel(); _statT = null; setState(() => _st = null); return; }
    Future<void> pull() async { final m = await _c?.stats(); if (mounted && _statT != null) setState(() => _st = m ?? const {}); }
    _statT = Timer.periodic(const Duration(seconds: 1), (_) => pull());
    pull();
  }

  Widget _statsBox() {
    final m = _st ?? const {};
    String mb(Object? v) => v is num && v > 0 ? '${(v / 1e6).toStringAsFixed(1)} Mbps' : '—';
    String sec(Object? v) => v is num && v >= 0 ? '${(v / 1000).toStringAsFixed(1)} ث' : '—';
    final rows = <List<String>>[
      ['المحرّك', LiveCtl.native ? 'TOTV Live (Media3)' : 'AVPlayer'],
      ['المصدر', _onXt ? 'احتياطي (Xtream)' : 'Cloudflare'],
      ['الاتصال', '${m['net'] ?? '—'}'],
      ['الجودة الآن', _q > 0 ? '${_q}p · ${mb(m['br'])}' : '—'],
      ['سرعة نتك (تقدير)', mb(m['bw'])],
      ['المخزّن أمامك', sec(m['buf'])],
      ['المسافة عن البث', sec(m['off'])],
      ['السرعة', m['speed'] is num ? '${(m['speed'] as num).toStringAsFixed(2)}×' : '—'],
      ['مرات التوقف للتحميل', '$_rebuf'],
    ];
    return Directionality(textDirection: TextDirection.rtl, child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(12)),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('إحصاءات البث', style: T.cairo(s: 13, w: FontWeight.w900, c: C.gold)),
        const SizedBox(height: 6),
        for (final r in rows) Padding(padding: const EdgeInsets.symmetric(vertical: 1.5), child: Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 130, child: Text(r[0], style: T.cairo(s: 12, c: Colors.white60))),
          Text(r[1], textDirection: TextDirection.ltr, style: T.cairo(s: 12, w: FontWeight.w800, c: Colors.white)),
        ])),
      ]),
    ));
  }

  // ── الجودة (مثل يوتيوب): تلقائي أو حدّ أقصى يختاره المشاهد ─────────────
  void _qualitySheet() {
    _hide?.cancel();
    const opts = [0, 1080, 720, 480, 360];
    showModalBottomSheet(context: context, backgroundColor: const Color(0xF0111114),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (s) => Directionality(textDirection: TextDirection.rtl, child: SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 10),
        Text('جودة البث', style: T.cairo(s: 16, w: FontWeight.w900, c: Colors.white)),
        const SizedBox(height: 4),
        for (final h in opts) ListTile(
          dense: true,
          leading: Icon(_savedMaxH == h ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
              color: _savedMaxH == h ? C.gold : Colors.white54),
          title: Text(h == 0 ? 'تلقائي (موصى به)' : '${h}p', style: T.cairo(s: 14.5, w: FontWeight.w800, c: Colors.white)),
          subtitle: h == 0 ? Text(_q > 0 ? 'الآن ${_q}p — يتكيّف مع سرعة النت' : 'يتكيّف مع سرعة النت',
              style: T.cairo(s: 12, c: Colors.white54)) : null,
          onTap: () {
            Navigator.pop(s);
            _savedMaxH = h;
            _c?.setMaxHeight(h);
            setState(() {});
            _autoHide();
          },
        ),
        const SizedBox(height: 6),
      ]))),
    );
  }

  String get _qLabel => _q >= 1000 ? 'HD ${_q}p' : _q > 0 ? '${_q}p' : '';

  // ══════════════════════════════════════════════════════════════
  //  الواجهة — بنفس لغة تصميم مشغّل الأفلام (زجاج، تدرّجات، أزرار دائرية)
  // ══════════════════════════════════════════════════════════════
  static const _glassC = Color(0x66101014), _strokeC = Color(0x26FFFFFF), _dimC = Color(0xB3FFFFFF), _redC = Color(0xFFE50914);

  Widget _glassBox(Widget child, {EdgeInsets pad = const EdgeInsets.symmetric(horizontal: 12, vertical: 7), double r = 12}) =>
      ClipRRect(borderRadius: BorderRadius.circular(r), child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(padding: pad, decoration: BoxDecoration(color: _glassC, borderRadius: BorderRadius.circular(r),
            border: Border.all(color: _strokeC)), child: child)));

  Widget _chip(IconData i, String l, VoidCallback f) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 8),
    child: GestureDetector(onTap: () { f(); _autoHide(); }, child: _glassBox(Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(i, size: 17, color: Colors.white),
      if (l.isNotEmpty) ...[const SizedBox(width: 6), Text(l, style: T.cairo(s: 12.5, w: FontWeight.w800, c: Colors.white))],
    ]))),
  );

  Widget _bigBtn(IconData i, VoidCallback f) => SizedBox(width: 76, height: 76, child: Material(
    color: const Color(0x33FFFFFF),
    shape: const CircleBorder(side: BorderSide(color: _strokeC)),
    clipBehavior: Clip.antiAlias,
    child: InkWell(onTap: f, child: Center(child: AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
      child: Icon(i, key: ValueKey(i), color: Colors.white, size: 44)))),
  ));

  Widget _splashView(LiveChannel ch) => Positioned.fill(child: IgnorePointer(child: Stack(fit: StackFit.expand, children: [
    const ColoredBox(color: Colors.black),
    if (ch.poster.isNotEmpty) Opacity(opacity: .4, child: ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
      child: CachedNetworkImage(imageUrl: ch.poster, fit: BoxFit.cover, memCacheWidth: 400,
          errorWidget: (_, __, ___) => const SizedBox()))),
    Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 40), child: Column(mainAxisSize: MainAxisSize.min, children: [
      const _LiveTag(s: 13),
      const SizedBox(height: 12),
      Text(ch.heading, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
          style: T.cairo(s: 22, w: FontWeight.w900, c: Colors.white)),
      if (ch.subtitle.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(ch.subtitle,
          textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.cairo(s: 14, c: _dimC))),
      const SizedBox(height: 22),
      SizedBox(width: 170, child: ClipRRect(borderRadius: BorderRadius.circular(2),
          child: const LinearProgressIndicator(minHeight: 2.5, color: C.gold, backgroundColor: Color(0x1FFFFFFF)))),
      const SizedBox(height: 12),
      Text(_err.isNotEmpty ? _err : 'جاري الاتصال بالبث…', style: T.cairo(s: 13, c: _dimC, w: FontWeight.w600)),
    ]))),
  ])));

  Widget _bufView() => IgnorePointer(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
    const SizedBox(width: 46, height: 46, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)),
    const SizedBox(height: 12),
    _glassBox(Text(_bufMsg, style: T.cairo(s: 12.5, w: FontWeight.w700, c: Colors.white)),
        pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 5)),
  ])));

  Widget _topBar(LiveChannel ch) {
    final up = _uptime(ch.startedAt);
    return Directionality(textDirection: TextDirection.rtl, child: Row(children: [
      IconButton(onPressed: () => Navigator.of(context).maybePop(), splashRadius: 24,
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 26)),
      const SizedBox(width: 4),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(ch.heading, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.cairo(s: 17, w: FontWeight.w900, c: Colors.white)),
        if (ch.subtitle.isNotEmpty || up.isNotEmpty) Text(
          [if (ch.subtitle.isNotEmpty) ch.subtitle, if (up.isNotEmpty) 'على الهواء منذ $up'].join(' · '),
          maxLines: 1, overflow: TextOverflow.ellipsis, style: T.cairo(s: 12, c: _dimC)),
      ])),
      if (!kIsWeb && Plat.isAndroid) IconButton(tooltip: 'صورة داخل صورة', onPressed: _enterPip, splashRadius: 22,
          icon: const Icon(Icons.picture_in_picture_alt_rounded, color: Colors.white, size: 23)),
      if (_qLabel.isNotEmpty) _glassBox(Text(_savedMaxH == 0 ? 'تلقائي · $_qLabel' : _qLabel,
          style: T.cairo(s: 12, w: FontWeight.w800, c: Colors.white)), pad: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), r: 8),
    ]));
  }

  Widget _bottomBar() => Directionality(textDirection: TextDirection.rtl, child: Row(children: [
    GestureDetector(
      onTap: _userPaused ? _togglePlay : () { _c?.goLive(); _autoHide(); },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(color: _userPaused ? const Color(0x33FFFFFF) : _redC, borderRadius: BorderRadius.circular(7)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(color: _userPaused ? _dimC : Colors.white, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(_userPaused ? 'العودة للمباشر' : 'مباشر', style: T.cairo(s: 12.5, w: FontWeight.w900, c: Colors.white)),
        ]),
      ),
    ),
    const SizedBox(width: 10),
    Expanded(child: Container(height: 3, decoration: BoxDecoration(
        color: _userPaused ? const Color(0x40FFFFFF) : Colors.white, borderRadius: BorderRadius.circular(2)))),
    if (LiveCtl.native && !_onXt) _chip(Icons.tune_rounded, _savedMaxH == 0 ? 'تلقائي' : '${_savedMaxH}p', _qualitySheet),
    _chip(_cover ? Icons.fit_screen_rounded : Icons.crop_free_rounded, '', () => setState(() => _cover = !_cover)),
    if (LiveCtl.native) _chip(Icons.insights_rounded, '', _toggleStats),
    _chip(Icons.lock_outline_rounded, '', () { setState(() { _locked = true; _ui = false; }); _toast('الشاشة مقفلة'); }),
  ]));

  @override
  Widget build(BuildContext context) {
    final ch = TotvLive.state.value;
    final c = _c;
    final ok = c != null && c.ready && _ready;
    final show = (_ui || _userPaused) && ok && !_ended && !_locked;
    if (_pip) {
      return Scaffold(backgroundColor: Colors.black, body: ok
          ? SizedBox.expand(child: c.view(fit: BoxFit.contain))
          : const Center(child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))));
    }
    final sz = MediaQuery.sizeOf(context);
    return PopScope(
      canPop: !_locked,
      onPopInvokedWithResult: (did, _) {
        if (did) { Orient.restore(); return; }
        if (_locked) setState(() => _ui = true);
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _tap,
          onDoubleTap: _locked ? null : () => setState(() => _cover = !_cover),
          onLongPress: _locked ? null : _toggleStats,
          onVerticalDragStart: (d) => _vStart(d, sz.width),
          onVerticalDragUpdate: (d) => _vUpdate(d, sz.height),
          onVerticalDragEnd: _vEnd,
          child: Stack(fit: StackFit.expand, children: [
            if (ok) SizedBox.expand(child: c.view(fit: _cover ? BoxFit.cover : BoxFit.contain)),
            if (!ok && !_ended) _splashView(ch),
            // علامة مائية خفيفة (تتنقّل) — تردع إعادة البث وتكشف مصدر أي تسريب
            AnimatedAlign(alignment: _wmPos, duration: const Duration(seconds: 3), curve: Curves.easeInOut,
                child: IgnorePointer(child: Text(_wmText,
                    style: T.cairo(s: 12, w: FontWeight.w800, c: Colors.white.withOpacity(.10))))),
            if (ok && _showBuf && !_ended && !_userPaused) _bufView(),
            // أدوات التحكم
            IgnorePointer(ignoring: !show, child: AnimatedOpacity(
              opacity: show ? 1 : 0, duration: const Duration(milliseconds: 220), curve: Curves.easeOut,
              child: Stack(fit: StackFit.expand, children: [
                const IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Color(0xB3000000), Color(0x00000000), Color(0x00000000), Color(0xD9000000)],
                  stops: [0, .28, .55, 1])))),
                SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 10), child: Column(children: [
                  _topBar(ch),
                  const Spacer(),
                  if (!_showBuf || _userPaused) _bigBtn(_userPaused ? Icons.play_arrow_rounded : Icons.pause_rounded, _togglePlay),
                  const Spacer(),
                  _bottomBar(),
                ]))),
              ]),
            )),
            // زر الرجوع دائماً متاح أثناء الاتصال
            if (!ok && !_ended) SafeArea(child: Align(alignment: AlignmentDirectional.topStart, child: Directionality(
              textDirection: TextDirection.rtl,
              child: IconButton(onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 26))))),
            if (_onXt && ok && !_ended) PositionedDirectional(bottom: show ? 70 : 14, start: 14, child: IgnorePointer(child: _glassBox(
              Text('مصدر احتياطي — نعود للبث الأساسي تلقائياً', style: T.cairo(s: 11.5, w: FontWeight.w700, c: Colors.white)),
              pad: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), r: 8))),
            if (_st != null) PositionedDirectional(top: 70, start: 16, child: IgnorePointer(child: _statsBox())),
            if (_hud) _hudView(),
            // القفل: زر فتح فقط
            if (_locked && _ui) SafeArea(child: Align(alignment: Alignment.bottomCenter, child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: GestureDetector(
                onTap: () { setState(() { _locked = false; _ui = true; }); _toast('أُلغي القفل'); _autoHide(); },
                child: _glassBox(Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.lock_open_rounded, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Text('اضغط لفتح القفل', style: T.cairo(s: 13, w: FontWeight.w800, c: Colors.white)),
                ]), pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 9)))))),
            if (_toastMsg.isNotEmpty) Align(alignment: const Alignment(0, -.55), child: IgnorePointer(child: _glassBox(
              Text(_toastMsg, style: T.cairo(s: 13, w: FontWeight.w800, c: Colors.white)),
              pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 7)))),
            if (_ended) _endedView(ch),
          ]),
        ),
      ),
    );
  }

  Widget _endedView(LiveChannel ch) => ColoredBox(color: const Color(0xE6000000), child: Center(child: Column(
    mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.tv_off_rounded, color: Colors.white54, size: 46),
      const SizedBox(height: 10),
      Text('انتهى البث', style: T.cairo(s: 20, w: FontWeight.w900, c: Colors.white)),
      const SizedBox(height: 4),
      Text('سيصلك إشعار عند البث القادم على ${ch.name}', style: T.cairo(s: 13.5, c: Colors.white60, w: FontWeight.w600)),
      const SizedBox(height: 16),
      OutlinedButton(onPressed: () => Navigator.of(context).maybePop(),
          style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white38)),
          child: Text('رجوع', style: T.cairo(s: 14, w: FontWeight.w800, c: Colors.white))),
    ])));
}

// ════════════════════════════════════════════════════════════════════
//  📺 بطاقة القناة (الرئيسية/الرياضة) — معاينة حيّة تلقائية أثناء البث
//   • المشترك: يشتغل البث داخل البطاقة تلقائياً (صامت) + زر الصوت + ملء الشاشة
//     المعاينة بجودة 360 فقط (توفير باقة المشاهد وتكلفة البث) وتتوقف حين:
//     تختفي البطاقة من الشاشة · يغادر القسم · يفتح صفحة أخرى · يصغّر التطبيق
//   • غير المشترك: البوستر + «مباشر» + زر «اشترك»
// ════════════════════════════════════════════════════════════════════
class TotvLiveCard extends StatefulWidget {
  final EdgeInsets margin;
  final int tab;          // تبويب الصدفة الذي تعيش فيه البطاقة (0 الرئيسية · 3 الرياضة)
  const TotvLiveCard({super.key, this.margin = const EdgeInsets.fromLTRB(16, 14, 16, 4), this.tab = 0});
  @override State<TotvLiveCard> createState() => _TotvLiveCardState();
}

class _TotvLiveCardState extends State<TotvLiveCard> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static bool _muted = true;
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  LiveCtl? _pv;
  bool _pvReady = false, _starting = false, _fg = true;
  // ★ v3.9.8: المعاينة الصامتة تتوقف بعد 90 ث (توفير دقائق Cloudflare) ⇐ «اضغط للمتابعة»
  static const _pvCap = Duration(seconds: 90);
  DateTime? _pvAt;
  bool _capped = false;
  // ★ v3.9.9: معاينة مجانية قصيرة لغير المشترك (مرة واحدة في كل فتح للتطبيق)
  static bool _teaserUsed = false;
  bool _teaser = false;
  DateTime? _teaserEnd;
  DateTime? _wantOffSince, _retryAt;
  Timer? _loop;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    TotvLive.ensure();
    TotvLive.state.addListener(_sync);
    _sync();
    _loop = Timer.periodic(const Duration(seconds: 1), (_) => _evaluate());
    WidgetsBinding.instance.addPostFrameCallback((_) => _evaluate());   // ابدأ فوراً بلا انتظار ثانية
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    TotvLive.state.removeListener(_sync);
    _loop?.cancel();
    _stopPreview();
    _pulse.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    _fg = s == AppLifecycleState.resumed;
    if (!_fg) _stopPreview();
    if (_fg) _capped = false;
  }

  void _sync() {
    final on = TotvLive.state.value.onAir;
    if (on && !_pulse.isAnimating) _pulse.repeat(reverse: true);
    if (!on && _pulse.isAnimating) _pulse.stop();
    if (!TotvLive.state.value.live) _stopPreview();
    if (mounted) setState(() {});
  }

  bool get _full {
    final c = TotvLive.state.value;
    return c.live && TotvLive.canWatch && (FirebaseAuth.instance.currentUser != null || TotvLive.openToAll) && RC.livePreview;
  }
  bool get _teaserOk => !_full && !_teaserUsed && TotvLive.state.value.live && RC.livePreview;
  bool get _eligible => (_full && !_capped) || _teaserOk || (_teaser && _pv != null);

  /// هل البطاقة ظاهرة فعلاً للمستخدم الآن؟
  bool _onScreen() {
    if (!mounted || !_fg || kShellTab.value != widget.tab) return false;
    if (ModalRoute.of(context)?.isCurrent == false) return false;
    final ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) return false;
    final top = ro.localToGlobal(Offset.zero).dy, h = MediaQuery.of(context).size.height;
    // ★ v3.9.9: يكفي ظهور ربع البطاقة لتبدأ (كانت تحتاج نصفها ⇐ لا تعمل تحت الشريط الكبير)
    return top + ro.size.height * .75 > 0 && top + ro.size.height * .25 < h - 40;
  }

  void _evaluate() {
    final vis = _onScreen();
    if (vis && _full) TotvLive.prewarm();            // التذكرة جاهزة قبل الضغط
    final want = _eligible && vis;
    if (want) {
      _wantOffSince = null;
      if (_pv == null && !_starting && (_retryAt == null || DateTime.now().isAfter(_retryAt!))) _startPreview();
      if (_teaser && _teaserEnd != null && DateTime.now().isAfter(_teaserEnd!)) {
        _teaserUsed = true;
        _stopPreview();
        if (mounted) setState(() {});
        return;
      }
      final v = _pv;
      if (v != null && v.ready && (v.failed || (!v.playing && !v.buffering))) {
        if (v.failed) { _stopPreview(); _retryAt = DateTime.now().add(const Duration(seconds: 10)); } else { v.play(); }
      }
      if (!_teaser && _muted && _pvAt != null && DateTime.now().difference(_pvAt!) > _pvCap) {
        _capped = true;
        _stopPreview();
        if (mounted) setState(() {});
        return;
      }
      if (_teaser && _pv != null && mounted) setState(() {});   // عدّاد المعاينة
    } else if (_pv != null) {
      _wantOffSince ??= DateTime.now();
      if (DateTime.now().difference(_wantOffSince!).inSeconds >= 2) _stopPreview();
    }
  }

  Future<void> _startPreview() async {
    _starting = true;
    try {
      List<String>? urls;
      var teaser = false, secs = 60;
      if (_full) {
        urls = await TotvLive.signedUrls();
      } else if (_teaserOk) {
        final r = await Engage.pub('live_teaser');
        if (r['ok'] == true) {
          teaser = true;
          secs = (r['secs'] as num?)?.toInt() ?? 60;
          urls = [for (final u in (r['urls'] as List? ?? const [])) if (TotvLive._playable('$u')) '$u'];
        } else {
          _teaserUsed = true;   // الخادم رفض (حد المعاينات) ⇐ لا نعيد المحاولة
        }
      }
      if (urls == null || urls.isEmpty || !mounted) return;
      // ★ v3.9.8: محرّك البث نفسه بوضع «معاينة» (360p كحد أقصى، بلا تركيز صوتي)
      final c = LiveCtl.create(preview: true);
      await c.setVolume(teaser || _muted ? 0 : 1);
      try {
        await c.start(urls.first, timeout: const Duration(seconds: 10));
      } catch (_) { c.dispose(); rethrow; }
      if (!mounted || !_eligible) { c.dispose(); return; }
      await c.setVolume(teaser || _muted ? 0 : 1);
      await c.play();
      _pv = c;
      _pvAt = DateTime.now();
      _teaser = teaser;
      _teaserEnd = teaser ? DateTime.now().add(Duration(seconds: secs)) : null;
      if (mounted) setState(() => _pvReady = true);
    } catch (_) {
      _retryAt = DateTime.now().add(const Duration(seconds: 15));
    } finally {
      _starting = false;
    }
  }

  void _stopPreview() {
    final c = _pv;
    _pv = null;
    if (_teaser) { _teaserUsed = true; _teaser = false; _teaserEnd = null; }
    _wantOffSince = null;
    _pvAt = null;
    if (c != null) { c.dispose(); if (mounted) setState(() => _pvReady = false); }
  }

  void _toggleMute() {
    _muted = !_muted;
    _pvAt = DateTime.now();
    _pv?.setVolume(_muted ? 0 : 1);
    HapticFeedback.selectionClick();
    setState(() {});
  }

  void _openFull() {
    // المعاينة الشغّالة تنتقل كما هي إلى ملء الشاشة (صورة فورية، بلا اتصال جديد)
    final pv = _pv;
    if (pv != null && _pvReady && pv.ready && !pv.failed && !_teaser) {
      _pv = null; _pvAt = null;
      TotvLive._handoff?.dispose();
      TotvLive._handoff = pv;
      setState(() => _pvReady = false);
    } else {
      _stopPreview();
    }
    _capped = false;
    TotvLive.open(context);
  }

  String _since(DateTime? t) {
    if (t == null) return '';
    final m = DateTime.now().difference(t).inMinutes;
    if (m < 1) return 'بدأ الآن';
    if (m < 60) return 'منذ $m دقيقة';
    return 'منذ ${m ~/ 60} س ${m % 60} د';
  }

  Widget _round(IconData i, VoidCallback onTap, {String? tip}) => Material(
    color: const Color(0x99000000), shape: const CircleBorder(),
    child: InkWell(customBorder: const CircleBorder(), onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(8), child: Icon(i, color: Colors.white, size: 20))),
  );

  @override
  Widget build(BuildContext context) {
    final c = TotvLive.state.value;
    if (!c.visible) return const SizedBox.shrink();
    final w = MediaQuery.of(context).size.width - widget.margin.horizontal;
    final dpr = MediaQuery.of(context).devicePixelRatio;
    final locked = c.onAir && !TotvLive.canWatch;
    final pv = _pv;
    final playing = _pvReady && pv != null && pv.ready;
    return Padding(
      padding: widget.margin,
      child: GestureDetector(
        onTap: _openFull,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(fit: StackFit.expand, children: [
              if (c.poster.isNotEmpty)
                CachedNetworkImage(imageUrl: c.poster, fit: BoxFit.cover,
                    memCacheWidth: (w * dpr).round().clamp(400, 1400),
                    errorWidget: (_, __, ___) => const ColoredBox(color: Color(0xFF16161A)))
              else
                const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                    begin: Alignment.topRight, end: Alignment.bottomLeft,
                    colors: [Color(0xFF3A0A0A), Color(0xFF0D0D10)]))),
              // البث الحي داخل البطاقة
              AnimatedOpacity(
                opacity: playing ? 1 : 0, duration: const Duration(milliseconds: 400),
                child: playing
                    ? ColoredBox(color: Colors.black, child: pv.view())
                    : const SizedBox.shrink(),
              ),
              DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  stops: const [0, .45, 1],
                  colors: [const Color(0x66000000), const Color(0x00000000), Color(playing ? 0xB3000000 : 0xE6000000)]))),
              PositionedDirectional(top: 12, start: 12, child: Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: c.onAir ? const Color(0xFFE50914) : const Color(0xCC1E1E22),
                    borderRadius: BorderRadius.circular(6)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (c.onAir) FadeTransition(
                      opacity: Tween(begin: .25, end: 1.0).animate(_pulse),
                      child: Container(width: 7, height: 7,
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle))),
                    if (c.onAir) const SizedBox(width: 6),
                    Text(c.onAir ? 'مباشر' : 'البث متوقف',
                        style: T.cairo(s: FS.sm, w: FontWeight.w800, c: Colors.white)),
                  ]),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(color: const Color(0x99000000), borderRadius: BorderRadius.circular(6)),
                  child: Text(c.name, style: T.cairo(s: FS.sm, w: FontWeight.w800, c: C.gold)),
                ),
              ])),
              // ★ معاينة مجانية لغير المشترك: عدّاد + «اشترك لمتابعة المباراة»
              if (playing && _teaser) PositionedDirectional(top: 10, end: 10, child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: C.gold.withOpacity(.6))),
                child: Text('معاينة مجانية · ${(_teaserEnd?.difference(DateTime.now()).inSeconds ?? 0).clamp(0, 999)}ث',
                    style: T.cairo(s: FS.sm, w: FontWeight.w800, c: C.gold)),
              )),
              // أزرار المعاينة: الصوت · ملء الشاشة
              if (playing && !_teaser) PositionedDirectional(top: 8, end: 8, child: Row(children: [
                _round(_muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, _toggleMute),
                const SizedBox(width: 8),
                _round(Icons.fullscreen_rounded, _openFull),
              ])),
              PositionedDirectional(start: 14, end: 14, bottom: 12, child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(c.heading, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: T.cairo(s: playing ? FS.lg : FS.xl, w: FontWeight.w900, c: Colors.white, h: 1.25)),
                    if (c.subtitle.isNotEmpty || c.onAir)
                      Text([if (c.subtitle.isNotEmpty) c.subtitle, if (c.onAir) _since(c.startedAt)]
                              .where((x) => x.isNotEmpty).join('  •  '),
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: T.cairo(s: FS.sm, w: FontWeight.w600, c: const Color(0xFFCFCFD4))),
                  ])),
                  const SizedBox(width: 10),
                  if (!playing || _teaser) Container(
                    height: 40, padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                        color: c.onAir ? C.gold : const Color(0x33FFFFFF),
                        borderRadius: BorderRadius.circular(10)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(!c.onAir ? Icons.notifications_active_rounded : locked ? Icons.lock_rounded : Icons.play_arrow_rounded,
                          color: c.onAir ? Colors.black : Colors.white, size: 21),
                      const SizedBox(width: 4),
                      Text(!c.onAir ? 'قريباً' : locked ? 'اشترك' : 'شاهد',
                          style: T.cairo(s: FS.md, w: FontWeight.w900, c: c.onAir ? Colors.black : Colors.white)),
                    ]),
                  ),
                ],
              )),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Life with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) TotvLive.refresh();
  }
}
