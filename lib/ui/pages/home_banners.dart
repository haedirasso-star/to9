part of '../../main.dart';

// ════════════════════════════════════════════════════════════════════
//  🖼️ بوسترات إعلانية أعلى الرئيسية (v3.9.9)
//  الإدارة تضيف روابط صور ⇐ feeds/banners.json على موقعنا ⇐ تمرير تلقائي بين البوسترات.
//  الضغط: قناة TOTV Live · قسم الرياضة · صفحة الاشتراك · أو أي رابط.
// ════════════════════════════════════════════════════════════════════
class HomeBanners {
  static final ValueNotifier<List<Map<String, String>>> items = ValueNotifier(const []);
  // ★ وضع المشغّل: ملف بوسترات خاص به (إعلانات الرعاة فقط — لا ترويج اشتراكات)
  static const _kCache = kPlayer ? 'player_banners_v1' : 'home_banners_v1';
  static const _feed = kPlayer ? 'feeds/player_banners.json' : 'feeds/banners.json';
  static DateTime? _at;
  static bool _busy = false;

  static Future<void> load({bool force = false}) async {
    if (_busy) return;
    if (!force && _at != null && DateTime.now().difference(_at!).inMinutes < 5) return;
    _busy = true;
    try {
      if (items.value.isEmpty) {
        final raw = (await SPref.i).getString(_kCache);
        if (raw != null) items.value = _parse(raw);
      }
      final base = RC.cdnBase.trim().replaceAll(RegExp(r'/+$'), '');
      if (base.isNotEmpty) {
        final r = await Dio().get<String>('$base/$_feed?t=${DateTime.now().millisecondsSinceEpoch ~/ 60000}',
            options: Options(responseType: ResponseType.plain, receiveTimeout: const Duration(seconds: 8),
                sendTimeout: const Duration(seconds: 8)));
        final body = r.data ?? '';
        if (body.contains('items')) {
          items.value = _parse(body);
          _at = DateTime.now();
          (await SPref.i).setString(_kCache, body);
        }
      }
    } catch (_) {}
    _busy = false;
  }

  static List<Map<String, String>> _parse(String raw) {
    try {
      final j = jsonDecode(raw) as Map;
      return [
        for (final e in (j['items'] as List? ?? const []))
          if (e is Map && '${e['img'] ?? ''}'.startsWith('https://'))
            {'img': '${e['img']}', 'link': '${e['link'] ?? ''}', 'title': '${e['title'] ?? ''}'},
      ];
    } catch (_) { return const []; }
  }

  static void open(BuildContext context, String link) {
    if (link.isEmpty) return;
    HapticFeedback.selectionClick();
    if (kPlayer && link.startsWith('app:') && link != 'app:reels') return;   // لا اشتراك ولا رياضة في المشغّل
    switch (link) {
      case 'app:live': TotvLive.ensure(); TotvLive.open(context); return;
      case 'app:sports': ShellNav.go(3); return;
      case 'app:subscribe': SubscribeFlowPage.open(context); return;
    }
    final u = Uri.tryParse(link);
    if (u != null && (u.scheme == 'https' || u.scheme == 'http' || u.scheme == 'tg' || u.scheme == 'whatsapp')) {
      launchUrl(u, mode: LaunchMode.externalApplication);
    }
  }
}

bool _isVideo(String u) {
  final p = (Uri.tryParse(u)?.path ?? u).toLowerCase();
  return p.endsWith('.mp4') || p.endsWith('.m3u8') || p.endsWith('.mov') || p.endsWith('.webm') || p.endsWith('.m4v');
}

/// ★ الشريط العلوي للرئيسية: بوسترات/فيديوهات الإدارة بدل صور الأفلام (حين توجد)
class HomeBannerHero extends StatefulWidget {
  const HomeBannerHero({super.key});
  @override State<HomeBannerHero> createState() => _HomeBannerHeroState();
}

class _HomeBannerHeroState extends State<HomeBannerHero> with WidgetsBindingObserver {
  final _pc = PageController();
  Timer? _t;
  int _i = 0;
  bool _touch = false, _fg = true;
  static bool _muted = true;
  final Map<int, VideoPlayerController> _v = {};
  DateTime _shownAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HomeBanners.items.addListener(_changed);
    HomeBanners.load();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepare(0));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _t?.cancel();
    HomeBanners.items.removeListener(_changed);
    for (final c in _v.values) { c.dispose(); }
    _pc.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    _fg = s == AppLifecycleState.resumed;
    final c = _v[_i];
    if (c != null) { if (_fg) { c.play(); } else { c.pause(); } }
  }

  void _changed() {
    if (!mounted) return;
    setState(() { if (_i >= HomeBanners.items.value.length) _i = 0; });
    _prepare(_i);
  }

  bool get _visible => mounted && _fg && kShellTab.value == 0 && (ModalRoute.of(context)?.isCurrent ?? true);

  Future<void> _prepare(int i) async {
    final list = HomeBanners.items.value;
    if (i >= list.length) return;
    // فيديو واحد فقط في الذاكرة (الحالي)
    for (final k in _v.keys.toList()) { if (k != i) { _v.remove(k)?.dispose(); } }
    final u = list[i]['img']!;
    if (!_isVideo(u) || _v.containsKey(i)) { _v[i]?.play(); return; }
    final c = VideoPlayerController.networkUrl(Uri.parse(u),
        formatHint: u.toLowerCase().contains('.m3u8') ? VideoFormat.hls : null,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
    _v[i] = c;
    try {
      await c.initialize().timeout(const Duration(seconds: 12));
      await c.setLooping(list.length < 2);
      await c.setVolume(_muted ? 0 : 1);
      if (_i == i && _visible) await c.play();
      if (mounted) setState(() {});
    } catch (_) { if (_v[i] == c) { _v.remove(i); c.dispose(); } }
  }

  void _tick() {
    final list = HomeBanners.items.value;
    if (!mounted || list.isEmpty) return;
    final c = _v[_i];
    if (c != null && c.value.isInitialized) {
      if (_visible && !c.value.isPlaying && c.value.position < c.value.duration) c.play();
      if (!_visible && c.value.isPlaying) c.pause();
    }
    if (list.length < 2 || _touch || !_visible || !_pc.hasClients) return;
    final secs = DateTime.now().difference(_shownAt).inSeconds;
    final isVid = _isVideo(list[_i]['img']!);
    bool go;
    if (isVid && c != null && c.value.isInitialized) {
      final d = c.value.duration, p = c.value.position;
      go = (d > Duration.zero && p >= d - const Duration(milliseconds: 400)) || secs >= 60;
    } else {
      go = secs >= (isVid ? 14 : 6);   // فيديو لم يعمل خلال 14 ث ⇐ التالي
    }
    if (go) _pc.animateToPage((_i + 1) % list.length, duration: const Duration(milliseconds: 700), curve: Curves.easeInOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final list = HomeBanners.items.value;
    if (list.isEmpty) return const SectionTopBar(current: 0);
    final w = MediaQuery.of(context).size.width;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      const SectionTopBar(current: 0),
      const SizedBox(height: 4),
      SizedBox(height: w * 9 / 16, child: Listener(
        onPointerDown: (_) => _touch = true,
        onPointerUp: (_) => _touch = false,
        onPointerCancel: (_) => _touch = false,
        child: PageView.builder(
          controller: _pc,
          itemCount: list.length,
          onPageChanged: (i) { setState(() => _i = i); _shownAt = DateTime.now(); _prepare(i); },
          itemBuilder: (_, i) {
            final it = list[i];
            final u = it['img']!;
            final c = _v[i];
            final vid = _isVideo(u);
            return GestureDetector(
              onTap: () => HomeBanners.open(context, it['link'] ?? ''),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: const Color(0xFF111114), borderRadius: BorderRadius.circular(16),
                    boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 16, offset: Offset(0, 8))]),
                clipBehavior: Clip.antiAlias,
                child: Stack(fit: StackFit.expand, children: [
                  if (!vid) CachedNetworkImage(imageUrl: u, fit: BoxFit.cover, fadeInDuration: const Duration(milliseconds: 250),
                      placeholder: (_, __) => const ColoredBox(color: Color(0xFF16161A)),
                      errorWidget: (_, __, ___) => const ColoredBox(color: Color(0xFF16161A))),
                  if (vid && c != null && c.value.isInitialized)
                    FitVideo(c),
                  if (vid && (c == null || !c.value.isInitialized))
                    const Center(child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2, color: C.gold))),
                  if (vid && c != null && c.value.isInitialized) PositionedDirectional(bottom: 10, end: 10, child: Material(
                    color: const Color(0x99000000), shape: const CircleBorder(),
                    child: InkWell(customBorder: const CircleBorder(), onTap: () {
                      _muted = !_muted;
                      c.setVolume(_muted ? 0 : 1);
                      HapticFeedback.selectionClick();
                      setState(() {});
                    }, child: Padding(padding: const EdgeInsets.all(8),
                        child: Icon(_muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: Colors.white, size: 20))),
                  )),
                ]),
              ),
            );
          },
        ),
      )),
      if (list.length > 1) Padding(
        padding: const EdgeInsets.only(top: 9),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < list.length; i++)
            AnimatedContainer(duration: const Duration(milliseconds: 250), margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _i ? 18 : 6, height: 6,
                decoration: BoxDecoration(color: i == _i ? C.gold : Colors.white24, borderRadius: BorderRadius.circular(3))),
        ]),
      ),
    ]);
  }
}

