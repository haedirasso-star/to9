part of '../../main.dart';

// ════════════════════════════════════════════════════════════════════
//  🎬 صفحة الريلز — تمرير عمودي بملء الشاشة بأسلوب تيك توك
//
//  السلاسة:
//   • مجمّع مشغّلات صغير: الحالي + السابق + التاليان فقط (تحميل مسبق) — والباقي يُحرَّر فوراً
//     ⇐ الريل التالي جاهز قبل أن تمرّر إليه، والذاكرة ثابتة مهما طالت القائمة
//   • توفير البيانات (من إعدادات المشغّل) ⇐ تحميل مسبق لريل واحد فقط
//   • البوستر يظهر فوراً حتى يصل أول إطار · فيديو معطوب ⇐ تخطٍّ تلقائي
//   • الخروج من التطبيق يوقف الفيديو، والعودة تكمله
//  اللمس: ضغطة = إيقاف/تشغيل · ضغطتان = ❤ حيث الإصبع · ضغط مطوّل = سرعة ×2 · سحب الشريط = تقديم/ترجيع
//  الأعلى: «لك» (الخوارزمية) · «الأحدث» · زر «نشر» لأصحاب صلاحية الرفع
// ════════════════════════════════════════════════════════════════════
class ReelsPage extends StatefulWidget {
  final int start;
  /// داخل الشريط السفلي (تبويب «ريلز») — بلا زر رجوع
  final bool embedded;
  const ReelsPage({super.key, this.start = 0, this.embedded = false});

  static void open(BuildContext context, {int start = 0}) {
    if (Reels.list.isEmpty) return;
    Sound.nav();
    Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, __, ___) => ReelsPage(start: start.clamp(0, Reels.list.length - 1)),
      transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
    ));
  }

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> with WidgetsBindingObserver {
  late final PageController _pc = PageController(initialPage: widget.start);
  late int _i = widget.start;
  final Map<int, VideoPlayerController> _ctl = {};
  final Set<int> _bad = {};
  bool _paused = false;
  Timer? _skipT;
  // ── إشارات الخوارزمية للريل الحالي ──
  DateTime _shownAt = DateTime.now();
  Duration _watched = Duration.zero, _lastPos = Duration.zero;
  int _loops = 0;
  VideoPlayerController? _tracked;

  List<Reel> get _l => Reels.list;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb) WakelockPlus.enable();
    Orient.restore();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    Reels.rev.addListener(_onList);
    Reels.reshuffle();   // ★ ترتيب جديد حسب ما شاهده المستخدم مؤخراً
    _sig = _l.map((r) => r.id).join(',');
    _sync();
    if (_l.isNotEmpty) Reels.view(_l[_i]);
    Reels.load();   // تحديث القائمة من موقعنا (المحفوظة تظهر فوراً)
  }

  /// وصلت قائمة جديدة ⇐ نعيد بناء المشغّلات إن تغيّرت الريلز
  String _sig = '';
  void _onList() {
    if (!mounted) return;
    final sig = _l.map((r) => r.id).join(',');
    if (sig == _sig) { setState(() {}); return; }
    // القائمة كبرت فقط (جولة جديدة في آخرها) ⇐ لا نمسّ المشغّلات الحالية
    if (_sig.isNotEmpty && sig.startsWith(_sig)) { _sig = sig; setState(() {}); _sync(); return; }
    _sig = sig;
    for (final c in _ctl.values) { c.dispose(); }
    _ctl.clear();
    _bad.clear();
    if (_i >= _l.length) _i = 0;
    if (_pc.hasClients && _l.isNotEmpty) _pc.jumpToPage(_i);
    setState(() {});
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Reels.rev.removeListener(_onList);
    _record();
    _tracked?.removeListener(_track);
    _skipT?.cancel();
    for (final c in _ctl.values) { c.dispose(); }
    _ctl.clear();
    _pc.dispose();
    if (!kIsWeb) WakelockPlus.disable();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    final c = _ctl[_i];
    if (c == null) return;
    if (s == AppLifecycleState.paused || s == AppLifecycleState.inactive) { c.pause(); }
    else if (s == AppLifecycleState.resumed && !_paused) { c.play(); }
  }

  /// نافذة المشغّلات حول الريل الحالي
  Set<int> get _window {
    final ahead = PlayerPrefs.dataSaver ? 1 : 2;
    return {for (int k = _i - 1; k <= _i + ahead; k++) if (k >= 0 && k < _l.length) k};
  }

  void _sync() {
    final w = _window;
    for (final k in _ctl.keys.where((k) => !w.contains(k)).toList()) {
      _ctl.remove(k)?.dispose();
    }
    // الحالي أولاً ثم التالي ثم البقية — كي لا يتنافس التحميل المسبق مع الريل المعروض
    final order = [_i, _i + 1, ...w.where((k) => k != _i && k != _i + 1)];
    for (final k in order) {
      if (w.contains(k) && !_ctl.containsKey(k) && !_bad.contains(k)) _make(k);
    }
    // تنزيل مسبق لريلين إضافيين بعد النافذة (ملفات فقط بلا مشغّل) ⇐ التمرير السريع يبقى سلساً
    if (!PlayerPrefs.dataSaver) {
      for (int k = _i + 3; k <= _i + 4 && k < _l.length; k++) {
        if (!_l[k].isHls) unawaited(ReelCache.fetch(_l[k].video));
      }
    }
    _ctl.forEach((k, c) {
      if (!c.value.isInitialized) return;
      if (k == _i) {
        c.setVolume(Reels.muted ? 0 : 1);
        if (!_paused) c.play();
        _attachTracker(c);
      } else {
        c.pause();
        if (c.value.position > Duration.zero) c.seekTo(Duration.zero);
      }
    });
  }

  // ★ v3.9.1: الريلز التالية تُنزَّل كاملة أولاً (كاش) ثم تُشغّل من الملف ⇐ بدء فوري بلا تقطيع
  final Set<int> _making = {};

  void _make(int k) {
    final r = _l[k];
    if (r.isHls) { _makeCtl(k, null); return; }
    if (!_making.add(k)) {
      // الحالي ما زال يُنزَّل في الخلفية ⇐ لا ننتظر: نشغّله من الشبكة فوراً (والملف يُحفظ للمرة القادمة)
      if (k == _i && !_ctl.containsKey(k)) _makeCtl(k, null);
      return;
    }
    () async {
      io.File? f = await ReelCache.cached(r.video);
      if (f == null && k != _i) f = await ReelCache.fetch(r.video);
      _making.remove(k);
      if (!mounted || _ctl.containsKey(k) || k >= _l.length || _l[k].id != r.id || !_window.contains(k) || _bad.contains(k)) return;
      _makeCtl(k, f);
    }();
  }

  void _makeCtl(int k, io.File? file) {
    final r = _l[k];
    final c = file != null
        ? VideoPlayerController.file(file, videoPlayerOptions: VideoPlayerOptions(mixWithOthers: false))
        : VideoPlayerController.networkUrl(
            Uri.parse(r.video),
            formatHint: r.isHls ? VideoFormat.hls : null,
            videoPlayerOptions: VideoPlayerOptions(mixWithOthers: false),
          );
    _ctl[k] = c;
    c.setLooping(true);
    c.initialize().then((_) {
      if (!mounted || _ctl[k] != c) return;
      c.setVolume(Reels.muted ? 0 : 1);
      if (k == _i && !_paused) c.play();
      if (k == _i) _attachTracker(c);
      setState(() {});
    }).catchError((Object e) {
      debugPrint('[reels] $k: $e');
      if (!mounted || _ctl[k] != c) return;
      _ctl.remove(k);
      c.dispose();
      setState(() => _bad.add(k));
      if (k == _i) _autoSkip();
    });
  }

  void _autoSkip() {
    _skipT?.cancel();
    _skipT = Timer(const Duration(milliseconds: 2200), () {
      if (mounted && _bad.contains(_i) && _i + 1 < _l.length) {
        _pc.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
      }
    });
  }

  // ── تتبّع المشاهدة: كم شوهد من الريل وكم مرة تكرر (يغذّي الخوارزمية) ──
  void _attachTracker(VideoPlayerController c) {
    if (_tracked == c) return;
    _tracked?.removeListener(_track);
    _tracked = c;
    _lastPos = Duration.zero;
    c.addListener(_track);
  }

  void _track() {
    final c = _tracked;
    if (c == null || !c.value.isInitialized) return;
    final pos = c.value.position, dur = c.value.duration;
    if (dur > Duration.zero && pos + const Duration(milliseconds: 900) < _lastPos &&
        _lastPos > dur - const Duration(milliseconds: 1500)) {
      _loops++;
      // ★ بعد تكرارين تلقائياً إلى الريل التالي — المشاهدة لا تتوقف (مثل ريلز فيسبوك)
      if (_loops >= 2 && !_paused && _i + 1 < _l.length && mounted) {
        _pc.nextPage(duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
      }
    }
    _lastPos = pos;
  }

  void _record() {
    if (_i < 0 || _i >= _l.length) return;
    final c = _ctl[_i];
    final watched = _watched + (_paused ? Duration.zero : DateTime.now().difference(_shownAt));
    Reels.watched(_l[_i], watched, c?.value.duration ?? Duration.zero, _loops);
  }

  void _onPage(int i) {
    _record();
    _shownAt = DateTime.now();
    _watched = Duration.zero;
    _loops = 0;
    if (i >= _l.length - 3) Reels.extend();   // ★ قائمة لا تنتهي
    setState(() { _i = i; _paused = false; });
    HapticFeedback.selectionClick();
    _sync();
    Reels.view(_l[i]);
    if (_bad.contains(i)) _autoSkip();
  }

  void _togglePause() {
    final c = _ctl[_i];
    if (c == null || !c.value.isInitialized) return;
    setState(() => _paused = !_paused);
    if (_paused) {
      _watched += DateTime.now().difference(_shownAt);
      c.pause();
    } else {
      _shownAt = DateTime.now();
      c.play();
    }
  }

  void _toggleMute() {
    Reels.setMuted(!Reels.muted);
    _ctl[_i]?.setVolume(Reels.muted ? 0 : 1);
    HapticFeedback.selectionClick();
    setState(() {});
  }

  Future<void> _openLink(Reel r) async {
    Reels.click(r);
    Sound.hapticM();
    final l = r.link.trim();
    // روابط داخلية: totv://subscribe · totv://sports · totv://home
    if (l.startsWith('totv://')) {
      final what = l.substring(7).toLowerCase();
      if (what.startsWith('subscribe')) { PayPlansSheet.show(context); return; }
      Navigator.of(context).popUntil((r) => r.isFirst);
      ShellNav.go(what.startsWith('sports') ? 3 : what.startsWith('movies') ? 1 : what.startsWith('series') ? 2 : 0);
      return;
    }
    _ctl[_i]?.pause();
    setState(() => _paused = true);
    try { await launchUrl(Uri.parse(l), mode: LaunchMode.externalApplication); } catch (_) {}
  }

  Future<void> _share(Reel r) async {
    Reels.shared(r);
    final app = kPlayer ? '' : (RC.updateUrl.isNotEmpty ? RC.updateUrl : RC.telegram);
    final t = '🎬 ${r.title}${r.hasLink && r.link.startsWith('http') ? '\n${r.link}' : ''}'
        '${app.isNotEmpty ? '\n\nشاهد المزيد على TOTV+: $app' : ''}';
    await Clipboard.setData(ClipboardData(text: t));
    HapticFeedback.mediumImpact();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating, backgroundColor: const Color(0xFF1C1C21),
      duration: const Duration(milliseconds: 1600),
      content: Text('نُسخ — الصقه لأصدقائك', textDirection: TextDirection.rtl,
          style: T.cairo(s: FS.sm, c: Colors.white, w: FontWeight.w700))));
  }

  void _setMode(String m) {
    if (m == Reels.mode) return;
    HapticFeedback.selectionClick();
    _record();
    _i = 0;
    _shownAt = DateTime.now(); _watched = Duration.zero; _loops = 0;
    Reels.setMode(m);
  }

  /// ضغط مطوّل = سرعة ×2 (مثل تيك توك) · رفع الإصبع = عودة للسرعة العادية
  void _speed(bool on) {
    final c = _ctl[_i];
    if (c == null || !c.value.isInitialized) return;
    c.setPlaybackSpeed(on ? 2.0 : 1.0);
    if (on) HapticFeedback.mediumImpact();
    setState(() => _fast = on);
  }
  bool _fast = false;

  /// ★ v3.9.1: الفيديو الأفقي بملء الشاشة (تدوير أفقي) بنفس المشغّل — يكمل من حيث توقف
  Future<void> _fullscreen(int k) async {
    final c = _ctl[k];
    if (c == null || !c.value.isInitialized) return;
    HapticFeedback.selectionClick();
    await Navigator.of(context).push(PageRouteBuilder(
      opaque: true, transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, __, ___) => _ReelFullPage(ctl: c, title: _l[k].title),
      transitionsBuilder: (_, a, __, ch) => FadeTransition(opacity: a, child: ch),
    ));
    if (!mounted) return;
    Orient.restore();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    if (!_paused) c.play();
  }

  Future<void> _advertise() async {
    _ctl[_i]?.pause();
    setState(() => _paused = true);
    Sound.hapticM();
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdvertisePage()));
    if (!mounted) return;
    setState(() => _paused = false);
    _ctl[_i]?.play();
  }

  Future<void> _publish() async {
    _ctl[_i]?.pause();
    setState(() => _paused = true);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const UploadReelsPage()));
    if (!mounted) return;
    setState(() => _paused = false);
    _ctl[_i]?.play();
    Reels.load(force: true);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          if (_l.isEmpty)
            Center(child: Reels.loading
                ? const CircularProgressIndicator(color: C.gold, strokeWidth: 2)
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.slow_motion_video_rounded, color: Colors.white24, size: 64),
                    const SizedBox(height: 12),
                    Text('لا توجد ريلز بعد', style: T.cairo(s: FS.lg, c: Colors.white70, w: FontWeight.w800)),
                    TextButton(onPressed: () => Reels.load(force: true),
                        child: Text('تحديث', style: T.cairo(s: FS.md, c: C.gold, w: FontWeight.w800))),
                  ]))
          else
            RefreshIndicator(
              color: C.gold, backgroundColor: Colors.black, edgeOffset: 90,
              onRefresh: () => Reels.load(force: true),
              child: PageView.builder(
                controller: _pc,
                scrollDirection: Axis.vertical,
                physics: const _ReelPhysics(),
                itemCount: _l.length,
                onPageChanged: _onPage,
                itemBuilder: (_, k) => _ReelView(
                  key: ValueKey('${k}_${_l[k].id}'),
                  reel: _l[k],
                  ctl: _ctl[k],
                  broken: _bad.contains(k),
                  active: k == _i,
                  paused: k == _i && _paused,
                  fast: k == _i && _fast,
                  bottomGap: widget.embedded ? 6 : 14,
                  onTap: _togglePause,
                  onLink: () => _openLink(_l[k]),
                  onShare: () => _share(_l[k]),
                  onMute: _toggleMute,
                  onSpeed: _speed,
                  onRetry: () { setState(() => _bad.remove(k)); _sync(); },
                  onFull: () => _fullscreen(k),
                ),
              ),
            ),
          // ── الشريط العلوي: «لك | الأحدث» بالمنتصف + نشر ريلز (لأصحاب الصلاحية) ──
          PositionedDirectional(
            top: 0, start: 0, end: 0,
            child: SafeArea(child: SizedBox(height: 52, child: Directionality(
              textDirection: TextDirection.rtl,
              child: Stack(alignment: Alignment.center, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  _modeTab('for', 'لك'),
                  Container(width: 1, height: 14, margin: const EdgeInsets.symmetric(horizontal: 14), color: Colors.white30),
                  _modeTab('new', 'الأحدث'),
                ]),
                PositionedDirectional(start: 4, child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (!widget.embedded) IconButton(onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 26)),
                  // ★ v3.9: «أعلن معنا» — طلب إعلان أو ترويج من داخل الريلز (ليس في وضع المشغّل)
                  if (!kPlayer) GestureDetector(
                    onTap: _advertise,
                    child: Container(
                      margin: EdgeInsetsDirectional.only(start: widget.embedded ? 6 : 0),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: Colors.black.withOpacity(0.25), borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white38)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.campaign_outlined, color: Colors.white, size: 16),
                        const SizedBox(width: 4),
                        Text('أعلن معنا', style: T.cairo(s: 12, w: FontWeight.w800, c: Colors.white)),
                      ]),
                    ),
                  ),
                ])),
                PositionedDirectional(end: 8, child: StaffGate(child: GestureDetector(
                  onTap: _publish,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.16), borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white38)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.add_rounded, color: Colors.white, size: 18),
                      const SizedBox(width: 2),
                      Text('نشر', style: T.cairo(s: 13, w: FontWeight.w900, c: Colors.white)),
                    ]),
                  ),
                ))),
              ]),
            ))),
          ),
          if (_l.length > 1) const _SwipeHint(),
        ]),
      ),
    );
  }

  Widget _modeTab(String m, String t) {
    final on = Reels.mode == m;
    return GestureDetector(
      onTap: () => _setMode(m),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 180),
          style: T.cairo(s: on ? 18 : 16.5, w: FontWeight.w900, c: on ? Colors.white : Colors.white60)
              .copyWith(shadows: const [Shadow(color: Colors.black54, blurRadius: 8)]),
          child: Text(t),
        ),
        AnimatedContainer(duration: const Duration(milliseconds: 180), margin: const EdgeInsets.only(top: 3),
            width: on ? 22 : 0, height: 2.6,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2))),
      ]),
    );
  }
}

/// تمرير بإحساس تيك توك: يكفي سحب قصير وسريع للانتقال
class _ReelPhysics extends ScrollPhysics {
  const _ReelPhysics({super.parent});
  @override
  _ReelPhysics applyTo(ScrollPhysics? ancestor) => _ReelPhysics(parent: buildParent(ancestor));
  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(mass: 0.5, stiffness: 170, ratio: 1.0);
  @override
  double get minFlingVelocity => 60;
  @override
  double get dragStartDistanceMotionThreshold => 2.0;
}

/// تلميح «اسحب للأعلى» أول مرة فقط
class _SwipeHint extends StatefulWidget {
  const _SwipeHint();
  @override State<_SwipeHint> createState() => _SwipeHintState();
}

class _SwipeHintState extends State<_SwipeHint> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  bool _show = false;
  @override
  void initState() {
    super.initState();
    SPref.i.then((p) {
      if (p.getBool('reels_hint_v1') == true || !mounted) return;
      setState(() => _show = true);
      p.setBool('reels_hint_v1', true);
      Future.delayed(const Duration(seconds: 4), () { if (mounted) setState(() => _show = false); });
    });
  }
  @override
  void dispose() { _a.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => IgnorePointer(child: AnimatedOpacity(
    opacity: _show ? 1 : 0, duration: const Duration(milliseconds: 400),
    child: Center(child: AnimatedBuilder(animation: _a, builder: (_, __) => Transform.translate(
      offset: Offset(0, 30 - _a.value * 60),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.keyboard_double_arrow_up_rounded, color: Colors.white, size: 54),
        Text('اسحب للأعلى للمزيد', style: T.cairo(s: 16, w: FontWeight.w900, c: Colors.white)
            .copyWith(shadows: const [Shadow(color: Colors.black, blurRadius: 10)])),
      ]),
    ))),
  ));
}

// ── ريل واحد (بأسلوب تيك توك) ─────────────────────────────────────────
class _ReelView extends StatefulWidget {
  final Reel reel;
  final VideoPlayerController? ctl;
  final bool broken, active, paused, fast;
  final double bottomGap;
  final VoidCallback onTap, onLink, onShare, onMute, onRetry;
  final VoidCallback? onFull;
  final void Function(bool) onSpeed;
  const _ReelView({super.key, required this.reel, required this.ctl, required this.broken, required this.active,
      required this.paused, required this.fast, required this.bottomGap, required this.onTap, required this.onLink,
      required this.onShare, required this.onMute, required this.onSpeed, required this.onRetry, this.onFull});
  @override
  State<_ReelView> createState() => _ReelViewState();
}

class _ReelViewState extends State<_ReelView> with TickerProviderStateMixin {
  late final AnimationController _disc = AnimationController(vsync: this, duration: const Duration(seconds: 6));
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));
  final List<(Offset, double, AnimationController)> _hearts = [];
  bool _expanded = false, _scrub = false;
  double _scrubAt = 0;
  late bool _liked = Reels.liked(widget.reel);
  late int _likes = widget.reel.likes;
  Offset _tapAt = Offset.zero;

  @override
  void didUpdateWidget(covariant _ReelView old) {
    super.didUpdateWidget(old);
    final spin = widget.active && !widget.paused;
    if (spin && !_disc.isAnimating) { _disc.repeat(); } else if (!spin && _disc.isAnimating) { _disc.stop(); }
  }

  @override
  void initState() {
    super.initState();
    if (widget.active && !widget.paused) _disc.repeat();
  }

  @override
  void dispose() {
    _disc.dispose(); _pop.dispose();
    for (final h in _hearts) { h.$3.dispose(); }
    super.dispose();
  }

  Future<void> _like({bool burst = false}) async {
    if (burst) {
      // قلب حيث ضغط الإصبع بزاوية عشوائية (مثل تيك توك)
      final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 850));
      final h = (_tapAt, (math.Random().nextDouble() - 0.5) * 0.6, c);
      setState(() => _hearts.add(h));
      c.forward().then((_) { if (mounted) setState(() => _hearts.remove(h)); c.dispose(); });
      if (_liked) { HapticFeedback.lightImpact(); return; }
    }
    HapticFeedback.lightImpact();
    _pop.forward(from: 0);
    final on = await Reels.toggleLike(widget.reel);
    if (mounted) setState(() { _liked = on; _likes += on ? 1 : -1; if (_likes < 0) _likes = 0; });
  }

  String _n(int v) => v >= 1000000 ? '${(v / 1000000).toStringAsFixed(1)}M'
      : v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}K' : '$v';
  String _t(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  static const _shadow = [Shadow(color: Colors.black54, blurRadius: 8)];

  @override
  Widget build(BuildContext context) {
    final r = widget.reel;
    final c = widget.ctl;
    final ready = c != null && c.value.isInitialized;
    final bottom = MediaQuery.of(context).padding.bottom + widget.bottomGap;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onDoubleTapDown: (d) => _tapAt = d.localPosition,
      onDoubleTap: () => _like(burst: true),
      onLongPressStart: (_) => widget.onSpeed(true),
      onLongPressEnd: (_) => widget.onSpeed(false),
      child: Stack(fit: StackFit.expand, children: [
        // ★ v3.9.1 بأسلوب تيك توك/إنستغرام: خلفية سوداء صافية والفيديو كاملاً بلا قصّ أي إطار
        //   (يملأ الشاشة فقط إن كان القصّ أقل من 6%) · الفيديو الأفقي له زر «ملء الشاشة»
        const ColoredBox(color: Colors.black),
        LayoutBuilder(builder: (_, box) {
          final sa = box.maxHeight > 0 ? box.maxWidth / box.maxHeight : 0.5;
          if (!ready) {
            return r.poster.isEmpty ? const SizedBox.shrink() : CachedNetworkImage(imageUrl: r.poster, fit: BoxFit.contain,
                width: box.maxWidth, height: box.maxHeight, fadeInDuration: Duration.zero,
                placeholder: (_, __) => const SizedBox.shrink(), errorWidget: (_, __, ___) => const SizedBox.shrink());
          }
          final va = c!.value.aspectRatio > 0 ? c.value.aspectRatio : 9 / 16;
          final crop = va > sa ? 1 - sa / va : 1 - va / sa;
          if (crop < 0.06) {
            return FitVideo(c);
          }
          final vh = box.maxWidth / va;
          return Stack(fit: StackFit.expand, children: [
            Center(child: AspectRatio(aspectRatio: va, child: VideoPlayer(c))),
            if (va > 1.05 && widget.onFull != null) Positioned(
              top: math.min(box.maxHeight - 120, (box.maxHeight + vh) / 2 + 16), left: 0, right: 0,
              child: Center(child: GestureDetector(
                onTap: widget.onFull,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.14), borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: Colors.white24)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.fullscreen_rounded, color: Colors.white, size: 20),
                    const SizedBox(width: 6),
                    Text('ملء الشاشة', style: T.cairo(s: 13, w: FontWeight.w800, c: Colors.white)),
                  ]),
                ),
              )),
            ),
          ]);
        }),
        // تدرّجات للقراءة
        const IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Color(0x66000000), Color(0x00000000), Color(0x00000000), Color(0xB3000000)],
          stops: [0, .16, .6, 1],
        )))),
        // تحميل (خط متحرك رفيع بدل دائرة كبيرة — مثل تيك توك)
        if (!widget.broken && widget.active && (!ready || (c!.value.isBuffering && !widget.paused)))
          Positioned(left: 0, right: 0, bottom: bottom, child: const LinearProgressIndicator(
              minHeight: 2, color: Colors.white70, backgroundColor: Colors.transparent)),
        if (widget.broken)
          Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.wifi_off_rounded, color: Colors.white54, size: 40),
            const SizedBox(height: 8),
            Text('تعذّر تشغيل هذا الريل', style: T.cairo(s: FS.md, c: Colors.white70, w: FontWeight.w700)),
            TextButton(onPressed: widget.onRetry,
                child: Text('إعادة المحاولة', style: T.cairo(s: FS.md, c: C.gold, w: FontWeight.w800))),
          ])),
        // إيقاف مؤقت
        if (widget.paused)
          IgnorePointer(child: Center(child: Icon(Icons.play_arrow_rounded, color: Colors.white.withOpacity(0.75), size: 90,
              shadows: const [Shadow(color: Colors.black38, blurRadius: 20)]))),
        // سرعة ×2
        if (widget.fast)
          PositionedDirectional(top: MediaQuery.of(context).padding.top + 64, start: 0, end: 0, child: Center(child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.fast_forward_rounded, color: Colors.white, size: 18),
              Text(' سرعة ×2', style: T.cairo(s: 13, w: FontWeight.w900, c: Colors.white)),
            ]),
          ))),
        // قلوب الضغطتين حيث الإصبع
        for (final h in _hearts) AnimatedBuilder(
          animation: h.$3,
          builder: (_, __) {
            final t = h.$3.value;
            final scale = t < .25 ? Curves.easeOutBack.transform(t / .25) * 1.2 : 1.2 - (t - .25) * .3;
            return Positioned(left: h.$1.dx - 55, top: h.$1.dy - 55 - t * 60, child: IgnorePointer(child: Opacity(
              opacity: t < .65 ? 1 : (1 - (t - .65) / .35),
              child: Transform.rotate(angle: h.$2, child: Transform.scale(scale: scale,
                  child: const Icon(Icons.favorite_rounded, color: Color(0xFFFF2D55), size: 110,
                      shadows: [Shadow(color: Colors.black38, blurRadius: 18)]))),
            )));
          },
        ),
        // ── العمود الجانبي ──
        PositionedDirectional(
          end: 8, bottom: bottom + 26,
          child: Column(children: [
            _avatar(),
            const SizedBox(height: 22),
            AnimatedBuilder(animation: _pop, builder: (_, child) => Transform.scale(
                scale: 1 + math.sin(_pop.value * math.pi) * 0.35, child: child),
              child: _side(Icons.favorite_rounded, 'إعجاب', () => _like(),
                  color: _liked ? const Color(0xFFFF2D55) : Colors.white)),
            // ★ v3.9.2: لا أرقام للمستخدمين — إعجاب ومشاركة فقط (الأرقام الدقيقة للإدارة وللمعلن في «إعلاناتي»)
            _side(Icons.reply_rounded, 'مشاركة', widget.onShare, flip: true),
            _side(Reels.muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, Reels.muted ? 'صامت' : 'صوت', widget.onMute),
            // ★ وضع المشغّل: إبلاغ · إخفاء · حظر (متطلبات آبل للمحتوى المنشور)
            if (kPlayer && !widget.reel.sponsored)
              _side(Icons.more_horiz_rounded, 'المزيد', () => ReelModeration.show(context, widget.reel)),
            const SizedBox(height: 4),
            _discView(r),
          ]),
        ),
        // ── المعلومات ──
        PositionedDirectional(
          start: 12, end: 80, bottom: bottom + 18,
          child: Directionality(textDirection: TextDirection.rtl, child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min,
            children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(r.isAd && r.brand.isNotEmpty ? r.brand : '@TOTV+', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: T.cairo(s: 16.5, w: FontWeight.w900, c: Colors.white).copyWith(shadows: _shadow))),
                const SizedBox(width: 4),
                if (!r.isAd || r.brand.isEmpty) const Icon(Icons.verified_rounded, color: Color(0xFF20D5EC), size: 16),
                if (r.created != null) Text('  ·  ${_ago(r.created!)}',
                    style: T.cairo(s: 12.5, w: FontWeight.w600, c: Colors.white70).copyWith(shadows: _shadow)),
              ]),
              if (r.sponsored) Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(3)),
                child: Text(r.cid > 0 ? 'ممول · إعلان' : 'ممول', style: T.cairo(s: 11, w: FontWeight.w800, c: Colors.white)),
              ),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () => setState(() => _expanded = !_expanded),
                child: Text.rich(TextSpan(children: [
                  if (r.title.isNotEmpty) TextSpan(text: r.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                  if (r.desc.isNotEmpty) TextSpan(text: '  ${r.desc}'),
                  if (r.tags.isNotEmpty) TextSpan(text: '  ${r.tags.take(4).map((t) => '#$t').join(' ')}',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ]), maxLines: _expanded ? 10 : 2, overflow: TextOverflow.ellipsis,
                    style: T.cairo(s: 14, w: FontWeight.w500, c: Colors.white, h: 1.45).copyWith(shadows: _shadow)),
              ),
              if (!_expanded && (r.desc.length + r.title.length) > 70) GestureDetector(
                onTap: () => setState(() => _expanded = true),
                child: Text('المزيد', style: T.cairo(s: 13, w: FontWeight.w900, c: Colors.white70)),
              ),
              if (r.hasLink && r.isAd) Padding(
                padding: const EdgeInsets.only(top: 10),
                child: GestureDetector(
                  onTap: widget.onLink,
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: r.sponsored || r.link.startsWith('totv://subscribe') ? C.gold : Colors.white.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(6)),
                    child: Row(children: [
                      Icon(AdCta.iconFor(r.cta, r.link),
                          size: 18, color: r.sponsored || r.link.startsWith('totv://subscribe') ? Colors.black : Colors.white),
                      const SizedBox(width: 8),
                      Expanded(child: Text(r.linkLabel.isNotEmpty ? r.linkLabel : 'اعرف المزيد',
                          style: T.cairo(s: 14, w: FontWeight.w900,
                              c: r.sponsored || r.link.startsWith('totv://subscribe') ? Colors.black : Colors.white))),
                      Icon(Icons.chevron_left_rounded,
                          color: r.sponsored || r.link.startsWith('totv://subscribe') ? Colors.black : Colors.white),
                    ]),
                  ),
                ),
              ),
            ],
          )),
        ),
        // ── شريط التقدّم: رفيع، ويكبر عند السحب مع الوقت ──
        if (ready && widget.active) Positioned(
          left: 0, right: 0, bottom: bottom - 10,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (d) => setState(() { _scrub = true; _scrubAt = _frac(d.localPosition.dx, context); }),
            onHorizontalDragUpdate: (d) => setState(() => _scrubAt = _frac(d.localPosition.dx, context)),
            onHorizontalDragEnd: (_) {
              c!.seekTo(c.value.duration * _scrubAt);
              setState(() => _scrub = false);
            },
            child: SizedBox(height: 26, child: Stack(alignment: Alignment.bottomCenter, children: [
              if (_scrub) Positioned(bottom: 40, child: Text(
                  '${_t(c!.value.duration * _scrubAt)} / ${_t(c.value.duration)}', textDirection: TextDirection.ltr,
                  style: T.cairo(s: 22, w: FontWeight.w900, c: Colors.white).copyWith(shadows: _shadow))),
              ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: c!,
                builder: (_, v, __) {
                  final d = v.duration.inMilliseconds;
                  final f = _scrub ? _scrubAt : (d > 0 ? v.position.inMilliseconds / d : 0.0);
                  return Directionality(textDirection: TextDirection.ltr, child: Container(
                    height: _scrub ? 6 : 2.2,
                    color: Colors.white24,
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(widthFactor: f.clamp(0.0, 1.0),
                        child: Container(color: _scrub ? Colors.white : Colors.white70)),
                  ));
                },
              ),
            ])),
          ),
        ),
      ]),
    );
  }

  double _frac(double x, BuildContext ctx) => (x / MediaQuery.of(ctx).size.width).clamp(0.0, 1.0);

  String _ago(DateTime d) {
    final m = DateTime.now().difference(d).inMinutes;
    if (m < 60) return m <= 1 ? 'الآن' : 'منذ $m د';
    if (m < 1440) return 'منذ ${m ~/ 60} س';
    if (m < 43200) return 'منذ ${m ~/ 1440} يوم';
    return '${d.year}/${d.month}/${d.day}';
  }

  Widget _avatar() => Container(
    width: 48, height: 48,
    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.6),
        gradient: const LinearGradient(colors: [Color(0xFFFFD54F), Color(0xFFB8860B)])),
    alignment: Alignment.center,
    child: Text('T+', style: T.cairo(s: 17, w: FontWeight.w900, c: Colors.black)),
  );

  Widget _discView(Reel r) => RotationTransition(
    turns: _disc,
    child: Container(
      width: 44, height: 44,
      padding: const EdgeInsets.all(9),
      decoration: const BoxDecoration(shape: BoxShape.circle,
          gradient: SweepGradient(colors: [Color(0xFF222222), Color(0xFF444444), Color(0xFF222222)])),
      child: ClipOval(child: r.poster.isEmpty
          ? const ColoredBox(color: C.gold)
          : CachedNetworkImage(imageUrl: r.poster, fit: BoxFit.cover, memCacheWidth: 80,
              errorWidget: (_, __, ___) => const ColoredBox(color: C.gold))),
    ),
  );

  Widget _side(IconData i, String label, VoidCallback? f, {Color color = Colors.white, bool flip = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: GestureDetector(
      onTap: f,
      child: Column(children: [
        Transform(alignment: Alignment.center, transform: Matrix4.rotationY(flip ? math.pi : 0),
            child: Icon(i, color: color, size: 36, shadows: const [Shadow(color: Colors.black45, blurRadius: 10)])),
        const SizedBox(height: 1),
        if (label.isNotEmpty) Text(label, style: T.cairo(s: 12.5, w: FontWeight.w800, c: Colors.white).copyWith(shadows: _shadow)),
      ]),
    ),
  );
}

// ── شريط الريلز في الرئيسية ───────────────────────────────────────────
class ReelsStrip extends StatefulWidget {
  const ReelsStrip({super.key});
  @override
  State<ReelsStrip> createState() => _ReelsStripState();
}

class _ReelsStripState extends State<ReelsStrip> {
  @override
  void initState() { super.initState(); Reels.rev.addListener(_r); Reels.load(); }
  @override
  void dispose() { Reels.rev.removeListener(_r); super.dispose(); }
  void _r() { if (mounted) setState(() {}); }

  @override
  Widget build(BuildContext context) {
    if (!Reels.enabled || Reels.list.isEmpty) return const SizedBox.shrink();
    final l = Reels.list.take(15).toList();
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
          child: Row(children: [
            const Icon(Icons.slow_motion_video_rounded, color: C.gold, size: 22),
            const SizedBox(width: 6),
            Expanded(child: Text(Reels.title, style: T.cairo(s: 21, w: FontWeight.w800, c: Colors.white))),
            GestureDetector(onTap: () => ReelsPage.open(context),
                child: Text('شاهد الكل', style: T.cairo(s: FS.sm, w: FontWeight.w700, c: C.gold))),
          ]),
        ),
        SizedBox(
          height: 200,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            physics: const BouncingScrollPhysics(),
            itemCount: l.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final r = l[i];
              return GestureDetector(
                onTap: () => ReelsPage.open(context, start: i),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(width: 118, child: Stack(fit: StackFit.expand, children: [
                    r.poster.isEmpty
                        ? const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                            colors: [Color(0xFF2A2412), Color(0xFF0E0E13)],
                            begin: Alignment.topCenter, end: Alignment.bottomCenter)))
                        : CachedNetworkImage(imageUrl: r.poster, fit: BoxFit.cover, memCacheWidth: 300,
                            placeholder: (_, __) => const ColoredBox(color: Color(0xFF141417)),
                            errorWidget: (_, __, ___) => const ColoredBox(color: Color(0xFF141417))),
                    const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                      begin: Alignment.topCenter, end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0xCC000000)], stops: [.45, 1]))),
                    const Center(child: Icon(Icons.play_circle_outline_rounded, color: Colors.white70, size: 34)),
                    if (r.sponsored) PositionedDirectional(top: 6, start: 6, child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(4)),
                      child: Text('إعلان', style: T.cairo(s: 10, w: FontWeight.w800, c: Colors.white)))),
                    PositionedDirectional(start: 8, end: 8, bottom: 8, child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: T.cairo(s: 12.5, w: FontWeight.w800, c: Colors.white, h: 1.3)),
                        if (r.views > 0) Row(children: [
                          const Icon(Icons.play_arrow_rounded, color: Colors.white70, size: 14),
                          Text(r.views >= 1000 ? '${(r.views / 1000).toStringAsFixed(1)}K' : '${r.views}',
                              style: T.cairo(s: 11, c: Colors.white70, w: FontWeight.w700)),
                        ]),
                      ])),
                  ])),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// تبويب «ريلز» في الشريط السفلي — يُبنى فقط حين يكون ظاهراً
/// (الخروج منه يحرّر كل المشغّلات ⇐ لا صوت ولا استهلاك في الخلفية)
class ReelsTab extends StatelessWidget {
  static const index = 6;
  const ReelsTab({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: kShellTab,
    builder: (_, t, __) => t == index ? const ReelsPage(embedded: true) : const ColoredBox(color: Colors.black),
  );
}


/// فيديو الريل الأفقي بملء الشاشة — نفس المشغّل (لا تحميل جديد)
class _ReelFullPage extends StatefulWidget {
  final VideoPlayerController ctl;
  final String title;
  const _ReelFullPage({required this.ctl, required this.title});
  @override State<_ReelFullPage> createState() => _ReelFullPageState();
}

class _ReelFullPageState extends State<_ReelFullPage> {
  bool _ui = true;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    widget.ctl.play();
    _arm();
  }

  void _arm() { _hide?.cancel(); _hide = Timer(const Duration(seconds: 3), () { if (mounted) setState(() => _ui = false); }); }

  @override
  void dispose() {
    _hide?.cancel();
    Orient.restore();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.ctl;
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () { setState(() => _ui = !_ui); if (_ui) _arm(); },
        onDoubleTap: () { c.value.isPlaying ? c.pause() : c.play(); setState(() {}); _arm(); },
        child: Stack(fit: StackFit.expand, children: [
          Center(child: AspectRatio(aspectRatio: c.value.aspectRatio > 0 ? c.value.aspectRatio : 16 / 9, child: VideoPlayer(c))),
          AnimatedOpacity(
            opacity: _ui ? 1 : 0, duration: const Duration(milliseconds: 200),
            child: IgnorePointer(ignoring: !_ui, child: Stack(children: [
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Color(0x99000000), Color(0x00000000), Color(0x00000000), Color(0x99000000)])), child: SizedBox.expand()),
              SafeArea(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), child: Column(children: [
                Directionality(textDirection: TextDirection.rtl, child: Row(children: [
                  IconButton(onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.fullscreen_exit_rounded, color: Colors.white, size: 30)),
                  Expanded(child: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: T.cairo(s: 15, w: FontWeight.w800, c: Colors.white))),
                ])),
                const Spacer(),
                Center(child: GestureDetector(
                  onTap: () { c.value.isPlaying ? c.pause() : c.play(); setState(() {}); _arm(); },
                  child: Icon(c.value.isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                      color: Colors.white, size: 64))),
                const Spacer(),
                VideoProgressIndicator(c, allowScrubbing: true, padding: const EdgeInsets.symmetric(vertical: 10),
                    colors: const VideoProgressColors(playedColor: Colors.white, bufferedColor: Colors.white30, backgroundColor: Colors.white12)),
              ]))),
            ])),
          ),
        ]),
      ),
    );
  }
}
