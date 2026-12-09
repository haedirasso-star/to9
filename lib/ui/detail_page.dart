part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  صفحات التفاصيل: فيلم (تشغيل/استكمال + القصة + المشابه) · مسلسل (المواسم + الحلقات)
// ════════════════════════════════════════════════════════════════════
class _DetailHeader extends StatelessWidget {
  final String image, title, type;
  final List<String> meta;
  final double rating;
  const _DetailHeader({required this.image, required this.title, required this.type, required this.meta, required this.rating});

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height * .5;
    final top = MediaQuery.of(context).padding.top;
    return SizedBox(height: h, child: Stack(fit: StackFit.expand, children: [
      Img(image, memW: 900, fallback: NoImg(title)),
      const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
          stops: [0, .3, .7, 1], colors: [Color(0x99000000), Colors.transparent, Color(0xB3000000), Colors.black]))),
      PositionedDirectional(top: top + 6, start: 8, child: _round(Icons.arrow_back_rounded, () => Navigator.of(context).maybePop())),
      PositionedDirectional(start: 16, end: 16, bottom: 8, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, maxLines: 3, overflow: TextOverflow.ellipsis,
            style: T.cairo(s: FS.x2l + 2, w: FontWeight.w900).copyWith(shadows: const [Shadow(blurRadius: 18, color: Colors.black)])),
        const SizedBox(height: 6),
        Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (rating > 0) Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.star_rounded, color: C.imdb, size: 16),
            const SizedBox(width: 3),
            Text(rating.toStringAsFixed(1), style: T.cairo(s: FS.md, w: FontWeight.w800, c: C.imdb)),
          ]),
          for (final m in meta) if (m.isNotEmpty) Text(m, style: T.cairo(s: FS.md, c: Colors.white70, w: FontWeight.w600)),
        ]),
      ])),
    ]));
  }

  static Widget _round(IconData i, VoidCallback onTap) => Pressable(
        onTap: onTap,
        child: Container(width: 40, height: 40, decoration: BoxDecoration(color: Colors.black.withValues(alpha: .45), shape: BoxShape.circle),
            child: Icon(i, color: Colors.white, size: 22)),
      );
}

String _dur(Object? v) {
  final s = '${v ?? ''}';
  if (s.contains(':')) {
    final p = s.split(':').map((e) => int.tryParse(e) ?? 0).toList();
    final mins = p.length >= 2 ? p[0] * 60 + p[1] : 0;
    return mins <= 0 ? '' : mins < 60 ? '$mins د' : '${mins ~/ 60}س ${mins % 60}د';
  }
  final secs = int.tryParse(s) ?? 0;
  return secs <= 0 ? '' : '${secs ~/ 60} د';
}

// ── فيلم ─────────────────────────────────────────────────────────────
class MovieDetailPage extends StatefulWidget {
  final Map<String, dynamic> movie;
  const MovieDetailPage({super.key, required this.movie});
  @override
  State<MovieDetailPage> createState() => _MovieDetailPageState();
}

class _MovieDetailPageState extends State<MovieDetailPage> {
  Map<String, dynamic> _info = {};
  bool _loading = true;

  String get _id => XItem.s(widget.movie, 'stream_id');

  @override
  void initState() {
    super.initState();
    Xt.vodInfo(_id).then((j) {
      if (!mounted) return;
      setState(() {
        _info = j['info'] is Map ? Map<String, dynamic>.from(j['info'] as Map) : {};
        _loading = false;
      });
    });
  }

  void _play({bool resume = true}) {
    final pos = resume ? History.posOf('movie', _id) : 0;
    Navigator.of(context).push(fadeRoute(PlayerPage.movie(widget.movie, start: Duration(seconds: pos)))).then((_) { if (mounted) setState(() {}); });
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.movie;
    final all = {...m, ..._info};
    final plot = '${_info['plot'] ?? _info['description'] ?? ''}'.trim();
    final cast = '${_info['cast'] ?? _info['actors'] ?? ''}'.trim();
    final dir = '${_info['director'] ?? ''}'.trim();
    final genre = '${_info['genre'] ?? ''}'.trim();
    final pos = History.posOf('movie', _id);
    final prog = History.progressOf('movie', _id);
    final similar = Xt.inCat('movie', '${m['category_id'] ?? ''}').where((e) => XItem.s(e, 'stream_id') != _id && XItem.poster(e).isNotEmpty).take(18).toList();
    final fav = Favs.has('movie', m);
    return Scaffold(
      body: CustomScrollView(physics: const BouncingScrollPhysics(), slivers: [
        SliverToBoxAdapter(child: _DetailHeader(
          image: XItem.backdrop(all), title: XItem.name(m), type: 'movie', rating: XItem.rating(all),
          meta: [XItem.year(all), _dur(_info['duration'] ?? _info['duration_secs']), genre.split(RegExp(r'[,/،]')).first.trim()],
        )),
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            GoldButton(label: pos > 30 ? 'استكمال المشاهدة' : 'تشغيل', icon: Icons.play_arrow_rounded, onTap: _play),
            if (prog > .02) Padding(padding: const EdgeInsets.only(top: 8), child: ClipRRect(borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(value: prog, minHeight: 4, color: C.gold, backgroundColor: C.raised))),
            const SizedBox(height: 10),
            Row(children: [
              if (pos > 30) ...[Expanded(child: _ghost(Icons.replay_rounded, 'من البداية', () => _play(resume: false))), const SizedBox(width: 10)],
              Expanded(child: _ghost(fav ? Icons.check_rounded : Icons.add_rounded, fav ? 'في قائمتي' : 'قائمتي', () async {
                await Favs.toggle('movie', m);
                if (mounted) setState(() {});
              }, on: fav)),
            ]),
            if (_loading) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
            if (plot.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(plot, style: T.cairo(s: FS.md + 1, c: Colors.white70, w: FontWeight.w500, h: 1.7)),
            ],
            if (cast.isNotEmpty) ...[const SizedBox(height: 12), _kv('بطولة', cast)],
            if (dir.isNotEmpty) ...[const SizedBox(height: 6), _kv('إخراج', dir)],
          ]),
        )),
        if (similar.isNotEmpty) ...[
          const SliverToBoxAdapter(child: SectionHdr('قد يعجبك أيضاً')),
          SliverToBoxAdapter(child: PosterRow(items: similar, type: 'movie')),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 40)),
      ]),
    );
  }
}

Widget _ghost(IconData i, String t, VoidCallback onTap, {bool on = false}) => Pressable(
      onTap: onTap,
      child: Container(
        height: 46,
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: on ? C.gold : C.border)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(i, color: on ? C.gold : C.textPri, size: 20),
          const SizedBox(width: 6),
          Text(t, style: T.cairo(s: FS.md, w: FontWeight.w700, c: on ? C.gold : C.textPri)),
        ]),
      ),
    );

Widget _kv(String k, String v) => RichText(text: TextSpan(children: [
      TextSpan(text: '$k: ', style: T.cairo(s: FS.md, w: FontWeight.w800, c: C.textSec)),
      TextSpan(text: v, style: T.cairo(s: FS.md, w: FontWeight.w500, c: C.textSec)),
    ]), maxLines: 3, overflow: TextOverflow.ellipsis);

// ── مسلسل ─────────────────────────────────────────────────────────────
class SeriesDetailPage extends StatefulWidget {
  final Map<String, dynamic> series;
  const SeriesDetailPage({super.key, required this.series});
  @override
  State<SeriesDetailPage> createState() => _SeriesDetailPageState();
}

class _SeriesDetailPageState extends State<SeriesDetailPage> {
  Map<String, dynamic> _info = {};
  Map<String, List<Map<String, dynamic>>> _eps = {};
  List<String> _seasons = [];
  String _season = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
    History.rev.addListener(_on);
  }

  @override
  void dispose() { History.rev.removeListener(_on); super.dispose(); }
  void _on() { if (mounted) setState(() {}); }

  Future<void> _load() async {
    final j = await Xt.seriesInfo(XItem.s(widget.series, 'series_id'));
    if (!mounted) return;
    final eps = <String, List<Map<String, dynamic>>>{};
    final raw = j['episodes'];
    if (raw is Map) {
      for (final e in raw.entries) {
        if (e.value is List) eps['${e.key}'] = [for (final x in e.value as List) if (x is Map) Map<String, dynamic>.from(x)];
      }
    } else if (raw is List) {
      for (final x in raw) {
        if (x is Map) eps.putIfAbsent('${x['season'] ?? 1}', () => []).add(Map<String, dynamic>.from(x));
      }
    }
    final seasons = eps.keys.toList()..sort((a, b) => (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0));
    // آخر موسم شوهد ⇐ يُفتح مباشرة
    var sel = seasons.isEmpty ? '' : seasons.first;
    final last = History.continueList().where((r) => r['series'] is Map && '${(r['series'] as Map)['series_id']}' == XItem.s(widget.series, 'series_id')).firstOrNull;
    if (last != null) {
      final s = '${(last['item'] as Map)['season'] ?? ''}';
      if (eps.containsKey(s)) sel = s;
    }
    setState(() {
      _info = j['info'] is Map ? Map<String, dynamic>.from(j['info'] as Map) : {};
      _eps = eps; _seasons = seasons; _season = sel; _loading = false;
    });
  }

  List<Map<String, dynamic>> get _allEps => [for (final s in _seasons) ...?_eps[s]];

  void _playEp(Map<String, dynamic> ep) {
    final pos = History.posOf('episode', XItem.s(ep, 'id'));
    Navigator.of(context).push(fadeRoute(PlayerPage.episode(ep, series: widget.series, episodes: _allEps, start: Duration(seconds: pos))));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.series;
    final all = {...s, ..._info};
    final plot = '${_info['plot'] ?? s['plot'] ?? ''}'.trim();
    final cast = '${_info['cast'] ?? s['cast'] ?? ''}'.trim();
    final genre = '${_info['genre'] ?? s['genre'] ?? ''}'.trim();
    final eps = _eps[_season] ?? const [];
    final fav = Favs.has('series', s);
    // زر «تشغيل»: آخر حلقة لم تكتمل، وإلا أول حلقة
    final cont = History.continueList().where((r) => r['series'] is Map && '${(r['series'] as Map)['series_id']}' == XItem.s(s, 'series_id')).firstOrNull;
    return Scaffold(
      body: CustomScrollView(physics: const BouncingScrollPhysics(), slivers: [
        SliverToBoxAdapter(child: _DetailHeader(
          image: XItem.backdrop(all), title: XItem.name(s), type: 'series', rating: XItem.rating(all),
          meta: [XItem.year(all), genre.split(RegExp(r'[,/،]')).first.trim(), if (_seasons.isNotEmpty) '${_seasons.length} مواسم'],
        )),
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            GoldButton(
              label: cont != null ? 'استكمال ${XItem.name(Map<String, dynamic>.from(cont['item'] as Map))}' : 'تشغيل الحلقة الأولى',
              icon: Icons.play_arrow_rounded,
              onTap: _allEps.isEmpty ? null : () {
                if (cont != null) {
                  final ep = Map<String, dynamic>.from(cont['item'] as Map);
                  Navigator.of(context).push(fadeRoute(PlayerPage.episode(ep, series: s, episodes: _allEps,
                      start: Duration(seconds: (cont['pos'] as num?)?.toInt() ?? 0))));
                } else {
                  _playEp(_allEps.first);
                }
              },
            ),
            const SizedBox(height: 10),
            _ghost(fav ? Icons.check_rounded : Icons.add_rounded, fav ? 'في قائمتي' : 'أضف إلى قائمتي', () async {
              await Favs.toggle('series', s);
              if (mounted) setState(() {});
            }, on: fav),
            if (plot.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(plot, maxLines: 5, overflow: TextOverflow.ellipsis, style: T.cairo(s: FS.md + 1, c: Colors.white70, w: FontWeight.w500, h: 1.7)),
            ],
            if (cast.isNotEmpty) ...[const SizedBox(height: 10), _kv('بطولة', cast)],
            const SizedBox(height: 14),
          ]),
        )),
        if (_loading) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))),
        if (!_loading && _seasons.isEmpty) const SliverToBoxAdapter(child: SizedBox(height: 200,
            child: EmptyState(icon: Icons.video_library_outlined, title: 'لا توجد حلقات متاحة'))),
        if (_seasons.length > 1) SliverToBoxAdapter(child: SizedBox(height: 44, child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            for (final se in _seasons) Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Pressable(
                onTap: () => setState(() => _season = se),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: _season == se ? C.gold : C.card, borderRadius: BorderRadius.circular(R.pill),
                      border: Border.all(color: _season == se ? C.gold : C.border)),
                  child: Text('الموسم $se', style: T.cairo(s: FS.md, w: FontWeight.w800, c: _season == se ? Colors.black : C.textPri)),
                ),
              ),
            ),
          ],
        ))),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
          sliver: SliverList.separated(
            itemCount: eps.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) => _epTile(eps[i], i),
          ),
        ),
      ]),
    );
  }

  Widget _epTile(Map<String, dynamic> ep, int i) {
    final info = ep['info'] is Map ? Map<String, dynamic>.from(ep['info'] as Map) : <String, dynamic>{};
    final img = '${info['movie_image'] ?? ''}'.startsWith('http') ? '${info['movie_image']}' : XItem.poster(widget.series);
    final prog = History.progressOf('episode', XItem.s(ep, 'id'));
    final no = XItem.s(ep, 'episode_num').isEmpty ? '${i + 1}' : XItem.s(ep, 'episode_num');
    final title = XItem.s(ep, 'title');
    final d = _dur(info['duration'] ?? info['duration_secs']);
    return Pressable(
      onTap: () => _playEp(ep),
      child: Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 136, height: 78, child: Stack(fit: StackFit.expand, children: [
          Img(img, memW: 300, fallback: const ColoredBox(color: C.card)),
          const ColoredBox(color: Color(0x33000000)),
          const Center(child: Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 30)),
          if (prog > .02) Positioned(left: 0, right: 0, bottom: 0, child: LinearProgressIndicator(value: prog, minHeight: 3, color: C.gold, backgroundColor: Colors.white24)),
        ]))),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('الحلقة $no', style: T.cairo(s: FS.md + 1, w: FontWeight.w800)),
          if (title.isNotEmpty && !title.contains(XItem.name(widget.series)))
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.caption(c: C.textSec)),
          if (d.isNotEmpty) Text(d, style: T.caption()),
        ])),
      ]),
    );
  }
}
