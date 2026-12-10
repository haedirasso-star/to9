part of '../../main.dart';

// ── Play gate: فحص صلاحية التشغيل ────────────────────────────
// يتحقق من: هل المستخدم مسجّل؟ هل لديه اشتراك مفعّل؟ (لا ساعة مجانية)
bool _canPlay(BuildContext context) {
  if (kPlayer) return true;   // ★ وضع المشغّل: لا حسابات ولا اشتراك — المحتوى من سيرفر المستخدم
  final user = AuthService.currentUser;
  // غير مسجّل → نافذة تسجيل الدخول
  if (user == null) {
    showLoginGate(context);
    return false;
  }
  // مشترك مدفوع → مسموح
  if (SubCompat.isPremium) return true;
  // مسجّل بلا اشتراك → بوابة الاشتراك المميّز (بدل الساعة المجانية)
  PayPlansSheet.show(context);
  return false;
}

// ── Lock overlay: طبقة القفل على بطاقات المحتوى للزوار ────────
Widget _buildLockedCard({
  required BuildContext context,
  required Widget child,
  required dynamic item,
  required String type,
}) {
  // المشترك يرى المحتوى بدون قفل
  if (SubCompat.isPremium) return child;
  return Stack(
    children: [
      child,
      Positioned.fill(
        child: Container(
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.38),
            borderRadius: BorderRadius.circular(R.sm),
          ),
          child: Center(
            child: Icon(
              AuthService.currentUser == null
                  ? Icons.person_rounded
                  : Icons.lock_rounded,
              color: C.gold.withOpacity(0.9),
              size: 20,
            ),
          ),
        ),
      ),
    ],
  );
}


class HomePage extends StatefulWidget {
  const HomePage();
  @override State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with AutomaticKeepAliveClientMixin {
  @override bool get wantKeepAlive => true;

  List<_HeroItem> _heroes = [];
  List<Map<String,dynamic>> _featuredActors = [];
  bool _busy  = true;
  int  _hIdx  = 0;

  // ★ v3.9.9: آخر شرائح العرض محفوظة على الجهاز ⇐ تظهر فوراً عند الفتح بدل انتظار المحتوى (كان 5–10 ث)
  static const _kHeroCache = 'home_heroes_v1';
  Future<void> _restoreHeroes() async {
    try {
      final raw = (await SPref.i).getString(_kHeroCache);
      if (raw == null || !mounted || _heroes.isNotEmpty || !Sub.hasServer) return;
      final list = [for (final e in (jsonDecode(raw) as List)) if (e is Map) _HeroItem.fromJson(e)]
          .where((h) => h.item != null && h.backdrop.startsWith('http')).toList();
      if (list.isEmpty) return;
      setState(() { _heroes = list; _busy = false; });
    } catch (_) {}
  }
  void _saveHeroes(List<_HeroItem> hs) {
    final keep = hs.where((h) => h.promo == null && h.item != null && h.backdrop.startsWith('http')).take(6).toList();
    if (keep.length < 2) return;
    unawaited(SPref.i.then((p) => p.setString(_kHeroCache, jsonEncode([for (final h in keep) h.toJson()]))).catchError((_) => true));
    // تحميل مسبق لأول خلفيتين ⇐ الصورة جاهزة في الذاكرة لحظة الظهور
    for (final h in keep.take(2)) {
      if (mounted) precacheImage(CachedNetworkImageProvider(h.backdrop), context).catchError((_) {});
    }
  }

  @override void initState() {
    super.initState();
    _restoreHeroes();
    _build();
    AppState.addListener(_onContent); // ★ تحديث تلقائي عند وصول/تفعيل المحتوى
    SportsFeed.rev.addListener(_onFeed); // ★ إعلانات المباريات + أهم مباريات الأسبوع
    SportsFeed.load();
    Showcase.rev.addListener(_onShowcase); // ★ v3.5: واجهة العرض لغير المشترك
    ArtBook.rev.addListener(_onArt); // ★ v3.5: خلفيات سينمائية لكل عنوان
    HomeBanners.items.addListener(_onFeed); // ★ v3.9.9: بوسترات الإدارة أعلى الرئيسية
    HomeBanners.load();
    HomePins.rev.addListener(_onArt);   // ★ v3.9.9: «الأحدث» من الإدارة
    WatchHistory.rev.addListener(_onFeed); // ★ v4.7: «متابعة المشاهدة» تتحدث فور الرجوع من المشغّل
    HomePins.load();
    ArtBook.load();
    // ★ تأخير تحميل الممثلين — لا يتنافس مع تحميل المحتوى الرئيسي
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) _loadActors();
    });
  }

  @override void dispose() {
    AppState.removeListener(_onContent);
    SportsFeed.rev.removeListener(_onFeed);
    Showcase.rev.removeListener(_onShowcase);
    ArtBook.rev.removeListener(_onArt);
    HomeBanners.items.removeListener(_onFeed);
    HomePins.rev.removeListener(_onArt);
    WatchHistory.rev.removeListener(_onFeed);
    super.dispose();
  }
  void _onFeed() { if (mounted) setState(() {}); }
  void _onShowcase() { _scHeroes = null; if (mounted) setState(() {}); }
  void _onArt() { _rowsKey = -1; if (mounted) { setState(() {}); unawaited(_buildHeroes()); } }

  // ── صفوف الرئيسية (تُحسب مرة لكل تغيّر في المحتوى) ─────────────
  int _rowsKey = -1;
  List<dynamic> _rowNewest = [], _rowTop = [], _rowSeries = [];
  List<(String, List<dynamic>)> _rowSeriesCats = [];
  List<dynamic> _rowSpot = [];
  List<(String, List<dynamic>, String)> _rowMoods = [];
  final Map<String, String> _moodCat = {};
  final Map<String, int> _moodTotal = {};

  void _computeRows() {
    final key = AppState.allMovies.length * 7919 + AppState.allSeries.length + ArtBook.rev.value * 104729 + HomePins.rev.value * 7;
    if (key == _rowsKey) return;
    _rowsKey = key;
    int n(Object? v) => int.tryParse('${v ?? ''}') ?? 0;
    double rate(dynamic e) {
      final r5 = double.tryParse('${e['rating_5based'] ?? ''}');
      if (r5 != null && r5 > 0) return r5 * 2;
      return double.tryParse('${e['rating'] ?? ''}') ?? 0;
    }
    bool img(dynamic e) => WatchHistory.posterOf(e).isNotEmpty;
    bool ok(dynamic e) => img(e) && _isHeroEligible(e);

    final movies = AppState.allMovies.where(ok).toList()
      ..sort((a, b) => n(b['added']).compareTo(n(a['added'])));
    // ★ v3.9.9: المختار من الإدارة أولاً (بالترتيب) ثم الأحدث تلقائياً
    _rowNewest = HomePins.merge(HomePins.movies, movies, 'stream_id', AppState.allMovies, keepAuto: HomePins.autoMovies);
    final fresh = movies.take(500).toList()..sort((a, b) => rate(b).compareTo(rate(a)));
    final shown = _rowNewest.take(8).toSet();
    _rowTop = fresh.where((e) => rate(e) > 0 && !shown.contains(e)).take(15).toList();

    // الأحدث = آخر تعديل، ثم الأحدث إضافةً (رقم أكبر) — بعض السيرفرات لا تحدّث last_modified للجديد
    final series = AppState.allSeries.where(ok).toList()
      ..sort((a, b) {
        final c = n(b['last_modified']).compareTo(n(a['last_modified']));
        return c != 0 ? c : n(b['series_id']).compareTo(n(a['series_id']));
      });
    _rowSeries = HomePins.merge(HomePins.series, series, 'series_id', AppState.allSeries, keepAuto: HomePins.autoSeries);

    final byCat = <String, List<dynamic>>{};
    for (final e in series) {
      final c = e['category_id']?.toString() ?? '';
      if (c.isNotEmpty) byCat.putIfAbsent(c, () => []).add(e);
    }
    String catName(String id) {
      for (final c in AppState.seriesCats) {
        if (c['category_id']?.toString() == id) {
          return (c['category_name']?.toString() ?? '')
              .replaceAll(RegExp(r'^[A-Za-z]{2,3}\s*[|:\-]\s*'), '').trim();
        }
      }
      return '';
    }
    final cats = byCat.entries.where((e) => e.value.length >= 4 && catName(e.key).isNotEmpty).toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));
    _rowSeriesCats = [for (final e in cats.take(3)) (catName(e.key), e.value)];

    // ★ «اختيارات TOTV+ اليوم»: عناوين لها خلفية سينمائية، مختلطة أفلام/مسلسلات، تتبدّل يومياً
    final day = DateTime.now().difference(DateTime(2024)).inDays;
    final pool = [
      ...movies.take(400).where((e) => ArtBook.has(e) && rate(e) >= 6),
      ...series.take(250).where((e) => ArtBook.has(e) && rate(e) >= 6),
    ];
    pool.shuffle(math.Random(day));
    _rowSpot = pool.take(10).toList();

    // ★ «تصفّح حسب المزاج»: أكبر تصنيفات الأفلام + المسلسلات كمربعات ملوّنة
    String nm(List<dynamic> cl, String id) {
      for (final c in cl) {
        if (c['category_id']?.toString() == id) {
          return (c['category_name']?.toString() ?? '')
              .replaceAll(RegExp(r'^[A-Za-z]{2,3}\s*[|:\-]\s*'), '').trim();
        }
      }
      return '';
    }
    final mCat = <String, List<dynamic>>{};
    for (final e in movies) {
      final c = e['category_id']?.toString() ?? '';
      if (c.isNotEmpty) mCat.putIfAbsent(c, () => []).add(e);
    }
    final mc = mCat.entries.where((e) => e.value.length >= 6 && nm(AppState.movieCats, e.key).isNotEmpty).toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));
    final sc = cats.skip(3).take(2);
    _rowMoods = [
      for (final e in mc.take(6)) (nm(AppState.movieCats, e.key), e.value, 'movie'),
      for (final e in sc) (catName(e.key), e.value, 'series'),
    ];
    _moodCat.clear(); _moodTotal.clear();
    for (final e in mc.take(6)) {
      final n = nm(AppState.movieCats, e.key);
      _moodCat[n] = e.key;
      _moodTotal[n] = math.max(AppState.catCounts['movie']?[e.key] ?? 0, e.value.length);
    }
    for (final e in sc) {
      final n = catName(e.key);
      _moodCat[n] = e.key;
      _moodTotal[n] = math.max(AppState.catCounts['series']?[e.key] ?? 0, e.value.length);
    }
  }

  /// فتح تصنيف من «المزاج»: القوائم الكاملة أولاً إن كان المعروض «الرئيسية» فقط
  Future<void> _openMood(String t, List<dynamic> items, String type) async {
    var list = items;
    if (AppState.partial) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 2),
          content: Text('لحظة… نجهّز كل عناوين «$t»', style: T.cairo(s: FS.sm, c: Colors.white))));
      await AppState.ensureFull();
      final id = _moodCat[t] ?? '';
      final src = type == 'series' ? AppState.allSeries : AppState.allMovies;
      final full = src.where((e) => '${e['category_id'] ?? ''}' == id).toList();
      if (full.isNotEmpty) list = full;
    }
    if (!mounted) return;
    Navigator.push(context, _fade(_AllItemsPage(title: t, items: list, type: type, onTap: _openInfo)));
  }

  /// ★ إعلانات المباريات تدخل شريط الإعلانات: الأولى في البداية ثم كل شريحتين
  List<_HeroItem> _withPromos(List<_HeroItem> base) {
    // الإعلانات العامة (ad_) لصفحة الرياضة فقط — الرئيسية لإعلانات المباريات
    if (kPlayer) return base;   // ★ وضع المشغّل: لا إعلانات مباريات
    final promos = SportsFeed.activePromos.where((p) => !p.ad).toList();
    if (promos.isEmpty) return base;
    final out = <_HeroItem>[];
    var pi = 0, bi = 0;
    while (pi < promos.length || bi < base.length) {
      if (pi < promos.length) out.add(_HeroItem.fromPromo(promos[pi++]));
      for (int k = 0; k < 2 && bi < base.length; k++) { out.add(base[bi++]); }
    }
    return out;
  }
  void _onContent() { if (mounted) _build(); }

  Future<void> _build() async {
    if (!mounted) return;

    if (AppState.allMovies.isNotEmpty || AppState.allSeries.isNotEmpty
        || AppState.allLive.isNotEmpty) {
      // ★ Data ready — hide skeleton and build heroes
      if (_busy) setState(() => _busy = false);
      unawaited(_buildHeroes());
      return;
    }

    // ★ التحميل انتهى لكن لا محتوى (لا سيرفر متصل) — أوقف الهيكل العظمي
    //   وأظهر حالة "اتصل بسيرفرك" بدل الانتظار للأبد.
    if (AppState.isLoaded) {
      if (_busy) setState(() => _busy = false);
      return;
    }

    // ★ Data not ready — keep skeleton visible (_busy = true)
    // Shell's onPartialLoad callback will call setState → _build() again
    if (!_busy) setState(() => _busy = true);
  }

  // فلترة المحتوى غير المناسب للـ Hero الرئيسي
  bool _isHeroEligible(dynamic item) {
    final name = (item['name'] ?? '').toString().toLowerCase();
    final cat  = (item['category_name'] ?? '').toString().toLowerCase();
    // استبعاد: أطفال، كرتون، max، disney، adult
    const excluded = ['kids','أطفال','cartoon','baby','children','max ',
                      'disney','adult','xxx','18+','toddler'];
    for (final kw in excluded) {
      if (name.contains(kw) || cat.contains(kw)) return false;
    }
    return true;
  }

  Future<void> _buildHeroes() async {
    if (!mounted) return;
    // ★ v3.6.1: محتوى هذه السنة بخلفيات سينمائية من الفهرس — فوري وبلا TMDB على الجهاز
    final picked = HeroPick.build(movies: AppState.allMovies.where(_isHeroEligible).toList(),
        series: AppState.allSeries.where(_isHeroEligible).toList());
    if (picked.isNotEmpty) {
      setState(() => _heroes = picked);
      if (HeroPick.rich(picked)) { _saveHeroes(picked); return; }
    }
    // فلترة: بدون قنوات أطفال أو max أو كرتون
    final eligibleMovies  = AppState.allMovies.where(_isHeroEligible).take(10).toList();
    final eligibleSeries  = AppState.allSeries.where(_isHeroEligible).take(10).toList();
    final featured = [...eligibleMovies, ...eligibleSeries];
    if (featured.isEmpty) return;
    featured.shuffle();

    // Step 3: أظهر المحتوى فوراً بدون TMDB
    final quickHeroes = <_HeroItem>[];
    for (final item in featured.take(4)) {
      final isTv = AppState.allSeries.contains(item);
      final name = item['name']?.toString() ?? '';
      final icon = item['stream_icon']?.toString() ?? item['cover']?.toString() ?? '';
      quickHeroes.add(_HeroItem(
        item: item, isTv: isTv,
        backdrop: icon, poster: icon,
        title: name, overview: '', rating: '', year: '',
        cast: '', director: '', needsSub: false,
      ));
    }
    if (mounted && _heroes.isEmpty) setState(() => _heroes = quickHeroes);

    // Step 4: حسّن بـ TMDB في الخلفية (بالتوازي)
    _enrichWithTmdb(featured.take(8).toList());
  }

  Future<void> _loadActors() async {
    // جلب أشهر الممثلين من TMDB
    try {
      final r = await DioClient.tmdb.get('https://api.themoviedb.org/3/person/popular',
          queryParameters: {'api_key': TMDB._defaultKey, 'language': 'ar', 'page': 1});
      final results = (r.data['results'] as List?)?.cast<Map>() ?? [];
      if (!mounted) return;
      setState(() {
        _featuredActors = results.take(15).map((p) => <String,dynamic>{
          'id':    p['id'],
          'name':  p['name'] ?? '',
          'photo': p['profile_path'] != null
              ? 'https://image.tmdb.org/t/p/w185${p['profile_path']}' : '',
          'dept':  p['known_for_department'] ?? '',
          'known_for': (p['known_for'] as List?)?.take(1)
              .map((m) => m['title'] ?? m['name'] ?? '').join('') ?? '',
        }).toList();
      });
    } catch (e) { debugPrint('[home_pages] $e'); }
  }

  Widget _buildActorsSection() {
    if (_featuredActors.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());
    return SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
        child: Row(children: [
          Container(width: 3, height: 18, color: C.gold, margin: const EdgeInsets.only(left: 8)),
          Text('نجوم وممثلون', style: TExtra.h2()),
          const Spacer(),
          GestureDetector(
              onTap: () => Navigator.push(context, _fade(ActorPage(
                actorId: _featuredActors.isNotEmpty ? (_featuredActors[0]['id'] as int? ?? 0) : 0,
                actorName: 'نجوم وممثلون',
                photoUrl: ''))),
              child: Text('عرض الكل', style: T.caption(c: C.gold))),
        ]),
      ),
      SizedBox(height: 120, child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemCount: _featuredActors.length,
        itemBuilder: (ctx, i) {
          final a = _featuredActors[i];
          return GestureDetector(
            onTap: () => Navigator.push(ctx, _fade(ActorPage(
                actorId: a['id'] as int, actorName: a['name'].toString(),
                photoUrl: a['photo'].toString()))),
            child: SizedBox(width: 72, child: Column(children: [
              CircleAvatar(radius: 36, backgroundColor: C.surface,
                backgroundImage: (a['photo'] as String).isNotEmpty
                    ? CachedNetworkImageProvider(a['photo'].toString()) : null,
                child: (a['photo'] as String).isEmpty
                    ? const Icon(Icons.person, color: C.dim) : null),
              const SizedBox(height: 5),
              Text(a['name'].toString(), style: T.caption(),
                  maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
              if ((a['known_for'] as String).isNotEmpty)
                Text(a['known_for'].toString(), style: T.caption(c: C.dim),
                    maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
            ])),
          );
        },
      )),
    ]));
  }

  Future<void> _enrichWithTmdb(List items) async {
    // ★ نفحص 8 عناوين بالتوازي (TMDB + الإعلان الترويجي) ونعرض أول 6،
    //   والأولوية لمن له فيديو يعمل تلقائياً داخل التطبيق.
    final probed = await Future.wait(items.take(8).map((item) async {
      final isTv = AppState.allSeries.contains(item);
      final name = item['name']?.toString() ?? '';
      final icon = item['stream_icon']?.toString() ?? item['cover']?.toString() ?? '';
      Map<String, String> tmdb = {};
      try {
        tmdb = await TMDB.search(name, isTv: isTv)
            .timeout(const Duration(seconds: 6), onTimeout: () => <String, String>{});
      } catch (_) {}
      final tid = int.tryParse(tmdb['tmdb_id']?.toString() ?? '') ?? 0;
      bool has = false;
      if (tid > 0) {
        try {
          has = await TmdbTrailerService.byId(tid, isTv: isTv)
              .timeout(const Duration(seconds: 8), onTimeout: () => null) != null;
        } catch (_) {}
      }
      final year = tmdb['year'] ?? '';
      return (has: has, hero: _HeroItem(
        item: item, isTv: isTv,
        backdrop: tmdb['backdrop']?.isNotEmpty == true ? tmdb['backdrop']! : icon,
        poster:   tmdb['poster_sm']?.isNotEmpty == true ? tmdb['poster_sm']! : icon,
        title:    tmdb['title']?.isNotEmpty == true ? tmdb['title']! : name,
        overview: tmdb['overview'] ?? '',
        rating:   tmdb['rating']   ?? '',
        year:     year,
        cast:     tmdb['cast']     ?? '',
        director: tmdb['director'] ?? '',
        needsSub: _isNew(year),
        trailerKey: '',
        tmdbId: tid,
      ));
    }));
    if (!mounted || probed.isEmpty) return;
    probed.sort((a, b) => (b.has ? 1 : 0).compareTo(a.has ? 1 : 0));
    setState(() => _heroes = probed.take(6).map((p) => p.hero).toList());
    _saveHeroes(_heroes);
  }

  // المحتوى الجديد (2025/2026) يحتاج اشتراك
  bool _isNew(String year) {
    if (SubCompat.isPremium) return false;
    if (year.isEmpty) return false;
    final y = int.tryParse(year) ?? 0;
    return y >= 2025;
  }

  // ── حالة: لا محتوى — تتكيّف حسب حالة الاشتراك ────────────
  Widget _buildNoServer(BuildContext context) {
    final isPremium = Sub.isPremium;
    final expired   = Sub.wasExpired && !isPremium;
    return _ActivateScreen(
      expired: expired,
      isPremium: isPremium,
      onSupport: _openSupportWA,
      onRetry: () async {
        ListCache.invalidate();
        await AppState.loadAll(force: true);
        if (mounted) _build();
      },
    );
  }

  // ══════════════════════════════════════════════════════════════
  //  ★ v3.5 — رئيسية العرض: أفلام + مسلسلات + رياضة + توقعات + اشتراك
  // ══════════════════════════════════════════════════════════════
  List<_HeroItem>? _scHeroes;

  List<_HeroItem> _showcaseHeroes() => _scHeroes ??= [
    for (final it in [...Showcase.movies.take(4), ...Showcase.series.take(2)])
      if (Showcase.tmdbOf(it) case final t?)
        _HeroItem(
          item: it, isTv: Showcase.series.contains(it),
          backdrop: t['backdrop'] ?? '', poster: t['poster'] ?? '', title: t['title'] ?? '',
          overview: t['overview'] ?? '', rating: t['rating'] ?? '', year: t['year'] ?? '',
          cast: '', director: '', needsSub: !SubCompat.isPremium,
          tmdbId: int.tryParse(t['tmdb_id'] ?? '') ?? 0),
  ];

  Widget _buildShowcase(BuildContext context) {
    final heroes = _withPromos(_showcaseHeroes());
    final pending = Sub.isPremium && !Sub.hasServer;
    void open(_HeroItem h) {
      if (h.item == null) return;
      openDetail(context, h.item, h.isTv ? 'series' : 'movie');
    }
    return Scaffold(
      backgroundColor: C.bg,
      body: RefreshIndicator(color: C.gold, backgroundColor: C.surface, strokeWidth: 1.5,
        onRefresh: () async {
          await Future.wait([Showcase.load(force: true), SportsFeed.load(force: true)]);
          if (Sub.hasServer) { ListCache.invalidate(); await AppState.loadAll(force: true); await _build(); }
        },
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          cacheExtent: 1600,
          slivers: [
            // ★ v3.9.9: بوسترات/فيديوهات الإدارة تحل محل صور الأفلام في الأعلى ⇐ ثم قناتنا مباشرة
            if (HomeBanners.items.value.isNotEmpty)
              const SliverToBoxAdapter(child: HomeBannerHero())
            else if (heroes.isEmpty)
              const SliverToBoxAdapter(child: SectionTopBar(current: 0)),
            if (heroes.isNotEmpty && HomeBanners.items.value.isEmpty)
              SliverToBoxAdapter(child: _TODHeroCarousel(
                heroes: heroes,
                curIdx: math.min(_hIdx, heroes.length - 1),
                onChanged: (i) => setState(() => _hIdx = i),
                onPlay: (h) { if (h.item == null) return; if (_canPlay(context)) open(h); },
                onInfo: open,
              )),
            const SliverToBoxAdapter(child: TotvLiveCard()),
            if (pending) SliverToBoxAdapter(child: _pendingBanner()),
            // ★ بطاقات المباريات (تُلعب الآن + أفضل مباريات الأسبوع) بشارات الجودات والتوقع
            const SliverToBoxAdapter(child: HomeMatchesRow()),
            // ★ v3.9.1: الريلز في تبويبها فقط (لا تظهر في القوائم الرئيسية)
            SliverToBoxAdapter(child: _predictBanner()),
            if (Showcase.movies.where(ArtBook.has).length >= 3)
              SliverToBoxAdapter(child: SpotlightRow(title: 'اختيارات TOTV+ اليوم',
                  items: Showcase.movies.where(ArtBook.has).take(10).toList(), type: 'movie', onTap: _openInfo)),
            if (Showcase.movies.isNotEmpty) ...[
              SliverToBoxAdapter(child: _SectionHdr(title: 'الأفلام الأكثر رواجاً', onMore: () =>
                  Navigator.push(context, _fade(_AllItemsPage(title: 'الأفلام الأكثر رواجاً',
                      items: Showcase.movies, type: 'movie', onTap: _openInfo))))),
              SliverToBoxAdapter(child: _PortraitRow(items: Showcase.movies, type: 'movie', onTap: _openInfo)),
            ],
            if (Showcase.top.isNotEmpty) ...[
              SliverToBoxAdapter(child: _SectionHdr(title: 'أفضل 10 أفلام', onMore: () =>
                  Navigator.push(context, _fade(_AllItemsPage(title: 'الأعلى تقييماً',
                      items: Showcase.top, type: 'movie', onTap: _openInfo))))),
              SliverToBoxAdapter(child: _Top10Row(items: Showcase.top.take(10).toList(), type: 'movie', onTap: _openInfo)),
            ],
            if (Showcase.series.isNotEmpty) ...[
              SliverToBoxAdapter(child: _SectionHdr(title: 'المسلسلات الأكثر رواجاً', onMore: () =>
                  Navigator.push(context, _fade(_AllItemsPage(title: 'المسلسلات الأكثر رواجاً',
                      items: Showcase.series, type: 'series', onTap: _openInfo))))),
              SliverToBoxAdapter(child: _PortraitRow(items: Showcase.series, type: 'series', onTap: _openInfo)),
            ],
            if (!Showcase.has && Showcase.loading)
              const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator(color: C.gold, strokeWidth: 1.5)))),
            const SliverToBoxAdapter(child: SizedBox(height: 110)),
          ],
        ),
      ),
    );
  }

  Widget _pendingBanner() => Container(
    margin: const EdgeInsets.fromLTRB(16, 10, 16, 4),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: C.green.withOpacity(0.08), borderRadius: BorderRadius.circular(12),
        border: Border.all(color: C.green.withOpacity(0.35))),
    child: Row(textDirection: TextDirection.rtl, children: [
      const Icon(Icons.hourglass_top_rounded, color: C.green, size: 20),
      const SizedBox(width: 10),
      Expanded(child: Text('اشتراكك فعّال — نجهّز سيرفرك الآن، سيظهر محتواك الكامل خلال دقائق',
          textDirection: TextDirection.rtl, style: T.cairo(s: FS.sm, c: Colors.white, w: FontWeight.w700))),
      TextButton(onPressed: _openSupportWA, child: Text('الدعم', style: T.cairo(s: FS.sm, c: C.gold, w: FontWeight.w800))),
    ]),
  );

  Widget _predictBanner() => GestureDetector(
    onTap: () { Sound.nav(); ShellNav.go(3); },
    child: Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [const Color(0xFF1B5E20).withOpacity(0.55), const Color(0xFF0E0E13)],
            begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12)),
      child: Row(textDirection: TextDirection.rtl, children: [
        const Icon(Icons.sports_score_rounded, color: Colors.white, size: 30),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('توقّع النتيجة واربح', style: T.cairo(s: FS.md, w: FontWeight.w900, c: Colors.white)),
          Text('توقّع نتائج المباريات قبل صافرة البداية واربح أياماً مجانية',
              style: T.cairo(s: FS.xs, c: Colors.white70, w: FontWeight.w600)),
        ])),
        const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white54, size: 15),
      ]),
    ),
  );

  void _openSupportWA() {
    final wa = RC.whatsapp.trim();
    final url = wa.isNotEmpty
        ? 'https://wa.me/${wa.replaceAll(RegExp(r'[^0-9]'), '')}'
        : 'https://t.me/${RC.telegram.replaceAll('https://t.me/', '')}';
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)
        .catchError((_) => false);
  }

  // ── Skeleton Loading — بدلاً من الشاشة السوداء ────────
  Widget _buildSkeleton() {
    return Scaffold(
      backgroundColor: C.bg,
      body: SafeArea(
        child: Shimmer.fromColors(
          // ★ Gold shimmer effect matching app identity
          baseColor:  C.surface,
          highlightColor: C.gold.withOpacity(0.15),
          period: const Duration(milliseconds: 1200),
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // ── Hero skeleton ───────────────────────────────
              Container(
                height: 240,
                margin: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: C.surface,
                  borderRadius: BorderRadius.circular(R.md)),
              ),
              // ── Filter chips ────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: List.generate(4, (i) => Container(
                  width: 72, height: 30,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: C.surface,
                    borderRadius: BorderRadius.circular(R.xl)),
                ))),
              ),
              const SizedBox(height: 16),
              // ── Section title ───────────────────────────────
              Container(
                width: 120, height: 14,
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                decoration: BoxDecoration(
                  color: C.surface,
                  borderRadius: BorderRadius.circular(R.sm)),
              ),
              // ── Cards row ────────────────────────────────────
              SizedBox(height: 180, child: ListView.builder(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: 5,
                itemBuilder: (_, i) => Container(
                  width: 110,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(
                    color: C.surface,
                    borderRadius: BorderRadius.circular(R.md)),
                ),
              )),
              const SizedBox(height: 24),
              // ── Second section ─────────────────────────────
              Container(
                width: 140, height: 14,
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                decoration: BoxDecoration(
                  color: C.surface,
                  borderRadius: BorderRadius.circular(R.sm)),
              ),
              SizedBox(height: 180, child: ListView.builder(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: 5,
                itemBuilder: (_, i) => Container(
                  width: 110,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(
                    color: C.surface,
                    borderRadius: BorderRadius.circular(R.md)),
                ),
              )),
            ]),
          ),
        ),
      ),
    );
  }


  Widget build(BuildContext context) {
    super.build(context);
    // ★ إذا وصل المحتوى (أو انتهى التحميل) بينما ما زال الهيكل ظاهراً، حدّث الحالة
    if (_busy && (AppState.isLoaded
        || AppState.allMovies.isNotEmpty
        || AppState.allSeries.isNotEmpty
        || AppState.allLive.isNotEmpty)) {
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _build(); });
    }
    // بدلاً من شاشة بيضاء/سوداء — أظهر skeleton loading
    if (_busy && _heroes.isEmpty) return _buildSkeleton();

    // ★ لا محتوى بعد:
    if (_heroes.isEmpty
        && AppState.allMovies.isEmpty
        && AppState.allSeries.isEmpty
        && AppState.allLive.isEmpty) {
      // مشترك وله سيرفر → المحتوى قيد التحميل → skeleton (لا تُظهر شاشة التفعيل)
      if (Sub.isPremium && Sub.hasServer) {
        // ★ وضع المشغّل: السيرفر انتهى ولم يُرجع شيئاً ⇐ رسالة واضحة بدل هيكل تحميل لا ينتهي
        if (kPlayer && AppState.isLoaded && !_busy) {
          return PlayerNoContent(onRetry: () async {
            ListCache.invalidate();
            await AppState.loadAll(force: true);
            if (mounted) _build();
          });
        }
        if (!AppState.isLoaded && !_busy) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) { AppState.loadAll(); _build(); }
          });
        }
        return _buildSkeleton();
      }
      // ★ v3.5: غير المشترك (أو بانتظار التفعيل) ⇐ رئيسية كاملة بدل شاشة «فعّل اشتراكك»
      if (!Showcase.loaded) Showcase.load();
      if (Showcase.has || Showcase.loading || !Showcase.loaded) return _buildShowcase(context);
      return _buildNoServer(context);
    }

    final heroes = _withPromos(_heroes);
    return Scaffold(
      backgroundColor: C.bg,
      body: RefreshIndicator(color: C.gold, backgroundColor: C.surface, strokeWidth: 1.5,
        onRefresh: () async {
          ListCache.invalidate(); unawaited(HomePins.load(force: true)); await AppState.loadAll(force: true); await _build();
        },
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          cacheExtent: 1600,
          slivers: [
            // ── Hero Carousel (TOD Style) ──
            // ★ v3.9.9: بوسترات/فيديوهات الإدارة تحل محل صور الأفلام في الأعلى
            if (HomeBanners.items.value.isNotEmpty)
              const SliverToBoxAdapter(child: HomeBannerHero())
            else if (heroes.isEmpty)
              const SliverToBoxAdapter(child: SectionTopBar(current: 0)),
            if (heroes.isNotEmpty && HomeBanners.items.value.isEmpty)
              SliverToBoxAdapter(child: _TODHeroCarousel(
                heroes: heroes,
                curIdx: math.min(_hIdx, heroes.length - 1),
                onChanged: (i) => setState(() => _hIdx = i),
                onPlay: _playHero,
                onInfo: _infoHero,
              )),
            // ★ قناة TOTV Live — تظهر فقط حين يفعّلها الأدمن من «استوديو البث»
            if (!kPlayer) const SliverToBoxAdapter(child: TotvLiveCard()),


            // ★ «تُلعب الآن» + «أفضل مباريات كرة القدم هذا الأسبوع» (بطاقات TOD)
            if (!kPlayer) const SliverToBoxAdapter(child: HomeMatchesRow()),
            // ★ v3.9.1: الريلز في تبويبها فقط (لا تظهر في القوائم الرئيسية)

            // ── متابعة المشاهدة (بطاقات عريضة بأسلوب TOD) ──────────
            if (WatchHistory.continueWatching().isNotEmpty) ...[
              SliverToBoxAdapter(child: _SectionHdr(
                title: 'متابعة المشاهدة',
                onMore: () => Navigator.push(context, _fade(_AllItemsPage(
                  title: 'تابع ما بدأت',
                  items: WatchHistory.continueWatching(),
                  type: 'movie',
                  onTap: _openInfo))))),
              SliverToBoxAdapter(child: _ContinueWatchingRow(
                  items: WatchHistory.continueWatching(),
                  onTap: _openInfo)),
            ],

            // ★ v3: الرئيسية = المباريات + الأفلام + المسلسلات فقط (بلا تشوّهات)
            ...() {
              _computeRows();
              return <Widget>[
                // ── ✨ اختيارات اليوم (خلفيات سينمائية) ──
                if (_rowSpot.length >= 3)
                  SliverToBoxAdapter(child: SpotlightRow(title: 'اختيارات TOTV+ اليوم', items: _rowSpot,
                      type: 'movie', onTap: _openInfo)),
                // ── أحدث الأفلام ──
                if (_rowNewest.isNotEmpty) ...[
                  SliverToBoxAdapter(child: _SectionHdr(title: 'أحدث الأفلام', onMore: () =>
                      ShellNav.go(1))),
                  SliverToBoxAdapter(child: _PortraitRow(
                      items: _rowNewest, type: 'movie', onTap: _openInfo)),
                ],
                // ── أفضل الأفلام ──
                if (_rowTop.isNotEmpty) ...[
                  SliverToBoxAdapter(child: _SectionHdr(title: 'أفضل 10 أفلام', onMore: () =>
                      ShellNav.go(1))),
                  SliverToBoxAdapter(child: _Top10Row(
                      items: _rowTop.take(10).toList(), type: 'movie', onTap: _openInfo)),
                ],
                // ── أحدث المسلسلات ──
                if (_rowSeries.isNotEmpty) ...[
                  SliverToBoxAdapter(child: _SectionHdr(title: 'أحدث المسلسلات', onMore: () =>
                      ShellNav.go(2))),
                  SliverToBoxAdapter(child: _PortraitRow(
                      items: _rowSeries, type: 'series', onTap: _openInfo)),
                ],
                // ── ✨ تصفّح حسب المزاج ──
                if (_rowMoods.length >= 2)
                  SliverToBoxAdapter(child: MoodGrid(groups: _rowMoods, totals: _moodTotal, onOpen: _openMood)),
                // ── تصنيفات المسلسلات ──
                for (final (title, items) in _rowSeriesCats) ...[
                  SliverToBoxAdapter(child: _SectionHdr(title: title, onMore: () =>
                      Navigator.push(context, _fade(_AllItemsPage(
                          title: title, items: items, type: 'series', onTap: _openInfo))))),
                  SliverToBoxAdapter(child: _PortraitRow(
                      items: items.take(15).toList(), type: 'series', onTap: _openInfo)),
                ],
              ];
            }(),

            const SliverToBoxAdapter(child: SizedBox(height: 110)),
          ])));
  }

  void _playHero(_HeroItem h) {
    if (!_canPlay(context)) return;
    Ads.show();
    GuestSession.startPlayback();
    if (h.isTv) { Navigator.push(context, _fade(SeriesDetailPage(series: h.item))); return; }
    Navigator.push(context, _fade(PlayerPage(
        urls: Api.movieUrls(h.item), title: h.title, item: h.item)));
  }

  void _infoHero(_HeroItem h) {
    _showInfo(h.item, h.isTv ? 'series' : 'movie',
        backdrop: h.backdrop, poster: h.poster, title: h.title,
        overview: h.overview, rating: h.rating, year: h.year,
        cast: h.cast, director: h.director, needsSub: h.needsSub);
  }

  void _openInfo(dynamic item, String type) {
    Sound.hapticL();
    _showInfoLazy(item, type);
  }

  // ترشيحات ذكية بناءً على تاريخ المشاهدة
  List<dynamic> _getRecommended() {
    final pool = [...AppState.allMovies, ...AppState.allSeries];
    return WatchHistory.recommend(pool);
  }

  // ── القنوات العراقية ──────────────────────────────────────────
  // يلتقط القنوات التي فئتها أو اسمها يحتوي كلمات عراقية.
  static const List<String> _iraqiKw = [
    'عراق', 'العراق', 'عراقية', 'عراقي',
    'iraq', 'iraqi', 'iq', 'iraqe', 'bagdad', 'baghdad', 'بغداد',
  ];

  bool _isIraqiText(String s) {
    final t = s.toLowerCase();
    for (final kw in _iraqiKw) {
      if (t.contains(kw)) return true;
    }
    return false;
  }

  List<dynamic>? _iraqiCache;
  int _iraqiCacheLen = -1;

  List<dynamic> _iraqiChannels() {
    if (AppState.allLive.isEmpty) return const [];
    // ★ memoize — لا نعيد المسح إلا عند تغيّر قائمة القنوات
    if (_iraqiCache != null && _iraqiCacheLen == AppState.allLive.length) {
      return _iraqiCache!;
    }
    // 1) جمع معرّفات الفئات العراقية من liveCats
    final iraqiCatIds = <String>{};
    for (final c in AppState.liveCats) {
      final nm = (c['category_name'] ?? '').toString();
      if (_isIraqiText(nm)) {
        final id = (c['category_id'] ?? '').toString();
        if (id.isNotEmpty) iraqiCatIds.add(id);
      }
    }
    // 2) فلترة القنوات: حسب الفئة أو اسم القناة
    final out = <dynamic>[];
    for (final ch in AppState.allLive) {
      final catId = (ch['category_id'] ?? '').toString();
      final name  = (ch['name'] ?? '').toString();
      final catNm = (ch['category_name'] ?? '').toString();
      if (iraqiCatIds.contains(catId) ||
          _isIraqiText(name) || _isIraqiText(catNm)) {
        out.add(ch);
      }
    }
    _iraqiCache = out;
    _iraqiCacheLen = AppState.allLive.length;
    return out;
  }

  // ── باقة كأس العالم ───────────────────────────────────────────
  static const List<String> _worldCupKw = [
    'كاس العالم', 'كأس العالم', 'مونديال', 'المونديال', 'كاس عالم',
    'world cup', 'worldcup', 'fifa', 'mondial', 'قطر 2022', 'كاس',
    'bein', 'بين سبورت', 'الكاس', 'alkass',
  ];
  bool _isWorldCupText(String s) {
    final t = s.toLowerCase();
    for (final kw in _worldCupKw) {
      if (t.contains(kw)) return true;
    }
    return false;
  }

  List<dynamic>? _wcCache;
  int _wcCacheLen = -1;
  List<dynamic> _worldCupChannels() {
    if (AppState.allLive.isEmpty) return const [];
    if (_wcCache != null && _wcCacheLen == AppState.allLive.length) {
      return _wcCache!;
    }
    final wcCatIds = <String>{};
    for (final c in AppState.liveCats) {
      final nm = (c['category_name'] ?? '').toString();
      if (_isWorldCupText(nm)) {
        final id = (c['category_id'] ?? '').toString();
        if (id.isNotEmpty) wcCatIds.add(id);
      }
    }
    final out = <dynamic>[];
    for (final ch in AppState.allLive) {
      final catId = (ch['category_id'] ?? '').toString();
      final name  = (ch['name'] ?? '').toString();
      final catNm = (ch['category_name'] ?? '').toString();
      if (wcCatIds.contains(catId) ||
          _isWorldCupText(name) || _isWorldCupText(catNm)) {
        out.add(ch);
      }
    }
    _wcCache = out;
    _wcCacheLen = AppState.allLive.length;
    return out;
  }
  Future<List<String>> _resolveUrls(dynamic item, String type) async {
    final id = item['stream_id']?.toString() ?? '';
    if (id.isNotEmpty) {
      if (type == 'live') return Api.liveUrls(item);
      if (type == 'movie') return Api.movieUrls(item);
    }
    // البحث عن ID من السيرفر باسم المحتوى
    try {
      final name = (item['name'] ?? '').toString();
      final action = type == 'series' ? 'get_series' : 'get_vod_streams';
      final list = await Api.getList(action);
      final found = list.firstWhere(
        (e) => (e['name'] ?? '').toString().toLowerCase() == name.toLowerCase(),
        orElse: () => null,
      );
      if (found != null) {
        if (type == 'movie') return Api.movieUrls(found);
        if (type == 'live') return Api.liveUrls(found);
      }
    } catch (e) { debugPrint('[home_pages] $e'); }
    return [];
  }

  void _showInfo(dynamic item, String type, {
    String backdrop = '', String poster = '', String title = '',
    String overview = '', String rating = '', String year = '',
    String cast = '', String director = '', bool needsSub = false}) {
    if (item == null) return;
    openDetail(context, item, type, tmdb: {
      'backdrop': backdrop, 'poster': poster, 'title': title, 'overview': overview,
      'rating': rating, 'year': year, 'cast': cast, 'director': director,
    }..removeWhere((_, v) => v.isEmpty));
  }

  void _showInfoLazy(dynamic item, String type) {
    openDetail(context, item, type);
  }

  void _openHistoryItem(Map<String,dynamic> h) {
    Sound.hapticL();
    final item = h['item'] ?? h;
    final type = h['type']?.toString() ?? 'movie';
    _showInfoLazy(item, type);
  }
}


// ══════════════════════════════════════════════════════════════
//  HERO ITEM DATA
// ══════════════════════════════════════════════════════════════
class _HeroItem {
  final dynamic item; final bool isTv;
  final String backdrop, poster, title, overview, rating, year, cast, director;
  final bool needsSub;
  final String trailerKey; // YouTube key for trailer overlay
  final int tmdbId;        // ★ لجلب الإعلان المتحرّك بدقة
  final MatchPromo? promo; // ★ شريحة «إعلان مباراة» (صورة يومية + عدّاد)
  const _HeroItem({required this.item, required this.isTv,
      required this.backdrop, required this.poster, required this.title,
      required this.overview, required this.rating, required this.year,
      required this.cast, required this.director, required this.needsSub,
      this.trailerKey = '', this.tmdbId = 0, this.promo});

  Map<String, dynamic> toJson() => {'item': item, 'tv': isTv, 'b': backdrop, 'p': poster, 't': title, 'o': overview,
      'r': rating, 'y': year, 'c': cast, 'd': director, 'n': needsSub, 'k': trailerKey, 'id': tmdbId};
  factory _HeroItem.fromJson(Map j) => _HeroItem(item: j['item'], isTv: j['tv'] == true, backdrop: '${j['b'] ?? ''}',
      poster: '${j['p'] ?? ''}', title: '${j['t'] ?? ''}', overview: '${j['o'] ?? ''}', rating: '${j['r'] ?? ''}',
      year: '${j['y'] ?? ''}', cast: '${j['c'] ?? ''}', director: '${j['d'] ?? ''}', needsSub: j['n'] == true,
      trailerKey: '${j['k'] ?? ''}', tmdbId: (j['id'] as num?)?.toInt() ?? 0);

  factory _HeroItem.fromPromo(MatchPromo p) => _HeroItem(
      item: null, isTv: false, backdrop: p.img, poster: p.img, title: p.title,
      overview: '', rating: '', year: '', cast: '', director: '', needsSub: false,
      promo: p);
}

// ══════════════════════════════════════════════════════════════
//  CINEMA HERO CAROUSEL — أحدث تصميم 2025
//  • خلفية تتغير لون مع كل بوستر (Color Bleed Effect)
//  • تدرج سواد ناعم متعدد الطبقات
//  • معلومات شاملة مع Trailer button
//  • Auto-slide مع Parallax Effect
// ══════════════════════════════════════════════════════════════
class _TODHeroCarousel extends StatefulWidget {
  final List<_HeroItem> heroes;
  final int curIdx;
  final void Function(int) onChanged;
  final void Function(_HeroItem) onPlay;
  final void Function(_HeroItem) onInfo;
  final int tab;   // ★ التبويب الذي يعيش فيه (لإيقاف الإعلان عند مغادرته)
  const _TODHeroCarousel({
    this.tab = 0,
    required this.heroes, required this.curIdx,
    required this.onChanged, required this.onPlay, required this.onInfo,
    super.key,
  });
  @override State<_TODHeroCarousel> createState() => _TODHeroCarouselState();
}

class _TODHeroCarouselState extends State<_TODHeroCarousel>
    with SingleTickerProviderStateMixin {
  late final PageController _pc;
  Timer? _auto;
  // Ambient color extracted from current poster
  Color _ambientColor = C.goldBg;
  final Map<String, Color> _colorCache = {};

  // TV Remote: when D-Pad left/right → change hero
  void _tvLeft()  { if (_pc.hasClients && widget.curIdx > 0) _pc.animateToPage(widget.curIdx - 1, duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic); }
  void _tvRight() { if (_pc.hasClients && widget.curIdx < widget.heroes.length - 1) _pc.animateToPage(widget.curIdx + 1, duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic); }
  void _tvSelect(){
    if (widget.heroes.isEmpty) return;
    final h = widget.heroes[widget.curIdx];
    if (h.promo != null) { SportsActions.openPromo(context, h.promo!); return; }
    widget.onPlay(h);
  }

  // ★ الإعلان المتحرّك (Trailer) للشريحة الحالية
  TrailerSource? _tSrc;
  int   _tFor = -1;
  bool  _tOn  = false;
  Timer? _tDelay;
  late final TrailerGate _gate = TrailerGate(tab: widget.tab)..addListener(_onGate);
  void _onGate() { if (mounted) setState(() {}); }

  @override
  void initState() {
    super.initState();
    _pc = PageController(viewportFraction: 1.0);
    _startAuto();
    if (widget.heroes.isNotEmpty) _extractColor(widget.heroes[widget.curIdx].backdrop);
    _scheduleTrailer(widget.curIdx);
    if (TrailerPolicy.enabled) _prefetchTrailers();
  }

  /// ★ جلب مفاتيح الإعلانات مسبقاً (مخزّنة) ⇐ يبدأ الإعلان فور استقرار الشريحة
  Future<void> _prefetchTrailers() async {
    final list = List<_HeroItem>.from(widget.heroes.take(8));
    for (final h in list) {
      if (!mounted) return;
      if (h.promo != null) continue;
      try {
        await TmdbTrailerService.byTitle(h.title, isTv: h.isTv,
            tmdbId: h.tmdbId > 0 ? h.tmdbId : null);
      } catch (_) {}
    }
  }

  @override
  void didChangeDependencies() { super.didChangeDependencies(); _gate.attach(context); }

  @override
  void didUpdateWidget(covariant _TODHeroCarousel old) {
    super.didUpdateWidget(old);
    // بيانات TMDB وصلت للشريحة الحالية ⇐ أعد المحاولة بالعنوان الصحيح
    final i = widget.curIdx;
    if (i < widget.heroes.length && i < old.heroes.length &&
        (old.heroes[i].title != widget.heroes[i].title ||
         old.heroes[i].tmdbId != widget.heroes[i].tmdbId) && !_tOn) {
      _scheduleTrailer(i);
    }
    if (old.heroes.length != widget.heroes.length) _prefetchTrailers();
  }

  @override
  void dispose() {
    _auto?.cancel(); _tDelay?.cancel();
    _gate.removeListener(_onGate); _gate.dispose();
    _pc.dispose(); super.dispose();
  }

  /// يبدأ الإعلان بعد استقرار الشريحة ثانيتين — لا تحميل أثناء التمرير السريع
  void _scheduleTrailer(int i) {
    _tDelay?.cancel();
    if (_tSrc != null || _tOn) setState(() { _tSrc = null; _tOn = false; });
    if (i < 0 || i >= widget.heroes.length) return;
    if (widget.heroes[i].promo != null) return;   // شريحة مباراة: صورة + عدّاد
    if (!TrailerPolicy.enabled) return;            // جهاز ضعيف / شاشة / موقوف من الإدارة
    _tDelay = Timer(const Duration(milliseconds: 700), () async {
      if (!mounted || widget.curIdx != i || i >= widget.heroes.length) return;
      final h = widget.heroes[i];
      final src = await TmdbTrailerService.byTitle(h.title, isTv: h.isTv,
          tmdbId: h.tmdbId > 0 ? h.tmdbId : null);
      if (!mounted || widget.curIdx != i || src == null) return;
      // ★ كان التبديل التلقائي (كل 6 ث) ينقل الشريحة قبل أن يجهز يوتيوب
      //   فلا يظهر الإعلان أبداً. نوقفه أثناء التحميل (حتى 14 ث) ثم نعيده إن فشل.
      _auto?.cancel();
      _auto = Timer(const Duration(seconds: 14), () { if (!_tOn) { _nextHero(); _startAuto(); } });
      setState(() { _tSrc = src; _tFor = i; });
    });
  }

  void _onTrailerReady() {
    if (!mounted) return;
    setState(() => _tOn = true);
    // الإعلان يعمل ⇐ أوقف التبديل كل 6 ثوانٍ، وانتقل بعد 45 ثانية أو عند نهايته
    _auto?.cancel();
    _auto = Timer(const Duration(seconds: 45), _nextHero);
  }

  void _nextHero() {
    if (!mounted || widget.heroes.isEmpty || !_pc.hasClients) return;
    _pc.animateToPage((widget.curIdx + 1) % widget.heroes.length,
        duration: const Duration(milliseconds: 900), curve: Curves.easeInOutCubic);
  }

  void _startAuto() {
    _auto?.cancel();
    _auto = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || widget.heroes.isEmpty) return;
      final next = (widget.curIdx + 1) % widget.heroes.length;
      _pc.animateToPage(next,
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeInOutCubic);
    });
  }

  Future<void> _extractColor(String imageUrl) async {
    if (imageUrl.isEmpty) return;
    if (_colorCache.containsKey(imageUrl)) {
      if (mounted) setState(() => _ambientColor = _colorCache[imageUrl]!);
      return;
    }
    // استخرج اللون الرئيسي من رقمي الـ URL (hash بسيط بدون package)
    // تُحاكي الـ palette extraction باستخدام تجزئة الـ URL
    try {
      final hash = imageUrl.hashCode.abs();
      // ألوان سينمائية دافئة — تتغير مع كل محتوى
      final colors = [
        const Color(0xFF1A0A02), // بني داكن دافئ
        const Color(0xFF020A1A), // أزرق داكن
        const Color(0xFF0A1A02), // أخضر داكن
        const Color(0xFF1A0205), // أحمر داكن
        const Color(0xFF0D0A1A), // بنفسجي داكن
        const Color(0xFF1A1002), // ذهبي داكن
        const Color(0xFF001A10), // فيروزي داكن
        const Color(0xFF1A0A15), // وردي داكن
      ];
      final color = colors[hash % colors.length];
      _colorCache[imageUrl] = color;
      if (mounted) setState(() => _ambientColor = color);
    } catch (e) { debugPrint('[home_pages] $e'); }
  }

  @override
  Widget build(BuildContext context) {
    final top  = MediaQuery.of(context).padding.top;
    final size = MediaQuery.of(context).size;
    final h    = size.height * 0.60; // ★ 60% — يُظهر المحتوى أسفل Hero

    return AnimatedContainer(
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeInOut,
      height: h + top,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [
            _ambientColor.withOpacity(0.95),
            Colors.black.withOpacity(0.6),
            Colors.black,
          ],
        ),
      ),
      child: Stack(children: [
        // ── Background Images with PageView ────────────────
        PageView.builder(
          controller: _pc,
          itemCount: widget.heroes.length,
          onPageChanged: (i) {
            widget.onChanged(i);
            _startAuto();
            if (i < widget.heroes.length) _extractColor(widget.heroes[i].backdrop);
            _scheduleTrailer(i);
          },
          itemBuilder: (_, i) => _buildBg(widget.heroes[i]),
        ),

        // ── ★ الإعلان المتحرّك فوق الصورة (صامت، يتكرّر، يختفي بهدوء إن فشل) ──
        if (_tSrc != null && _tFor == widget.curIdx)
          Positioned.fill(child: HeroTrailerPlayer(
            key: ValueKey('hero_${_tFor}_${_tSrc!.id}'),
            source: _tSrc!,
            active: _gate.active,
            onReady: _onTrailerReady,
            onFailed: () {
              if (!mounted) return;
              // ★ جرّب إعلاناً بديلاً لنفس المحتوى قبل الرجوع للصورة
              final alt = _tSrc == null ? null : TmdbTrailerService.alternative(_tSrc!);
              if (alt != null) { setState(() { _tSrc = alt; _tOn = false; }); return; }
              setState(() { _tSrc = null; _tOn = false; });
              _startAuto();
            },
            onEnded: _nextHero,
          )),

        // ── Multi-layer gradient overlay (cinematic) ───────
        Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            stops: const [0.0, 0.25, 0.55, 0.75, 1.0],
            colors: [
              Colors.black.withOpacity(0.55),  // top — مساحة للـ header
              Colors.transparent,               // وسط شفاف — يظهر الصورة
              Colors.black.withOpacity(0.3),
              Colors.black.withOpacity(0.75),
              Colors.black,                     // أسفل — ناعم كامل
            ],
          ),
        ))),

        // ── Ambient color bleed at bottom ──────────────────
        Positioned(bottom: 0, left: 0, right: 0, height: 180,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 600),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter, end: Alignment.bottomCenter,
                colors: [Colors.transparent, _ambientColor.withOpacity(0.4), Colors.black],
              ),
            ),
          ),
        ),

        // ── Top header: Logo + Subscribe ──────────────────
        Positioned(top: top + 10, left: 16, right: 16,
          child: Row(children: [
            ShaderMask(
              shaderCallback: (b) => const LinearGradient(
                colors: [C.gold, C.imdb, C.goldDim],
              ).createShader(b),
              blendMode: BlendMode.srcIn,
              child: Text('TOTV+',
          textDirection: TextDirection.ltr,
                style: TExtra.cinzel(s: FS.xl, c: C.textPri, w: FontWeight.w900)
                    .copyWith(letterSpacing: 4))),
            const Spacer(),
            // Network quality indicator
            _NetQualityBadge(),
            const SizedBox(width: 10),
            if (!SubCompat.isPremium)
              GestureDetector(
                onTap: () => PayPlansSheet.show(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [C.gold, Color(0xFFF5A623)]),
                    borderRadius: BorderRadius.circular(R.sm),
                    boxShadow: [BoxShadow(
                        color: C.gold.withOpacity(0.4), blurRadius: FS.sm, spreadRadius: 1)]),
                  child: Text('اشتراك',
                      style: T.cairo(s: FS.sm, w: FontWeight.w800, c: Colors.black)))),
          ]),
        ),

        // ── ★ الأقسام العلوية: رياضة · أفلام · مسلسلات (بأسلوب TOD) ──
        Positioned(top: top + 54, left: 16, right: 16,
          child: TopSectionTabs(current: widget.tab)),

        // ── ★ زر الصوت — يظهر فقط حين يعمل الإعلان ─────────
        Positioned(top: top + 104, left: 16,
          child: AnimatedOpacity(
            opacity: _tOn ? 1 : 0,
            duration: const Duration(milliseconds: 400),
            child: IgnorePointer(ignoring: !_tOn, child: const TrailerMuteButton()),
          )),

        // ── Content info overlay ───────────────────────────
        if (widget.curIdx < widget.heroes.length)
          Positioned(bottom: 0, left: 0, right: 0,
            child: _buildInfo(widget.heroes[widget.curIdx], context)),

        // ── Progress dots ──────────────────────────────────
        Positioned(bottom: 16, left: 0, right: 0,
          child: Center(child: Row(mainAxisSize: MainAxisSize.min,
            children: List.generate(math.min(widget.heroes.length, 8), (i) =>
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                width: i == widget.curIdx ? 24 : 5,
                height: 3,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: i == widget.curIdx
                      ? C.gold : Colors.white.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(R.tiny),
                ))))),
        ),
      ]),
    );
  }

  void _showTrailerOverlay(BuildContext ctx, String ytKey, String title) {
    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TrailerOverlay(ytKey: ytKey, title: title),
    );
  }

  Widget _buildBg(_HeroItem h) {
    final url = _imgUrl(h.backdrop.isNotEmpty ? h.backdrop : h.poster);
    return Stack(fit: StackFit.expand, children: [
      url.isNotEmpty
        ? CachedNetworkImage(
            imageUrl: url, fit: BoxFit.cover,
            fadeInDuration: const Duration(milliseconds: 400),
            memCacheHeight: 500,
            errorWidget: (_, __, ___) => Container(color: C.surface))
        : Container(color: C.surface),
      // Cinematic gradient — أغمق في الأسفل
      DecoratedBox(decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [
            Colors.black.withOpacity(0.05),
            Colors.black.withOpacity(0.2),
            Colors.black.withOpacity(0.75),
            Colors.black.withOpacity(0.97),
          ],
          stops: const [0.0, 0.3, 0.7, 1.0]))),
      // Left/right vignette
      DecoratedBox(decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerRight, end: Alignment.centerLeft,
          colors: [Colors.transparent, Colors.black.withOpacity(0.15)]))),
    ]);
  }

  Widget _buildInfo(_HeroItem h, BuildContext ctx) {
    if (h.promo != null) return PromoHeroInfo(promo: h.promo!);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 44),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min, children: [
        // ── Genre / Category tags ─────────────────────────
        Row(children: [
          if (h.isTv)
            _TypeTag('مسلسل', color: const Color(0xFF9C27B0))
          else
            _TypeTag('فيلم', color: const Color(0xFF1565C0)),
          if (h.needsSub) ...[
            const SizedBox(width: 6),
            _TypeTag('حصري ✦', color: C.gold, textColor: Colors.black),
          ],
        ]),
        const SizedBox(height: 8),

        // ── Title ─────────────────────────────────────────
        Text(h.title,
          style: T.cairo(s: FS.x2l, w: FontWeight.w900)
              .copyWith(letterSpacing: -0.5,
                  shadows: [const Shadow(blurRadius: FS.xl, color: Colors.black)]),
          maxLines: 2, overflow: TextOverflow.ellipsis),

        // ── Meta: Rating + Year ───────────────────────────
        const SizedBox(height: 6),
        Row(children: [
          if (h.rating.isNotEmpty && h.rating != '0.0') ...[
            const Icon(Icons.star_rounded, color: C.imdb, size: 14),
            const SizedBox(width: 3),
            Text(h.rating, style: TExtra.mont(s: FS.sm, c: C.imdb, w: FontWeight.w700)),
            const SizedBox(width: 10),
          ],
          if (h.year.isNotEmpty) ...[
            Text(h.year.length >= 4 ? h.year.substring(0,4) : h.year,
                style: TExtra.mont(s: FS.sm, c: Colors.white54)),
            const SizedBox(width: 10),
          ],
          Container(width: 4, height: 4,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: C.textDim)),
          const SizedBox(width: 10),
          Text('HD', style: TExtra.mont(s: FS.sm, c: C.textDim)),
        ]),

        // ── Overview ──────────────────────────────────────
        if (h.overview.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(h.overview,
            style: T.cairo(s: FS.sm, c: Colors.white60)
                .copyWith(height: 1.5),
            maxLines: 2, overflow: TextOverflow.ellipsis),
        ],

        const SizedBox(height: 14),

        // ── Action Buttons ────────────────────────────────
        Row(children: [
          // Trailer button — shows when trailerKey available
          if (h.trailerKey.isNotEmpty) ...[
            GestureDetector(
              onTap: () => _showTrailerOverlay(ctx, h.trailerKey, h.title),
              child: Container(width: 46, height: 46,
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(R.md),
                  border: Border.all(color: Colors.red.withOpacity(0.5), width: 0.8)),
                child: const Icon(Icons.play_circle_outline_rounded, color: Colors.red, size: 20))),
            const SizedBox(width: 10),
          ],

          // Info button
          GestureDetector(
            onTap: () => widget.onInfo(h),
            child: Container(width: 46, height: 46,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(R.md),
                border: Border.all(color: Colors.white.withOpacity(0.25), width: 0.8)),
              child: const Icon(Icons.info_outline_rounded, color: C.textPri, size: 20))),

          const SizedBox(width: 10),

          // Watchlist button
          GestureDetector(
            onTap: () {
              final inWl = WL.has(h.item);
              WL.toggle(h.item, h.isTv ? 'series' : 'movie');
            },
            child: Container(width: 46, height: 46,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(R.md),
                border: Border.all(color: Colors.white.withOpacity(0.25), width: 0.8)),
              child: const Icon(Icons.add_rounded, color: C.textPri, size: 22))),
        ]),
      ]),
    );
  }
}

// _MetaChip class is defined elsewhere in file


// ── Meta Chip (used in Info Sheet) ──────────────────────────
class _MetaChip extends StatelessWidget {
  final String text;
  const _MetaChip(this.text);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(R.sm),
        border: Border.all(color: Colors.white.withOpacity(0.15), width: 0.5)),
    child: Text(text, style: TExtra.mont(s: FS.sm, c: C.grey)));
}


// ── Type Tag (for hero carousel) ─────────────────────────────
class _TypeTag extends StatelessWidget {
  final String text;
  final Color color;
  final Color textColor;
  const _TypeTag(this.text, {required this.color, this.textColor = Colors.white});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
        color: color.withOpacity(0.25),
        borderRadius: BorderRadius.circular(R.sm),
        border: Border.all(color: color.withOpacity(0.5), width: 0.5)),
    child: Text(text, style: TExtra.mont(s: FS.sm, c: textColor, w: FontWeight.w700)));
}

// ── Network Quality Badge ─────────────────────────────────────
class _NetQualityBadge extends StatefulWidget {
  @override State<_NetQualityBadge> createState() => _NetQualityBadgeState();
}
class _NetQualityBadgeState extends State<_NetQualityBadge> {
  String _quality = '';
  Color  _color   = Colors.green;
  Timer? _timer;

  @override void initState() { super.initState(); _check(); _timer = Timer.periodic(const Duration(seconds: 30), (_) => _check()); }
  @override void dispose() { _timer?.cancel(); super.dispose(); }

  Future<void> _check() async {
    try {
      final sw = Stopwatch()..start();
      await DioClient.tmdb
          .get('https://api.themoviedb.org/3/configuration?api_key=${TMDB._defaultKey}',
               options: Options(receiveTimeout: const Duration(seconds: 3)))
          .timeout(const Duration(seconds: 3));
      sw.stop();
      final ms = sw.elapsedMilliseconds;
      if (!mounted) return;
      setState(() {
        if (ms < 300)       { _quality = 'ممتاز'; _color = C.green; }
        else if (ms < 800)  { _quality = 'جيد';   _color = C.imdb; }
        else if (ms < 1500) { _quality = 'بطيء';  _color = const Color(0xFFFF9800); }
        else                { _quality = 'ضعيف';  _color = C.red; }
      });
    } catch (_) {
      if (mounted) setState(() { _quality = 'لا إنترنت'; _color = C.red; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_quality.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
          color: _color.withOpacity(0.15),
          borderRadius: BorderRadius.circular(R.md),
          border: Border.all(color: _color.withOpacity(0.3))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 5, height: 5,
            decoration: BoxDecoration(shape: BoxShape.circle, color: _color)),
        const SizedBox(width: 4),
        Text(_quality, style: TExtra.mont(s: FS.xs, c: _color, w: FontWeight.w700)),
      ]),
    );
  }
}


// ══════════════════════════════════════════════════════════════
//  TOD INFO SHEET — مثل الصورة تماماً
// ══════════════════════════════════════════════════════════════
class _TODInfoSheet extends StatefulWidget {
  final dynamic item; final String type;
  final String backdrop, poster, title, overview, rating, year, cast, director;
  final bool needsSub;
  final bool isLive;
  _TODInfoSheet({required this.item, required this.type,
      required this.backdrop, required this.poster, required this.title,
      required this.overview, required this.rating, required this.year,
      required this.cast, required this.director, required this.needsSub,
      this.isLive = false});
  @override State<_TODInfoSheet> createState() => _TODInfoSheetState();
}

class _TODInfoSheetState extends State<_TODInfoSheet> {
  bool _inWl = false;
  String _trailerKey = '';
  bool _trailerLoading = false;

  @override void initState() {
    super.initState();
    _inWl = WL.has(widget.item);
    // Auto-load trailer key from poster key (TMDB)
    _fetchTrailerKey();
  }

  Future<void> _fetchTrailerKey() async {
    if (widget.isLive) return;
    setState(() => _trailerLoading = true);
    try {
      final key = await TMDB.getTrailerKeyByName(
        widget.title.isNotEmpty ? widget.title : (widget.item['name']?.toString() ?? ''),
        isTv: widget.type == 'series',
      ).timeout(const Duration(seconds: 6));
      if (mounted && key != null && key.isNotEmpty) {
        setState(() { _trailerKey = key; _trailerLoading = false; });
      } else {
        if (mounted) setState(() => _trailerLoading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _trailerLoading = false);
    }
  }

  void _showTrailer() {
    if (_trailerKey.isEmpty) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TrailerOverlay(ytKey: _trailerKey, title: widget.title),
    );
  }

  void _play() {
    if (!_canPlay(context)) return;
    Navigator.pop(context);
    Ads.show();
    GuestSession.startPlayback();
    WatchHistory.addItem(widget.item, widget.type);
    if (widget.type == 'series') {
      Navigator.push(context, _fade(SeriesDetailPage(series: widget.item)));
      return;
    }
    final urls = widget.type == 'live'
        ? Api.liveUrls(widget.item)
        : Api.movieUrls(widget.item);
    Navigator.push(context, _fade(PlayerPage(urls: urls, title: widget.title,
        isLive: widget.type == 'live', item: widget.item)));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xF2080808), // شبه شفاف عميق
        borderRadius: const BorderRadius.vertical(top: Radius.circular(S.rXl)),
        border: Border.all(color: CC.glassBdr, width: 0.5)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // Handle
        Container(width: 40, height: 4, margin: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(color: C.dim.withOpacity(0.6),
                borderRadius: BorderRadius.circular(R.tiny))),

        // ── Backdrop ──────────────────────────────────────
        Stack(children: [
          // زر الإغلاق
          Positioned(top: 12, left: 12, child: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(width: 32, height: 32,
              decoration: BoxDecoration(shape: BoxShape.circle,
                  color: Colors.black.withOpacity(0.6)),
              child: const Icon(Icons.close_rounded, color: C.textPri, size: 18)))),

          SizedBox(height: 260, width: double.infinity,
            child: ClipRRect(borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(S.rXl), topRight: Radius.circular(S.rXl)),
              child: widget.backdrop.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: widget.backdrop,
                      fit: BoxFit.cover,
                      memCacheHeight: 400,
                      fadeInDuration: const Duration(milliseconds: 200),
                      errorWidget: (_, __, ___) => widget.poster.isNotEmpty
                          ? CachedNetworkImage(imageUrl: widget.poster, fit: BoxFit.cover)
                          : SmartPoster(item: widget.item, isTv: widget.type == 'series',
                              fit: BoxFit.cover))
                  : SmartPoster(item: widget.item, isTv: widget.type == 'series',
                      fit: BoxFit.cover))),
          Container(height: 220, decoration: BoxDecoration(gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Colors.transparent, C.surface.withOpacity(0.98)]))),
        ]),

        // ── Content ───────────────────────────────────────
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Poster + Title row (TOD style)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // Poster/Logo
              if (widget.poster.isNotEmpty)
                ClipRRect(borderRadius: BorderRadius.circular(R.md),
                  child: SizedBox(width: 90, height: 130,
                    child: CachedNetworkImage(imageUrl: widget.poster, fit: BoxFit.cover,
                        memCacheWidth: 300,
                        errorWidget: (_, __, ___) => Container(color: C.surface)))),
              if (widget.poster.isNotEmpty) const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.title, style: T.cairo(s: FS.lg, w: FontWeight.w900),
                    maxLines: 3, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 8),
                // Meta: year • rating • genre
                Wrap(runSpacing: 6, spacing: 8, children: [
                  if (widget.year.isNotEmpty)
                    _MetaChip(widget.year.length >= 4 ? widget.year.substring(0,4) : widget.year),
                  if (widget.rating.isNotEmpty && widget.rating != '0.0')
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.star_rounded, color: C.gold, size: 13),
                      const SizedBox(width: 3),
                      Text(widget.rating, style: TExtra.mont(s: FS.sm, c: C.gold, w: FontWeight.w700)),
                    ]),
                  if (widget.type == 'live')
                    _LiveBadge(),
                  _MetaChip('HD'),
                  if (widget.needsSub)
                    Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(R.sm)),
                      child: Text('حصري', style: TExtra.mont(s: FS.xs, c: Colors.black, w: FontWeight.w700))),
                ]),
              ])),
            ]),

            // Overview
            if (widget.overview.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(widget.overview, style: TExtra.mont(s: FS.md, c: C.grey, ls: 0.2),
                  maxLines: 4, overflow: TextOverflow.ellipsis),
            ],

            // Director
            if (widget.director.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('إخراج  ', style: T.cairo(s: FS.sm, c: C.gold, w: FontWeight.w700)),
                Expanded(child: Text(widget.director, style: T.cairo(s: FS.sm, c: C.grey))),
              ]),
            ],
            // Cast
            if (widget.cast.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('بطولة  ', style: T.cairo(s: FS.sm, c: C.gold, w: FontWeight.w700)),
                Expanded(child: Text(widget.cast, style: T.cairo(s: FS.sm, c: C.grey),
                    maxLines: 2, overflow: TextOverflow.ellipsis)),
              ]),
            ],

            const SizedBox(height: 16),
            // Buttons
            Row(children: [
              // زر الاشتراك أو التشغيل
              Expanded(child: widget.needsSub && !SubCompat.isPremium
                  ? Column(children: [
                      // زر الاشتراك الرئيسي
                      // ── زر تفعيل الاشتراك ──
                      GestureDetector(
                        onTap: () {
                          Navigator.pop(context);
                          PayPlansSheet.show(context);
                        },
                        child: Container(
                          height: 52, width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [C.imdb, C.goldDim],
                            ),
                            borderRadius: BorderRadius.circular(R.md),
                          ),
                          child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                            Icon(Icons.verified_user_rounded,
                                color: Colors.black, size: 20),
                            SizedBox(width: 8),
                            Text('عرض خطط الاشتراك',
                                style: TextStyle(
                                    color: Colors.black,
                                    fontWeight: FontWeight.bold,
                                    fontSize: FS.lg)),
                          ]),
                        ),
                      ),
                      const SizedBox(height: 8),
                      // ── زر شراء اشتراك جديد ──
                      GestureDetector(
                        onTap: () {
                          Navigator.pop(context);
                          launchUrl(Uri.parse(RC.buyUrl),
                              mode: LaunchMode.externalApplication);
                        },
                        child: Container(
                          height: 42, width: double.infinity,
                          decoration: BoxDecoration(
                            color: C.gold.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(R.md),
                            border: Border.all(
                                color: C.gold.withOpacity(0.5), width: 1),
                          ),
                          child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                            Icon(Icons.shopping_cart_rounded,
                                color: C.gold, size: 16),
                            SizedBox(width: 6),
                            Text('شراء اشتراك جديد',
                                style: TextStyle(
                                    color: C.gold,
                                    fontSize: FS.md,
                                    fontWeight: FontWeight.w700)),
                          ]),
                        ),
                      ),
                    ])
                  : GestureDetector(
                      onTap: _play,
                      child: Container(
                        height: 52, width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: C.playGrad,
                          borderRadius: BorderRadius.circular(R.md),
                          boxShadow: [BoxShadow(color: C.gold.withOpacity(0.4), blurRadius: FS.md)],
                        ),
                        child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(Icons.play_arrow_rounded, color: Colors.black, size: 26),
                          SizedBox(width: 8),
                          Text('تشغيل الآن', style: TextStyle(color: Colors.black,
                              fontWeight: FontWeight.bold, fontSize: FS.lg)),
                        ]),
                      ),
                    )),
              const SizedBox(width: 10),
              // + قائمتي
              GestureDetector(
                onTap: () async {
                  await WL.toggle(widget.item, widget.type);
                  if (mounted) if (mounted) setState(() => _inWl = !_inWl);
                  Sound.hapticL();
                },
                child: Column(children: [
                  Icon(_inWl ? Icons.check_rounded : Icons.add_rounded,
                      color: _inWl ? C.gold : Colors.white, size: 24),
                  Text('قائمتي', style: T.cairo(s: FS.xs, c: _inWl ? C.gold : C.grey)),
                ])),
              const SizedBox(width: 10),
              // مشاركة
              GestureDetector(
                onTap: () {
                  Sound.hapticL();
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('رابط "${widget.title}" تم نسخه',
                        style: const TextStyle(color: Colors.black)),
                    backgroundColor: C.gold, duration: const Duration(seconds: 2),
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.md))));
                },
                child: Column(children: [
                  const Icon(Icons.share_rounded, color: C.textPri, size: 22),
                  Text('مشاركة', style: T.cairo(s: FS.xs, c: C.grey)),
                ])),
              // Trailer button
              if (!widget.isLive) ...[const SizedBox(width: 10),
                GestureDetector(
                  onTap: _trailerKey.isNotEmpty ? _showTrailer : null,
                  child: Column(children: [
                    _trailerLoading
                        ? const SizedBox(width: 22, height: 22,
                            child: CircularProgressIndicator(color: Colors.red, strokeWidth: 1.5))
                        : Icon(Icons.video_library_outlined,
                            color: _trailerKey.isNotEmpty ? Colors.red : C.textDim.withOpacity(0.24), size: 22),
                    Text('ترويجي', style: T.cairo(s: FS.xs, c: _trailerKey.isNotEmpty ? Colors.red : C.dim)),
                  ])),
              ],
            ]),
            // ── أفلام مشابهة ──────────────────────────────
            if (!widget.isLive) _SimilarMovies(
              item: widget.item,
              type: widget.type,
              catId: widget.item['category_id']?.toString() ?? '',
            ),
          ])),
      ]));
  }
}

// ── All Items Page — عرض الكل ────────────────────────────
class _AllItemsPage extends StatelessWidget {
  final String title;
  final List<dynamic> items;
  final String type;
  final void Function(dynamic, String) onTap;
  const _AllItemsPage({required this.title, required this.items,
      required this.type, required this.onTap});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: C.bg,
    appBar: AppBar(backgroundColor: C.bg, elevation: 0,
      leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          onPressed: () => Navigator.pop(context)),
      title: Text(title, style: TExtra.h2())),
    body: GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3, crossAxisSpacing: 10,
          mainAxisSpacing: 10, childAspectRatio: 0.62),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final item = items[i];
        final img  = item['stream_icon']?.toString()
                  ?? item['cover']?.toString()
                  ?? item['icon']?.toString() ?? '';
        return GestureDetector(
          onTap: () => onTap(item, type),
          child: ClipRRect(borderRadius: BorderRadius.circular(R.sm),
            child: img.isNotEmpty
              ? CachedNetworkImage(imageUrl: _imgUrl(img), fit: BoxFit.cover, memCacheHeight: 300)
              : _NoImg(item['name']?.toString() ?? '')));
      }));
}

// ── ★ شاشة التفعيل الأولى — خلفية بوسترات + بطاقة شفافة ──
class _ActivateScreen extends StatefulWidget {
  final bool expired;
  final bool isPremium;
  final VoidCallback onSupport;
  final Future<void> Function() onRetry;
  const _ActivateScreen({
    required this.expired, required this.isPremium,
    required this.onSupport, required this.onRetry});
  @override State<_ActivateScreen> createState() => _ActivateScreenState();
}

class _ActivateScreenState extends State<_ActivateScreen> {
  List<String> _posters = const [];

  @override
  void initState() {
    super.initState();
    // بوسترات زخرفية للخلفية (تُحمّل بهدوء، لا توقف الشاشة)
    final cached = [
      ...AppState.allMovies, ...AppState.allSeries,
    ].map((m) => (m['stream_icon'] ?? m['cover'] ?? '').toString())
     .where((u) => u.startsWith('http')).take(18).toList();
    if (cached.length >= 9) {
      _posters = cached;
    } else {
      TMDB.popularPosters().then((p) {
        if (mounted && p.isNotEmpty) setState(() => _posters = p);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final expired = widget.expired;
    final isPremium = widget.isPremium;
    final title = expired ? 'تم إنهاء الاشتراك'
        : isPremium ? 'بانتظار التفعيل' : 'اشترك الآن';
    final subtitle = expired
        ? 'انتهت صلاحية اشتراكك. جدّد عبر خطط الاشتراك أو محادثة الدعم.'
        : isPremium
          ? 'سيُفعّل حسابك من قِبل الإدارة قريباً.\nإن تأخّر التفعيل تواصل معنا بالمحادثة.'
          : 'اختر باقتك من خطط الاشتراك وأكمل الدفع.\nسيُفعّل حسابك من قِبل الإدارة.';

    return Scaffold(
      backgroundColor: C.bg,
      body: Stack(fit: StackFit.expand, children: [
        // ── خلفية البوسترات ──
        if (_posters.length >= 6)
          _PosterWall(posters: _posters)
        else
          const DecoratedBox(decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0xFF14110A), C.bg]))),
        // ── تعتيم + ضبابية فوق الخلفية ──
        Positioned.fill(child: ClipRect(child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: DecoratedBox(decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [C.bg.withOpacity(0.72), C.bg.withOpacity(0.92), C.bg]))),
        ))),
        // ── البطاقة الشفافة ──
        SafeArea(child: Center(child: SingleChildScrollView(
          padding: const EdgeInsets.all(26),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            // شعار ذهبي
            Container(width: 100, height: 100,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [C.gold.withOpacity(0.18), C.gold.withOpacity(0.04)]),
                shape: BoxShape.circle,
                border: Border.all(color: C.gold.withOpacity(0.5), width: 2),
                boxShadow: [BoxShadow(color: C.gold.withOpacity(0.3), blurRadius: 30, spreadRadius: 1)]),
              child: Padding(padding: const EdgeInsets.all(20),
                child: ClipOval(child: Image.asset('assets/images/logo.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(
                      Icons.workspace_premium_rounded, color: C.gold, size: 40))))),
            if (expired) ...[
              const SizedBox(height: 12),
              Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(color: C.red.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: C.red.withOpacity(0.4))),
                child: Text('منتهي', style: T.cairo(s: FS.xs, w: FontWeight.w800, c: C.red))),
            ],
            const SizedBox(height: 22),
            Text(title, textAlign: TextAlign.center,
              style: T.cairo(s: FS.x2l, w: FontWeight.w900, c: C.textPri)),
            const SizedBox(height: 10),
            Text(subtitle, textAlign: TextAlign.center,
              style: T.cairo(s: FS.sm, c: C.textSec, h: 1.6)),
            const SizedBox(height: 26),
            // ── الزر الأساسي: خطط الاشتراك (التفعيل من الإدارة فقط) ──
            GestureDetector(
              onTap: () => PayPlansSheet.show(context),
              child: Container(height: 56, width: double.infinity,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFFFE27A), C.gold]),
                  borderRadius: BorderRadius.circular(R.md),
                  boxShadow: [BoxShadow(color: C.gold.withOpacity(0.35), blurRadius: 20, offset: const Offset(0, 5))]),
                child: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(expired ? Icons.refresh_rounded : Icons.workspace_premium_rounded, color: Colors.black, size: 21),
                  const SizedBox(width: 7),
                  Text(expired ? 'تجديد الاشتراك' : 'عرض خطط الاشتراك',
                    style: T.cairo(s: FS.md, w: FontWeight.w900, c: Colors.black)),
                ])))),
            const SizedBox(height: 11),
            // واتساب
            GestureDetector(
              onTap: widget.onSupport,
              child: Container(height: 50, width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0x1A25D366),
                  borderRadius: BorderRadius.circular(R.md),
                  border: Border.all(color: const Color(0x4D25D366))),
                child: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.chat_rounded, color: Color(0xFF25D366), size: 19),
                  const SizedBox(width: 8),
                  Text('تواصل معنا بالمحادثة',
                    style: T.cairo(s: FS.sm, w: FontWeight.w800, c: const Color(0xFF25D366))),
                ])))),
            const SizedBox(height: 14),
            GestureDetector(
              onTap: () => widget.onRetry(),
              child: Text('إعادة المحاولة',
                style: T.cairo(s: FS.sm, c: C.dim, w: FontWeight.w600))),
          ]),
        ))),
      ]),
    );
  }
}

// شبكة بوسترات زخرفية للخلفية
class _PosterWall extends StatelessWidget {
  final List<String> posters;
  const _PosterWall({required this.posters});
  @override
  Widget build(BuildContext context) => GridView.builder(
    physics: const NeverScrollableScrollPhysics(),
    padding: EdgeInsets.zero,
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3, childAspectRatio: 0.66),
    itemCount: posters.length,
    itemBuilder: (_, i) => CachedNetworkImage(memCacheWidth: 300,
      imageUrl: posters[i], fit: BoxFit.cover,
      placeholder: (_, __) => Container(color: C.surface),
      errorWidget: (_, __, ___) => Container(color: C.surface)),
  );
}

// ── Channels grid page (القنوات العراقية / كأس العالم …) ────
class _IraqiChannelsPage extends StatelessWidget {
  final List<dynamic> channels;
  final void Function(dynamic, String) onTap;
  final String title;
  final IconData icon;
  const _IraqiChannelsPage({required this.channels, required this.onTap,
      this.title = 'القنوات العراقية', this.icon = Icons.flag_rounded});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: C.bg,
    appBar: AppBar(backgroundColor: C.bg, elevation: 0,
      leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          onPressed: () => Navigator.pop(context)),
      title: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: C.gold, size: 18),
        const SizedBox(width: 8),
        Text('$title (${channels.length})', style: TExtra.h2()),
      ])),
    body: channels.isEmpty
      ? Center(child: Text('لا توجد قنوات في سيرفرك',
          style: T.cairo(s: FS.sm, c: C.textSec)))
      : GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3, crossAxisSpacing: 10,
              mainAxisSpacing: 14, childAspectRatio: 0.82),
          itemCount: channels.length,
          itemBuilder: (_, i) {
            final ch  = channels[i];
            final img = ch['stream_icon']?.toString() ?? '';
            final nm  = ch['name']?.toString() ?? '';
            return GestureDetector(
              onTap: () => onTap(ch, 'live'),
              child: Column(children: [
                Container(
                  decoration: BoxDecoration(
                    color: C.surface,
                    borderRadius: BorderRadius.circular(R.md),
                    border: Border.all(color: CExtra.border, width: 0.5)),
                  child: AspectRatio(aspectRatio: 1,
                    child: ClipRRect(borderRadius: BorderRadius.circular(R.md),
                      child: img.isNotEmpty
                        ? CachedNetworkImage(imageUrl: _imgUrl(img),
                            fit: BoxFit.cover, memCacheHeight: 360,
                            errorWidget: (_, __, ___) =>
                              const Center(child: Icon(Icons.live_tv_rounded, color: C.dim, size: 26)))
                        : const Center(child: Icon(Icons.live_tv_rounded, color: C.dim, size: 26)))),
                ),
                const SizedBox(height: 6),
                Text(nm, style: T.cairo(s: FS.xs, c: C.grey),
                    maxLines: 2, overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center),
              ]));
          }));
}

// ── Similar Movies ─────────────────────────────────────────
class _SimilarMovies extends StatelessWidget {
  final dynamic item;
  final String type;
  final String catId;
  const _SimilarMovies({required this.item, required this.type, required this.catId});

  List<dynamic> _similar() {
    final pool   = type == 'series' ? AppState.allSeries : AppState.allMovies;
    final myId   = item['stream_id']?.toString() ?? item['series_id']?.toString() ?? '';
    final myName = (item['name'] ?? '').toString().toLowerCase();
    final myYear = item['year']?.toString() ?? '';

    // نفس الفئة أولاً
    var similar = pool.where((e) {
      final eid  = e['stream_id']?.toString() ?? e['series_id']?.toString() ?? '';
      final ecat = e['category_id']?.toString() ?? '';
      return eid != myId && (catId.isNotEmpty ? ecat == catId : true);
    }).take(20).toList();

    // إذا لم تكفِ، أضف من عام مشابه
    if (similar.length < 6 && myYear.isNotEmpty) {
      final yr = int.tryParse(myYear.length >= 4 ? myYear.substring(0,4) : myYear) ?? 0;
      final byYear = pool.where((e) {
        final eid = e['stream_id']?.toString() ?? e['series_id']?.toString() ?? '';
        final ey  = int.tryParse((e['year']?.toString() ?? '').length >= 4
            ? (e['year']?.toString() ?? '').substring(0,4) : (e['year']?.toString() ?? '')) ?? 0;
        return eid != myId && (ey - yr).abs() <= 2 && !similar.contains(e);
      }).take(10).toList();
      similar = [...similar, ...byYear];
    }

    similar.shuffle();
    return similar.take(10).toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = _similar();
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 20),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 0),
        child: Row(children: [
          Container(width: 3, height: 16, decoration: BoxDecoration(
            color: C.gold, borderRadius: BorderRadius.circular(R.tiny))),
          const SizedBox(width: 8),
          Text(type == 'series' ? 'مسلسلات مشابهة' : 'أفلام مشابهة',
              style: T.cairo(s: FS.md, w: FontWeight.w800)),
        ])),
      const SizedBox(height: 10),
      SizedBox(height: 140, child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: items.length,
        itemBuilder: (ctx, i) {
          final sim = items[i];
          final img = sim['stream_icon']?.toString() ?? sim['cover']?.toString() ?? '';
          return GestureDetector(
            onTap: () {
              Sound.hapticL();
              openDetail(ctx, sim, type);
            },
            child: Container(
              width: 100, margin: const EdgeInsets.only(right: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: ClipRRect(
                  borderRadius: BorderRadius.circular(R.md),
                  child: img.isNotEmpty
                    ? CachedNetworkImage(imageUrl: _imgUrl(img), fit: BoxFit.cover,
                        memCacheWidth: 330,
                        placeholder: (_, __) => Container(color: C.surface),
                        errorWidget: (_, __, ___) => _NoImg(sim['name']?.toString() ?? ''))
                    : _NoImg(sim['name']?.toString() ?? ''))),
                const SizedBox(height: 4),
                Text(sim['name']?.toString() ?? '',
                  style: T.caption(c: Colors.white70),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              ])));
        })),
    ]);
  }
}

// ── Lazy Info Sheet Loader ─────────────────────────────────
class _InfoSheetLoader extends StatefulWidget {
  final dynamic item; final String type;
  _InfoSheetLoader({required this.item, required this.type});
  @override State<_InfoSheetLoader> createState() => _InfoSheetLoaderState();
}
class _InfoSheetLoaderState extends State<_InfoSheetLoader> {
  Map<String, String> _tmdb = {};
  bool _loading = true;

  @override void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final name = widget.item['name']?.toString() ?? '';
    final id   = widget.item['stream_id']?.toString() ?? widget.item['series_id']?.toString() ?? '';
    final icon = widget.item['stream_icon']?.toString() ?? widget.item['cover']?.toString() ?? '';
    final isTv = widget.type == 'series';
    final tmdb = id.isNotEmpty
        ? await TMDBFromWorker.fromWorker(id, name, isTv: isTv)
        : await TMDB.search(name, isTv: isTv);
    if (mounted) setState(() {
      _tmdb = tmdb;
      if ((_tmdb['poster'] ?? '').isEmpty && icon.isNotEmpty) _tmdb['poster'] = icon;
      if ((_tmdb['backdrop'] ?? '').isEmpty && icon.isNotEmpty) _tmdb['backdrop'] = icon;
      _loading = false;
    });
  }

  bool _isNew(String year) {
    // VIP: never needs subscribe
    if (SubCompat.isPremium) return false; // أي مشترك (Premium أو TOTV) لا يحتاج اشتراك
    if (year.isEmpty) return false;
    final y = int.tryParse(year) ?? 0;
    return y >= 2025;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return Container(
      height: 300, color: C.surface,
      child: const Center(child: CircularProgressIndicator(color: C.gold, strokeWidth: 1.5)));

    final year = _tmdb['year'] ?? '';
    return _TODInfoSheet(
      item: widget.item, type: widget.type,
      backdrop: _tmdb['backdrop'] ?? widget.item['stream_icon'] ?? '',
      poster:   _tmdb['poster']   ?? widget.item['stream_icon'] ?? '',
      title:    _tmdb['title']    ?? widget.item['name'] ?? '',
      overview: _tmdb['overview'] ?? '',
      rating:   _tmdb['rating']   ?? '',
      year:     year,
      cast:     _tmdb['cast']     ?? '',
      director: _tmdb['director'] ?? '',
      needsSub: _isNew(year),
    );
  }
}

// ══════════════════════════════════════════════════════════════
//  UI COMPONENTS — TOD Style
// ══════════════════════════════════════════════════════════════

// ── Category Tabs (horizontal scroll) ─────────────────────
class _CategoryTabs extends StatefulWidget {
  final List<String> cats; final ValueChanged<int> onTap;
  _CategoryTabs({required this.cats, required this.onTap});
  @override State<_CategoryTabs> createState() => _CategoryTabsState();
}
class _CategoryTabsState extends State<_CategoryTabs> {
  int _sel = 0;
  @override
  Widget build(BuildContext context) => SizedBox(height: 46,
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      itemCount: widget.cats.length,
      itemBuilder: (_, i) {
        final sel = i == _sel;
        return GestureDetector(
          onTap: () { setState(() => _sel = i); widget.onTap(i); },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: sel ? C.gold : Colors.transparent,
              borderRadius: BorderRadius.circular(R.xl),
              border: Border.all(color: sel ? C.gold : CExtra.border)),
            child: Text(widget.cats[i],
                style: T.cairo(s: FS.sm, c: sel ? Colors.black : C.grey,
                    w: sel ? FontWeight.w700 : FontWeight.w400))));
      }));
}

// ── Section Header (أسلوب TOD: عنوان واضح كبير + سهم) ─────────
class _SectionHdr extends StatelessWidget {
  final String title;
  final VoidCallback onMore;
  final IconData? icon;
  _SectionHdr({required this.title, required this.onMore, this.icon});
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onMore,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 12, 12),
      child: Row(children: [
        Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: T.cairo(s: 20, w: FontWeight.w900, c: Colors.white))),
        const Icon(Icons.chevron_left_rounded, color: Colors.white54, size: 26),
      ]),
    ),
  );
}

// ── متابعة المشاهدة: بطاقة عريضة (صورة + تشغيل + الوقت المتبقي + شريط + العنوان) ──
class _ContinueWatchingRow extends StatelessWidget {
  final List<dynamic> items;
  final void Function(dynamic, String) onTap;
  _ContinueWatchingRow({required this.items, required this.onTap});

  dynamic _fullMovie(dynamic h) {
    final id = h['stream_id']?.toString() ?? '';
    for (final e in AppState.allMovies) { if (e['stream_id']?.toString() == id) return e; }
    return h;
  }

  String _timeLeft(String id) {
    final pos  = WatchHistory.getPositionSecs(id);
    final known = WatchHistory.durationOf(id);
    final dur  = known > 0 ? known : 5400;
    final left = (dur - pos).clamp(0, dur);
    if (left <= 0) return 'اكتمل';
    final m = left ~/ 60;
    if (m < 60) return '$m د متبقية';
    return '${m ~/ 60}س ${m % 60}د متبقية';
  }

  void _open(BuildContext context, dynamic item, String img) {
    final sid = item['_series_id']?.toString() ?? '';
    if (sid.isNotEmpty) {
      final s = AppState.allSeries.firstWhere((e) => e['series_id']?.toString() == sid,
          orElse: () => {'series_id': sid, 'name': item['_series_name'] ?? '', 'cover': img});
      Navigator.push(context, _fade(SeriesDetailPage(series: s)));
      return;
    }
    final type = item['_type']?.toString() ?? 'movie';
    if (type == 'series') { onTap(_fullMovie(item), 'series'); return; }
    // ★ v4.7: «متابعة» = تشغيل فوري من حيث توقّف (كان يفتح صفحة التفاصيل ثم زر تشغيل)
    if (!_canPlay(context)) return;
    final m = _fullMovie(item);
    final full = m is Map && m['container_extension'] != null ? m : {...item, 'container_extension': item['container_extension'] ?? 'mp4'};
    final name = '${full['name'] ?? item['name'] ?? ''}';
    Ads.show();
    GuestSession.startPlayback();
    Navigator.push(context, _fade(PlayerPage(urls: Api.movieUrls(full), title: name, isLive: false, item: full)));
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final cardW = math.min(w * 0.86, 420.0);
    final imgH = cardW * 9 / 16;
    return SizedBox(
      height: imgH + 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        physics: const BouncingScrollPhysics(),
        itemCount: items.length > 15 ? 15 : items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final item = items[i];
          final img  = WatchHistory.posterOf(item);
          final id   = item['stream_id']?.toString() ?? item['series_id']?.toString() ?? '';
          final known = WatchHistory.durationOf(id);
          final progress = WatchHistory.getPercent(id, known > 0 ? known : 5400).clamp(0.0, 1.0);
          final sName = item['_series_name']?.toString() ?? '';
          final title = sName.isNotEmpty ? sName : (item['name']?.toString() ?? '');
          final sub = sName.isNotEmpty
              ? (item['name']?.toString() ?? '').replaceFirst('$sName — ', '')
              : '';
          return RepaintBoundary(child: GestureDetector(
            onTap: () => _open(context, item, img),
            child: SizedBox(width: cardW, child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: ColoredBox(color: const Color(0xFF121214), child: Column(children: [
                SizedBox(height: imgH, child: Stack(fit: StackFit.expand, children: [
                  // خلفية مموّهة من نفس الصورة + الصورة كاملة ⇐ تناسب البوستر الطولي والعرضي
                  // ★ «تمويه» مجاني: صورة مصغّرة جداً تُكبَّر ⇐ نفس الشكل بلا فلتر blur (أثقل شيء على المعالج الرسومي)
                  if (img.isNotEmpty) CachedNetworkImage(imageUrl: _imgUrl(img), fit: BoxFit.cover,
                      memCacheWidth: 24, filterQuality: FilterQuality.medium,
                      errorWidget: (_, __, ___) => const ColoredBox(color: Color(0xFF1A1A1E))),
                  const ColoredBox(color: Color(0x59000000)),
                  if (img.isNotEmpty) Align(alignment: Alignment.center, child: CachedNetworkImage(
                      imageUrl: _imgUrl(img), fit: BoxFit.contain, memCacheWidth: 500,
                      errorWidget: (_, __, ___) => _NoImg(title)))
                  else _NoImg(title),
                  const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                      begin: Alignment.topCenter, end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0x00000000), Color(0xCC000000)], stops: [0, .55, 1]))),
                  PositionedDirectional(start: 14, end: 14, bottom: 12, child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Row(children: [
                      Text(_timeLeft(id), style: T.cairo(s: 13.5, w: FontWeight.w800, c: Colors.white)),
                      const Spacer(),
                      const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 34),
                    ]),
                    const SizedBox(height: 6),
                    ClipRRect(borderRadius: BorderRadius.circular(3), child: LinearProgressIndicator(
                        value: progress, minHeight: 4, color: Colors.white, backgroundColor: Colors.white24)),
                  ])),
                ])),
                Expanded(child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(children: [
                    Expanded(child: Text(sub.isNotEmpty ? '$title · $sub' : title, maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.cairo(s: 15, w: FontWeight.w800, c: Colors.white))),
                  ]),
                )),
              ])),
            )),
          ));
        },
      ),
    );
  }
}

/// مقاس بوستر TOD: ~3 بطاقات في عرض الشاشة، نسبة 2:3
double _posterW(BuildContext c) => math.min((MediaQuery.of(c).size.width - 32 - 20) / 2.9, 170.0);

// ── أفضل 10: رقم ذهبي كبير + بوستر ─────────────────────────
class _Top10Row extends StatelessWidget {
  final List<dynamic> items; final String type;
  final void Function(dynamic, String) onTap;
  _Top10Row({required this.items, required this.type, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final pw = _posterW(context), ph = pw * 1.5;
    return SizedBox(height: ph, child: ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      physics: const BouncingScrollPhysics(),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final item = items[i];
        return GestureDetector(
          onTap: () => onTap(item, type),
          child: SizedBox(width: pw + 62, child: Stack(children: [
            PositionedDirectional(start: 0, bottom: -18, child: ShaderMask(
              shaderCallback: (b) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFD86B), Color(0xFFB8860B)]).createShader(b),
              blendMode: BlendMode.srcIn,
              child: Text('${i + 1}', textDirection: TextDirection.ltr,
                  style: TextStyle(fontSize: ph * .62, fontWeight: FontWeight.w900, height: 1,
                      color: Colors.white, letterSpacing: -6)),
            )),
            PositionedDirectional(end: 4, top: 0, bottom: 0, width: pw, child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SmartPoster(item: item, isTv: type == 'series', fit: BoxFit.cover,
                  memH: 360, memW: 240, radius: BorderRadius.circular(12)),
            )),
          ])),
        );
      },
    ));
  }
}

// ── Landscape Row (لم تعد مستخدمة في الرئيسية) ──────────────
class _LandscapeRow extends StatelessWidget {
  final List<dynamic> items; final String type;
  final void Function(dynamic, String) onTap;
  _LandscapeRow({required this.items, required this.type, required this.onTap});
  @override
  Widget build(BuildContext context) => _PortraitRow(items: items, type: type, onTap: onTap);
}

// ── Portrait Row: بوسترات TOD (بلا أسماء — الصورة تتكلم) ──────────
class _PortraitRow extends StatelessWidget {
  final List<dynamic> items; final String type;
  final void Function(dynamic, String) onTap;
  _PortraitRow({required this.items, required this.type, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final pw = _posterW(context), ph = pw * 1.5;
    return SizedBox(height: ph, child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      physics: const BouncingScrollPhysics(),
      itemCount: items.length > 20 ? 20 : items.length,
      separatorBuilder: (_, __) => const SizedBox(width: 10),
      itemBuilder: (_, i) {
        final item = items[i];
        return GestureDetector(
          onTap: () => onTap(item, type),
          child: SizedBox(width: pw, child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SmartPoster(item: item, isTv: type == 'series', fit: BoxFit.cover,
                memH: 360, memW: 240, radius: BorderRadius.circular(12)),
          )),
        );
      },
    ));
  }
}

// ── Live Channel Row (مع EPG) ──────────────────────────────
class _LiveChannelRow extends StatelessWidget {
  final List<dynamic> items;
  final void Function(dynamic, String) onTap;
  _LiveChannelRow({required this.items, required this.onTap});
  @override
  Widget build(BuildContext context) => SizedBox(height: 88,
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: items.length > 20 ? 20 : items.length,
      itemBuilder: (_, i) {
        final item = items[i];
        final img  = item['stream_icon']?.toString() ?? '';
        final id   = item['stream_id']?.toString() ?? '';
        final epg  = id.isNotEmpty ? EpgService.currentProgram(id) : null;
        return GestureDetector(
          onTap: () => onTap(item, 'live'),
          child: Container(
            width: 78, margin: const EdgeInsets.only(right: 8),
            child: Column(children: [
              Container(width: 60, height: 60,
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(R.md),
                    color: C.surface,
                    border: Border.all(color: CExtra.border, width: 0.5)),
                child: Stack(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(R.md),
                    child: img.isNotEmpty
                        ? CachedNetworkImage(imageUrl: _imgUrl(img), fit: BoxFit.cover, width: 60, height: 60, memCacheWidth: 180)
                        : const Center(child: Icon(Icons.live_tv_rounded, color: C.dim, size: 24))),
                  // مؤشر LIVE
                  Positioned(bottom: 4, right: 4,
                    child: Container(width: 8, height: 8,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: CExtra.live))),
                ])),
              const SizedBox(height: 4),
              Text(item['name'] ?? '', style: T.cairo(s: FS.xs, c: C.grey),
                  maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
              // EPG: اسم البرنامج الحالي
              if (epg != null)
                Text(epg ?? "", style: T.cairo(s: 8, c: C.dim),
                    maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
            ])));
      }));
}

// ── No Image Placeholder ───────────────────────────────────
class _NoImg extends StatelessWidget {
  final String name;
  final bool isTv;
  const _NoImg(this.name, {this.isTv = false});
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [C.card, C.bg])),
    child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(isTv ? Icons.tv_rounded : Icons.movie_rounded, color: C.dim, size: 24),
      const SizedBox(height: 6),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text(name, style: T.caption(c: C.dim),
            maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center)),
    ])));
}

class _SkeletonCard extends StatefulWidget {
  @override State<_SkeletonCard> createState() => _SkeletonCardState();
}
class _SkeletonCardState extends State<_SkeletonCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  @override void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
        ..repeat();
    _anim = Tween(begin: -1.5, end: 2.5).animate(
        CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }
  @override void dispose() { _ctrl.dispose(); super.dispose(); }
  @override Widget build(BuildContext _) => AnimatedBuilder(
    animation: _anim,
    builder: (__, ___) => ClipRRect(
      borderRadius: BorderRadius.circular(S.rMd),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            stops: [
              (_anim.value - 0.4).clamp(0.0, 1.0),
              _anim.value.clamp(0.0, 1.0),
              (_anim.value + 0.4).clamp(0.0, 1.0),
            ],
            colors: const [
              C.surface, Color(0xFF242424), C.surface,
            ])),
      ),
    ),
  );
}


// ══════════════════════════════════════════════════════════════
//  SEARCH PAGE — بحث موحّد Netflix-level
// ══════════════════════════════════════════════════════════════
class SearchPage extends StatefulWidget {
  const SearchPage();
  @override State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> with AutomaticKeepAliveClientMixin {
  @override bool get wantKeepAlive => true;
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  String _query = '';
  String _filterType = 'all';
  List<dynamic> _live = [], _movies = [], _series = [];
  int _mMore = 30, _sMore = 30;
  Timer? _debounce;
  static List<String> _history = [];

  @override void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) { _history = p.getStringList('search_hist') ?? []; if (mounted) setState(() {}); });
  }
  @override void dispose() { _ctrl.dispose(); _focus.dispose(); _debounce?.cancel(); super.dispose(); }

  void _onQueryChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () { if (mounted) _search(q); });
  }

  // ★ v4.6: قائمة القنوات المسموحة تُحسب مرة (كان فهرس البحث يُعاد بناؤه مع كل حرف)
  static List<dynamic> _liveSrc = const [];
  static int _liveKey = 0;
  static List<dynamic> _liveList() {
    final k = identityHashCode(AppState.allLive) ^ AppState.allLive.length ^ (Sub.isActive ? 1 : 0);
    if (k != _liveKey) {
      _liveKey = k;
      _liveSrc = AppState.allLive.where((c) => Sub.liveAllowed('${c['name'] ?? ''}')).toList();
    }
    return _liveSrc;
  }
  static Map<String, String> _catMap(List<dynamic> cats) =>
      {for (final c in cats) if (c is Map) '${c['category_id'] ?? ''}': '${c['category_name'] ?? ''}'};

  int _seq = 0;
  void _search(String q) {
    final t = q.trim();
    final seq = ++_seq;
    String nm(dynamic e) => '${e['name'] ?? ''}';
    setState(() {
      _query = t; _mMore = 30; _sMore = 30;
      if (t.isEmpty) { _live = []; _movies = []; _series = []; return; }
      // ★ كل النتائج بلا حد (العرض تدريجي) · البحث يشمل اسم القسم والسنة · خطأ حرف واحد مقبول
      final lc = _catMap(AppState.liveCats), mc = _catMap(AppState.movieCats), sc = _catMap(AppState.seriesCats);
      _live   = SmartSearch.filter(_liveList(), t, nm, fuzzy: true, alt: (e) => lc['${e['category_id'] ?? ''}'] ?? '');
      _movies = SmartSearch.filter(AppState.allMovies, t, nm, fuzzy: true,
          alt: (e) => '${mc['${e['category_id'] ?? ''}'] ?? ''} ${e['year'] ?? ''}');
      _series = SmartSearch.filter(AppState.allSeries, t, nm, fuzzy: true,
          alt: (e) => '${sc['${e['category_id'] ?? ''}'] ?? ''} ${e['year'] ?? ''}');
    });
    // ★ الاسم بلغة أخرى (مثل «باتمان» ⇐ Batman): نأخذ الأسماء الأصلية ونبحث بها في فهرسنا
    if (t.length >= 3 && _movies.length + _series.length < 12) {
      TMDB.altTitles(t).then((titles) {
        if (!mounted || seq != _seq || titles.isEmpty) return;
        final m = List<dynamic>.from(_movies), s = List<dynamic>.from(_series);
        final seenM = m.toSet(), seenS = s.toSet();
        for (final title in titles) {
          if (SmartSearch.norm(title) == SmartSearch.norm(t)) continue;
          for (final e in SmartSearch.filter(AppState.allMovies, title, nm, limit: 12)) { if (seenM.add(e)) m.add(e); }
          for (final e in SmartSearch.filter(AppState.allSeries, title, nm, limit: 12)) { if (seenS.add(e)) s.add(e); }
        }
        if (m.length != _movies.length || s.length != _series.length) setState(() { _movies = m; _series = s; });
      }).catchError((_) {});
    }
  }

  Future<void> _remember(String q) async {
    q = q.trim(); if (q.length < 2) return;
    _history = [q, ..._history.where((x) => x != q)].take(10).toList();
    (await SharedPreferences.getInstance()).setStringList('search_hist', _history);
  }

  void _openItem(dynamic item, String type) {
    Sound.hapticL();
    _remember(_query);
    if (type == 'live') {
      if (!_canPlay(context)) return;
      GuestSession.startPlayback();
      Navigator.push(context, _fade(PlayerPage(urls: Api.liveUrls(item), title: '${item['name'] ?? ''}', isLive: true, item: item,
          channels: _live.length > 1 ? _live : const [])));
      return;
    }
    openDetail(context, item, type);
  }

  Widget _hdr(String t, int n) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
    child: Row(children: [
      Text(t, style: T.cairo(s: 19, w: FontWeight.w900, c: Colors.white)),
      const SizedBox(width: 8),
      Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
          decoration: BoxDecoration(color: C.gold.withOpacity(.14), borderRadius: BorderRadius.circular(9)),
          child: Text('$n', style: T.cairo(s: FS.xs, w: FontWeight.w800, c: C.gold))),
    ]));

  Widget _liveRow() => SizedBox(height: 112, child: ListView.separated(
    scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14),
    itemCount: _live.length, separatorBuilder: (_, __) => const SizedBox(width: 10),
    itemBuilder: (_, i) {
      final ch = _live[i];
      return GestureDetector(onTap: () => _openItem(ch, 'live'), child: SizedBox(width: 120, child: Column(children: [
        Container(height: 76, width: 120, decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white10)),
          padding: const EdgeInsets.all(8),
          child: SmartPoster(item: ch, fit: BoxFit.contain, radius: BorderRadius.circular(8))),
        const SizedBox(height: 6),
        Text('${ch['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: T.cairo(s: FS.xs, w: FontWeight.w700, c: Colors.white70)),
      ])));
    }));

  SliverGrid _grid(List<dynamic> list, String type, int n) => SliverGrid(
    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: MediaQuery.of(context).size.width > 600 ? 5 : 3,
      childAspectRatio: 0.62, crossAxisSpacing: 8, mainAxisSpacing: 8),
    delegate: SliverChildBuilderDelegate((_, i) => _ContentCard(
        item: list[i], type: type, onTap: () => _openItem(list[i], type), onFav: () => setState(() {})),
      childCount: n.clamp(0, list.length)));

  Widget _moreBtn(int shown, int total, VoidCallback onTap) => shown >= total ? const SizedBox(height: 4) : Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(side: BorderSide(color: C.gold.withOpacity(.5)), padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      onPressed: onTap,
      child: Text('عرض المزيد (${total - shown})', style: T.cairo(s: FS.sm, w: FontWeight.w800, c: C.gold))));

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final top = MediaQuery.of(context).padding.top;
    final showL = _filterType == 'all' || _filterType == 'live';
    final showM = _filterType == 'all' || _filterType == 'movie';
    final showS = _filterType == 'all' || _filterType == 'series';
    final total = (showL ? _live.length : 0) + (showM ? _movies.length : 0) + (showS ? _series.length : 0);
    return Scaffold(backgroundColor: C.bg, body: Column(children: [
      Container(padding: EdgeInsets.fromLTRB(16, top + 12, 16, 10), color: C.bg,
        child: Column(children: [
          Container(height: 52, decoration: BoxDecoration(
            color: const Color(0xFF17171D), borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _focus.hasFocus ? C.gold.withOpacity(.6) : Colors.white10)),
            child: Row(children: [
              const SizedBox(width: 14),
              const Icon(Icons.search_rounded, color: C.gold, size: 22),
              const SizedBox(width: 10),
              Expanded(child: TextField(
                controller: _ctrl, focusNode: _focus,
                textDirection: TextDirection.rtl, textInputAction: TextInputAction.search,
                style: T.cairo(s: FS.md, w: FontWeight.w600),
                decoration: InputDecoration(
                  hintText: 'فيلم، مسلسل أو قناة — أي جزء من الاسم',
                  hintStyle: T.cairo(s: FS.sm, c: C.dim),
                  border: InputBorder.none, isDense: true),
                onSubmitted: (v) { _remember(v); },
                onChanged: _onQueryChanged)),
              if (_ctrl.text.isNotEmpty)
                GestureDetector(
                  onTap: () { _ctrl.clear(); _search(''); },
                  child: const Padding(padding: EdgeInsets.all(12),
                    child: Icon(Icons.close_rounded, color: Colors.white54, size: 18))),
            ])),
          const SizedBox(height: 10),
          SizedBox(height: 36, child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final f in [('all','الكل', total), ('live','القنوات', _live.length), ('movie','أفلام', _movies.length), ('series','مسلسلات', _series.length)])
              GestureDetector(
                onTap: () { Sound.hapticL(); setState(() => _filterType = f.$1); },
                child: AnimatedContainer(duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _filterType == f.$1 ? C.gold : const Color(0xFF17171D),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _filterType == f.$1 ? C.gold : Colors.white10)),
                  child: Text(_query.isEmpty ? f.$2 : '${f.$2}  ${f.$3}', style: T.cairo(s: FS.sm,
                    c: _filterType == f.$1 ? Colors.black : Colors.white70, w: FontWeight.w800)))),
          ])),
        ])),
      Expanded(child: _query.isEmpty ? _buildRecent()
        : total == 0
          ? Center(child: Padding(padding: const EdgeInsets.all(30), child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.search_off_rounded, color: C.dim, size: 52),
              const SizedBox(height: 12),
              Text('لا نتائج لـ «$_query»', style: T.cairo(s: FS.md, w: FontWeight.w700, c: Colors.white70)),
              const SizedBox(height: 6),
              Text('جرّب جزءاً آخر من الاسم أو اكتبه بالإنجليزية', textAlign: TextAlign.center, style: T.cairo(s: FS.sm, c: C.dim)),
            ])))
          : CustomScrollView(physics: const BouncingScrollPhysics(), slivers: [
              if (showL && _live.isNotEmpty) ...[
                SliverToBoxAdapter(child: _hdr('القنوات', _live.length)),
                SliverToBoxAdapter(child: _liveRow()),
              ],
              if (showM && _movies.isNotEmpty) ...[
                SliverToBoxAdapter(child: _hdr('الأفلام', _movies.length)),
                SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 12), sliver: _grid(_movies, 'movie', _filterType == 'movie' ? _mMore * 3 : _mMore)),
                SliverToBoxAdapter(child: _moreBtn(_filterType == 'movie' ? _mMore * 3 : _mMore, _movies.length, () => setState(() => _mMore += 30))),
              ],
              if (showS && _series.isNotEmpty) ...[
                SliverToBoxAdapter(child: _hdr('المسلسلات', _series.length)),
                SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 12), sliver: _grid(_series, 'series', _filterType == 'series' ? _sMore * 3 : _sMore)),
                SliverToBoxAdapter(child: _moreBtn(_filterType == 'series' ? _sMore * 3 : _sMore, _series.length, () => setState(() => _sMore += 30))),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 110)),
            ])),
    ]));
  }

  Widget _buildRecent() {
    final recent = WatchHistory.recent;
    if (_history.isNotEmpty) {
      return ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 100), children: [
        Row(children: [
          Text('عمليات بحث سابقة', style: T.cairo(s: FS.md, w: FontWeight.w800, c: Colors.white)),
          const Spacer(),
          GestureDetector(onTap: () async { _history = []; (await SharedPreferences.getInstance()).remove('search_hist'); setState(() {}); },
              child: Text('مسح', style: T.cairo(s: FS.sm, c: C.gold, w: FontWeight.w700))),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final h in _history) GestureDetector(
            onTap: () { _ctrl.text = h; _search(h); },
            child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: const Color(0xFF17171D), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.history_rounded, size: 16, color: Colors.white38), const SizedBox(width: 6),
                Text(h, style: T.cairo(s: FS.sm, w: FontWeight.w600, c: Colors.white70)),
              ]))),
        ]),
      ]);
    }
    if (recent.isEmpty) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.search_rounded, color: C.dim, size: 48),
      const SizedBox(height: 12),
      Text('ابحث عن محتواك المفضل', style: T.cairo(s: FS.md, c: C.grey))
    ]));
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      itemCount: recent.length,
      itemBuilder: (_, i) {
        final h = recent[i];
        return ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 4),
          leading: ClipRRect(borderRadius: BorderRadius.circular(R.sm),
            child: SizedBox(width: 56, height: 56,
              child: CachedNetworkImage(imageUrl: _imgUrl(h['stream_icon']?.toString() ?? h['icon']?.toString() ?? ''),
                fit: BoxFit.cover, memCacheWidth: 168,
                errorWidget: (_, __, ___) => Container(color: C.surface,
                  child: const Icon(Icons.movie_rounded, color: C.dim, size: 20))))),
          title: Text(h['name']?.toString() ?? '', style: T.cairo(s: FS.md, w: FontWeight.w600),
            maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(h['_type'] == 'live' ? 'بث مباشر' : h['_type'] == 'series' ? 'مسلسل' : 'فيلم',
            style: T.cairo(s: FS.sm, c: C.grey)),
          trailing: const Icon(Icons.play_circle_outline_rounded, color: C.gold, size: 22),
          onTap: () => _openItem(h, h['_type']?.toString() ?? 'movie'));
      });
  }
}

// ══════════════════════════════════════════════════════════════
//  LIVE PAGE — قنوات مباشرة بتصميم شبكي
// ══════════════════════════════════════════════════════════════
class LivePage extends StatefulWidget {
  const LivePage();
  @override State<LivePage> createState() => _LivePageState();
}

class _LivePageState extends State<LivePage> with AutomaticKeepAliveClientMixin {
  @override bool get wantKeepAlive => true;

  List<dynamic> _filtered = [];
  String _selCat = '', _query = '';
  String _group = '';          // ★ مجموعة منظمة (beIN · رياضة عربية · MBC …) أو __fav
  String _qualFilter = 'all'; // all | sd | hd | 4k — فلتر الجودة

  /// عنوان القائمة المفلترة: اسم القسم المختار (لا «نتائج البحث» إلا عند البحث فعلاً)
  String _filterTitle() {
    if (_query.isNotEmpty) return 'نتائج البحث';
    if (_selCat.isNotEmpty) {
      for (final c in AppState.liveCats) {
        if (c['category_id']?.toString() == _selCat) return '${c['category_name'] ?? 'القسم'}';
      }
    }
    return switch (_qualFilter) { 'sd' => 'قنوات SD', 'hd' => 'قنوات HD', '4k' => 'قنوات 4K', _ => 'القنوات' };
  }
  bool _busy = false;
  final _ctrl = TextEditingController();

  @override void initState() {
    super.initState(); _apply(); AppState.addListener(_onContent);
    SportsFeed.liveRev.addListener(_onContent);
    SportsFeed.focusMatch.addListener(_onContent);
    PlayerPrefs.rev.addListener(_onContent);
    PlayerPrefs.load().then((_) { if (mounted) setState(() {}); });   // المفضلة والأخيرة
    SportsFeed.refreshLiveIfStale();   // ★ قائمة قنوات جديدة إن كانت قديمة
  }
  @override void dispose() {
    AppState.removeListener(_onContent); SportsFeed.liveRev.removeListener(_onContent);
    SportsFeed.focusMatch.removeListener(_onContent); PlayerPrefs.rev.removeListener(_onContent);
    _ctrl.dispose(); super.dispose();
  }
  void _onContent() { if (mounted) setState(() => _apply()); }

  Future<void> _refresh() async {
    setState(() => _busy = true);
    AppState.allLive    = await Api.getList('get_live_streams', force: true);
    SportsFeed.liveAt   = DateTime.now();
    AppState.liveCats   = await Api.getList('get_live_categories', force: true);
    if (mounted) { setState(() => _busy = false); _apply(); }
  }

  void _apply() {
    var b = AppState.allLive;
    // ★ صلاحية الباقة: أخفِ قنوات 4K عن باقة الشهر
    b = b.where((c) => Sub.liveAllowed((c['name'] ?? '').toString())).toList();
    // ★ فلتر الجودة (SD/HD/4K)
    if (_qualFilter != 'all') {
      b = b.where((c) => ChQuality.of((c['name'] ?? '').toString()) == _qualFilter).toList();
    }
    if (_selCat.isNotEmpty) b = b.where((c) => c['category_id']?.toString() == _selCat).toList();
    if (_query.isNotEmpty) {
      final hit = SmartSearch.filter(AppState.allLive, _query, (c) => '${c['name'] ?? ''}');
      final keep = b.toSet();
      b = hit.where(keep.contains).toList();
    }
    _filtered = b;
  }

  /// ★ كل أقسام السيرفر: قائمة مرتبة قابلة للبحث مع عدد القنوات
  Future<void> _catSheet(List<dynamic> visible) async {
    final counts = <String, int>{};
    for (final c in visible) { final id = '${c['category_id'] ?? ''}'; counts[id] = (counts[id] ?? 0) + 1; }
    final cats = AppState.liveCats.where((c) => (counts['${c['category_id']}'] ?? 0) > 0).toList();
    final picked = await showModalBottomSheet<String>(
      context: context, isScrollControlled: true, backgroundColor: const Color(0xFF111116),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _CatSheet(cats: cats, counts: counts, selected: _selCat));
    if (picked == null || !mounted) return;
    setState(() { _selCat = picked; _group = ''; _apply(); });
  }

  /// ★ التشغيل دائماً من سيرفر اشتراك المستخدم + قائمة القسم للتنقّل داخل المشغّل
  void _openChannel(dynamic ch, [List<dynamic>? from]) {
    if (!_canPlay(context)) return;
    Sound.hapticL();
    GuestSession.startPlayback();
    Navigator.push(context, _fade(PlayerPage(
        urls: Api.liveUrls(ch), title: ch['name']?.toString() ?? '', isLive: true, item: ch,
        channels: (from != null && from.length > 1) ? from : const [])));
  }

  void _toggleFav(dynamic ch) {
    final on = PlayerPrefs.toggleFav(ch);
    Sound.hapticL();
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF1C1C21),
        duration: const Duration(milliseconds: 1400),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 90),
        content: Text(on ? '⭐ أُضيفت «${ch['name'] ?? ''}» إلى المفضلة' : 'أُزيلت من المفضلة',
            textDirection: TextDirection.rtl, style: T.cairo(s: FS.sm, c: Colors.white, w: FontWeight.w600)),
      ));
  }

  /// بطاقة قناة موحّدة (ضغطة = تشغيل · ضغطة مطوّلة = المفضلة)
  Widget _chTile(dynamic ch, List<dynamic> from, {bool grid = false}) {
    final nm  = ch['name']?.toString() ?? '';
    final fav = PlayerPrefs.isFav(ch);
    return GestureDetector(
      onTap: () => _openChannel(ch, from),
      onLongPress: () => _toggleFav(ch),
      child: Container(
        width: grid ? null : 106, margin: grid ? EdgeInsets.zero : const EdgeInsets.only(right: 10),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(S.rMd),
          border: Border.all(color: fav ? Colors.white54 : CExtra.border, width: fav ? 0.8 : 0.4)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(S.rMd),
          child: Stack(fit: StackFit.expand, children: [
            SmartPoster(item: ch, fit: BoxFit.contain, radius: BorderRadius.circular(S.rMd)),
            Positioned(bottom: 0, left: 0, right: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(6, 16, 6, 5),
                decoration: BoxDecoration(gradient: LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black.withOpacity(0.85)])),
                child: Text(nm,
                  style: T.caption(c: CC.textPri).copyWith(fontSize: FS.xs, fontWeight: FontWeight.w600),
                  maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center))),
            Positioned(top: 5, left: 5,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(color: CExtra.live, borderRadius: BorderRadius.circular(R.tiny)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 3, height: 3, margin: const EdgeInsets.only(right: 3),
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: C.textPri)),
                  Text('LIVE', style: TExtra.label(c: C.textPri, s: 7)),
                ]))),
            if (fav) const Positioned(top: 4, right: 5,
                child: Icon(Icons.star_rounded, color: Colors.white, size: 15)),
          ]))));
  }

  Widget _chRow(List<dynamic> list, {VoidCallback? onAll}) {
    final n = list.length > 20 ? 20 : list.length;
    final more = onAll != null && list.length > 20;
    return SizedBox(
      height: 130,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: n + (more ? 1 : 0),
        itemBuilder: (_, i) => i < n ? _chTile(list[i], list) : GestureDetector(
          onTap: onAll,
          child: Container(width: 106, decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(S.rMd),
              border: Border.all(color: C.gold.withOpacity(.4))),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.apps_rounded, color: C.gold, size: 28),
              const SizedBox(height: 6),
              Text('عرض الكل', style: T.cairo(s: FS.sm, w: FontWeight.w800, c: Colors.white)),
              Text('${list.length}', style: T.cairo(s: FS.xs, c: C.gold, w: FontWeight.w700)),
            ])))));
  }

  /// ★ «القنوات الناقلة» للمباراة التي جاء منها المستخدم — من سيرفر اشتراكه فقط
  Widget _matchBanner(FxMatch m) {
    final pin = MatchOverrides.pinned(m.id);
    final r = SportsFeed.channelsFor(m);
    final list = <dynamic>[
      if (pin != null && pin['_direct'] == null && '${pin['stream_id'] ?? ''}'.isNotEmpty &&
          Sub.liveAllowed('${pin['name'] ?? ''}')) pin,
      ...r.list.where((c) => pin == null || '${c['stream_id']}' != '${pin['stream_id']}'),
    ];
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 4),
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF141418),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white24, width: 0.8)),
      child: Directionality(textDirection: TextDirection.rtl, child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: const Color(0xFFE50914), borderRadius: BorderRadius.circular(6)),
              child: Text(m.isLive ? 'تُلعب الآن' : 'قريباً', style: T.cairo(s: FS.xs, w: FontWeight.w800, c: Colors.white))),
            const SizedBox(width: 8),
            Expanded(child: Text('${m.h.label} × ${m.a.label}', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: T.cairo(s: FS.md, w: FontWeight.w800, c: Colors.white))),
            GestureDetector(
              onTap: () => SportsFeed.focusMatch.value = null,
              child: const Padding(padding: EdgeInsets.all(4),
                  child: Icon(Icons.close_rounded, color: Colors.white60, size: 20))),
          ])),
          Padding(padding: const EdgeInsets.fromLTRB(14, 4, 14, 10), child: Text(
              list.isEmpty ? 'لم نجد قناة ناقلة مؤكدة في باقتك — اختر من القنوات أدناه'
                  : 'القنوات الناقلة في اشتراكك · ضغطة مطوّلة للمفضلة',
              style: T.cairo(s: FS.xs, c: Colors.white60, w: FontWeight.w600))),
          if (list.isNotEmpty)
            Directionality(textDirection: TextDirection.ltr, child: _chRow(list)),
        ])),
    );
  }

  int _cols(BuildContext ctx) {
    final w = MediaQuery.of(ctx).size.width;
    if (w > 900) return 5; if (w > 600) return 4; return 3;
  }

  // ★ v3.9.3: تقسيم القنوات لأقسام منظمة — العربي أولاً، الدولي في قسم مستقل، وترتيب رقمي حسب الجودة
  static final _foreign = RegExp(r'^\s*\|?\s*(fr|uk|us|usa|tr|de|es|it|pt|nl|id|my|ca|au|in|en|ger|ita|spa|por|tur|ind|mx|br|be|ch|pl|ro|gr|al|ru|ir|af|asia|latino)\s*[:|\-\]|]'
      r'|\b(france|french|turk|türk|usa|indonesia|malaysia|english|espa[nñ]a|deutsch|italia|portugal|thailand|hong ?kong|philippines|canada|australia|latino|mena en)\b',
      caseSensitive: false);

  static int _q(String n) {
    if (n.contains('4k') || n.contains('uhd')) return 0;
    if (n.contains('fhd') || n.contains('1080')) return 1;
    if (n.contains('hd') && !n.contains('fhd')) return 2;
    if (n.contains('sd')) return 4;
    return 3;
  }
  static int _num(String n) {
    final m = RegExp(r'(?:sports?|سبورت|max|xtra)\s*(\d{1,2})\b').firstMatch(n) ?? RegExp(r'\b(\d{1,2})\b').firstMatch(n);
    return int.tryParse(m?.group(1) ?? '') ?? 99;
  }
  static int _cmpCh(dynamic a, dynamic b) {
    final an = (a['name'] ?? '').toString().toLowerCase(), bn = (b['name'] ?? '').toString().toLowerCase();
    final d = _num(an).compareTo(_num(bn));
    if (d != 0) return d;
    final q = _q(an).compareTo(_q(bn));
    return q != 0 ? q : an.compareTo(bn);
  }

  // ★ v4.6: تنظيم الأقسام — الاسم + قسم السيرفر معاً، دول وأنواع واضحة، والباقي بأقسام السيرفر نفسها
  static final _sportWord = RegExp(r'sport|رياض|arena|eurosport|dazn|espn|\btnt\b|\bmatch\b|supersport|setanta|eleven', caseSensitive: false);
  static final _arSportBrand = RegExp(r'\bssc\b|abu ?dhabi sport|ad sport|dubai sport|alkass|al kass|الكأس|ksa sport|ثمانية|thmanyah|on ?time sport|اون تايم سبورت|alrabiaa sport|الرابعة الرياض|sharjah sport|yas sport|ياس', caseSensitive: false);
  static final _arCountry = RegExp(r'iraq|عراق|saudi|سعود|\bksa\b|uae|امارات|إمارات|kuwait|كويت|qatar|قطر|bahrain|بحرين|oman|عمان|egypt|مصر|jordan|اردن|أردن|syria|سوري|lebanon|لبنان|arab|عرب', caseSensitive: false);
  static final _gIraq = RegExp(r'iraq|عراق|\biq\b|baghdad|بغداد|الشرقية|sharqiya|السومرية|sumaria|دجلة|dijlah|الرشيد|العهد|الفرات|\butv\b|الرابعة|alrabiaa|كربلاء|karbala|هنا بغداد|زاكروس', caseSensitive: false);
  static final _gNews = RegExp(r'news|أخبار|اخبار|الجزيرة|jazeera|العربية|arabiya|الحدث|hadath|\bcnn\b|\bbbc\b|france ?24|\brt\b|الميادين|mayadeen|سكاي نيوز', caseSensitive: false);
  static final _gKids = RegExp(r'kids|أطفال|اطفال|cartoon|baby|spacetoon|سبيس ?تون|طيور|toyor|nick|disney|\bcn\b|boomerang|ماجد|majid|كراميش|karameesh|junior', caseSensitive: false);
  static final _gRel = RegExp(r'quran|قرآن|قران|islam|إسلام|اسلام|ديني|religi|الكوثر|kawthar|المعارف|maaref|ahl ?ul ?bayt|اهل البيت|أهل البيت|sunnah|السنة|makkah|mecca|مكة|المجد|iqraa|اقرأ|الرسالة|الأنوار|الانوار|anwar|الفرات الديني|christian|مسيحي|noursat|sat ?7', caseSensitive: false);
  static final _gDoc = RegExp(r'\bdoc|وثائق|nat ?geo|national geographic|discovery|animal planet|history|ناشيونال|ديسكفري|\bwild\b|science|planet', caseSensitive: false);
  static final _gMusic = RegExp(r'music|موسيق|أغاني|اغاني|\bmtv\b|rotana clip|mazzika|مزيكا|طرب|melody|ميلودي|\bclip\b|كليب|wanasah|وناسة', caseSensitive: false);
  static final _gMovies = RegExp(r'movie|أفلام|افلام|cinema|سينما|film|\baction\b|\bhbo\b|\bosn\b|rotana cinema|روتانا سينما|\bstarz\b|netflix|aflam', caseSensitive: false);
  static final _gSeries = RegExp(r'serie|مسلسل|drama|دراما|مسلسلات', caseSensitive: false);
  static final _gGulf = RegExp(r'saudi|سعود|\bksa\b|\buae\b|امارات|إمارات|dubai|دبي|abu ?dhabi|ابوظبي|أبوظبي|kuwait|كويت|qatar|قطر|bahrain|بحرين|oman|عمان|gulf|خليج|روتانا خليج|sharjah|الشارقة', caseSensitive: false);
  static final _gEgypt = RegExp(r'egypt|مصر|nile|النيل|\bcbc\b|النهار|al ?hayat|الحياة|\bdmc\b|\bon ?e\b|صدى البلد|المحور', caseSensitive: false);
  static final _gSham = RegExp(r'syria|سوري|lebanon|لبنان|jordan|اردن|أردن|palestine|فلسطين|\blbc\b|\bmtv lebanon\b|الجديد|\botv\b|رؤيا|roya', caseSensitive: false);
  static final _gMaghreb = RegExp(r'morocco|maroc|مغرب|algeria|algerie|جزائر|tunis|تونس|libya|ليبيا|maghreb|2m\b|medi ?1', caseSensitive: false);
  static final _gTurk = RegExp(r'turk|ترك|\btrt\b|\batv\b|kanal|show tv|star tv', caseSensitive: false);
  static final _gKurd = RegExp(r'kurd|كرد|كورد|rudaw|روداو|kurdistan|\bk24\b|nrt|kurdsat|gali', caseSensitive: false);
  static final _catJunk = RegExp(r'^\s*[|\[(]*\s*[A-Za-z]{2,3}\s*[|:\-»►\])]+\s*');

  static String _cleanCat(String c) {
    var x = c.replaceFirst(_catJunk, '');
    x = x.replaceAll(RegExp(r'[|►»★☆✪●■◆▶️\[\]]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return x.isEmpty ? c.trim() : x;
  }

  static int _secKey = 0;
  static Map<String, List<dynamic>> _secCache = const {};

  Map<String, List<dynamic>> _buildSections(List<dynamic> all) {
    // ★ النتيجة تُحفظ: كانت تُعاد مع كل رسم للصفحة فوق آلاف القنوات ⇐ تقطيع في التمرير
    final key = Object.hash(identityHashCode(AppState.allLive), AppState.allLive.length, all.length, _qualFilter, AppState.liveCats.length);
    if (key == _secKey && _secCache.isNotEmpty) return _secCache;

    final catName = <String, String>{
      for (final c in AppState.liveCats) if (c is Map) '${c['category_id'] ?? ''}': '${c['category_name'] ?? ''}',
    };
    final g = <String, List<dynamic>>{};
    void to(String k, dynamic ch) => (g[k] ??= <dynamic>[]).add(ch);
    final rest = <String, List<dynamic>>{};

    for (final ch in all) {
      final raw = (ch['name'] ?? '').toString();
      final n = raw.toLowerCase();
      final cat = catName['${ch['category_id'] ?? ''}'] ?? '';
      final both = '$raw $cat';
      final intl = _foreign.hasMatch(raw);
      if (n.contains('bein') || n.contains('بي ان') || n.contains('بين سبورت')) {
        if (intl) { to('beIN الدولية', ch); }
        else if (n.contains('4k') || n.contains('uhd')) { to('beIN 4K', ch); }
        else if (n.contains('max') || n.contains('xtra') || n.contains('premium')) { to('beIN Max', ch); }
        else { to('beIN Sports', ch); }
        continue;
      }
      if (n.contains('sky sport')) { to('Sky Sports', ch); continue; }
      final isSport = _sportWord.hasMatch(both);
      if (!intl && (_arSportBrand.hasMatch(raw) || (isSport && _arCountry.hasMatch(both)))) { to('رياضة عربية', ch); continue; }
      if (isSport) { to('رياضة عالمية', ch); continue; }
      if (n.contains('mbc')) { to('MBC', ch); continue; }
      if (_gKids.hasMatch(both)) { to('أطفال', ch); continue; }
      if (_gRel.hasMatch(both)) { to('دينية', ch); continue; }
      if (_gIraq.hasMatch(both)) { to('العراق', ch); continue; }
      if (_gKurd.hasMatch(both)) { to('كردية', ch); continue; }
      if (_gNews.hasMatch(both)) { to('أخبار', ch); continue; }
      if (_gDoc.hasMatch(both)) { to('وثائقية', ch); continue; }
      if (_gMusic.hasMatch(both)) { to('موسيقى', ch); continue; }
      if (_gMovies.hasMatch(both)) { to('أفلام', ch); continue; }
      if (_gSeries.hasMatch(both)) { to('مسلسلات', ch); continue; }
      if (_gGulf.hasMatch(both)) { to('الخليج', ch); continue; }
      if (_gEgypt.hasMatch(both)) { to('مصر', ch); continue; }
      if (_gSham.hasMatch(both)) { to('الشام', ch); continue; }
      if (_gMaghreb.hasMatch(both)) { to('المغرب العربي', ch); continue; }
      if (_gTurk.hasMatch(both)) { to('تركيا', ch); continue; }
      final cc = _cleanCat(cat);
      (rest[cc.isEmpty ? 'عامة' : cc] ??= <dynamic>[]).add(ch);
    }
    for (final k in const ['beIN Sports', 'beIN 4K', 'beIN Max', 'beIN الدولية', 'رياضة عربية', 'Sky Sports', 'رياضة عالمية', 'MBC']) {
      g[k]?.sort(_cmpCh);
    }

    final sections = <String, List<dynamic>>{};
    for (final k in const ['beIN Sports', 'beIN 4K', 'beIN Max', 'رياضة عربية', 'العراق', 'Sky Sports', 'رياضة عالمية', 'beIN الدولية',
        'MBC', 'أخبار', 'أفلام', 'مسلسلات', 'أطفال', 'دينية', 'وثائقية', 'موسيقى', 'الخليج', 'مصر', 'الشام', 'المغرب العربي', 'كردية', 'تركيا']) {
      final v = g[k];
      if (v != null && v.isNotEmpty) sections[k] = v;
    }
    // الباقي: أقسام السيرفر نفسها (الأكبر أولاً) · الأقسام الصغيرة جداً تُجمع في «عامة»
    final general = <dynamic>[...?rest.remove('عامة')];
    final big = rest.entries.where((e) => e.value.length >= 6).toList()..sort((a, b) => b.value.length.compareTo(a.value.length));
    for (final e in rest.entries) { if (e.value.length < 6) general.addAll(e.value); }
    for (final e in big) { final cur = sections[e.key]; if (cur != null) { cur.addAll(e.value); } else { sections[e.key] = e.value; } }
    if (general.isNotEmpty) sections['عامة'] = general;
    _secKey = key; _secCache = sections;
    return sections;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final top = MediaQuery.of(context).padding.top;
    // ★ قائمة مرئية حسب الباقة + فلتر الجودة
    final visible = AppState.allLive.where((c) {
      final nm = (c['name'] ?? '').toString();
      if (!Sub.liveAllowed(nm)) return false;
      if (_qualFilter != 'all' && ChQuality.of(nm) != _qualFilter) return false;
      return true;
    }).toList();
    final noFilter = _query.isEmpty && _selCat.isEmpty && _qualFilter == 'all';
    final pool = noFilter ? visible : _filtered;

    // Hero: beIN 1-3 دائماً أولاً
    final heroList = visible.where((c) {
      final n = (c['name'] ?? '').toString().toLowerCase();
      return n.contains('bein') || n.contains('sky') || n.contains('mbc');
    }).take(8).toList();

    final allSections = _buildSections(visible);
    final favs    = PlayerPrefs.resolve(PlayerPrefs.favorites);
    final recents = PlayerPrefs.resolve(PlayerPrefs.recent);
    // ★ وضع الشبكة: مجموعة أو قسم أو بحث أو جودة ⇐ كل القنوات مرتبة
    final gridMode = _group.isNotEmpty || !noFilter;
    List<dynamic> gridList;
    String gridTitle;
    if (_group == '__fav') { gridList = favs; gridTitle = '⭐ المفضلة'; }
    else if (_group.isNotEmpty) {
      final base = allSections[_group] ?? const [];
      gridList = _query.isEmpty ? base : base.where((c) => _filtered.contains(c)).toList();
      gridTitle = _group;
    } else { gridList = [..._filtered]..sort(_cmpCh); gridTitle = _filterTitle(); }

    return Scaffold(backgroundColor: C.bg,
      body: RefreshIndicator(color: C.gold, backgroundColor: C.surface,
        strokeWidth: 1.5, onRefresh: _refresh,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          cacheExtent: 1200,
          slivers: [
            // ── Hero Carousel ──────────────────────────────────
            if (heroList.isNotEmpty && _query.isEmpty && _selCat.isEmpty)
              SliverToBoxAdapter(child: _LiveHeroCarousel(
                  channels: heroList, onTap: (ch) => _openChannel(ch, visible))),

            // ── Header ─────────────────────────────────────────
            SliverToBoxAdapter(child: _AppHdr(
                top: heroList.isEmpty ? top : 0,
                title: 'مباشر', onRefresh: _refresh)),

            // ── Search ─────────────────────────────────────────
            SliverToBoxAdapter(child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: _SearchBar(ctrl: _ctrl,
                    onChanged: (v) => setState(() { _query = v; _apply(); })))),

            // ── ★ القنوات الناقلة للمباراة المختارة ─────────────────
            if (SportsFeed.focusMatch.value != null && !SportsFeed.focusMatch.value!.isDone && _query.isEmpty)
              SliverToBoxAdapter(child: _matchBanner(SportsFeed.focusMatch.value!)),

            // ── ★ المفضلة والأخيرة ───────────────────────────────────
            if (noFilter && favs.isNotEmpty) ...[
              SliverToBoxAdapter(child: _SectionHdr(title: '⭐ المفضلة  •  ${favs.length}', onMore: () {})),
              SliverToBoxAdapter(child: _chRow(favs)),
            ],
            if (noFilter && recents.isNotEmpty) ...[
              SliverToBoxAdapter(child: _SectionHdr(title: 'شاهدتها مؤخراً', onMore: () {})),
              SliverToBoxAdapter(child: _chRow(recents)),
            ],

            // ── ★ v4.5: شريط المجموعات (كبير وواضح) + «كل الأقسام» ──────────
            SliverPersistentHeader(pinned: true, delegate: _PinnedBar(height: 58, child: Container(
              color: C.bg,
              child: Row(children: [
                Expanded(child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(6, 9, 14, 9),
                  children: [
                    _GroupTab(label: 'الكل', count: visible.length, sel: _group.isEmpty && _selCat.isEmpty,
                        onTap: () => setState(() { _group = ''; _selCat = ''; _apply(); })),
                    if (favs.isNotEmpty) _GroupTab(label: '⭐ المفضلة', count: favs.length, sel: _group == '__fav',
                        onTap: () => setState(() { _group = '__fav'; _selCat = ''; _apply(); })),
                    for (final k in allSections.keys)
                      _GroupTab(label: k, count: allSections[k]!.length, sel: _group == k,
                          onTap: () => setState(() { _group = k; _selCat = ''; _apply(); })),
                  ])),
                // كل أقسام السيرفر (بحث + عدد القنوات)
                GestureDetector(
                  onTap: () => _catSheet(visible),
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(12, 9, 0, 9),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(color: _selCat.isNotEmpty ? C.gold : C.surface,
                        borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white12)),
                    child: Row(children: [
                      Icon(Icons.grid_view_rounded, size: 18, color: _selCat.isNotEmpty ? Colors.black : Colors.white),
                      const SizedBox(width: 6),
                      Text('الأقسام', style: T.cairo(s: FS.sm, w: FontWeight.w800, c: _selCat.isNotEmpty ? Colors.black : Colors.white)),
                    ]))),
              ])))),

            // ── فلتر الجودة حسب الباقة (صغير، داخل الصفحة) ──
            SliverToBoxAdapter(child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
              child: Row(children: [
                for (final q in Sub.allowedLiveQualities) ...[
                  _QualChip(
                    label: q == 'all' ? 'كل الجودات' : ChQuality.label(q),
                    sel: _qualFilter == q,
                    onTap: () => setState(() { _qualFilter = q; _apply(); })),
                  const SizedBox(width: 8),
                ],
                if (!Sub.canAccess4K)
                  Expanded(child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                    const Icon(Icons.lock_outline_rounded, color: C.textDim, size: 13),
                    const SizedBox(width: 4),
                    Flexible(child: Text('4K لباقة 3 أشهر فأكثر',
                        style: T.caption(c: C.textDim), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ])),
              ]))),

            if (gridMode) ...[
              // ── مجموعة/قسم/بحث ⇐ كل القنوات في شبكة مرتبة (لا صف مقطوع) ──
              SliverToBoxAdapter(child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                child: Row(children: [
                  Expanded(child: Text(gridTitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: T.cairo(s: 20, w: FontWeight.w900, c: Colors.white))),
                  Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: C.gold.withOpacity(.14), borderRadius: BorderRadius.circular(10)),
                      child: Text('${gridList.length} قناة', style: T.cairo(s: FS.xs, w: FontWeight.w800, c: C.gold))),
                ]))),
              if (gridList.isEmpty)
                SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(40),
                    child: Text(_query.isNotEmpty ? 'لا توجد قناة بهذا الاسم' : 'لا توجد قنوات هنا',
                        textAlign: TextAlign.center, style: T.cairo(s: FS.md, c: C.textSec))))
              else SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: _cols(context), crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 0.82),
                  delegate: SliverChildBuilderDelegate((_, i) => _chTile(gridList[i], gridList, grid: true),
                      childCount: gridList.length))),
            ] else
              // ── الكل: أقسام منظمة (beIN أولاً) — كل صف يعرض حتى 20 ثم «عرض الكل» ──
              for (final entry in allSections.entries) ...[
                SliverToBoxAdapter(child: _SectionHdr(
                    title: '${entry.key}  •  ${entry.value.length}',
                    onMore: () => setState(() { _group = entry.key; _apply(); }))),
                SliverToBoxAdapter(child: _chRow(entry.value, onAll: () => setState(() { _group = entry.key; _apply(); }))),
              ],

            const SliverToBoxAdapter(child: SizedBox(height: 110)),
          ])));
  }
}

// ── Hero Carousel للقنوات المباشرة ──────────────────────────
class _LiveHeroCarousel extends StatefulWidget {
  final List<dynamic> channels;
  final void Function(dynamic) onTap;
  _LiveHeroCarousel({required this.channels, required this.onTap});
  @override State<_LiveHeroCarousel> createState() => _LiveHeroCarouselState();
}
class _LiveHeroCarouselState extends State<_LiveHeroCarousel> {
  int _cur = 0;
  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height * 0.42;
    final list = widget.channels;
    return SizedBox(height: h, child: Stack(children: [
      _AutoPageView(
        itemCount: list.length,
        interval: const Duration(seconds: 5),
        onPageChanged: (i) => setState(() => _cur = i),
        itemBuilder: (_, i) {
          final ch  = list[i];
          final img = ch['stream_icon']?.toString() ?? '';
          final nm  = ch['name']?.toString() ?? '';
          final cat = ch['category_name']?.toString() ?? 'LIVE';
          return GestureDetector(onTap: () => widget.onTap(ch),
            child: Stack(fit: StackFit.expand, children: [
              // صورة القناة
              img.isNotEmpty
                  ? CachedNetworkImage(imageUrl: _imgUrl(img), fit: BoxFit.cover, memCacheHeight: 600,
                      placeholder: (_, __) => Container(color: C.surface),
                      errorWidget: (_, __, ___) => _liveChannelBg(nm))
                  : _liveChannelBg(nm),
              // Gradient أسفل
              const DecoratedBox(decoration: BoxDecoration(gradient: CExtra.heroGrad)),
              // معلومات
              Positioned(bottom: 50, left: 16, right: 16,
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: CExtra.live, borderRadius: BorderRadius.circular(R.sm)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(width: 5, height: 5, margin: const EdgeInsets.only(left: 4),
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: C.textPri)),
                        Text('مباشر', style: TExtra.mont(s: FS.xs, w: FontWeight.w800, c: C.textPri)),
                      ])),
                  ]),
                  const SizedBox(height: 8),
                  Text(nm, style: T.cairo(s: FS.xl, w: FontWeight.w900),
                      maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right),
                  const SizedBox(height: 3),
                  Text(cat, style: TExtra.mont(s: FS.sm, c: C.grey)),
                  const SizedBox(height: 14),
                  // زر تشغيل
                  GestureDetector(onTap: () => widget.onTap(ch),
                    child: Container(height: 46, padding: const EdgeInsets.symmetric(horizontal: 28),
                      decoration: BoxDecoration(gradient: C.playGrad,
                          borderRadius: BorderRadius.circular(R.xl),
                          boxShadow: [BoxShadow(color: C.gold.withOpacity(0.4), blurRadius: FS.md)]),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.play_arrow_rounded, color: Colors.black, size: 22),
                        const SizedBox(width: 6),
                        Text('مشاهدة الآن', style: T.cairo(s: FS.md, w: FontWeight.w800, c: Colors.black)),
                      ]))),
                ])),
            ]));
        }),
      // Dots
      Positioned(bottom: 16, left: 0, right: 0,
        child: Row(mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(list.length > 8 ? 8 : list.length, (i) =>
            AnimatedContainer(duration: const Duration(milliseconds: 200),
              width: i == _cur ? 20 : 5, height: 5,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: i == _cur ? C.gold : C.dim,
                borderRadius: BorderRadius.circular(R.tiny)))))),
    ]));
  }

  Widget _liveChannelBg(String name) => Container(
    color: C.surface,
    child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.sensors_rounded, color: C.gold, size: 40),
      const SizedBox(height: 8),
      Text(name, style: T.cairo(s: FS.md, w: FontWeight.w700, c: C.grey),
          maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
    ])));
}

// ══════════════════════════════════════════════════════════════
//  CONTENT PAGE — أفلام / مسلسلات بتصميم TOD
// ══════════════════════════════════════════════════════════════
class ContentPage extends StatefulWidget {
  final String type, label;
  const ContentPage({required this.type, required this.label});
  @override State<ContentPage> createState() => _ContentPageState();
}

class _ContentPageState extends State<ContentPage> with AutomaticKeepAliveClientMixin {
  @override bool get wantKeepAlive => true;

  List<dynamic> _filtered = [];
  List<_HeroItem> _heroes  = [];
  int    _heroCur  = 0;
  String _selCat   = '', _query = '';
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  String _viewMode = 'portrait';
  bool   _heroLoading = false;

  // ★ Lazy loading — نعرض 24 عنصر ثم نُضيف عند الـ scroll
  static const _pageSize = 24;
  int _visibleCount = _pageSize;
  bool _loadingMore = false;

  // ★ CancelToken — يُلغي طلبات الشبكة عند dispose
  final _cancelToken = CancelToken();

  // ★ يصل المحتوى من السيرفر بعد فتح التبويب ⇐ يظهر وحده بلا تحديث يدوي
  void _onContent() {
    if (!mounted) return;
    setState(_apply);
    if (_heroes.isEmpty && _source.isNotEmpty) _loadHeroes();
  }

  @override
  void dispose() {
    AppState.removeListener(_onContent);
    Showcase.rev.removeListener(_onContent);
    if (!_cancelToken.isCancelled) _cancelToken.cancel('ContentPage disposed');
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    AppState.addListener(_onContent);
    Showcase.rev.addListener(_onContent);
    if (Showcase.active) Showcase.load();
    _apply();
    if (_source.isNotEmpty) _loadHeroes();
    _scrollCtrl.addListener(_onScroll);
    if (_source.isEmpty && !AppState.isLoaded) {
      // ★ FIX: Delay to let Shell's loadAll complete first
      // Prevents concurrent network calls that cause ANR on modern Android
      Future.delayed(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        if (_source.isEmpty) {
          AppState.loadAll().then((_) {
            if (mounted) { setState(_apply); if (_heroes.isEmpty) _loadHeroes(); }
          });
        }
      });
    }
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels > _scrollCtrl.position.maxScrollExtent - 400) {
      _loadMore();
    }
  }

  void _loadMore() {
    if (_loadingMore || _visibleCount >= _filtered.length) return;
    setState(() {
      _loadingMore = true;
      _visibleCount = (_visibleCount + _pageSize).clamp(0, _filtered.length);
      _loadingMore = false;
    });
    _prefetchNext();
  }

  /// ★ v4.0: تحميل صور الدفعة التالية مسبقاً ⇐ «عرض المزيد» يظهر بالصور فوراً بدل مربعات فارغة
  void _prefetchNext() {
    final from = _visibleCount, to = (_visibleCount + _pageSize).clamp(0, _filtered.length);
    for (var i = from; i < to; i++) {
      final it = _filtered[i];
      final u = '${it['stream_icon'] ?? it['cover'] ?? ''}';
      if (!u.startsWith('http')) continue;
      precacheImage(CachedNetworkImageProvider(u), context, onError: (_, __) {});
    }
  }

  List<dynamic> get _source {
    final s = widget.type == 'movie' ? AppState.allMovies : AppState.allSeries;
    // ★ v3.5: غير المشترك يرى أفلاماً ومسلسلات رائجة (عرض) بدل صفحة فارغة
    if (s.isEmpty && Showcase.active && Showcase.has) {
      if (widget.type != 'movie') return Showcase.series;
      final seen = <String>{};
      return [for (final e in [...Showcase.movies, ...Showcase.top]) if (seen.add('${(e['_tmdb'] as Map?)?['tmdb_id']}')) e];
    }
    return s;
  }
  List<dynamic> get _cats   => widget.type == 'movie' ? AppState.movieCats  : AppState.seriesCats;

  void _apply() {
    // FIX: إذا المصدر فارغ والبيانات لم تُحمَّل، ابدأ التحميل
    if (_source.isEmpty && !AppState.isLoaded) {
      // Shell already handles loadAll — just wait, don't double-call
      return;
    }
    // ★ بحث ذكي على القائمة الأصلية (فهرسها محفوظ ⇐ سريع) ثم القسم — الأقرب أولاً
    var b = _query.isNotEmpty ? SmartSearch.filter(_source, _query, (e) => '${e['name'] ?? ''}') : List<dynamic>.from(_source);
    if (_selCat.isNotEmpty) b = b.where((e) => e['category_id']?.toString() == _selCat).toList();
    if (_query.isEmpty) b.sort((x, y) {
      final xHas = (x['stream_icon']?.toString() ?? x['cover']?.toString() ?? '').isNotEmpty ? 1 : 0;
      final yHas = (y['stream_icon']?.toString() ?? y['cover']?.toString() ?? '').isNotEmpty ? 1 : 0;
      if (xHas != yHas) return yHas.compareTo(xHas);
      return (x['name'] ?? '').toString().compareTo(y['name'] ?? '');
    });
    _filtered = b;
    _visibleCount = _pageSize; // ★ reset on filter change
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _prefetchNext(); });
  }

  Future<void> _loadHeroes() async {
    if (_heroLoading || _heroes.isNotEmpty || _source.isEmpty) return;
    // ★ v3.6.1: محتوى هذه السنة بخلفيات من الفهرس أولاً (فوري)
    final quick = HeroPick.build(movies: widget.type == 'series' ? const [] : _source,
        series: widget.type == 'series' ? _source : const []);
    if (HeroPick.rich(quick)) { if (mounted) setState(() => _heroes = quick); return; }
    _heroLoading = true;
    // ★ الأولوية للمحتوى الذي له فيديو ترويجي يعمل داخل التطبيق:
    //   نفحص 10 عناوين معاً (بالتوازي) ونعرض أول 6، صاحبة الإعلان أولاً.
    final isTvAll = widget.type == 'series';
    final pool = _source.where((e) =>
        (e['stream_icon']?.toString() ?? e['cover']?.toString() ?? '').isNotEmpty && !HeroPick.lowQuality(e)).take(60).toList()..shuffle();
    final picks = (pool.isEmpty ? (List.from(_source.take(15))..shuffle()) : pool).take(10).toList();
    final probed = await Future.wait(picks.map((item) async {
      final name = item['name']?.toString() ?? '';
      Map<String, String> t = {};
      try { t = await TMDB.search(name, isTv: isTvAll); } catch (_) {}
      TrailerSource? src;
      final id = int.tryParse(t['tmdb_id']?.toString() ?? '') ?? 0;
      if (id > 0) { try { src = await TmdbTrailerService.byId(id, isTv: isTvAll); } catch (_) {} }
      return (item: item, tmdb: t, has: src != null);
    }));
    probed.sort((a, b) => (b.has ? 1 : 0).compareTo(a.has ? 1 : 0));
    final heroes = <_HeroItem>[];
    for (final p in probed.take(6)) {
      final item  = p.item;
      final isTv  = isTvAll;
      final name  = item['name']?.toString() ?? '';
      final icon  = item['stream_icon']?.toString() ?? item['cover']?.toString() ?? '';
      final tmdb  = p.tmdb;
      final year  = tmdb['year'] ?? '';
      heroes.add(_HeroItem(
        item: item, isTv: isTv,
        backdrop: tmdb['backdrop']?.isNotEmpty == true ? tmdb['backdrop']! : icon,
        poster:   tmdb['poster_sm']?.isNotEmpty == true ? tmdb['poster_sm']! : icon,
        title:    tmdb['title'] ?? name,
        overview: tmdb['overview'] ?? '',
        rating:   tmdb['rating'] ?? '',
        year:     year,
        cast:     tmdb['cast'] ?? '',
        director: tmdb['director'] ?? '',
        needsSub: _isNew(year),
        tmdbId: int.tryParse(tmdb['tmdb_id']?.toString() ?? '') ?? 0,
      ));
    }
    if (mounted) setState(() { _heroes = heroes; _heroLoading = false; });
  }

  bool _isNew(String year) {
    // VIP: never needs subscribe
    if (SubCompat.isPremium) return false; // أي مشترك (Premium أو TOTV) لا يحتاج اشتراك
    if (year.isEmpty) return false;
    final y = int.tryParse(year) ?? 0;
    return y >= 2025;
  }

  Future<void> _refresh() async {
    final action = widget.type == 'movie' ? 'get_vod_streams' : 'get_series';
    final fresh = await Api.getList(action, force: true);
    if (widget.type == 'movie') AppState.allMovies = fresh;
    else AppState.allSeries = fresh;
    _heroes.clear();
    if (mounted) { setState(_apply); _loadHeroes(); }
  }

  void _openItem(dynamic item) {
    Sound.hapticL();
    openDetail(context, item, widget.type);
  }

  int get _cols {
    final w = MediaQuery.of(context).size.width;
    if (_viewMode == 'grid') return w > 600 ? 6 : 4;
    return w > 900 ? 6 : w > 600 ? 5 : 3;
  }

  // ★ بوستر 2:3 بالضبط — بلا اسم تحته (أسلوب TOD) ⇐ لا تمدد ولا قصّ مشوّه
  double get _ratio => 2 / 3;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final top = MediaQuery.of(context).padding.top;

    return Scaffold(backgroundColor: C.bg,
      body: RefreshIndicator(color: C.gold, backgroundColor: C.surface,
          strokeWidth: 1.5, onRefresh: _refresh,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [

            // ── Hero Carousel كبير في الأعلى ──
            if (_heroes.isEmpty)
              SliverToBoxAdapter(child: SectionTopBar(current: widget.type == 'series' ? 2 : 1)),
            if (_heroes.isNotEmpty)
              SliverToBoxAdapter(child: _TODHeroCarousel(
                tab: widget.type == 'series' ? 2 : 1,
                heroes: _heroes,
                curIdx: _heroCur,
                onChanged: (i) => setState(() => _heroCur = i),
                onPlay: (h) {
                  if (!_canPlay(context)) return;
                  Ads.show();
                  GuestSession.startPlayback();
                  if (h.isTv) { Navigator.push(context, _fade(SeriesDetailPage(series: h.item))); return; }
                  if (!_canPlay(context)) return;
                  GuestSession.startPlayback();
                  Navigator.push(context, _fade(PlayerPage(urls: Api.movieUrls(h.item), title: h.title, item: h.item)));
                },
                onInfo: (h) {
                  openDetail(context, h.item, widget.type, tmdb: {
                    'backdrop': h.backdrop, 'poster': h.poster, 'title': h.title,
                    'overview': h.overview, 'rating': h.rating, 'year': h.year,
                    'cast': h.cast, 'director': h.director,
                    if (h.tmdbId > 0) 'tmdb_id': '${h.tmdbId}',
                  }..removeWhere((_, v) => v.isEmpty));
                },
              )),
            if (_heroes.isEmpty && _heroLoading)
              SliverToBoxAdapter(child: Container(
                height: MediaQuery.of(context).size.height * 0.52,
                color: C.surface,
                child: const Center(child: CircularProgressIndicator(color: C.gold, strokeWidth: 1.5)))),

            // ── Header + Search ──
            SliverToBoxAdapter(child: _AppHdr(top: _heroes.isEmpty ? top : 0, title: widget.label, onRefresh: _refresh)),
            SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(14,8,14,0),
              child: _SearchBar(ctrl: _ctrl,
                  onChanged: (v) => setState(() { _query = v; _apply(); })))),

            // ── أقسام التصنيف ──
            if (_cats.isNotEmpty)
              SliverToBoxAdapter(child: SizedBox(height: 46, child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                itemCount: _cats.length + 1,
                itemBuilder: (_, i) {
                  if (i == 0) return _Chip(label: 'الكل', sel: _selCat.isEmpty,
                      onTap: () => setState(() { _selCat = ''; _apply(); }));
                  final cat = _cats[i - 1];
                  final id  = cat['category_id']?.toString() ?? '';
                  return _Chip(label: cat['category_name']?.toString() ?? '',
                      sel: _selCat == id,
                      onTap: () => setState(() { _selCat = id; _apply(); }));
                }))),

            // ── Counter + أوضاع العرض ──
            SliverToBoxAdapter(child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
              child: Row(children: [
                _CounterBar(label: '${_filtered.length} ${widget.type == "series" ? "مسلسل" : "فيلم"}'),
                const Spacer(),
                ...[
                  ['portrait',  Icons.view_column_rounded],
                  ['grid',      Icons.grid_view_rounded],
                ].map((m) {
                  final mode = m[0] as String;
                  final ico  = m[1] as IconData;
                  return GestureDetector(
                    onTap: () => setState(() => _viewMode = mode),
                    child: Padding(padding: const EdgeInsets.only(left: 8),
                      child: Icon(ico, color: _viewMode == mode ? C.gold : C.dim, size: 18)));
                }),
              ]))),

            // ── Grid المحتوى ──
            if (_filtered.isEmpty)
              SliverToBoxAdapter(child: SizedBox(
                height: 280,
                child: Center(child: !AppState.isLoaded
                  ? const CircularProgressIndicator(color: C.gold, strokeWidth: 1.5)
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.movie_filter_rounded, color: C.dim, size: 48),
                      const SizedBox(height: 12),
                      Text('لا يوجد محتوى متاح', style: T.body(c: C.grey)),
                      const SizedBox(height: 16),
                      GestureDetector(onTap: _refresh,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                          decoration: BoxDecoration(gradient: C.playGrad, borderRadius: BorderRadius.circular(R.md)),
                          child: Text('إعادة التحميل', style: T.cairo(s: FS.sm, c: Colors.black, w: FontWeight.w700)))),
                    ])),
              )),
            SliverPadding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: _cols, childAspectRatio: _ratio,
                    crossAxisSpacing: 10, mainAxisSpacing: 10),
                delegate: SliverChildBuilderDelegate(
                    (_, i) {
                      if (i >= _filtered.length) return _SkeletonCard();
                      // ★ Staggered entry — كل بطاقة تظهر بتأخير 25ms
                      return RepaintBoundary(child: _StaggeredCard(
                        index: i,
                        child: _ContentCard(
                          item: _filtered[i], type: widget.type,
                          onTap: () => _openItem(_filtered[i]),
                          onFav: () => setState(() {}),
                          landscape: false))); 
                    },
                    childCount: _visibleCount.clamp(0, _filtered.length),
                    addRepaintBoundaries: true, addAutomaticKeepAlives: false))),

            // ★ زر "عرض الكل" / مؤشر تحميل المزيد
            if (_filtered.isNotEmpty)
              SliverToBoxAdapter(child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                child: _visibleCount < _filtered.length
                  ? GestureDetector(
                      onTap: _loadMore,
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: C.surface, borderRadius: BorderRadius.circular(R.md),
                          border: Border.all(color: C.gold.withOpacity(0.3))),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const Icon(Icons.expand_more_rounded, color: C.gold, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'عرض المزيد (${_filtered.length - _visibleCount} متبقي)',
                            style: T.cairo(s: FS.md, c: C.gold, w: FontWeight.w700)),
                        ])))
                  : Center(child: Text(
                      'عرض الكل — ${_filtered.length} عنصر',
                      style: T.caption(c: C.textDim.withOpacity(0.24)))))),
          ])));
  }
}

// ── Content Card — يدعم portrait + landscape + grid ───────

// ════════════════════════════════════════════════════════════════
//  _StaggeredCard — Staggered entry animation
//  كل بطاقة تظهر بتأخير يعتمد على index → تأثير موجة
// ════════════════════════════════════════════════════════════════
// ════════════════════════════════════════════════════════════════
//  _CardBadges — HD · 4K · جديد · حصري badges
//  تظهر في أعلى يمين بطاقة المحتوى
// ════════════════════════════════════════════════════════════════
class _CardBadges extends StatelessWidget {
  final dynamic item;
  final String type;
  const _CardBadges({required this.item, required this.type});

  @override
  Widget build(BuildContext context) {
    final name = item['name']?.toString().toLowerCase() ?? '';
    final cat  = item['category_name']?.toString().toLowerCase() ?? '';
    final badges = <Widget>[];

    // 4K badge
    if (name.contains('4k') || name.contains('2160') || cat.contains('4k')) {
      badges.add(_badge('4K', const Color(0xFF1565C0)));
    }
    // FHD badge
    else if (name.contains('fhd') || name.contains('1080') || name.contains('full hd')) {
      badges.add(_badge('FHD', const Color(0xFF2E7D32)));
    }
    // HD badge (default for most content)
    else {
      badges.add(_badge('HD', C.textDim.withOpacity(0.9)));
    }

    // NEW badge — محتوى 2024/2025/2026
    final year = item['year']?.toString() ?? item['releaseDate']?.toString() ?? '';
    if (year.contains('2024') || year.contains('2025') || year.contains('2026')) {
      badges.add(const SizedBox(height: 3));
      badges.add(_badge('جديد', C.gold));
    }

    if (badges.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: badges,
    );
  }

  Widget _badge(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
    decoration: BoxDecoration(
      color: color.withOpacity(0.85),
      borderRadius: BorderRadius.circular(R.tiny),
    ),
    child: Text(label, style: TextStyle(
      fontSize: FS.xs, fontWeight: FontWeight.w800,
      color: C.textPri, letterSpacing: 0.3,
    )),
  );
}


class _StaggeredCard extends StatefulWidget {
  final int index;
  final Widget child;
  const _StaggeredCard({required this.index, required this.child});
  @override State<_StaggeredCard> createState() => _StaggeredCardState();
}

class _StaggeredCardState extends State<_StaggeredCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _fade  = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));

    // تأخير بناءً على الـ index — أول 12 بطاقة فقط تأثير stagger
    final delay = Duration(milliseconds: (widget.index % 12) * 28);
    Future.delayed(delay, () {
      if (mounted) _ctrl.forward();
    });
  }

  @override void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _fade,
    child: SlideTransition(position: _slide, child: widget.child),
  );
}


class _ContentCard extends StatefulWidget {
  final dynamic item; final String type;
  final VoidCallback onTap; final VoidCallback onFav;
  final bool landscape;
  _ContentCard({required this.item, required this.type,
      required this.onTap, required this.onFav, this.landscape = false});
  @override State<_ContentCard> createState() => _ContentCardState();
}

class _ContentCardState extends State<_ContentCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ac;
  late final Animation<double>   _scale;

  @override
  void initState() {
    super.initState();
    _ac = AnimationController(vsync: this, duration: const Duration(milliseconds: 100));
    // ★ Spring-like: press down fast, release with elasticOut bounce
    _scale = Tween(begin: 1.0, end: 0.93).animate(
      CurvedAnimation(parent: _ac, curve: Curves.easeIn),
    );
  }

  @override void dispose() { _ac.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final img  = widget.item['stream_icon']?.toString() ?? widget.item['cover']?.toString() ?? '';
    final name = widget.item['name']?.toString() ?? '';

    return GestureDetector(
      onTapDown:   (_) => _ac.animateTo(1.0, curve: Curves.easeIn),
      onTapUp:     (_) {
        _ac.animateTo(0.0,
          duration: const Duration(milliseconds: 280),
          curve: Curves.elasticOut);
        widget.onTap();
      },
      onTapCancel: () => _ac.animateTo(0.0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.elasticOut),
      child: ScaleTransition(scale: _scale,
        child: widget.landscape
          ? _buildLandscape(img, name)
          : _buildPortrait(img, name)));
  }

  Widget _buildPortrait(String img, String name) {
    final id  = widget.item['stream_id']?.toString() ?? widget.item['series_id']?.toString() ?? '';
    final pct = id.isNotEmpty ? WatchHistory.getPercent(id, 0) : 0.0;
    final isTv = widget.type == 'series';
    // ★ بوستر نظيف بأسلوب TOD: صورة 2:3 بزوايا ناعمة، شارات صغيرة، شريط تقدّم
    return RepaintBoundary(child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 4))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(fit: StackFit.expand, children: [
          SmartPoster(item: widget.item, isTv: isTv, fit: BoxFit.cover,
              memH: 360, memW: 240, radius: BorderRadius.circular(12)),
          Positioned(top: 6, right: 6, child: _CardBadges(item: widget.item, type: widget.type)),
          if (pct > 0.02 && pct < 0.97)
            Positioned(left: 0, right: 0, bottom: 0, child: LinearProgressIndicator(
                value: pct.clamp(0.0, 1.0), minHeight: 3,
                color: C.gold, backgroundColor: Colors.white24)),
        ]),
      ),
    ));
  }

  Widget _buildLandscape(String img, String name) =>
    RepaintBoundary(child: GestureDetector(onTap: widget.onTap,
      child: Container(
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(R.sm),
            border: Border.all(color: CExtra.border, width: 0.4)),
        child: Row(children: [
          ClipRRect(borderRadius: const BorderRadius.horizontal(left: Radius.circular(8)),
            child: SizedBox(width: 80, height: double.infinity,
              child: img.isNotEmpty
                  ? CachedNetworkImage(imageUrl: _imgUrl(img), fit: BoxFit.cover, memCacheHeight: 360)
                  : _NoImg(name))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(name, style: T.cairo(s: FS.sm, w: FontWeight.w600),
                maxLines: 2, overflow: TextOverflow.ellipsis),
            if (widget.type == 'live') ...[
              const SizedBox(height: 4),
              Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: CExtra.live, borderRadius: BorderRadius.circular(R.tiny)),
                child: Text('مباشر', style: TExtra.mont(s: FS.xs, c: C.textPri, w: FontWeight.w700))),
            ],
          ])),
          Padding(padding: const EdgeInsets.only(right: 12),
            child: const Icon(Icons.play_circle_outline_rounded, color: C.gold, size: 24)),
        ]))));
}


// ══════════════════════════════════════════════════════════════
//  SERIES DETAIL — حلقات مع صور وتفاصيل TMDB
// ══════════════════════════════════════════════════════════════

// ══════════════════════════════════════════════════════════════
//  TRAILER OVERLAY — يفتح YouTube خارجياً
//  يُشغَّل تلقائياً من مفتاح البوستر (YouTube trailer key)
// ══════════════════════════════════════════════════════════════
class _TrailerOverlay extends StatelessWidget {
  final String ytKey;
  final String title;
  const _TrailerOverlay({required this.ytKey, required this.title});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: C.bg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 40, height: 4,
          decoration: BoxDecoration(color: C.textDim.withOpacity(0.24), borderRadius: BorderRadius.circular(R.tiny))),
        const SizedBox(height: 20),
        Container(width: 64, height: 64,
          decoration: BoxDecoration(shape: BoxShape.circle,
            color: Colors.red.withOpacity(0.12),
            border: Border.all(color: Colors.red.withOpacity(0.4), width: 1.5)),
          child: const Icon(Icons.play_arrow_rounded, color: Colors.red, size: 32)),
        const SizedBox(height: 16),
        Text(title, style: T.cairo(s: FS.lg, w: FontWeight.w800),
          textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 8),
        Text('سيُفتح العرض الترويجي في تطبيق YouTube',
          style: T.body(c: C.textDim), textAlign: TextAlign.center),
        const SizedBox(height: 24),
        GestureDetector(
          onTap: () {
            Navigator.pop(context);
            final url = 'https://www.youtube.com/watch?v=$ytKey';
            launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
          },
          child: Container(
            width: double.infinity, height: 52,
            decoration: BoxDecoration(
              color: Colors.red,
              borderRadius: BorderRadius.circular(R.md)),
            child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.smart_display_rounded, color: C.textPri, size: 22),
              SizedBox(width: 10),
              Text('فتح في YouTube', style: TextStyle(
                color: C.textPri, fontSize: FS.lg, fontWeight: FontWeight.w800)),
            ])),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('إغلاق', style: T.caption(c: C.textDim))),
        SizedBox(height: MediaQuery.of(context).viewInsets.bottom),
      ]));
  }
}

// ══════════════════════════════════════════════════════════════
//  AUTO TRAILER LAUNCHER — يشغّل الـ trailer تلقائياً
//  عند فتح صفحة التفاصيل لأول مرة (Netflix-style)
// ══════════════════════════════════════════════════════════════
class _AutoTrailerLauncher {
  static final Set<String> _shown = {};

  /// يُظهر الـ trailer تلقائياً مرة واحدة فقط لكل محتوى
  static Future<void> tryLaunch({
    required BuildContext context,
    required String contentId,
    required String contentName,
    required bool isTv,
    Duration delay = const Duration(milliseconds: 1200),
  }) async {
    if (_shown.contains(contentId)) return;
    _shown.add(contentId);

    await Future.delayed(delay);
    if (!context.mounted) return;

    try {
      final key = await TMDB.getTrailerKeyByName(contentName, isTv: isTv)
          .timeout(const Duration(seconds: 8));
      if (key == null || key.isEmpty) return;
      if (!context.mounted) return;

      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _TrailerOverlay(ytKey: key, title: contentName),
      );
    } catch (e) { debugPrint('[home_pages] $e'); }
  }

  /// مسح الـ cache لإعادة العرض
  static void reset(String contentId) => _shown.remove(contentId);
}

// شريحة فلتر الجودة (SD / HD / 4K)
class _QualChip extends StatelessWidget {
  final String label; final bool sel; final VoidCallback onTap;
  const _QualChip({required this.label, required this.sel, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () { Sound.hapticL(); onTap(); },
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: sel ? C.gold.withOpacity(0.16) : C.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: sel ? C.gold : Colors.white12, width: sel ? 1.3 : 1)),
      child: Text(label, style: T.cairo(s: FS.sm,
          w: sel ? FontWeight.w800 : FontWeight.w600,
          c: sel ? C.gold : C.textSec))));
}

// ── ★ v4.5: تبويب مجموعة القنوات (كبير وواضح مع العدد) ──
class _GroupTab extends StatelessWidget {
  final String label; final int count; final bool sel; final VoidCallback onTap;
  const _GroupTab({required this.label, required this.count, required this.sel, required this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8),
    child: GestureDetector(
      onTap: () { Sound.hapticL(); onTap(); },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: sel ? C.gold : const Color(0xFF17171D),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: sel ? C.gold : Colors.white10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: T.cairo(s: FS.sm, w: FontWeight.w800, c: sel ? Colors.black : Colors.white)),
          const SizedBox(width: 6),
          Text('$count', style: T.cairo(s: FS.xs, w: FontWeight.w700, c: sel ? Colors.black54 : Colors.white38)),
        ]))));
}

/// شريط مثبّت أعلى القائمة أثناء التمرير
class _PinnedBar extends SliverPersistentHeaderDelegate {
  final double height; final Widget child;
  _PinnedBar({required this.height, required this.child});
  @override double get minExtent => height;
  @override double get maxExtent => height;
  @override Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => SizedBox(height: height, child: child);
  @override bool shouldRebuild(_PinnedBar old) => true;
}

/// ورقة كل الأقسام: بحث + عدد القنوات + القسم المختار
class _CatSheet extends StatefulWidget {
  final List<dynamic> cats; final Map<String, int> counts; final String selected;
  const _CatSheet({required this.cats, required this.counts, required this.selected});
  @override State<_CatSheet> createState() => _CatSheetState();
}
class _CatSheetState extends State<_CatSheet> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final list = _q.isEmpty ? widget.cats : SmartSearch.filter(widget.cats, _q, (c) => '${c['category_name'] ?? ''}');
    return Directionality(textDirection: TextDirection.rtl, child: SizedBox(
      height: MediaQuery.of(context).size.height * .82,
      child: Column(children: [
        const SizedBox(height: 10),
        Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
        Padding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 8), child: Row(children: [
          Text('كل الأقسام', style: T.cairo(s: 20, w: FontWeight.w900, c: Colors.white)),
          const Spacer(),
          if (widget.selected.isNotEmpty) TextButton(onPressed: () => Navigator.pop(context, ''),
              child: Text('إلغاء الاختيار', style: T.cairo(s: FS.sm, c: C.gold, w: FontWeight.w700))),
        ])),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: TextField(
          autofocus: false, onChanged: (v) => setState(() => _q = v),
          style: T.cairo(s: FS.md, c: Colors.white),
          decoration: InputDecoration(hintText: 'ابحث عن قسم…', hintStyle: T.cairo(s: FS.md, c: Colors.white38),
            prefixIcon: const Icon(Icons.search_rounded, color: Colors.white54),
            filled: true, fillColor: const Color(0xFF1B1B22),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)))),
        const SizedBox(height: 8),
        Expanded(child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(height: 6),
          itemBuilder: (_, i) {
            final c = list[i]; final id = '${c['category_id']}'; final sel = id == widget.selected;
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.pop(context, id),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(color: sel ? C.gold.withOpacity(.14) : const Color(0xFF17171D),
                    borderRadius: BorderRadius.circular(14), border: Border.all(color: sel ? C.gold : Colors.white10)),
                child: Row(children: [
                  Expanded(child: Text('${c['category_name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: T.cairo(s: FS.md, w: FontWeight.w700, c: sel ? C.gold : Colors.white))),
                  Text('${widget.counts[id] ?? 0}', style: T.cairo(s: FS.sm, w: FontWeight.w800, c: Colors.white54)),
                  const SizedBox(width: 6),
                  const Icon(Icons.chevron_left_rounded, color: Colors.white38),
                ])));
          })),
      ])));
  }
}

