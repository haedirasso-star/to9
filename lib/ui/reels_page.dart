part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  الريلز — عرض عمودي بأسلوب تيك توك
//  • تحميل مسبق للمقطع التالي ⇐ انتقال فوري بلا انتظار
//  • إعجاب بالنقر المزدوج · كتم · مشاركة · إبلاغ · إخفاء · حظر صانع المحتوى
// ════════════════════════════════════════════════════════════════════
class ReelsTab extends StatefulWidget {
  const ReelsTab({super.key});
  static final ValueNotifier<int> startAt = ValueNotifier(-1);
  @override
  State<ReelsTab> createState() => _ReelsTabState();
}

class _ReelsTabState extends State<ReelsTab> {
  final _pc = PageController();
  int _i = 0;
  final Map<String, VideoPlayerController> _c = {};
  bool get _active => shellTab.value == 5;

  @override
  void initState() {
    super.initState();
    Reels.rev.addListener(_onReels);
    shellTab.addListener(_onTab);
    ReelsTab.startAt.addListener(_jump);
    Reels.load();
    WidgetsBinding.instance.addPostFrameCallback((_) { _jump(); _sync(); });
  }

  @override
  void dispose() {
    Reels.rev.removeListener(_onReels);
    shellTab.removeListener(_onTab);
    ReelsTab.startAt.removeListener(_jump);
    for (final c in _c.values) { c.dispose(); }
    _pc.dispose();
    super.dispose();
  }

  void _onReels() { if (mounted) { setState(() {}); _sync(); } }
  void _onTab() => _sync();

  void _jump() {
    final s = ReelsTab.startAt.value;
    if (s < 0 || !_pc.hasClients || s >= Reels.list.length) return;
    ReelsTab.startAt.value = -1;
    _pc.jumpToPage(s);
    _i = s;
    _sync();
  }

  /// يبقي في الذاكرة: السابق والحالي والتالي فقط — ويشغّل الحالي وحده
  void _sync() {
    final l = Reels.list;
    if (l.isEmpty) return;
    _i = _i.clamp(0, l.length - 1);
    final keep = <String>{for (var k = _i - 1; k <= _i + 1; k++) if (k >= 0 && k < l.length) l[k].id};
    for (final id in _c.keys.toList()) {
      if (!keep.contains(id)) { _c.remove(id)?.dispose(); }
    }
    for (var k = _i; k <= _i + 1 && k < l.length; k++) {
      final r = l[k];
      if (_c.containsKey(r.id)) continue;
      final c = VideoPlayerController.networkUrl(Uri.parse(r.video),
          formatHint: r.video.contains('.m3u8') ? VideoFormat.hls : null,
          videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
      _c[r.id] = c;
      c.initialize().then((_) {
        c.setLooping(true);
        c.setVolume(Settings.reelsMuted ? 0 : 1);
        if (mounted) { setState(() {}); _playCurrent(); }
      }).catchError((_) {});
    }
    _playCurrent();
  }

  void _playCurrent() {
    final l = Reels.list;
    for (final e in _c.entries) {
      final cur = _i < l.length && e.key == l[_i].id;
      if (cur && _active && e.value.value.isInitialized) {
        if (!e.value.value.isPlaying) e.value.play();
      } else if (e.value.value.isPlaying) {
        e.value.pause();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = Reels.list;
    if (l.isEmpty) {
      return Reels.loading
          ? const Center(child: CircularProgressIndicator())
          : EmptyState(icon: Icons.slow_motion_video_rounded, title: 'لا توجد ريلز الآن', sub: 'تحقق من اتصالك ثم حاول مجدداً',
              action: SizedBox(width: 180, child: GoldButton(label: 'تحديث', onTap: () => Reels.load(force: true))));
    }
    final top = MediaQuery.of(context).padding.top;
    return Stack(children: [
      PageView.builder(
        controller: _pc,
        scrollDirection: Axis.vertical,
        itemCount: l.length,
        onPageChanged: (i) { setState(() => _i = i); _sync(); },
        itemBuilder: (_, i) => _ReelView(reel: l[i], controller: _c[l[i].id], onChanged: () => setState(() {})),
      ),
      Positioned(top: top + 10, left: 16, right: 16, child: Row(children: [
        Text('ريلز', style: T.cairo(s: FS.xl + 2, w: FontWeight.w900).copyWith(shadows: const [Shadow(blurRadius: 10, color: Colors.black)])),
        const Spacer(),
        GestureDetector(
          onTap: () async {
            await Settings.setReelsMuted(!Settings.reelsMuted);
            for (final c in _c.values) { c.setVolume(Settings.reelsMuted ? 0 : 1); }
            setState(() {});
          },
          child: Icon(Settings.reelsMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: Colors.white, size: 26),
        ),
      ])),
    ]);
  }
}

class _ReelView extends StatefulWidget {
  final Reel reel;
  final VideoPlayerController? controller;
  final VoidCallback onChanged;
  const _ReelView({required this.reel, required this.controller, required this.onChanged});
  @override
  State<_ReelView> createState() => _ReelViewState();
}

class _ReelViewState extends State<_ReelView> {
  bool _heart = false, _paused = false;

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_on);
  }

  @override
  void didUpdateWidget(covariant _ReelView old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?.removeListener(_on);
      widget.controller?.addListener(_on);
    }
  }

  @override
  void dispose() { widget.controller?.removeListener(_on); super.dispose(); }
  void _on() { if (mounted) setState(() {}); }

  void _likeBurst() {
    if (!Reels.liked(widget.reel)) Reels.toggleLike(widget.reel);
    HapticFeedback.mediumImpact();
    setState(() => _heart = true);
    Future.delayed(const Duration(milliseconds: 700), () { if (mounted) setState(() => _heart = false); });
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.reel;
    final c = widget.controller;
    final ready = c != null && c.value.isInitialized;
    final bottom = MediaQuery.of(context).padding.bottom + 74;
    final liked = Reels.liked(r);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (!ready) return;
        c.value.isPlaying ? c.pause() : c.play();
        setState(() => _paused = !c.value.isPlaying);
      },
      onDoubleTap: _likeBurst,
      child: Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: Colors.black),
        if (!ready) Img(r.poster, memW: 600),
        if (ready) FitVideo(c, fit: BoxFit.cover),
        if (!ready) const Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            stops: [0, .15, .6, 1], colors: [Color(0x66000000), Colors.transparent, Colors.transparent, Color(0xCC000000)]))),
        if (_paused && ready && !c.value.isPlaying) const Center(child: Icon(Icons.play_arrow_rounded, color: Colors.white70, size: 84)),
        Center(child: AnimatedScale(
          scale: _heart ? 1.2 : 0, duration: const Duration(milliseconds: 260), curve: Curves.easeOutBack,
          child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 110),
        )),
        // الوصف
        PositionedDirectional(start: 16, end: 84, bottom: bottom, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (r.author.isNotEmpty) Row(children: [
            Container(width: 30, height: 30, alignment: Alignment.center,
                decoration: const BoxDecoration(gradient: C.playGrad, shape: BoxShape.circle),
                child: Text(r.author.characters.first, style: T.cairo(s: FS.md, w: FontWeight.w900, c: Colors.black))),
            const SizedBox(width: 8),
            Flexible(child: Text(r.author, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.cairo(s: FS.md + 1, w: FontWeight.w800))),
          ]),
          const SizedBox(height: 8),
          if (r.title.isNotEmpty) Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: T.cairo(s: FS.lg, w: FontWeight.w800).copyWith(shadows: const [Shadow(blurRadius: 8, color: Colors.black)])),
          if (r.desc.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(r.desc, maxLines: 3, overflow: TextOverflow.ellipsis,
              style: T.cairo(s: FS.md, c: Colors.white70, w: FontWeight.w500))),
        ])),
        // الأزرار الجانبية
        PositionedDirectional(end: 10, bottom: bottom, child: Column(children: [
          _act(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, liked ? 'أعجبني' : 'إعجاب',
              () { Reels.toggleLike(r); HapticFeedback.lightImpact(); widget.onChanged(); }, color: liked ? const Color(0xFFFF3B5C) : Colors.white),
          _act(Icons.ios_share_rounded, 'مشاركة', () => Share.share('${r.title}\n${r.video}')),
          _act(Icons.more_horiz_rounded, 'المزيد', () => _more(context)),
        ])),
        if (ready) Positioned(left: 0, right: 0, bottom: MediaQuery.of(context).padding.bottom + 62,
            child: VideoProgressIndicator(c, allowScrubbing: true, padding: EdgeInsets.zero,
                colors: const VideoProgressColors(playedColor: C.gold, bufferedColor: Colors.white24, backgroundColor: Colors.white10))),
      ]),
    );
  }

  Widget _act(IconData i, String t, VoidCallback f, {Color color = Colors.white}) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Pressable(onTap: f, child: Column(children: [
          Icon(i, color: color, size: 32, shadows: const [Shadow(blurRadius: 10, color: Colors.black54)]),
          const SizedBox(height: 3),
          Text(t, style: T.cairo(s: FS.sm, w: FontWeight.w700).copyWith(shadows: const [Shadow(blurRadius: 6, color: Colors.black)])),
        ])),
      );

  Future<void> _more(BuildContext context) async {
    final r = widget.reel;
    final a = await showModalBottomSheet<String>(context: context, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(height: 8),
      ListTile(leading: const Icon(Icons.flag_outlined, color: C.red), title: Text('إبلاغ عن المقطع', style: T.cairo()), onTap: () => Navigator.pop(c, 'report')),
      ListTile(leading: const Icon(Icons.visibility_off_outlined), title: Text('لست مهتماً — إخفاء', style: T.cairo()), onTap: () => Navigator.pop(c, 'hide')),
      if (r.author.isNotEmpty)
        ListTile(leading: const Icon(Icons.block_rounded), title: Text('حظر ${r.author}', style: T.cairo()), onTap: () => Navigator.pop(c, 'block')),
      ListTile(leading: const Icon(Icons.description_outlined), title: Text('شروط الاستخدام', style: T.cairo()), onTap: () => Navigator.pop(c, 'terms')),
    ])));
    if (!context.mounted || a == null) return;
    switch (a) {
      case 'hide':
        await Reels.hide(r);
        toast('لن يظهر هذا المقطع مجدداً');
      case 'block':
        await Reels.blockAuthor(r);
        toast('حُظر ${r.author} — لن تظهر مقاطعه بعد الآن');
      case 'terms':
        Navigator.of(context).push(fadeRoute(const LegalPage.terms()));
      case 'report':
        final why = await showModalBottomSheet<String>(context: context, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.all(16), child: Text('سبب الإبلاغ', style: T.cairo(s: FS.lg, w: FontWeight.w800))),
          for (final w in const ['محتوى مسيء أو يحض على الكراهية', 'عنف أو محتوى صادم', 'محتوى جنسي', 'معلومات مضللة', 'انتهاك حقوق ملكية', 'سبب آخر'])
            ListTile(title: Text(w, style: T.cairo()), onTap: () => Navigator.pop(c, w)),
        ])));
        if (why == null) return;
        await Reels.report(r, why);
        toast('شكراً لك — أُخفي المقطع وسيراجعه فريقنا خلال 24 ساعة');
    }
  }
}
