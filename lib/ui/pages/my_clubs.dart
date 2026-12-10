part of '../../main.dart';

// ════════════════════════════════════════════════════════════════════
//  ⚽ أنديتي والنتائج اللحظية (v3.9.3)
//  • المستخدم يختار أنديته ⇐ اشتراك في موضوع FCM لكل نادٍ (club_<id>)
//    فتصله: التشكيلة الرسمية · صافرة البداية · كل هدف باسم اللاعب · الطرد · النهاية
//  • النتائج من ملف واحد على موقعنا: live/live.json (يتحدث كل 15 ثانية أثناء المباريات)
//    لا مفاتيح ولا اتصال بأي جهة خارجية من التطبيق.
// ════════════════════════════════════════════════════════════════════
class LClub {
  final String id, name, ar, logo, color, league;
  final bool nat;
  const LClub(this.id, this.name, this.ar, this.logo, this.color, this.league, {this.nat = false});
  String get label => ar.isNotEmpty ? ar : name;
  factory LClub.fromJson(Map j) => LClub('${j['id'] ?? ''}', '${j['n'] ?? ''}', '${j['ar'] ?? ''}',
      '${j['logo'] ?? ''}', '${j['c'] ?? ''}', '${j['lgar'] ?? ''}', nat: j['nat'] == true);
}

class LTeam {
  final String id, name, ar, logo;
  final int score;
  final int? pk;
  const LTeam(this.id, this.name, this.ar, this.logo, this.score, this.pk);
  String get label => ar.isNotEmpty ? ar : name;
  factory LTeam.fromJson(Map j) => LTeam('${j['id'] ?? ''}', '${j['n'] ?? ''}', '${j['ar'] ?? ''}', '${j['logo'] ?? ''}',
      (j['s'] as num?)?.toInt() ?? 0, (j['pk'] as num?)?.toInt());
}

class LEvent {
  final String type, team, minute, player;
  const LEvent(this.type, this.team, this.minute, this.player);
  bool get isGoal => type == 'goal' || type == 'pen' || type == 'og';
}

class LPlayer {
  final String id, name, ar, no, pos, photo, iso, jersey;
  final int place;
  final bool subIn, subOut;
  const LPlayer(this.name, this.ar, this.no, this.pos, this.place, this.subIn, this.subOut,
      {this.id = '', this.photo = '', this.iso = '', this.jersey = ''});
  String get label => ar.isNotEmpty ? ar : name;
  String get short {
    final l = label.trim().split(RegExp(r'\s+'));
    return l.length > 1 && ar.isEmpty ? l.last : label;
  }
  /// المركز بالعربية من اختصار ESPN
  String get posAr {
    final p = pos.toUpperCase();
    if (p == 'G' || p == 'GK') return 'حارس مرمى';
    if (p.startsWith('CD') || p == 'D' || p.endsWith('B') || p.contains('CB')) return 'مدافع';
    if (p.contains('M')) return 'خط الوسط';
    if (p.isNotEmpty) return 'مهاجم';
    return '';
  }
  /// العلم كرمز تعبيري من رمز الدولة (ES ⇐ 🇪🇸 · GB-ENG ⇐ 🏴󠁧󠁢󠁥󠁮󠁧󠁿)
  String get flag {
    if (iso.isEmpty) return '';
    if (iso.startsWith('GB-')) {
      final sub = iso.substring(3).toLowerCase();
      return '\u{1F3F4}${String.fromCharCodes([...'gb$sub'.codeUnits.map((c) => 0xE0000 + c), 0xE007F])}';
    }
    if (iso.length != 2) return '';
    return String.fromCharCodes(iso.toUpperCase().codeUnits.map((c) => 0x1F1E6 + c - 65));
  }
  factory LPlayer.fromJson(Map j) => LPlayer('${j['n'] ?? ''}', '${j['ar'] ?? ''}', '${j['no'] ?? ''}', '${j['pos'] ?? ''}',
      (j['fp'] as num?)?.toInt() ?? 0, j['in'] == true, j['out'] == true,
      id: '${j['id'] ?? ''}', photo: '${j['ph'] ?? ''}', iso: '${j['iso'] ?? ''}', jersey: '${j['jer'] ?? ''}');
}

class LSide {
  final String formation;
  final List<LPlayer> xi, subs;
  const LSide(this.formation, this.xi, this.subs);
  factory LSide.fromJson(Map j) => LSide('${j['formation'] ?? ''}',
      ((j['xi'] as List?) ?? const []).whereType<Map>().map(LPlayer.fromJson).toList(),
      ((j['subs'] as List?) ?? const []).whereType<Map>().map(LPlayer.fromJson).toList());
}

class LGame {
  final String id, league, state, status, detail, clock, venue;
  final int ts, period;
  final LTeam h, a;
  final List<LEvent> events;
  final LSide? luH, luA;
  const LGame({required this.id, required this.league, required this.state, required this.status, required this.detail,
      required this.clock, required this.venue, required this.ts, required this.period, required this.h, required this.a,
      required this.events, this.luH, this.luA});

  factory LGame.fromJson(Map j) {
    final lu = j['lu'] is Map ? j['lu'] as Map : null;
    return LGame(
      id: '${j['id']}', league: '${j['lgar'] ?? ''}', state: '${j['st'] ?? 'pre'}', status: '${j['sn'] ?? ''}',
      detail: '${j['dt'] ?? ''}', clock: '${j['clk'] ?? ''}', venue: '${j['venue'] ?? ''}',
      ts: (j['ts'] as num?)?.toInt() ?? 0, period: (j['per'] as num?)?.toInt() ?? 0,
      h: LTeam.fromJson((j['h'] as Map?) ?? const {}), a: LTeam.fromJson((j['a'] as Map?) ?? const {}),
      events: ((j['ev'] as List?) ?? const []).whereType<Map>()
          .map((e) => LEvent('${e['t']}', '${e['tm']}', '${e['m'] ?? ''}', '${e['p'] ?? ''}')).toList(),
      luH: lu?['home'] is Map ? LSide.fromJson(lu!['home'] as Map) : null,
      luA: lu?['away'] is Map ? LSide.fromJson(lu!['away'] as Map) : null,
    );
  }

  DateTime get kick => DateTime.fromMillisecondsSinceEpoch(ts * 1000);
  bool get live => state == 'in';
  bool get done => state == 'post';
  bool get pre => state == 'pre';
  bool get halftime => status.contains('HALFTIME');
  bool get postponed => status.contains('POSTPONED') || status.contains('CANCEL');
  bool has(Set<String> ids) => ids.contains(h.id) || ids.contains(a.id);
  String get timeLabel {
    final t = kick;
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }
  String get dayLabel {
    final now = DateTime.now(), t = kick;
    final d0 = DateTime(now.year, now.month, now.day), d1 = DateTime(t.year, t.month, t.day);
    final diff = d1.difference(d0).inDays;
    if (diff == 0) return 'اليوم';
    if (diff == 1) return 'غداً';
    if (diff == -1) return 'أمس';
    const days = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    return '${days[t.weekday - 1]} ${t.day}/${t.month}';
  }
}

class LiveScores {
  LiveScores._();
  static List<LClub> clubs = [];
  static List<LGame> games = [];
  static Set<String> favs = {};
  static final rev = ValueNotifier<int>(0);
  static DateTime? _at, _clubsAt;
  static bool _loading = false;
  static Timer? _live;
  static int _watchers = 0;
  static const _kFav = 'fav_clubs_v1', _kAsked = 'fav_clubs_asked_v1';

  static String url(String p) => Cdn.abs(p);

  static Future<void> init() async {
    try { favs = ((await SPref.i).getStringList(_kFav) ?? const []).toSet(); } catch (_) {}
    await load();
  }

  static Future<void> load({bool force = false}) async {
    if (_loading) return;
    if (!force && _at != null && DateTime.now().difference(_at!).inSeconds < (anyLive ? 20 : 90)) return;
    _loading = true;
    try {
      if (clubs.isEmpty || _clubsAt == null || DateTime.now().difference(_clubsAt!).inMinutes > 30) {
        final c = await Cdn.json('live/clubs.json', bustMinutes: 30);
        if (c is Map) {
          clubs = ((c['clubs'] as List?) ?? const []).whereType<Map>().map(LClub.fromJson).toList();
          _clubsAt = DateTime.now();
        }
      }
      final j = await Cdn.json('live/live.json', bustMinutes: 0);
      if (j is Map) {
        games = ((j['games'] as List?) ?? const []).whereType<Map>().map(LGame.fromJson).toList()
          ..sort((x, y) => x.ts.compareTo(y.ts));
        _at = DateTime.now();
      }
      rev.value++;
    } catch (e) { debugPrint('[live] $e'); }
    _loading = false;
  }

  static bool get anyLive => games.any((g) => g.live);

  /// رقم الفريق في ESPN من مباراة الجدول (خلاصة ESPN تزيح الأرقام بـ 10,000,000)
  static String espnTeam(FxTeam t) => t.id > 10000000 ? '${t.id - 10000000}' : '';

  /// المباراة المطابقة لبطاقة الجدول (نفس الرقم · أو نفس الفريقين · أو نفس الوقت والاسم)
  static LGame? forFx(FxMatch m) {
    final byNum = byId('${m.id}');
    if (byNum != null) return byNum;
    final h = espnTeam(m.h), a = espnTeam(m.a);
    String n(String x) => x.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    for (final g in games) {
      if ((g.ts - m.ts).abs() > 3 * 3600) continue;
      if (h.isNotEmpty && g.h.id == h && g.a.id == a) return g;
      final gh = n(g.h.name), ma = n(m.h.name);
      if (gh.isNotEmpty && ma.isNotEmpty && (gh.contains(ma) || ma.contains(gh)) && (g.ts - m.ts).abs() < 1800) return g;
    }
    return null;
  }

  /// أولوية بطاقة الجدول: ⭐ أهم بطاقة (الإدارة) ثم بطاقة عدّلتها الإدارة ثم أنديتي
  static int prio(FxMatch m) {
    final o = MatchOverrides.of(m.id);
    if (o != null && o['top'] == true) return 3;
    if (o != null && ('${o['poster'] ?? ''}'.isNotEmpty || o['servers'] is List)) return 2;
    if (favs.contains(espnTeam(m.h)) || favs.contains(espnTeam(m.a))) return 1;
    final g = forFx(m);
    if (g != null && g.has(favs)) return 1;
    return 0;
  }
  static List<FxMatch> ordered(List<FxMatch> l) {
    final out = [...l];
    final p = {for (final m in out) m.id: prio(m)};
    out.sort((x, y) { final d = p[y.id]!.compareTo(p[x.id]!); return d != 0 ? d : x.ts.compareTo(y.ts); });
    return out;
  }
  /// انتهت فعلاً (من النتائج اللحظية) ⇐ تُحذف بطاقتها فوراً
  static bool ended(FxMatch m) { final g = forFx(m); return g != null && (g.done || g.postponed); }
  static LGame? byId(String id) { for (final g in games) { if (g.id == id) return g; } return null; }
  static LClub? club(String id) { for (final c in clubs) { if (c.id == id) return c; } return null; }

  /// مباريات أنديتي (الجارية أولاً ثم القادمة ثم آخر نتيجة لكل نادٍ)
  static List<LGame> get mine {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final l = games.where((g) => g.has(favs) && !g.postponed && (g.ts > now - 20 * 3600)).toList();
    l.sort((x, y) {
      int rank(LGame g) => g.live ? 0 : g.pre ? 1 : 2;
      final r = rank(x).compareTo(rank(y));
      return r != 0 ? r : (x.done ? y.ts.compareTo(x.ts) : x.ts.compareTo(y.ts));
    });
    return l;
  }

  /// تحديث تلقائي ما دامت شاشة نتائج مفتوحة
  static void watch() {
    _watchers++;
    _live ??= Timer.periodic(const Duration(seconds: 20), (_) {
      if (anyLive || games.any((g) => g.pre && g.kick.difference(DateTime.now()).inMinutes < 70)) load(force: true);
    });
  }
  static void unwatch() {
    _watchers = math.max(0, _watchers - 1);
    if (_watchers == 0) { _live?.cancel(); _live = null; }
  }

  static Future<void> setFav(String id, bool on) async {
    if (on) { favs.add(id); } else { favs.remove(id); }
    rev.value++;
    try { await (await SPref.i).setStringList(_kFav, favs.toList()); } catch (_) {}
    try {
      if (on) { await Push.sub('club_$id'); }
      else { await Push.unsub('club_$id'); }
    } catch (e) { debugPrint('[live] topic club_$id: $e'); }
  }

  /// إعادة الاشتراك (بعد تثبيت جديد أو تغيّر رمز الجهاز)
  static Future<void> resubscribe() async {
    for (final id in favs) {
      try { await Push.sub('club_$id'); } catch (_) {}
    }
  }

  static Future<bool> asked() async { try { return (await SPref.i).getBool(_kAsked) ?? false; } catch (_) { return true; } }
  static Future<void> markAsked() async { try { await (await SPref.i).setBool(_kAsked, true); } catch (_) {} }
}

// ════════════════════════════════════════════════════════════════════
//  شريط «أنديتي» في قسم الرياضة
// ════════════════════════════════════════════════════════════════════
class MyClubsStrip extends StatefulWidget {
  const MyClubsStrip({super.key});
  @override State<MyClubsStrip> createState() => _MyClubsStripState();
}

class _MyClubsStripState extends State<MyClubsStrip> {
  static bool _shown = false;   // مرة في كل فتح للتطبيق — ما دام المستخدم لم يختر أي نادٍ
  @override
  void initState() {
    super.initState();
    LiveScores.rev.addListener(_r);
    LiveScores.watch();
    LiveScores.load().then((_) => _askOnce());
  }
  @override
  void dispose() { LiveScores.rev.removeListener(_r); LiveScores.unwatch(); super.dispose(); }
  void _r() { if (mounted) setState(() {}); }

  /// أول زيارة لقسم الرياضة: نعرض اختيار الأندية مرة واحدة فقط
  Future<void> _askOnce() async {
    if (!mounted || LiveScores.clubs.isEmpty || LiveScores.favs.isNotEmpty || _MyClubsStripState._shown) return;
    _MyClubsStripState._shown = true;
    await Future.delayed(const Duration(milliseconds: 1400));
    if (!mounted || kShellTab.value != 3) return;
    await ClubsPickerPage.open(context);
  }

  @override
  Widget build(BuildContext context) {
    if (LiveScores.clubs.isEmpty) return const SizedBox.shrink();
    final favs = LiveScores.favs;
    if (favs.isEmpty) return _cta(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
        child: Row(children: [
          const Icon(Icons.favorite_rounded, color: C.gold, size: 18),
          const SizedBox(width: 6),
          Text('أنديتي', style: T.cairo(s: FS.lg, w: FontWeight.w800)),
          const SizedBox(width: 8),
          Expanded(child: SizedBox(height: 28, child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final id in favs)
              if (LiveScores.club(id) != null) Padding(padding: const EdgeInsetsDirectional.only(end: 6),
                  child: _ClubLogo(url: LiveScores.url(LiveScores.club(id)!.logo), size: 26)),
          ]))),
          TextButton(
            onPressed: () => ClubsPickerPage.open(context),
            child: Text('تعديل', style: T.cairo(s: FS.sm, w: FontWeight.w800, c: C.gold)),
          ),
        ]),
      ),
    ]);
  }

  Widget _cta(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: GestureDetector(
      onTap: () => ClubsPickerPage.open(context),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF1C1405), Color(0xFF101012)], begin: Alignment.topRight, end: Alignment.bottomLeft),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.gold.withOpacity(.35)),
        ),
        child: Row(children: [
          SizedBox(width: 84, height: 40, child: Stack(children: [
            for (var i = 0; i < math.min(3, LiveScores.clubs.length); i++)
              Positioned(right: i * 22.0, child: Container(
                width: 40, height: 40, padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(color: const Color(0xFF1A1A1C), shape: BoxShape.circle, border: Border.all(color: Colors.black, width: 2)),
                child: _ClubLogo(url: LiveScores.url(LiveScores.clubs[i].logo), size: 28))),
          ])),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('اختر أنديتك المفضلة', style: T.cairo(s: FS.lg, w: FontWeight.w800)),
            const SizedBox(height: 2),
            Text('تصلك الأهداف والتشكيلة الرسمية والنتيجة لحظة بلحظة', style: T.body(s: FS.sm)),
          ])),
          const Icon(Icons.chevron_left_rounded, color: C.gold),
        ]),
      ),
    ),
  );
}

class _ClubLogo extends StatelessWidget {
  final String url;
  final double size;
  const _ClubLogo({required this.url, required this.size});
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: url.isEmpty
      ? Icon(Icons.shield_rounded, size: size * .8, color: Colors.white24)
      : CachedNetworkImage(imageUrl: url, fit: BoxFit.contain, memCacheWidth: (size * 3).round(),
          fadeInDuration: const Duration(milliseconds: 150),
          errorWidget: (_, __, ___) => Icon(Icons.shield_rounded, size: size * .8, color: Colors.white24)));
}

/// بطاقة نتيجة صغيرة (مباشر / قادمة / انتهت)
class LiveScoreCard extends StatelessWidget {
  final LGame game;
  const LiveScoreCard({super.key, required this.game});

  @override
  Widget build(BuildContext context) {
    final g = game;
    Widget team(LTeam t) => Expanded(child: Column(mainAxisSize: MainAxisSize.min, children: [
      _ClubLogo(url: LiveScores.url(t.logo), size: 36),
      const SizedBox(height: 4),
      Text(t.label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
          style: T.cairo(s: FS.sm, w: FontWeight.w700)),
    ]));
    return GestureDetector(
      onTap: () => LiveMatchPage.open(context, g.id),
      child: Container(
        width: 236,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(
          color: const Color(0xFF121214),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: g.live ? const Color(0xFFE53935).withOpacity(.6) : const Color(0xFF232326)),
        ),
        child: Column(children: [
          Row(children: [
            Expanded(child: Text(g.league, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(s: FS.xs))),
            if (g.live) const _ScoreLiveDot() else Text(g.done ? 'انتهت' : g.dayLabel, style: T.cairo(s: FS.xs, w: FontWeight.w800, c: Colors.white54)),
          ]),
          const SizedBox(height: 6),
          Expanded(child: Row(children: [
            team(g.h),
            SizedBox(width: 70, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(g.pre ? g.timeLabel : '${g.a.score} - ${g.h.score}', textDirection: TextDirection.ltr,
                  style: T.cairo(s: g.pre ? FS.lg : FS.xl, w: FontWeight.w900, c: g.live ? const Color(0xFFFF5252) : Colors.white)),
              if (g.live) Text(g.halftime ? 'استراحة' : g.clock, style: T.cairo(s: FS.xs, w: FontWeight.w800, c: const Color(0xFFFF5252))),
            ])),
            team(g.a),
          ])),
        ]),
      ),
    );
  }
}

class _ScoreLiveDot extends StatefulWidget {
  const _ScoreLiveDot();
  @override State<_ScoreLiveDot> createState() => _ScoreLiveDotState();
}
class _ScoreLiveDotState extends State<_ScoreLiveDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    FadeTransition(opacity: _c, child: Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFFFF5252), shape: BoxShape.circle))),
    const SizedBox(width: 4),
    Text('مباشر', style: T.cairo(s: FS.xs, w: FontWeight.w900, c: const Color(0xFFFF5252))),
  ]);
}

// ════════════════════════════════════════════════════════════════════
//  اختيار الأندية
// ════════════════════════════════════════════════════════════════════
class ClubsPickerPage extends StatefulWidget {
  const ClubsPickerPage({super.key});
  static Future<void> open(BuildContext context) async {
    Sound.nav();
    await LiveScores.markAsked();
    if (!context.mounted) return;
    await Navigator.push(context, _fade(const ClubsPickerPage()));
  }
  @override State<ClubsPickerPage> createState() => _ClubsPickerPageState();
}

class _ClubsPickerPageState extends State<ClubsPickerPage> {
  @override
  void initState() { super.initState(); LiveScores.rev.addListener(_r); if (LiveScores.clubs.isEmpty) LiveScores.load(force: true); }
  @override
  void dispose() { LiveScores.rev.removeListener(_r); super.dispose(); }
  void _r() { if (mounted) setState(() {}); }

  @override
  Widget build(BuildContext context) {
    final byLeague = <String, List<LClub>>{};
    for (final c in LiveScores.clubs) { byLeague.putIfAbsent(c.league.isEmpty ? 'أندية ومنتخبات' : c.league, () => []).add(c); }
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, elevation: 0,
            title: Text('أنديتي', style: T.cairo(s: FS.lg, w: FontWeight.w800))),
        body: LiveScores.clubs.isEmpty
            ? const Center(child: CircularProgressIndicator(color: C.gold))
            : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 120), children: [
                Text('اختر الأندية التي تشجعها — يصلك إشعار بالتشكيلة الرسمية، صافرة البداية، كل هدف باسم اللاعب، والنتيجة النهائية.',
                    style: T.body(s: FS.md)),
                const SizedBox(height: 6),
                for (final e in byLeague.entries) ...[
                  Padding(padding: const EdgeInsets.fromLTRB(2, 16, 2, 10),
                      child: Text(e.key, style: T.cairo(s: FS.md, w: FontWeight.w800, c: Colors.white70))),
                  GridView.count(
                    crossAxisCount: 4, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: .78,
                    children: [for (final c in e.value) _tile(c)],
                  ),
                ],
              ]),
        bottomNavigationBar: SafeArea(child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: SizedBox(height: 50, child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: C.gold, foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            onPressed: () => Navigator.pop(context),
            child: Text(LiveScores.favs.isEmpty ? 'لاحقاً' : 'تم (${LiveScores.favs.length})',
                style: T.cairo(s: FS.lg, w: FontWeight.w900, c: Colors.black)),
          )),
        )),
      ),
    );
  }

  Widget _tile(LClub c) {
    final on = LiveScores.favs.contains(c.id);
    return GestureDetector(
      onTap: () { HapticFeedback.selectionClick(); LiveScores.setFav(c.id, !on); },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
        decoration: BoxDecoration(
          color: on ? C.gold.withOpacity(.12) : const Color(0xFF121214),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: on ? C.gold : const Color(0xFF232326), width: on ? 1.6 : 1),
        ),
        child: Stack(children: [
          Column(children: [
            Expanded(child: _ClubLogo(url: LiveScores.url(c.logo), size: 48)),
            const SizedBox(height: 6),
            Text(c.label, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis,
                style: T.cairo(s: FS.sm, w: FontWeight.w700, h: 1.2)),
          ]),
          if (on) const Positioned(top: 0, left: 0, child: Icon(Icons.check_circle_rounded, color: C.gold, size: 18)),
        ]),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════
//  صفحة المباراة المباشرة: النتيجة · الأحداث · التشكيلة على الملعب
// ════════════════════════════════════════════════════════════════════
class LiveMatchPage extends StatefulWidget {
  final String id;
  const LiveMatchPage({super.key, required this.id});
  static Future<void> open(BuildContext context, String id) async {
    Sound.nav();
    await Navigator.push(context, _fade(LiveMatchPage(id: id)));
  }
  /// من الإشعار: بعد تحميل النتائج
  static Future<void> openFromPush(String id) async {
    await LiveScores.load(force: true);
    final ctx = rootNavKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    final g = LiveScores.byId(id);
    if (g == null) { ShellNav.go(3); return; }
    // نفس بطاقة المباراة في الجدول (لا صفحة ثانية) — وإن لم تكن في الجدول فصفحة النتيجة
    await SportsFeed.load();
    FxMatch? fx;
    for (final m in SportsFeed.matches) { if (LiveScores.forFx(m)?.id == id) { fx = m; break; } }
    if (!ctx.mounted) return;
    if (fx != null) { MatchPage.open(ctx, fx); return; }
    await Navigator.push(ctx, _fade(LiveMatchPage(id: id)));
  }
  @override State<LiveMatchPage> createState() => _LiveMatchPageState();
}

class _LiveMatchPageState extends State<LiveMatchPage> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    LiveScores.rev.addListener(_r);
    LiveScores.watch();
    LiveScores.load(force: true);
  }
  @override
  void dispose() { LiveScores.rev.removeListener(_r); LiveScores.unwatch(); super.dispose(); }
  void _r() { if (mounted) setState(() {}); }

  @override
  Widget build(BuildContext context) {
    final g = LiveScores.byId(widget.id);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, elevation: 0,
            title: Text(g?.league ?? '', style: T.cairo(s: FS.md, w: FontWeight.w800))),
        body: g == null
            ? const Center(child: CircularProgressIndicator(color: C.gold))
            : RefreshIndicator(
                color: C.gold, backgroundColor: const Color(0xFF141418),
                onRefresh: () => LiveScores.load(force: true),
                child: ListView(padding: const EdgeInsets.only(bottom: 60), children: [
                  _header(g),
                  const SizedBox(height: 10),
                  _tabs(g),
                  const SizedBox(height: 12),
                  if (_tab == 0) _timeline(g) else _lineups(g),
                ]),
              ),
      ),
    );
  }

  Widget _header(LGame g) {
    Widget team(LTeam t) => Expanded(child: Column(children: [
      _ClubLogo(url: LiveScores.url(t.logo), size: 72),
      const SizedBox(height: 8),
      Text(t.label, textAlign: TextAlign.center, maxLines: 2, style: T.cairo(s: FS.lg, w: FontWeight.w800)),
      if (LiveScores.club(t.id) != null) Padding(padding: const EdgeInsets.only(top: 4), child: _FollowBtn(id: t.id)),
    ]));
    final red = const Color(0xFFFF5252);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF16161A), Color(0xFF0B0B0D)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: g.live ? red.withOpacity(.45) : const Color(0xFF232326)),
      ),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          team(g.h),
          SizedBox(width: 110, child: Column(children: [
            const SizedBox(height: 14),
            Text(g.pre ? g.timeLabel : '${g.a.score} - ${g.h.score}', textDirection: TextDirection.ltr,
                style: T.cairo(s: g.pre ? FS.x2l : 40, w: FontWeight.w900, c: g.live ? red : Colors.white)),
            if (g.h.pk != null && g.a.pk != null)
              Text('ركلات الترجيح \u2066${g.a.pk}-${g.h.pk}\u2069', style: T.body(s: FS.xs)),
            const SizedBox(height: 4),
            if (g.live) ...[
              const _ScoreLiveDot(),
              const SizedBox(height: 2),
              Text(g.halftime ? 'استراحة بين الشوطين' : g.clock, style: T.cairo(s: FS.sm, w: FontWeight.w800, c: red)),
            ] else
              Text(g.postponed ? 'مؤجلة' : g.done ? 'انتهت' : g.dayLabel, style: T.cairo(s: FS.sm, w: FontWeight.w800, c: Colors.white60)),
          ])),
          team(g.a),
        ]),
        if (g.venue.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.stadium_rounded, size: 14, color: Colors.white38),
            const SizedBox(width: 4),
            Flexible(child: Text(g.venue, overflow: TextOverflow.ellipsis, style: T.body(s: FS.xs))),
          ]),
        ],
        // الهدّافون تحت النتيجة
        if (g.events.any((e) => e.isGoal)) ...[
          const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _scorers(g, g.h.id, g.a.id, CrossAxisAlignment.center)),
            const SizedBox(width: 20, child: Icon(Icons.sports_soccer_rounded, size: 14, color: Colors.white38)),
            Expanded(child: _scorers(g, g.a.id, g.h.id, CrossAxisAlignment.center)),
          ]),
        ],
      ]),
    );
  }

  Widget _scorers(LGame g, String tid, String other, CrossAxisAlignment al) {
    final l = g.events.where((e) => e.isGoal && (e.type == 'og' ? e.team == other : e.team == tid)).toList();
    return Column(crossAxisAlignment: al, children: [
      for (final e in l)
        Text('${e.player}${e.type == 'pen' ? ' (ج)' : e.type == 'og' ? ' (ع.م)' : ''} ${e.minute}',
            textAlign: TextAlign.center, style: T.body(s: FS.xs, c: Colors.white70)),
    ]);
  }

  Widget _tabs(LGame g) {
    Widget t(int i, String label) {
      final on = _tab == i;
      return Expanded(child: GestureDetector(
        onTap: () { Sound.nav(); setState(() => _tab = i); },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200), height: 40, alignment: Alignment.center,
          decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(10)),
          child: Text(label, style: T.cairo(s: FS.md, w: FontWeight.w800, c: on ? Colors.black : Colors.white70)),
        ),
      ));
    }
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: const Color(0xFF141418), borderRadius: BorderRadius.circular(13), border: Border.all(color: const Color(0xFF222228))),
      child: Row(children: [t(0, 'الأحداث'), const SizedBox(width: 4), t(1, g.luH != null ? 'التشكيلة' : 'التشكيلة (قريباً)')]),
    );
  }

  Widget _timeline(LGame g) {
    if (g.events.isEmpty) {
      return Padding(padding: const EdgeInsets.all(30), child: Text(
          g.pre ? 'تبدأ المباراة ${g.dayLabel} الساعة ${g.timeLabel}\nالتشكيلة الرسمية تظهر قبل البداية بساعة تقريباً' : 'لا أحداث بعد',
          textAlign: TextAlign.center, style: T.body(s: FS.md)));
    }
    final list = g.events.reversed.toList();
    return Column(children: [
      for (final e in list)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(children: [
            Expanded(child: e.team == g.h.id ? _evRow(e, true) : const SizedBox()),
            Container(width: 46, alignment: Alignment.center, padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(color: const Color(0xFF141418), borderRadius: BorderRadius.circular(8)),
                child: Text(e.minute, textDirection: TextDirection.ltr, style: T.cairo(s: FS.sm, w: FontWeight.w800))),
            Expanded(child: e.team == g.a.id ? _evRow(e, false) : const SizedBox()),
          ]),
        ),
    ]);
  }

  Widget _evRow(LEvent e, bool home) {
    final icon = switch (e.type) {
      'red' => Container(width: 11, height: 15, decoration: BoxDecoration(color: const Color(0xFFE53935), borderRadius: BorderRadius.circular(2))),
      'yellow' => Container(width: 11, height: 15, decoration: BoxDecoration(color: const Color(0xFFFDD835), borderRadius: BorderRadius.circular(2))),
      _ => const Icon(Icons.sports_soccer_rounded, size: 18, color: Colors.white),
    };
    final txt = Flexible(child: Text(
        '${e.player}${e.type == 'pen' ? ' (ركلة جزاء)' : e.type == 'og' ? ' (بالخطأ)' : ''}',
        overflow: TextOverflow.ellipsis,
        style: T.cairo(s: FS.md, w: e.isGoal ? FontWeight.w800 : FontWeight.w600, c: e.isGoal ? Colors.white : Colors.white70)));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(mainAxisAlignment: home ? MainAxisAlignment.end : MainAxisAlignment.start,
          children: home ? [txt, const SizedBox(width: 6), icon] : [icon, const SizedBox(width: 6), txt]),
    );
  }

  Widget _lineups(LGame g) => Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ProLineup(game: g));

  Widget _subs(LTeam t, LSide s) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: const Color(0xFF121214), borderRadius: BorderRadius.circular(14)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('بدلاء ${t.label}', style: T.cairo(s: FS.sm, w: FontWeight.w800)),
      const SizedBox(height: 6),
      for (final p in s.subs)
        Padding(padding: const EdgeInsets.only(bottom: 4), child: Row(children: [
          SizedBox(width: 22, child: Text(p.no, style: T.body(s: FS.xs))),
          Expanded(child: Text(p.label, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: T.body(s: FS.sm, c: p.subIn ? Colors.white : Colors.white60))),
          if (p.subIn) const Icon(Icons.arrow_upward_rounded, size: 13, color: Color(0xFF43A047)),
        ])),
    ]),
  );
}

class _FollowBtn extends StatelessWidget {
  final String id;
  const _FollowBtn({required this.id});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: LiveScores.rev,
    builder: (_, __, ___) {
      final on = LiveScores.favs.contains(id);
      return GestureDetector(
        onTap: () { HapticFeedback.selectionClick(); LiveScores.setFav(id, !on); },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(color: on ? C.gold : Colors.transparent, borderRadius: BorderRadius.circular(20),
              border: Border.all(color: C.gold)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(on ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, size: 13, color: on ? Colors.black : C.gold),
            const SizedBox(width: 3),
            Text(on ? 'متابَع' : 'تابع', style: T.cairo(s: FS.xs, w: FontWeight.w800, c: on ? Colors.black : C.gold)),
          ]),
        ),
      );
    },
  );
}

// ════════════════════════════════════════════════════════════════════
//  ★ v3.9.5 التشكيلة الاحترافية: ملعب بمنظور واقعي، صور اللاعبين وأعلامهم،
//  أرقامهم وأحداثهم (هدف · بطاقة · تبديل)، ضغطة على اللاعب ⇐ بطاقته، والبدلاء بالصور.
// ════════════════════════════════════════════════════════════════════
class ProLineup extends StatefulWidget {
  final LGame game;
  const ProLineup({super.key, required this.game});
  @override State<ProLineup> createState() => _ProLineupState();
}

class _ProLineupState extends State<ProLineup> {
  bool _home = true;

  static Color _hex(String h, Color fb) {
    final v = int.tryParse(h.replaceAll('#', ''), radix: 16);
    if (v == null || h.length < 6) return fb;
    final c = Color(0xFF000000 | v);
    // لون فاتح جداً (أبيض) أو داكن جداً ⇐ ذهبي حتى تبقى الحلقة واضحة على الملعب
    final l = c.computeLuminance();
    return (l > .85 || l < .02) ? fb : c;
  }

  /// عمق المركز من اختصار ESPN (0 حارس ⇐ 6 رأس حربة) · null إن كان مجهولاً
  static double? _depth(String pos) {
    final p = pos.toUpperCase().replaceAll(' ', '');
    if (p.isEmpty) return null;
    if (p == 'G' || p == 'GK') return 0;
    if (p.contains('WB')) return 1.6;                                   // ظهير جناح
    if (p == 'SW') return .9;
    if (p.startsWith('CD') || p.startsWith('CB') || p == 'D' || p == 'LB' || p == 'RB' || p.endsWith('CB')) return 1;
    if (p.startsWith('DM') || p.startsWith('CDM')) return 2;
    if (p.startsWith('AM') || p.startsWith('CAM')) return 4;
    if (p == 'LM' || p == 'RM') return 3;
    if (p.startsWith('CM') || p == 'M' || p.endsWith('CM')) return 3;
    if (p == 'LW' || p == 'RW' || p.startsWith('LW') || p.startsWith('RW')) return 5;
    if (p == 'SS') return 5.5;
    if (p.startsWith('CF') || p == 'F' || p == 'ST' || p.startsWith('S')) return 6;
    if (p.contains('M')) return 3;
    return null;
  }

  /// الجهة: -1 يسار · 0 وسط · 1 يمين (من منظور الفريق المهاجم للأعلى)
  static double _side(String pos) {
    final p = pos.toUpperCase().replaceAll(' ', '');
    if (p.endsWith('-L') || p.endsWith('L)')) return -.5;
    if (p.endsWith('-R') || p.endsWith('R)')) return .5;
    if (p.startsWith('L')) return -1;
    if (p.startsWith('R')) return 1;
    return 0;
  }

  /// صفوف الملعب: [حارس]، ثم الخطوط من الدفاع للهجوم · كل صف مرتّب يسار ⇐ يمين.
  /// يعتمد على المركز الحقيقي (pos) لا على رقم formationPlace (ترقيم Opta غير مرتّب بالخطوط).
  static List<List<LPlayer>> rows(LSide s) {
    if (s.xi.isEmpty) return [];
    final xi = [...s.xi];
    int byPlace(LPlayer x, LPlayer y) => (x.place == 0 ? 99 : x.place).compareTo(y.place == 0 ? 99 : y.place);
    // الحارس: بالمركز أولاً، ثم formationPlace=1، ثم الأول
    var gkI = xi.indexWhere((p) => _depth(p.pos) == 0);
    if (gkI < 0) gkI = xi.indexWhere((p) => p.place == 1);
    if (gkI < 0) { xi.sort(byPlace); gkI = 0; }
    final gk = xi.removeAt(gkI);
    final known = xi.where((p) => _depth(p.pos) != null).length;
    final lines = s.formation.split('-').map((e) => int.tryParse(e.trim()) ?? 0).where((n) => n > 0).toList();
    final fits = lines.isNotEmpty && lines.fold<int>(0, (a, b) => a + b) == xi.length;
    void lateral(List<LPlayer> l) {
      final idx = {for (var i = 0; i < l.length; i++) l[i]: i};
      l.sort((x, y) { final c = _side(x.pos).compareTo(_side(y.pos)); return c != 0 ? c : idx[x]!.compareTo(idx[y]!); });
    }
    final out = <List<LPlayer>>[[gk]];
    if (known >= xi.length - 1) {
      // ترتيب بالعمق (والمجهول يأخذ عمق الوسط)
      xi.sort((x, y) {
        final c = (_depth(x.pos) ?? 3).compareTo(_depth(y.pos) ?? 3);
        return c != 0 ? c : byPlace(x, y);
      });
      if (fits) {
        var i = 0;
        for (final n in lines) { final l = xi.sublist(i, i + n); lateral(l); out.add(l); i += n; }
        return out;
      }
      // بلا خطة صالحة ⇐ تجميع بحسب الخط الحقيقي
      final g = <int, List<LPlayer>>{};
      for (final p in xi) {
        final d = _depth(p.pos) ?? 3;
        final k = d < 1.5 ? 1 : d < 2.5 ? 2 : d < 4.5 ? 3 : d < 5.75 ? 4 : 5;
        (g[k] ??= []).add(p);
      }
      for (final k in g.keys.toList()..sort()) { lateral(g[k]!); out.add(g[k]!); }
      return out;
    }
    // المراكز غير متوفرة ⇐ الترتيب القديم
    xi.sort(byPlace);
    var i = 0;
    for (final n in fits ? lines : const [4, 3, 3]) {
      if (i >= xi.length) break;
      out.add(xi.sublist(i, math.min(i + n, xi.length)));
      i += n;
    }
    if (i < xi.length) out.add(xi.sublist(i));
    return out;
  }

  List<LEvent> _evOf(LPlayer p) => widget.game.events.where((e) => e.player.isNotEmpty && (e.player == p.label || e.player == p.name)).toList();

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    if (g.luH == null || g.luA == null) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
        decoration: BoxDecoration(color: const Color(0xFF0C0C0E), borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0xFF1E1E22))),
        child: Column(children: [
          Container(width: 64, height: 64, decoration: BoxDecoration(shape: BoxShape.circle, color: C.gold.withOpacity(.1)),
              child: const Icon(Icons.groups_rounded, color: C.gold, size: 34)),
          const SizedBox(height: 12),
          Text('التشكيلة الرسمية تُعلن قبل المباراة بساعة تقريباً', textAlign: TextAlign.center, style: T.cairo(s: FS.md, w: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('تابع الفريق ليصلك إشعار لحظة إعلانها', textAlign: TextAlign.center, style: T.body(s: FS.sm)),
        ]),
      );
    }
    final t = _home ? g.h : g.a;
    final side = _home ? g.luH! : g.luA!;
    final col = _hex(LiveScores.club(t.id)?.color ?? '', _home ? C.gold : const Color(0xFF4A9EDA));
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF111114), Color(0xFF060607)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        borderRadius: BorderRadius.circular(26), border: Border.all(color: const Color(0xFF1E1E22)),
        boxShadow: [BoxShadow(color: col.withOpacity(.10), blurRadius: 40, spreadRadius: -10)],
      ),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: const Color(0xFF17171B), borderRadius: BorderRadius.circular(30)),
          child: Row(children: [_teamTab(g.h, true), _teamTab(g.a, false)]),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(color: col.withOpacity(.16), borderRadius: BorderRadius.circular(20), border: Border.all(color: col.withOpacity(.6))),
            child: Text(side.formation.isEmpty ? '—' : side.formation, textDirection: TextDirection.ltr,
                style: T.cairo(s: FS.md, w: FontWeight.w900, c: Colors.white)),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.verified_rounded, size: 16, color: Color(0xFF22C55E)),
          const SizedBox(width: 4),
          Text('التشكيلة الرسمية', style: T.cairo(s: FS.sm, w: FontWeight.w800, c: Colors.white70)),
          const Spacer(),
          Text('اضغط على اللاعب', style: T.body(s: FS.xs, c: Colors.white38)),
        ]),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .97, end: 1.0).animate(a), child: c)),
          child: KeyedSubtree(key: ValueKey(_home), child: _pitch(side, col)),
        ),
        if (side.subs.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(children: [
            Container(width: 3, height: 16, decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 8),
            Text('دكة البدلاء', style: T.cairo(s: FS.lg, w: FontWeight.w800)),
            const SizedBox(width: 6),
            Text('${side.subs.length}', style: T.body(s: FS.sm, c: Colors.white38)),
          ]),
          const SizedBox(height: 10),
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: side.subs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) => _bench(side.subs[i], col),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerLeft, child: Text('Photos: TheSportsDB · Wikipedia', textDirection: TextDirection.ltr, style: T.body(s: 9, c: Colors.white24))),
      ]),
    );
  }

  Widget _teamTab(LTeam t, bool home) {
    final on = _home == home;
    return Expanded(child: GestureDetector(
      onTap: () { if (!on) { HapticFeedback.selectionClick(); setState(() => _home = home); } },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220), height: 42,
        decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(26)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _ClubLogo(url: LiveScores.url(t.logo), size: 24),
          const SizedBox(width: 7),
          Flexible(child: Text(t.label, overflow: TextOverflow.ellipsis,
              style: T.cairo(s: FS.md, w: FontWeight.w800, c: on ? Colors.black : Colors.white70))),
        ]),
      ),
    ));
  }

  /// الملعب بمنظور: الحارس في الأسفل (قريب) والمهاجمون في الأعلى (أبعد وأصغر قليلاً)
  Widget _pitch(LSide side, Color col) => AspectRatio(
    aspectRatio: .70,
    child: LayoutBuilder(builder: (_, c) {
      final w = c.maxWidth, h = c.maxHeight;
      final r = rows(side);
      final kids = <Widget>[Positioned.fill(child: CustomPaint(painter: _ProPitchPainter(col)))];
      for (var li = 0; li < r.length; li++) {
        final line = r[li];
        // من الأسفل للأعلى
        final f = r.length == 1 ? 0.0 : li / (r.length - 1);
        final y = h * (.88 - f * .76);
        final narrow = 1 - .16 * (1 - y / h);              // يضيق الملعب في الأعلى
        final scale = .86 + .14 * (y / h);
        for (var pi = 0; pi < line.length; pi++) {
          final p = line[pi];                               // يسار ⇐ يمين
          final fx = line.length == 1 ? .5 : (pi + .5) / line.length;
          final x = w / 2 + (fx - .5) * w * .92 * narrow;
          const bw = 84.0;
          kids.add(Positioned(left: x - bw / 2, top: y - 40 * scale, width: bw,
              child: Transform.scale(scale: scale, child: _player(p, col))));
        }
      }
      return ClipRRect(borderRadius: BorderRadius.circular(20), child: Stack(clipBehavior: Clip.none, children: kids));
    }),
  );

  Widget _avatar(LPlayer p, Color col, double size, {bool gk = false}) {
    final url = p.photo.isNotEmpty ? LiveScores.url(p.photo) : '';
    Widget fallback() => p.jersey.isNotEmpty
        ? CachedNetworkImage(imageUrl: p.jersey, fit: BoxFit.contain, errorWidget: (_, __, ___) => _num(p, gk))
        : _num(p, gk);
    return Container(
      width: size, height: size,
      padding: const EdgeInsets.all(2.2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: gk ? const [Color(0xFFFFD27A), Color(0xFFE08A00)] : [col, Color.lerp(col, Colors.black, .45)!],
            begin: Alignment.topLeft, end: Alignment.bottomRight),
        boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 10, offset: Offset(0, 4))],
      ),
      child: ClipOval(child: Container(
        color: const Color(0xFF1B1B20),
        child: url.isEmpty ? fallback() : CachedNetworkImage(
          imageUrl: url, fit: BoxFit.cover, alignment: Alignment.topCenter,
          memCacheWidth: (size * 3).round(), fadeInDuration: const Duration(milliseconds: 180),
          errorWidget: (_, __, ___) => fallback()),
      )),
    );
  }

  Widget _num(LPlayer p, bool gk) => Container(
    alignment: Alignment.center,
    decoration: BoxDecoration(gradient: LinearGradient(colors: gk ? const [Color(0xFF3A2A08), Color(0xFF1A1205)] : const [Color(0xFF26262C), Color(0xFF0E0E10)],
        begin: Alignment.topCenter, end: Alignment.bottomCenter)),
    child: Text(p.no.isEmpty ? '•' : p.no, style: T.cairo(s: 17, w: FontWeight.w900, c: gk ? const Color(0xFFFFD27A) : Colors.white)),
  );

  Widget _player(LPlayer p, Color col) {
    final ev = _evOf(p);
    final goals = ev.where((e) => e.isGoal && e.type != 'og').length;
    final yellow = ev.any((e) => e.type == 'yellow'), red = ev.any((e) => e.type == 'red');
    final gk = p.posAr == 'حارس مرمى';
    return GestureDetector(
      onTap: () => _sheet(p, col),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Stack(clipBehavior: Clip.none, children: [
          _avatar(p, col, 54, gk: gk),
          // الرقم
          Positioned(bottom: -3, left: -4, child: Container(
            constraints: const BoxConstraints(minWidth: 20), height: 20, padding: const EdgeInsets.symmetric(horizontal: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(10), border: Border.all(color: col, width: 1.2)),
            child: Text(p.no, style: T.cairo(s: 10.5, w: FontWeight.w900, c: Colors.white)))),
          // العلم
          if (p.flag.isNotEmpty) Positioned(top: -4, left: -4, child: Text(p.flag, style: const TextStyle(fontSize: 15))),
          // الأهداف
          if (goals > 0) Positioned(top: -5, right: -6, child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.black)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.sports_soccer_rounded, size: 11, color: Colors.black),
              if (goals > 1) Text('$goals', style: T.cairo(s: 9, w: FontWeight.w900, c: Colors.black)),
            ]))),
          if (red || yellow) Positioned(top: goals > 0 ? 14 : -3, right: -3, child: Container(width: 9, height: 13,
              decoration: BoxDecoration(color: red ? const Color(0xFFE53935) : const Color(0xFFFDD835), borderRadius: BorderRadius.circular(2),
                  border: Border.all(color: Colors.black, width: 1)))),
          if (p.subOut) Positioned(bottom: -3, right: -5, child: Container(
            width: 18, height: 18, decoration: const BoxDecoration(color: Color(0xFFE53935), shape: BoxShape.circle),
            child: const Icon(Icons.south_rounded, size: 12, color: Colors.white))),
        ]),
        const SizedBox(height: 5),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(color: Colors.black.withOpacity(.62), borderRadius: BorderRadius.circular(8)),
          child: Text(p.short, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
              style: T.cairo(s: 10.5, w: FontWeight.w800, c: Colors.white)),
        ),
      ]),
    );
  }

  Widget _bench(LPlayer p, Color col) {
    final goals = _evOf(p).where((e) => e.isGoal).length;
    return GestureDetector(
      onTap: () => _sheet(p, col),
      child: Container(
        width: 86, padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
        decoration: BoxDecoration(color: p.subIn ? const Color(0xFF0F2418) : const Color(0xFF141417), borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.subIn ? const Color(0xFF22C55E).withOpacity(.6) : const Color(0xFF222226))),
        child: Column(children: [
          Stack(clipBehavior: Clip.none, children: [
            _avatar(p, col, 46),
            if (p.subIn) Positioned(bottom: -3, right: -5, child: Container(width: 18, height: 18,
                decoration: const BoxDecoration(color: Color(0xFF22C55E), shape: BoxShape.circle),
                child: const Icon(Icons.north_rounded, size: 12, color: Colors.white))),
            if (goals > 0) const Positioned(top: -4, right: -4, child: Icon(Icons.sports_soccer_rounded, size: 15, color: Colors.white)),
            if (p.flag.isNotEmpty) Positioned(top: -4, left: -4, child: Text(p.flag, style: const TextStyle(fontSize: 13))),
          ]),
          const SizedBox(height: 6),
          Text(p.short, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.cairo(s: 11, w: FontWeight.w800)),
          Text(p.no, style: T.body(s: 10, c: Colors.white38)),
        ]),
      ),
    );
  }

  /// بطاقة اللاعب
  void _sheet(LPlayer p, Color col) {
    HapticFeedback.selectionClick();
    final ev = _evOf(p);
    showModalBottomSheet(context: context, backgroundColor: Colors.transparent, builder: (_) => Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        margin: const EdgeInsets.all(10),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [Color.lerp(col, Colors.black, .72)!, const Color(0xFF0A0A0C)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          borderRadius: BorderRadius.circular(28), border: Border.all(color: col.withOpacity(.4)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 16),
          Row(children: [
            _avatar(p, col, 96, gk: p.posAr == 'حارس مرمى'),
            const SizedBox(width: 16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.label, style: T.cairo(s: 22, w: FontWeight.w900)),
              if (p.ar.isNotEmpty) Text(p.name, textDirection: TextDirection.ltr, style: T.body(s: FS.sm, c: Colors.white54)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                if (p.no.isNotEmpty) _chip('#${p.no}', col),
                if (p.posAr.isNotEmpty) _chip(p.posAr, col),
                if (p.flag.isNotEmpty) _chip(p.flag, col),
                if (p.subIn) _chip('دخل بديلاً', const Color(0xFF22C55E)),
                if (p.subOut) _chip('خرج', const Color(0xFFE53935)),
              ]),
            ])),
          ]),
          if (ev.isNotEmpty) ...[
            const SizedBox(height: 16),
            for (final e in ev)
              Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [
                e.isGoal ? const Icon(Icons.sports_soccer_rounded, size: 18, color: Colors.white)
                    : Container(width: 11, height: 15, decoration: BoxDecoration(color: e.type == 'red' ? const Color(0xFFE53935) : const Color(0xFFFDD835), borderRadius: BorderRadius.circular(2))),
                const SizedBox(width: 10),
                Text(e.type == 'pen' ? 'هدف من ركلة جزاء' : e.type == 'og' ? 'هدف عكسي' : e.isGoal ? 'هدف' : e.type == 'red' ? 'بطاقة حمراء' : 'بطاقة صفراء',
                    style: T.cairo(s: FS.md, w: FontWeight.w700)),
                const Spacer(),
                Text(e.minute, textDirection: TextDirection.ltr, style: T.cairo(s: FS.md, w: FontWeight.w800, c: C.gold)),
              ])),
          ],
        ]),
      ),
    ));
  }

  Widget _chip(String t, Color c) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: c.withOpacity(.16), borderRadius: BorderRadius.circular(14), border: Border.all(color: c.withOpacity(.5))),
    child: Text(t, style: T.cairo(s: FS.sm, w: FontWeight.w800)),
  );
}

/// ملعب ليلي واقعي: عشب بخطوط قصّ، منظور يضيق للأعلى، إضاءة كشافات وظل على الأطراف
class _ProPitchPainter extends CustomPainter {
  final Color team;
  _ProPitchPainter(this.team);
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    // شكل الملعب (شبه منحرف)
    const inset = .08;
    Offset pt(double fx, double fy) {
      final narrow = 1 - .16 * (1 - fy);
      return Offset(w / 2 + (fx - .5) * w * (1 - inset * 2) * narrow, h * (.04 + fy * .93));
    }
    // خلفية داكنة
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF07140C));
    // خطوط القص
    const n = 12;
    for (var i = 0; i < n; i++) {
      final y0 = i / n, y1 = (i + 1) / n;
      final path = Path()..moveTo(pt(-.06, y0).dx, pt(0, y0).dy)..lineTo(pt(1.06, y0).dx, pt(1, y0).dy)
        ..lineTo(pt(1.06, y1).dx, pt(1, y1).dy)..lineTo(pt(-.06, y1).dx, pt(0, y1).dy)..close();
      c.drawPath(path, Paint()..color = i.isEven ? const Color(0xFF14502F) : const Color(0xFF0F4227));
    }
    // إضاءة كشافات من الأعلى + ظل الأطراف
    c.drawRect(Offset.zero & s, Paint()..shader = RadialGradient(center: const Alignment(0, -1.1), radius: 1.3,
        colors: [Colors.white.withOpacity(.10), Colors.transparent]).createShader(Offset.zero & s));
    c.drawRect(Offset.zero & s, Paint()..shader = RadialGradient(radius: .95, colors: [Colors.transparent, Colors.black.withOpacity(.55)]).createShader(Offset.zero & s));
    c.drawRect(Offset.zero & s, Paint()..shader = LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter,
        colors: [team.withOpacity(.10), Colors.transparent]).createShader(Offset.zero & s));
    final p = Paint()..color = Colors.white.withOpacity(.28)..style = PaintingStyle.stroke..strokeWidth = 1.6;
    Path poly(List<Offset> o, {bool close = true}) { final pa = Path()..moveTo(o.first.dx, o.first.dy); for (final x in o.skip(1)) { pa.lineTo(x.dx, x.dy); } if (close) pa.close(); return pa; }
    // حدود الملعب وخط المنتصف (في الأعلى)
    c.drawPath(poly([pt(0, 0), pt(1, 0), pt(1, 1), pt(0, 1)]), p);
    // نصف دائرة المنتصف عند الحد العلوي
    final ctr = pt(.5, 0);
    c.drawArc(Rect.fromCenter(center: ctr, width: w * .30, height: h * .14), 0, math.pi, false, p);
    c.drawCircle(ctr, 2.5, Paint()..color = Colors.white.withOpacity(.4));
    // منطقة الجزاء ومنطقة المرمى والمرمى (في الأسفل)
    c.drawPath(poly([pt(.2, 1), pt(.2, .80), pt(.8, .80), pt(.8, 1)], close: false), p);
    c.drawPath(poly([pt(.36, 1), pt(.36, .93), pt(.64, .93), pt(.64, 1)], close: false), p);
    final pen = pt(.5, .86);
    c.drawCircle(pen, 2.5, Paint()..color = Colors.white.withOpacity(.4));
    c.drawArc(Rect.fromCenter(center: pt(.5, .80), width: w * .26, height: h * .07), math.pi, math.pi, false, p);
    // المرمى
    final g0 = pt(.43, 1), g1 = pt(.57, 1);
    c.drawRect(Rect.fromLTRB(g0.dx, g0.dy, g1.dx, g0.dy + h * .02), Paint()..color = Colors.white.withOpacity(.35)..style = PaintingStyle.stroke..strokeWidth = 1.6);
    // أقواس الزوايا
    for (final o in [pt(0, 1), pt(1, 1)]) { c.drawCircle(o, 8, p); }
  }
  @override
  bool shouldRepaint(covariant _ProPitchPainter old) => old.team != team;
}

// ════════════════════════════════════════════════════════════════════
//  داخل بطاقة المباراة نفسها (MatchPage): النتيجة المباشرة · الأحداث · التشكيلة
//  — لا صفحة ثانية للمباراة
// ════════════════════════════════════════════════════════════════════
class MatchLivePanel extends StatefulWidget {
  final FxMatch match;
  const MatchLivePanel({super.key, required this.match});
  @override State<MatchLivePanel> createState() => _MatchLivePanelState();
}

class _MatchLivePanelState extends State<MatchLivePanel> {
  @override
  void initState() { super.initState(); LiveScores.rev.addListener(_r); LiveScores.watch(); LiveScores.load(); }
  @override
  void dispose() { LiveScores.rev.removeListener(_r); LiveScores.unwatch(); super.dispose(); }
  void _r() { if (mounted) setState(() {}); }

  @override
  Widget build(BuildContext context) {
    final g = LiveScores.forFx(widget.match);
    if (g == null) return const SizedBox.shrink();
    final goals = g.events.where((e) => e.isGoal || e.type == 'red').toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (goals.isNotEmpty) ...[
          Row(children: [
            Container(width: 3, height: 18, decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 8),
            Text('أحداث المباراة', style: T.cairo(s: FS.xl, w: FontWeight.w800)),
          ]),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
            decoration: BoxDecoration(color: const Color(0xFF0E0E10), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFF1E1E22))),
            child: Column(children: [
              for (final e in goals.reversed)
                Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [
                  Expanded(child: e.team == g.h.id ? Text(e.player, textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: T.cairo(s: FS.md, w: FontWeight.w700)) : const SizedBox()),
                  const SizedBox(width: 8),
                  Container(width: 54, padding: const EdgeInsets.symmetric(vertical: 4), alignment: Alignment.center,
                      decoration: BoxDecoration(color: const Color(0xFF17171B), borderRadius: BorderRadius.circular(8)),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        e.type == 'red'
                            ? Container(width: 8, height: 12, decoration: BoxDecoration(color: const Color(0xFFE53935), borderRadius: BorderRadius.circular(2)))
                            : const Icon(Icons.sports_soccer_rounded, size: 13, color: Colors.white),
                        const SizedBox(width: 4),
                        Text(e.minute, textDirection: TextDirection.ltr, style: T.cairo(s: 11, w: FontWeight.w800, c: Colors.white70)),
                      ])),
                  const SizedBox(width: 8),
                  Expanded(child: e.team == g.a.id ? Text(e.player, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: T.cairo(s: FS.md, w: FontWeight.w700)) : const SizedBox()),
                ])),
            ]),
          ),
          const SizedBox(height: 16),
        ],
        Row(children: [
          Container(width: 3, height: 18, decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          Text('التشكيلة', style: T.cairo(s: FS.xl, w: FontWeight.w800)),
        ]),
        const SizedBox(height: 10),
        ProLineup(game: g),
      ]),
    );
  }
}


// ════════════════════════════════════════════════════════════════════
//  ★ v3.9.4: «تابع فرقك» عند فتح التطبيق — قبل الرئيسية، لمن لا يتابع أي فريق
// ════════════════════════════════════════════════════════════════════
class FavGate extends StatefulWidget {
  final Widget next;
  const FavGate({super.key, required this.next});
  @override State<FavGate> createState() => _FavGateState();
}

class _FavGateState extends State<FavGate> {
  bool _ready = false, _show = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    // ★ v3.9.9: من اختار أنديته سابقاً يدخل فوراً (كان ينتظر الشبكة حتى 4 ث في كل فتح)
    try {
      final saved = (await SPref.i).getStringList(LiveScores._kFav) ?? const [];
      if (saved.isNotEmpty) {
        LiveScores.favs = saved.toSet();
        if (mounted) setState(() { _show = false; _ready = true; });
        unawaited(LiveScores.init());
        return;
      }
    } catch (_) {}
    try {
      await LiveScores.init().timeout(const Duration(seconds: 3));
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _show = LiveScores.favs.isEmpty && LiveScores.clubs.isNotEmpty;
      _ready = true;
    });
    if (_show) _MyClubsStripState._shown = true;
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const ColoredBox(color: Colors.black, child: Center(child: CircularProgressIndicator(color: C.gold, strokeWidth: 2)));
    if (!_show) return widget.next;
    return TeamsOnboarding(onDone: () { if (mounted) setState(() => _show = false); });
  }
}

class TeamsOnboarding extends StatefulWidget {
  final VoidCallback onDone;
  const TeamsOnboarding({super.key, required this.onDone});
  @override State<TeamsOnboarding> createState() => _TeamsOnboardingState();
}

class _TeamsOnboardingState extends State<TeamsOnboarding> {
  String _q = '';
  static const _green = Color(0xFF22C55E);

  @override
  void initState() { super.initState(); LiveScores.rev.addListener(_r); }
  @override
  void dispose() { LiveScores.rev.removeListener(_r); super.dispose(); }
  void _r() { if (mounted) setState(() {}); }

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final list = LiveScores.clubs.where((c) => q.isEmpty || c.label.toLowerCase().contains(q) || c.name.toLowerCase().contains(q)).toList();
    final n = LiveScores.favs.length;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          bottom: false,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 0),
              child: Row(children: [
                Expanded(child: Text('تابع فرقك', style: T.cairo(s: 30, w: FontWeight.w900))),
                TextButton(onPressed: () { LiveScores.markAsked(); widget.onDone(); },
                    child: Text('تخطي', style: T.cairo(s: FS.md, w: FontWeight.w700, c: Colors.white54))),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
              child: Align(alignment: Alignment.centerRight, child: Text(
                  'اختر فرقك ومنتخباتك — تصلك التشكيلة الرسمية وكل هدف والنتيجة لحظة بلحظة',
                  style: T.body(s: FS.md, c: Colors.white60))),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                height: 50,
                decoration: BoxDecoration(color: const Color(0xFF141417), borderRadius: BorderRadius.circular(25), border: Border.all(color: const Color(0xFF232326))),
                child: TextField(
                  onChanged: (v) => setState(() => _q = v),
                  style: T.cairo(s: FS.lg, w: FontWeight.w600),
                  cursorColor: C.gold,
                  decoration: InputDecoration(border: InputBorder.none, hintText: 'ابحث عن الفرق',
                      hintStyle: T.cairo(s: FS.md, w: FontWeight.w500, c: Colors.white38),
                      prefixIcon: const Icon(Icons.search_rounded, color: Colors.white54), contentPadding: const EdgeInsets.symmetric(vertical: 14)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 130),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: .98),
              itemCount: list.length,
              itemBuilder: (_, i) => _card(list[i]),
            )),
          ]),
        ),
        bottomSheet: Container(
          color: Colors.black,
          padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(context).padding.bottom + 14),
          child: Row(children: [
            Expanded(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(n == 0 ? 'اختر فريقاً واحداً على الأقل' : 'تتابع $n ${n == 1 ? 'فريقاً' : n <= 10 ? 'فرق' : 'فريقاً'}',
                  style: T.cairo(s: FS.sm, w: FontWeight.w700, c: n == 0 ? Colors.white54 : _green)),
              const SizedBox(height: 6),
              ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(
                value: (n / 3).clamp(0, 1).toDouble(), minHeight: 6,
                backgroundColor: const Color(0xFF232326), valueColor: const AlwaysStoppedAnimation(_green))),
            ])),
            const SizedBox(width: 16),
            SizedBox(height: 50, width: 130, child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: n == 0 ? const Color(0xFF232326) : _green, foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25))),
              onPressed: n == 0 ? null : () { LiveScores.markAsked(); HapticFeedback.mediumImpact(); widget.onDone(); },
              child: Text('التالي', style: T.cairo(s: FS.lg, w: FontWeight.w900, c: Colors.white)),
            )),
          ]),
        ),
      ),
    );
  }

  Widget _card(LClub c) {
    final on = LiveScores.favs.contains(c.id);
    return GestureDetector(
      onTap: () { HapticFeedback.selectionClick(); LiveScores.setFav(c.id, !on); },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: on ? const Color(0xFF0F2418) : const Color(0xFF111113),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: on ? _green : const Color(0xFF1F1F23), width: on ? 2 : 1),
        ),
        child: Stack(children: [
          Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 58, height: 58, padding: EdgeInsets.all(c.nat ? 0 : 6),
              decoration: BoxDecoration(shape: BoxShape.circle, color: c.nat ? Colors.transparent : const Color(0xFF1A1A1D)),
              child: ClipOval(child: _ClubLogo(url: LiveScores.url(c.logo), size: 58)),
            ),
            const SizedBox(height: 8),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text(c.label, maxLines: 1, overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center, style: T.cairo(s: FS.md, w: FontWeight.w800, c: on ? Colors.white : Colors.white70))),
          ])),
          if (on) Positioned(top: 8, right: 8, child: Container(
            width: 22, height: 22, decoration: const BoxDecoration(color: _green, shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 16))),
        ]),
      ),
    );
  }
}


/// ★ رأس بطاقة المباراة: الفريقان + متابعة كل فريق + النتيجة المباشرة أو الموعد في الوسط
class MatchHeaderLive extends StatefulWidget {
  final FxMatch match;
  const MatchHeaderLive({super.key, required this.match});
  @override State<MatchHeaderLive> createState() => _MatchHeaderLiveState();
}

class _MatchHeaderLiveState extends State<MatchHeaderLive> {
  @override
  void initState() { super.initState(); LiveScores.rev.addListener(_r); LiveScores.load(); }
  @override
  void dispose() { LiveScores.rev.removeListener(_r); super.dispose(); }
  void _r() { if (mounted) setState(() {}); }

  @override
  Widget build(BuildContext context) {
    final m = widget.match;
    final g = LiveScores.forFx(m);
    const red = Color(0xFFFF5252);
    final live = g?.live ?? m.isLive, done = g?.done ?? false;
    Widget side(FxTeam t, String? espnId) => Expanded(child: Column(children: [
      Container(
        width: 78, height: 78, padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF121215), border: Border.all(color: const Color(0xFF222226))),
        child: _ClubLogo(url: SportsFeed.url(t.logo), size: 60),
      ),
      const SizedBox(height: 8),
      Text(t.label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.cairo(s: 16, w: FontWeight.w900, h: 1.3)),
      if (espnId != null && LiveScores.club(espnId) != null) Padding(padding: const EdgeInsets.only(top: 6), child: _FollowBtn(id: espnId)),
    ]));
    String? idOf(FxTeam t, bool home) {
      final e = LiveScores.espnTeam(t);
      if (e.isNotEmpty) return e;
      return g == null ? null : (home ? g.h.id : g.a.id);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        side(m.h, idOf(m.h, true)),
        SizedBox(width: 112, child: Column(children: [
          const SizedBox(height: 18),
          if (g != null && !g.pre) ...[
            Text('${g.a.score} - ${g.h.score}', textDirection: TextDirection.ltr,
                style: T.cairo(s: 38, w: FontWeight.w900, c: live ? red : Colors.white)),
            if (g.h.pk != null && g.a.pk != null) Text('ترجيح \u2066${g.a.pk}-${g.h.pk}\u2069', style: T.body(s: FS.xs)),
            const SizedBox(height: 2),
            if (live) Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const _ScoreLiveDot(), const SizedBox(width: 6),
              Text(g.halftime ? 'استراحة' : g.clock, style: T.cairo(s: FS.sm, w: FontWeight.w800, c: red)),
            ]) else Text(done ? 'انتهت' : '', style: T.cairo(s: FS.sm, w: FontWeight.w800, c: Colors.white54)),
          ] else ...[
            Text(m.time, textDirection: TextDirection.ltr, style: T.cairo(s: 30, w: FontWeight.w900)),
            Text(live ? 'مباشر الآن' : m.dateLabel, style: T.cairo(s: FS.sm, w: FontWeight.w700, c: live ? red : Colors.white54)),
          ],
        ])),
        side(m.a, idOf(m.a, false)),
      ]),
    );
  }
}
