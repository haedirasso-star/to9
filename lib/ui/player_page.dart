part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  المشغّل الاحترافي
//  • محاولات تلقائية: الصيغة المفضلة ⇐ الصيغة الأخرى ⇐ المحرك الآخر (بلا تدخل المستخدم)
//  • مباشر: التنقل بين القنوات + قائمة القنوات + الدليل (الآن/التالي)
//  • أفلام/حلقات: استكمال من حيث توقفت، ±10 ثوانٍ، السرعة، الحلقة التالية تلقائياً
//  • مسارات الصوت والترجمة والجودة (libmpv) · ملء الشاشة/احتواء/تمديد · قفل الشاشة
// ════════════════════════════════════════════════════════════════════
class PlayerPage extends StatefulWidget {
  final String kind;   // live | movie | episode
  final Map<String, dynamic> item;
  final List<Map<String, dynamic>>? playlist;   // قنوات (مباشر)
  final Map<String, dynamic>? series;
  final List<Map<String, dynamic>>? episodes;
  final Duration start;

  const PlayerPage.live(this.item, {super.key, this.playlist})
      : kind = 'live', series = null, episodes = null, start = Duration.zero;
  const PlayerPage.movie(this.item, {super.key, this.start = Duration.zero})
      : kind = 'movie', playlist = null, series = null, episodes = null;
  const PlayerPage.episode(this.item, {super.key, this.series, this.episodes, this.start = Duration.zero})
      : kind = 'episode', playlist = null;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> with WidgetsBindingObserver {
  PlayerEngine? _e;
  late Map<String, dynamic> _item = widget.item;
  List<(String, EngineKind)> _tries = [];
  int _try = 0, _gen = 0;
  Duration _pos = Duration.zero, _dur = Duration.zero, _buf = Duration.zero;
  bool _playing = false, _buffering = true, _started = false, _ui = true, _locked = false;
  String _err = '';
  BoxFit _fit = BoxFit.contain;
  double _rate = 1;
  Timer? _hide, _saveT, _watchdog;
  int _nextIn = 0;
  Timer? _nextT;
  String _epgNow = '', _epgNext = '';
  String? _seekHint;
  Timer? _seekHintT;

  bool get _live => widget.kind == 'live';
  String get _title {
    if (widget.kind == 'episode') {
      final s = widget.series == null ? '' : XItem.name(widget.series!);
      final n = XItem.s(_item, 'episode_num');
      final se = XItem.s(_item, 'season');
      return [if (s.isNotEmpty) s, if (se.isNotEmpty || n.isNotEmpty) 'م$se · ح$n'].join(' — ');
    }
    return XItem.name(_item);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    }
    WakelockPlus.enable().catchError((_) {});
    _begin(_item, start: widget.start);
    _saveT = Timer.periodic(const Duration(seconds: 5), (_) => _save());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _save();
    _gen++;
    for (final t in [_hide, _saveT, _watchdog, _nextT, _seekHintT]) { t?.cancel(); }
    _e?.dispose();
    WakelockPlus.disable().catchError((_) {});
    if (!kIsWeb) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) { _save(); _e?.pause(); }
  }

  // ── التشغيل والمحاولات ──
  List<String> _urls(Map<String, dynamic> it) => switch (widget.kind) {
        'live' => Xt.liveUrls(it),
        'episode' => [Xt.episodeUrl(it)],
        _ => [Xt.movieUrl(it)],
      };

  void _begin(Map<String, dynamic> it, {Duration start = Duration.zero}) {
    _item = it;
    _err = ''; _started = false; _buffering = true; _pos = start; _dur = Duration.zero; _nextIn = 0;
    _nextT?.cancel();
    final urls = _urls(it);
    final tries = <(String, EngineKind)>[];
    for (final u in urls) {
      final k = engineFor(u);
      tries.add((u, k));
      if (!kIsWeb) tries.add((u, k == EngineKind.native ? EngineKind.mpv : EngineKind.native));
    }
    // mpv أولاً للصيغ التي لا يشغّلها مشغّل آبل، ولا نكرر نفس المحاولة
    final seen = <String>{};
    _tries = [for (final t in tries) if (seen.add('${t.$1}|${t.$2}')) t];
    _try = 0;
    setState(() {});
    _attempt(start);
    if (_live) _loadEpg();
    _showUi();
  }

  Future<void> _attempt(Duration start) async {
    final gen = ++_gen;
    if (_try >= _tries.length) {
      setState(() { _err = _live ? 'تعذّر تشغيل القناة — قد تكون متوقفة عند المزوّد' : 'تعذّر تشغيل هذا المحتوى من السيرفر'; _buffering = false; });
      return;
    }
    final (url, kind) = _tries[_try];
    final t = _try;
    var e = _e;
    if (e == null || e.kind != kind) {
      final old = e;
      e = PlayerEngine.create(kind, title: _title, live: _live);
      _e = e;
      await old?.dispose();
      await e.init();
      if (gen != _gen || !mounted) return;
      _wire(e);
    }
    _watchdog?.cancel();
    _watchdog = Timer(Duration(seconds: _live ? 15 : 25), () {
      if (gen == _gen && !_started && mounted) _fail(t, 'timeout');
    });
    try {
      await e.open(url, start: start > Duration.zero ? start : null, live: _live);
      if (_rate != 1 && !_live) await e.setRate(_rate);
    } catch (err) {
      if (gen == _gen) _fail(t, '$err');
    }
    if (mounted) setState(() {});
  }

  void _fail(int t, String why) {
    if (!mounted || _err.isNotEmpty || t != _try) return;
    debugPrint('[player] attempt $_try failed: $why');
    _try++;
    _attempt(_pos);
  }

  void _wire(PlayerEngine e) {
    e.onPlaying = (v) { if (mounted) setState(() => _playing = v); };
    e.onBuffering = (v) { if (mounted) setState(() => _buffering = v); };
    e.onPosition = (v) {
      if (!mounted) return;
      _pos = v;
      if (!_live && widget.kind == 'episode' && _dur > Duration.zero && _nextIn == 0 && _dur - v < const Duration(seconds: 25) && _next != null) {
        _offerNext();
      }
      setState(() {});
    };
    e.onDuration = (v) { if (mounted) setState(() => _dur = v); };
    e.onBuffer = (v) => _buf = v;
    e.onFirstFrame = () { if (mounted) setState(() { _started = true; _buffering = false; _err = ''; }); _watchdog?.cancel(); };
    e.onSurface = () { if (mounted) setState(() {}); };
    e.onTracks = () { if (mounted) setState(() {}); };
    e.onCompleted = () {
      if (widget.kind == 'episode' && _next != null) { _goNext(); }
      else if (!_live) { _save(done: true); }
    };
    e.onError = (msg) {
      if (!mounted) return;
      if (!_started) { _fail(_try, msg); }
      else if (_live) { _try = 0; _attempt(Duration.zero); }   // بث انقطع أثناء التشغيل ⇐ إعادة اتصال
    };
  }

  void _save({bool done = false}) {
    if (_live || _dur <= Duration.zero) return;
    final id = XItem.idOf(_item, widget.kind == 'episode' ? 'episode' : 'movie');
    History.save(type: widget.kind == 'episode' ? 'episode' : 'movie', id: id, item: _item,
        pos: done ? _dur.inSeconds : _pos.inSeconds, dur: _dur.inSeconds, series: widget.series);
  }

  // ── الحلقة التالية ──
  Map<String, dynamic>? get _next {
    final l = widget.episodes;
    if (l == null) return null;
    final i = l.indexWhere((e) => XItem.s(e, 'id') == XItem.s(_item, 'id'));
    return i >= 0 && i + 1 < l.length ? l[i + 1] : null;
  }

  void _offerNext() {
    _nextIn = 10;
    _nextT?.cancel();
    _nextT = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _nextIn--);
      if (_nextIn <= 0) { t.cancel(); _goNext(); }
    });
  }

  void _goNext() {
    final n = _next;
    if (n == null) return;
    _save(done: true);
    _nextT?.cancel();
    _begin(n, start: Duration(seconds: History.posOf('episode', XItem.s(n, 'id'))));
  }

  // ── المباشر ──
  void _zap(int d) {
    final l = widget.playlist;
    if (l == null || l.isEmpty) return;
    var i = l.indexWhere((e) => XItem.s(e, 'stream_id') == XItem.s(_item, 'stream_id'));
    i = (i + d) % l.length;
    if (i < 0) i += l.length;
    HapticFeedback.selectionClick();
    _begin(l[i]);
  }

  Future<void> _loadEpg() async {
    _epgNow = ''; _epgNext = '';
    final id = XItem.s(_item, 'stream_id');
    final l = await Xt.shortEpg(id);
    if (!mounted || XItem.s(_item, 'stream_id') != id) return;
    final now = DateTime.now();
    final cur = l.where((e) => e.$2 != null && e.$3 != null && !now.isBefore(e.$2!) && now.isBefore(e.$3!)).firstOrNull;
    final nxt = l.where((e) => e.$2 != null && now.isBefore(e.$2!)).firstOrNull;
    setState(() { _epgNow = cur?.$1 ?? (l.isNotEmpty ? l.first.$1 : ''); _epgNext = nxt?.$1 ?? ''; });
  }

  // ── الواجهة ──
  void _showUi() {
    _hide?.cancel();
    if (!_ui) setState(() => _ui = true);
    _hide = Timer(const Duration(seconds: 4), () { if (mounted && _playing) setState(() => _ui = false); });
  }

  void _toggleUi() {
    if (_ui) { _hide?.cancel(); setState(() => _ui = false); } else { _showUi(); }
  }

  void _seekBy(int s) {
    if (_live || _e == null) return;
    final t = Duration(seconds: (_pos.inSeconds + s).clamp(0, math.max(0, _dur.inSeconds - 1)));
    _e!.seek(t);
    HapticFeedback.lightImpact();
    _seekHintT?.cancel();
    setState(() => _seekHint = s > 0 ? '+$s ث' : '$s ث');
    _seekHintT = Timer(const Duration(milliseconds: 700), () { if (mounted) setState(() => _seekHint = null); });
    _showUi();
  }

  String _fmt(Duration d) {
    final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  @override
  Widget build(BuildContext context) {
    final e = _e;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Directionality(
        textDirection: TextDirection.ltr,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _locked ? () => _showUi() : _toggleUi,
          onDoubleTapDown: _live || _locked ? null : (d) {
            final w = MediaQuery.of(context).size.width;
            _seekBy(d.localPosition.dx < w / 2 ? -10 : 10);
          },
          onDoubleTap: _live || _locked ? null : () {},
          onVerticalDragEnd: _live && !_locked ? (d) { if ((d.primaryVelocity ?? 0).abs() > 300) _zap((d.primaryVelocity ?? 0) < 0 ? 1 : -1); } : null,
          child: Stack(fit: StackFit.expand, children: [
            if (e != null) Positioned.fill(child: e.view(fit: _fit)),
            if ((_buffering || !_started) && _err.isEmpty) const Center(child: SizedBox(width: 46, height: 46,
                child: CircularProgressIndicator(strokeWidth: 3, color: C.gold))),
            if (_seekHint != null) Center(child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(R.md)),
              child: Text(_seekHint!, style: T.cairo(s: FS.xl, w: FontWeight.w900)),
            )),
            if (_err.isNotEmpty) _errorView(),
            AnimatedOpacity(
              opacity: _ui ? 1 : 0,
              duration: const Duration(milliseconds: 220),
              child: IgnorePointer(ignoring: !_ui, child: _locked ? _lockedUi() : _controls()),
            ),
            if (_nextIn > 0 && _next != null) Positioned(right: 24, bottom: 90, child: _nextCard()),
          ]),
        ),
      ),
    );
  }

  Widget _errorView() => Center(child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.error_outline_rounded, color: C.red, size: 44),
          const SizedBox(height: 10),
          Text(_err, textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: T.cairo(s: FS.lg, w: FontWeight.w700)),
          const SizedBox(height: 16),
          Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: 160, child: GoldButton(label: 'إعادة المحاولة', icon: Icons.refresh_rounded, onTap: () => _begin(_item, start: _pos))),
            if (_live && (widget.playlist?.length ?? 0) > 1) ...[
              const SizedBox(width: 10),
              SizedBox(width: 150, child: _ghost(Icons.skip_next_rounded, 'القناة التالية', () => _zap(1))),
            ],
          ]),
        ]),
      ));

  Widget _lockedUi() => Positioned.fill(child: Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(left: 24),
          child: _circle(Icons.lock_rounded, () { setState(() => _locked = false); _showUi(); }, size: 52),
        ),
      ));

  Widget _controls() {
    final pad = MediaQuery.of(context).padding;
    final e = _e;
    return Stack(fit: StackFit.expand, children: [
      const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
          stops: [0, .22, .7, 1], colors: [Color(0xB3000000), Colors.transparent, Colors.transparent, Color(0xCC000000)]))),
      // الشريط العلوي
      Positioned(top: pad.top + 8, left: pad.left + 12, right: pad.right + 12, child: Row(children: [
        _circle(Icons.arrow_back_ios_new_rounded, () => Navigator.of(context).maybePop()),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_title, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.rtl,
              style: T.cairo(s: FS.lg, w: FontWeight.w800)),
          if (_live && _epgNow.isNotEmpty)
            Text('الآن: $_epgNow${_epgNext.isNotEmpty ? '  ·  التالي: $_epgNext' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl, style: T.caption(c: C.textSec)),
        ])),
        if (_live) Container(
          margin: const EdgeInsets.only(left: 8),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: C.live, borderRadius: BorderRadius.circular(R.sm)),
          child: Text('LIVE', style: T.cairo(s: FS.sm, w: FontWeight.w900, c: Colors.white)),
        ),
        const SizedBox(width: 8),
        if (e != null && e.supportsTracks) _circle(Icons.subtitles_outlined, _tracksSheet),
        const SizedBox(width: 8),
        _circle(_fit == BoxFit.contain ? Icons.fit_screen_rounded : _fit == BoxFit.cover ? Icons.crop_free_rounded : Icons.aspect_ratio_rounded, () {
          setState(() => _fit = _fit == BoxFit.contain ? BoxFit.cover : _fit == BoxFit.cover ? BoxFit.fill : BoxFit.contain);
          toast(_fit == BoxFit.contain ? 'احتواء' : _fit == BoxFit.cover ? 'ملء الشاشة' : 'تمديد');
          _showUi();
        }),
        if (_live && widget.playlist != null) ...[const SizedBox(width: 8), _circle(Icons.format_list_bulleted_rounded, _channelsSheet)],
      ])),
      // الوسط
      Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (_live && widget.playlist != null) _circle(Icons.skip_previous_rounded, () => _zap(-1), size: 50)
        else if (!_live) _circle(Icons.replay_10_rounded, () => _seekBy(-10), size: 50),
        const SizedBox(width: 34),
        _circle(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, () { e?.playOrPause(); _showUi(); }, size: 70, gold: true),
        const SizedBox(width: 34),
        if (_live && widget.playlist != null) _circle(Icons.skip_next_rounded, () => _zap(1), size: 50)
        else if (!_live) _circle(Icons.forward_10_rounded, () => _seekBy(10), size: 50),
      ])),
      // الشريط السفلي
      Positioned(left: pad.left + 16, right: pad.right + 16, bottom: pad.bottom + 12, child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (!_live) Row(children: [
          Text(_fmt(_pos), style: T.cairo(s: FS.sm, w: FontWeight.w700)),
          Expanded(child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              activeTrackColor: C.gold, inactiveTrackColor: Colors.white24, thumbColor: C.gold,
              secondaryActiveTrackColor: Colors.white38,
            ),
            child: Slider(
              value: _pos.inMilliseconds.clamp(0, math.max(1, _dur.inMilliseconds)).toDouble(),
              secondaryTrackValue: _buf.inMilliseconds.clamp(0, math.max(1, _dur.inMilliseconds)).toDouble(),
              max: math.max(1, _dur.inMilliseconds).toDouble(),
              onChanged: (v) { setState(() => _pos = Duration(milliseconds: v.toInt())); _showUi(); },
              onChangeEnd: (v) => e?.seek(Duration(milliseconds: v.toInt())),
            ),
          )),
          Text(_fmt(_dur), style: T.cairo(s: FS.sm, w: FontWeight.w700)),
        ]),
        Row(children: [
          _pill(Icons.lock_open_rounded, 'قفل', () { setState(() => _locked = true); _showUi(); }),
          if (!_live) ...[const SizedBox(width: 8), _pill(Icons.speed_rounded, '${_rate}x', _speedSheet)],
          const Spacer(),
          if (widget.kind == 'episode' && _next != null) _pill(Icons.skip_next_rounded, 'الحلقة التالية', _goNext),
        ]),
      ])),
    ]);
  }

  Widget _circle(IconData i, VoidCallback onTap, {double size = 42, bool gold = false}) => Pressable(
        onTap: () { onTap(); },
        child: Container(
          width: size, height: size,
          decoration: BoxDecoration(
            color: gold ? C.gold : Colors.black.withValues(alpha: .45),
            shape: BoxShape.circle,
            border: gold ? null : Border.all(color: Colors.white24, width: .8),
          ),
          child: Icon(i, color: gold ? Colors.black : Colors.white, size: size * .5),
        ),
      );

  Widget _pill(IconData i, String t, VoidCallback onTap) => Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: .45), borderRadius: BorderRadius.circular(R.pill), border: Border.all(color: Colors.white24, width: .8)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(i, color: Colors.white, size: 17),
            const SizedBox(width: 6),
            Text(t, style: T.cairo(s: FS.sm + 1, w: FontWeight.w700)),
          ]),
        ),
      );

  Widget _nextCard() => Pressable(
        onTap: _goNext,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(color: C.surface.withValues(alpha: .92), borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.gold)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.skip_next_rounded, color: C.gold),
            const SizedBox(width: 8),
            Text('الحلقة التالية خلال $_nextIn', textDirection: TextDirection.rtl, style: T.cairo(s: FS.md, w: FontWeight.w800)),
            const SizedBox(width: 10),
            GestureDetector(onTap: () { _nextT?.cancel(); setState(() => _nextIn = -1); }, child: const Icon(Icons.close_rounded, color: C.textSec, size: 20)),
          ]),
        ),
      );

  // ── القوائم ──
  Future<void> _sheet(Widget child) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: C.surface,
        constraints: const BoxConstraints(maxWidth: 560),
        builder: (_) => Directionality(textDirection: TextDirection.rtl, child: SafeArea(child: child)),
      );

  void _speedSheet() => _sheet(Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.all(14), child: Text('سرعة التشغيل', style: T.cairo(s: FS.lg, w: FontWeight.w800))),
        for (final r in const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
          ListTile(
            dense: true,
            title: Text('${r}x', style: T.cairo(c: r == _rate ? C.gold : C.textPri)),
            trailing: r == _rate ? const Icon(Icons.check_rounded, color: C.gold) : null,
            onTap: () { setState(() => _rate = r); _e?.setRate(r); Navigator.pop(context); },
          ),
      ]));

  void _tracksSheet() {
    final e = _e;
    if (e == null) return;
    final a = e.audioTracks(), s = e.subtitleTracks(), v = e.videoTracks();
    _sheet(SizedBox(
      height: MediaQuery.of(context).size.height * .8,
      child: ListView(padding: const EdgeInsets.all(8), children: [
        if (a.length > 1) ...[
          _hdr('الصوت'),
          for (final t in a) _opt(t.label, e.currentAudio == t.id, () => e.selectAudio(t)),
        ],
        _hdr('الترجمة'),
        _opt('إيقاف', e.currentSubtitle == null || e.currentSubtitle == 'no', () => e.selectSubtitle(null)),
        for (final t in s) _opt(t.label, e.currentSubtitle == t.id, () => e.selectSubtitle(t)),
        if (v.length > 1) ...[
          _hdr('الجودة'),
          _opt('تلقائي', e.currentVideo == null || e.currentVideo == 'auto', () => e.selectVideo(null)),
          for (final t in v) _opt(t.label, e.currentVideo == t.id, () => e.selectVideo(t)),
        ],
      ]),
    ));
  }

  Widget _hdr(String t) => Padding(padding: const EdgeInsets.fromLTRB(12, 14, 12, 6), child: Text(t, style: T.cairo(s: FS.md, w: FontWeight.w900, c: C.gold)));
  Widget _opt(String t, bool on, VoidCallback f) => ListTile(
        dense: true,
        title: Text(t, style: T.cairo(c: on ? C.gold : C.textPri)),
        trailing: on ? const Icon(Icons.check_rounded, color: C.gold) : null,
        onTap: () { f(); Navigator.pop(context); setState(() {}); },
      );

  void _channelsSheet() {
    final l = widget.playlist ?? const [];
    final cur = l.indexWhere((e) => XItem.s(e, 'stream_id') == XItem.s(_item, 'stream_id'));
    _sheet(SizedBox(
      height: MediaQuery.of(context).size.height * .85,
      child: ListView.builder(
        controller: ScrollController(initialScrollOffset: math.max(0, cur - 2) * 60.0),
        itemExtent: 60,
        itemCount: l.length,
        itemBuilder: (_, i) => ListTile(
          leading: SizedBox(width: 44, height: 44, child: Img(XItem.poster(l[i]), fit: BoxFit.contain, memW: 120,
              fallback: const Icon(Icons.live_tv_rounded, color: C.textDim))),
          title: Text(XItem.name(l[i]), maxLines: 1, overflow: TextOverflow.ellipsis, style: T.cairo(c: i == cur ? C.gold : C.textPri)),
          trailing: i == cur ? const Icon(Icons.equalizer_rounded, color: C.gold) : null,
          onTap: () { Navigator.pop(context); _begin(l[i]); },
        ),
      ),
    ));
  }
}
