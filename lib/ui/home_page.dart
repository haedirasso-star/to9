part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  الرئيسية — شريط عرض سينمائي + متابعة المشاهدة + الريلز + القنوات + الأحدث + أفضل 10
// ════════════════════════════════════════════════════════════════════
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  int _key = -1;
  List<(String, Map<String, dynamic>)> _hero = [];
  List<Map<String, dynamic>> _newMovies = [], _topMovies = [], _newSeries = [], _topSeries = [], _live = [];
  List<(String, String, List<Map<String, dynamic>>)> _cats = [];

  @override
  void initState() {
    super.initState();
    Xt.rev.addListener(_on);
    History.rev.addListener(_on);
    Favs.rev.addListener(_on);
    Reels.rev.addListener(_on);
  }

  @override
  void dispose() {
    Xt.rev.removeListener(_on);
    History.rev.removeListener(_on);
    Favs.rev.removeListener(_on);
    Reels.rev.removeListener(_on);
    super.dispose();
  }

  void _on() { if (mounted) setState(() {}); }

  bool _ok(Map m) {
    final n = '${XItem.name(m)} ${Xt.catName('movie', '${m['category_id']}')}'.toLowerCase();
    const bad = ['xxx', 'adult', '+18', '18+', 'for adults'];
    return XItem.poster(m).isNotEmpty && !bad.any(n.contains);
  }

  void _compute() {
    final k = Xt.vod.length * 7919 + Xt.series.length * 31 + Xt.live.length;
    if (k == _key) return;
    _key = k;
    final movies = Xt.vod.where(_ok).toList();
    final series = Xt.series.where(_ok).toList();
    _newMovies = movies.take(20).toList();
    _newSeries = series.take(20).toList();
    final recent = movies.take(400).toList()..sort((a, b) => XItem.rating(b).compareTo(XItem.rating(a)));
    _topMovies = recent.where((e) => XItem.rating(e) > 0).take(10).toList();
    final rs = series.take(300).toList()..sort((a, b) => XItem.rating(b).compareTo(XItem.rating(a)));
    _topSeries = rs.where((e) => XItem.rating(e) > 0).take(10).toList();
    _live = Xt.live.where((e) => XItem.poster(e).isNotEmpty).take(20).toList();

    // شرائح العرض: الأحدث الأعلى تقييماً من الأفلام والمسلسلات (مختلطة)
    final pool = <(String, Map<String, dynamic>)>[
      for (final m in recent.take(6)) ('movie', m),
      for (final s in rs.take(4)) ('series', s),
    ];
    if (pool.length < 4) pool.addAll([for (final m in movies.take(6)) ('movie', m)]);
    final seen = <String>{};
    _hero = [for (final p in pool) if (seen.add('${p.$1}${XItem.idOf(p.$2, p.$1)}')) p].take(8).toList();

    // أكبر التصنيفات
    List<(String, String, List<Map<String, dynamic>>)> big(String type, List<XCat> cats, int n) {
      final out = <(String, String, List<Map<String, dynamic>>)>[];
      for (final c in cats) {
        final l = Xt.inCat(type, c.id).where(_ok).toList();
        if (l.length >= 6 && c.name.isNotEmpty) out.add((type, c.name, l));
      }
      out.sort((a, b) => b.$3.length.compareTo(a.$3.length));
      return out.take(n).toList();
    }
    _cats = [...big('movie', Xt.vodCats, 4), ...big('series', Xt.seriesCats, 3)];
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    _compute();
    final empty = Xt.vod.isEmpty && Xt.series.isEmpty && Xt.live.isEmpty;
    final cont = History.continueList();
    final favs = Favs.mine();
    return RefreshIndicator(
      color: C.gold,
      backgroundColor: C.surface,
      edgeOffset: MediaQuery.of(context).padding.top,
      onRefresh: () async { await Xt.loadAll(force: true); await Reels.load(force: true); },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        slivers: [
          SliverToBoxAdapter(child: _hero.isNotEmpty
              ? HeroCarousel(items: _hero)
              : SectionTopBar(current: 0, onGo: Shell.go)),
          if (empty && Xt.loading) SliverToBoxAdapter(child: _loading()),
          if (empty && !Xt.loading && Xt.error.isNotEmpty) SliverToBoxAdapter(child: SizedBox(height: 380, child: EmptyState(
              icon: Icons.wifi_off_rounded, title: Xt.error, sub: 'تأكد من اتصالك وبيانات السيرفر',
              action: SizedBox(width: 200, child: GoldButton(label: 'إعادة المحاولة', onTap: () => Xt.loadAll(force: true)))))),
          if (cont.isNotEmpty) ...[
            const SliverToBoxAdapter(child: SectionHdr('متابعة المشاهدة')),
            SliverToBoxAdapter(child: ContinueRow(rows: cont)),
          ],
          if (Reels.list.isNotEmpty) ...[
            SliverToBoxAdapter(child: SectionHdr('ريلز TOTV', sub: 'مقاطع قصيرة من صنّاع المحتوى', onMore: () => Shell.go(5))),
            SliverToBoxAdapter(child: _reelsStrip()),
          ],
          if (_live.isNotEmpty) ...[
            SliverToBoxAdapter(child: SectionHdr('البث المباشر', onMore: () => Shell.go(1))),
            SliverToBoxAdapter(child: SizedBox(height: 96, child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              physics: const BouncingScrollPhysics(),
              itemCount: _live.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) => ChannelCard(item: _live[i], playlist: _live),
            ))),
          ],
          if (favs.isNotEmpty) ...[
            const SliverToBoxAdapter(child: SectionHdr('قائمتي')),
            SliverToBoxAdapter(child: _favRow(favs)),
          ],
          if (_newMovies.isNotEmpty) ...[
            SliverToBoxAdapter(child: SectionHdr('أحدث الأفلام', onMore: () => Shell.go(2))),
            SliverToBoxAdapter(child: PosterRow(items: _newMovies, type: 'movie')),
          ],
          if (_topMovies.length >= 5) ...[
            const SliverToBoxAdapter(child: SectionHdr('أفضل 10 أفلام')),
            SliverToBoxAdapter(child: Top10Row(items: _topMovies, type: 'movie')),
          ],
          if (_newSeries.isNotEmpty) ...[
            SliverToBoxAdapter(child: SectionHdr('أحدث المسلسلات', onMore: () => Shell.go(3))),
            SliverToBoxAdapter(child: PosterRow(items: _newSeries, type: 'series')),
          ],
          if (_topSeries.length >= 5) ...[
            const SliverToBoxAdapter(child: SectionHdr('أفضل 10 مسلسلات')),
            SliverToBoxAdapter(child: Top10Row(items: _topSeries, type: 'series')),
          ],
          for (final c in _cats) ...[
            SliverToBoxAdapter(child: SectionHdr(c.$2, onMore: () => Navigator.of(context).push(fadeRoute(
                GridPage(title: c.$2, type: c.$1, items: c.$3))))),
            SliverToBoxAdapter(child: PosterRow(items: c.$3, type: c.$1)),
          ],
          if (Xt.loading && !empty) SliverToBoxAdapter(child: Padding(
            padding: const EdgeInsets.all(20),
            child: ValueListenableBuilder<String>(valueListenable: Xt.stage, builder: (_, s, __) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 10),
              Text(s.isEmpty ? 'جارٍ التحميل…' : 'جارٍ تحميل $s…', style: T.caption(c: C.textSec)),
            ])),
          )),
          const SliverToBoxAdapter(child: SizedBox(height: 110)),
        ],
      ),
    );
  }

  Widget _loading() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ValueListenableBuilder<String>(valueListenable: Xt.stage, builder: (_, s, __) => Text(
              s.isEmpty ? 'نتصل بالسيرفر…' : 'جارٍ تحميل $s…', style: T.cairo(s: FS.md, c: C.textSec))),
          const SizedBox(height: 16),
          for (var r = 0; r < 3; r++) ...[
            const Shimmer(w: 140, h: 18, r: 6),
            const SizedBox(height: 12),
            SizedBox(height: posterW(context) * 1.5, child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 4,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, __) => Shimmer(w: posterW(context), h: posterW(context) * 1.5),
            )),
            const SizedBox(height: 24),
          ],
        ]),
      );

  Widget _reelsStrip() {
    final l = Reels.list.take(10).toList();
    return SizedBox(height: 210, child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      physics: const BouncingScrollPhysics(),
      itemCount: l.length,
      separatorBuilder: (_, __) => const SizedBox(width: 10),
      itemBuilder: (_, i) => Pressable(
        onTap: () { ReelsTab.startAt.value = i; Shell.go(5); },
        child: ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(width: 120, child: Stack(fit: StackFit.expand, children: [
          Img(l[i].poster, memW: 260, fallback: const ColoredBox(color: C.card, child: Icon(Icons.play_circle_outline_rounded, color: C.textDim))),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0xDD000000)], stops: [.5, 1]))),
          const Positioned(top: 8, left: 8, child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 22)),
          PositionedDirectional(start: 8, end: 8, bottom: 8, child: Text(l[i].title, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: T.cairo(s: FS.sm, w: FontWeight.w800))),
        ]))),
      ),
    ));
  }

  Widget _favRow(List<(String, Map<String, dynamic>)> favs) {
    final pw = posterW(context);
    return SizedBox(height: pw * 1.5, child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      physics: const BouncingScrollPhysics(),
      itemCount: math.min(favs.length, 20),
      separatorBuilder: (_, __) => const SizedBox(width: 10),
      itemBuilder: (_, i) => favs[i].$1 == 'live'
          ? SizedBox(width: pw, child: Center(child: ChannelCard(item: favs[i].$2, size: pw * .8)))
          : PosterCard(item: favs[i].$2, type: favs[i].$1, width: pw),
    ));
  }
}

// ════════════════════════════════════════════════════════════════════
//  شريط العرض السينمائي (بأسلوب TOD)
// ════════════════════════════════════════════════════════════════════
class HeroCarousel extends StatefulWidget {
  final List<(String, Map<String, dynamic>)> items;
  const HeroCarousel({super.key, required this.items});
  @override
  State<HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<HeroCarousel> {
  final _pc = PageController();
  int _i = 0;
  Timer? _auto;
  final Map<String, Map<String, dynamic>> _info = {};

  @override
  void initState() {
    super.initState();
    _start();
    _enrich(0);
  }

  @override
  void dispose() { _auto?.cancel(); _pc.dispose(); super.dispose(); }

  void _start() {
    _auto?.cancel();
    _auto = Timer.periodic(const Duration(seconds: 7), (_) {
      if (!mounted || widget.items.isEmpty || !_pc.hasClients) return;
      _pc.animateToPage((_i + 1) % widget.items.length, duration: const Duration(milliseconds: 900), curve: Curves.easeInOutCubic);
    });
  }

  /// خلفية أعرض ووصف من تفاصيل الفيلم (طلب واحد لكل شريحة عند ظهورها)
  Future<void> _enrich(int i) async {
    if (i >= widget.items.length) return;
    final (type, m) = widget.items[i];
    final k = '$type${XItem.idOf(m, type)}';
    if (_info.containsKey(k)) return;
    _info[k] = {};
    final j = type == 'series' ? await Xt.seriesInfo(XItem.s(m, 'series_id')) : await Xt.vodInfo(XItem.s(m, 'stream_id'));
    final info = j['info'] is Map ? Map<String, dynamic>.from(j['info'] as Map) : <String, dynamic>{};
    if (mounted) setState(() => _info[k] = info);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final h = MediaQuery.of(context).size.height * .62;
    final items = widget.items;
    final (type, cur) = items[math.min(_i, items.length - 1)];
    final info = _info['$type${XItem.idOf(cur, type)}'] ?? const {};
    final plot = '${info['plot'] ?? info['description'] ?? ''}'.trim();
    final genre = '${info['genre'] ?? ''}'.split(RegExp(r'[,/،]')).first.trim();
    final r = XItem.rating(cur);
    final y = XItem.year(info.isNotEmpty ? {...cur, ...info} : cur);
    return SizedBox(height: h + top, child: Stack(children: [
      PageView.builder(
        controller: _pc,
        itemCount: items.length,
        onPageChanged: (i) { setState(() => _i = i); _start(); _enrich(i); _enrich(i + 1); },
        itemBuilder: (_, i) {
          final (t, m) = items[i];
          final inf = _info['$t${XItem.idOf(m, t)}'] ?? const {};
          final bd = XItem.backdrop({...m, ...inf});
          return Stack(fit: StackFit.expand, children: [
            Img(bd.isNotEmpty ? bd : XItem.poster(m), memW: 900),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                stops: [0, .25, .55, .78, 1], colors: [Color(0x8C000000), Colors.transparent, Color(0x4D000000), Color(0xBF000000), Colors.black]))),
          ]);
        },
      ),
      Positioned(top: top + 10, left: 16, right: 16, child: Row(children: [
        const BrandLogo(size: FS.xl),
        const Spacer(),
        GestureDetector(onTap: () => Shell.go(4), child: const Icon(Icons.search_rounded, color: Colors.white, size: 26)),
      ])),
      Positioned(top: top + 54, left: 16, right: 16, child: TopSectionTabs(current: 0, onGo: Shell.go)),
      Positioned(left: 0, right: 0, bottom: 0, child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            _tag(type == 'series' ? 'مسلسل' : 'فيلم', type == 'series' ? const Color(0xFF9C27B0) : const Color(0xFF1565C0)),
            if (genre.isNotEmpty) ...[const SizedBox(width: 6), _tag(genre, Colors.white24)],
          ]),
          const SizedBox(height: 8),
          Text(XItem.name(cur), maxLines: 2, overflow: TextOverflow.ellipsis,
              style: T.cairo(s: FS.x2l + 2, w: FontWeight.w900, ls: -.5).copyWith(shadows: const [Shadow(blurRadius: 20, color: Colors.black)])),
          const SizedBox(height: 6),
          Row(children: [
            if (r > 0) ...[
              const Icon(Icons.star_rounded, color: C.imdb, size: 15),
              const SizedBox(width: 3),
              Text(r.toStringAsFixed(1), style: T.cairo(s: FS.sm + 1, c: C.imdb, w: FontWeight.w800)),
              const SizedBox(width: 10),
            ],
            if (y.isNotEmpty) Text(y, style: T.cairo(s: FS.sm + 1, c: Colors.white60)),
          ]),
          if (plot.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(plot, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.cairo(s: FS.sm + 1, c: Colors.white70, w: FontWeight.w500, h: 1.5)),
          ],
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: GoldButton(label: type == 'series' ? 'الحلقات' : 'تشغيل', icon: Icons.play_arrow_rounded, onTap: () {
              if (type == 'series') {
                openItem(context, 'series', cur);
              } else {
                Navigator.of(context).push(fadeRoute(PlayerPage.movie(cur, start: Duration(seconds: History.posOf('movie', XItem.s(cur, 'stream_id'))))));
              }
            })),
            const SizedBox(width: 10),
            GlassBtn(Icons.info_outline_rounded, onTap: () => openItem(context, type, cur)),
            const SizedBox(width: 10),
            GlassBtn(Favs.has(type, cur) ? Icons.check_rounded : Icons.add_rounded,
                color: Favs.has(type, cur) ? C.gold : C.textPri,
                onTap: () async { await Favs.toggle(type, cur); if (mounted) setState(() {}); }),
          ]),
        ]),
      )),
      Positioned(bottom: 16, left: 0, right: 0, child: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < items.length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: i == _i ? 24 : 5, height: 3,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(color: i == _i ? C.gold : Colors.white30, borderRadius: BorderRadius.circular(R.tiny)),
          ),
      ]))),
    ]));
  }

  Widget _tag(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(R.sm)),
        child: Text(t, style: T.cairo(s: FS.sm, w: FontWeight.w800, c: Colors.white)),
      );
}
