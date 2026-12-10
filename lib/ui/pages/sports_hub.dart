part of '../../main.dart';

// ════════════════════════════════════════════════════════════════════
//  SPORTS HUB — صفحة «رياضة» (v4 — بطاقات بأسلوب TOD)
//  • إعلانات المباريات (صور يومية يرفعها المشرف) مع عدّاد تنازلي
//  • مباريات الأسبوع: تُلعب الآن · اليوم · غداً · بقية الأيام
//  • بطاقة المباراة: شريط البطولة (وقت + تاريخ + شعار) ثم شريط لكل
//    نادٍ بلون شعاره — بلا نتائج (انطلاق المباراة فقط)
//  • «شاهد» يفتح القناة الناقلة، أو القنوات المحتملة، أو «القنوات المباشرة»
// ════════════════════════════════════════════════════════════════════

// ── أدوات مشتركة ────────────────────────────────────────────────────
Color _tone(Color? c, {double lo = 0.20, double hi = 0.34, Color fallback = const Color(0xFF24242C)}) {
  if (c == null) return fallback;
  final h = HSLColor.fromColor(c);
  if (h.saturation < 0.18) {
    // أبيض/أسود/رمادي (ريال مدريد، يوفنتوس…) ⇐ فحمي أنيق بدل الرمادي الباهت
    return HSLColor.fromAHSL(1, h.hue, 0.10, (lo + hi) / 2 - 0.06).toColor();
  }
  return h
      .withSaturation(math.min(h.saturation, 0.82))
      .withLightness(h.lightness.clamp(lo, hi))
      .toColor();
}

Color _deeper(Color c, [double by = 0.07]) {
  final h = HSLColor.fromColor(c);
  return h.withLightness((h.lightness - by).clamp(0.04, 1.0)).toColor();
}

String _countdownText(Duration d) {
  if (d.isNegative) return '00:00:00';
  final days = d.inDays;
  final hh = (d.inHours % 24).toString().padLeft(2, '0');
  final mm = (d.inMinutes % 60).toString().padLeft(2, '0');
  final ss = (d.inSeconds % 60).toString().padLeft(2, '0');
  return days > 0 ? '$days يوم  \u2066$hh:$mm:$ss\u2069' : '$hh:$mm:$ss';
}

/// عدّاد تنازلي محلي — يعتمد على ساعة الجهاز ووقت الانطلاق فقط
class MatchCountdown extends StatefulWidget {
  final DateTime target;
  final TextStyle style;
  final String startedLabel;
  const MatchCountdown({super.key, required this.target, required this.style,
      this.startedLabel = 'انطلقت المباراة'});
  @override State<MatchCountdown> createState() => _MatchCountdownState();
}

class _MatchCountdownState extends State<MatchCountdown> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) { if (mounted) setState(() {}); });
  }
  @override void dispose() { _t?.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final d = widget.target.difference(DateTime.now());
    return Text(d.isNegative ? widget.startedLabel : _countdownText(d),
        textDirection: (d.isNegative || d.inDays > 0) ? TextDirection.rtl : TextDirection.ltr,
        style: widget.style);
  }
}

// ── الإجراءات: المشاهدة وفتح الإعلان ───────────────────────────────
class SportsActions {
  /// ★ v3.4: بطاقات المباريات لا تفتح بثاً مباشرة — تنقل المستخدم إلى قسم القنوات
  ///   مع إظهار القنوات الناقلة من سيرفر اشتراكه هو (لا من قناة التطبيق).
  static Future<void> watch(BuildContext context, FxMatch m) async {
    if (!m.watchable) {
      final d = m.kick.difference(DateTime.now());
      _toast(context, m.isOff
          ? 'المباراة ${m.offLabel}'
          : 'تبدأ المباراة بعد ${_countdownText(d)} — يُفتح البث قبل الانطلاق بـ 30 دقيقة');
      return;
    }
    if (!_canPlay(context)) return;
    Sound.hapticM();
    // ★ v3.5: سيرفرات المباراة (حتى 3 جودات) من اشتراك المستخدم ⇐ تشغيل مباشر
    if (MatchOverrides.serverCount(m.id) > 0) {
      var srcs = MatchOverrides.sources(m.id);
      if (srcs.isEmpty && Sub.isActive) {
        // أسماء القنوات تحتاج قائمة قنوات المشترك — نحدّثها مرة (بحد أقصى 8 ثوانٍ)
        _toast(context, 'جاري تجهيز سيرفرات المباراة…');
        // الأخف أولاً: فئة القناة فقط من سيرفر المشترك · وإلا قائمة القنوات كاملة
        final light = await MatchOverrides.prepareLight(m.id).timeout(const Duration(seconds: 6), onTimeout: () => false);
        if (!light) {
          await SportsFeed.refreshLiveIfStale(minutes: 30).timeout(const Duration(seconds: 8), onTimeout: () {});
        }
        if (!context.mounted) return;
        srcs = MatchOverrides.sources(m.id);
      }
      if (srcs.isNotEmpty) {
        await MatchNet.load();
        if (!context.mounted) return;
        ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
        final start = MatchNet.startIndex(srcs.length);
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlayerPage(
          urls: srcs[start].urls,
          title: '${m.h.label} × ${m.a.label}',
          isLive: true,
          item: srcs[start].ch,
          matchSources: srcs,
          matchSourceIndex: start,
          channels: [for (final s in srcs) s.ch],
        )));
        return;
      }
    }
    SportsFeed.focusMatch.value = m;
    // إن كنا داخل صفحة مباراة أو أي صفحة فوق الغلاف ⇐ نعود للغلاف أولاً
    Navigator.of(context).popUntil((r) => r.isFirst);
    ShellNav.go(3);
    SportsFeed.openChannels.value++;
    SportsFeed.refreshLiveIfStale(minutes: 8);
  }

  static void openPromo(BuildContext context, MatchPromo p) {
    if (p.ad) {
      // إعلان عام: غير المشترك ⇐ الاشتراك · المشترك ⇐ المباريات
      if (!SubCompat.isPremium) { PayPlansSheet.show(context); return; }
      Sound.nav();
      ShellNav.go(3);
      return;
    }
    final m = p.match;
    if (m != null) { MatchPage.open(context, m); return; }
    Sound.nav();
    ShellNav.go(3);
  }

  static void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF1C1C21),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 90),
        content: Text(msg, textDirection: TextDirection.rtl,
            style: T.cairo(s: FS.sm, c: Colors.white, w: FontWeight.w600)),
      ));
  }
}

// ════════════════════════════════════════════════════════════════════
//  بطاقة المباراة بأسلوب TOD
// ════════════════════════════════════════════════════════════════════
class TodMatchCard extends StatelessWidget {
  final FxMatch match;
  final double width;
  const TodMatchCard({super.key, required this.match, this.width = 340});

  static const double height = 236;

  // ★ v4.5: بطاقة «لوحة نتيجة» داكنة أنيقة — الفريقان متقابلان، النتيجة/الوقت في الوسط، التفاصيل في الأسفل
  @override
  Widget build(BuildContext context) {
    final m  = match;
    final lg = SportsFeed.leagues[m.lg];
    final lgC = _tone(lg?.color, lo: 0.30, hi: 0.55, fallback: const Color(0xFF3A3A48));
    final today = DateUtils.isSameDay(m.kick, DateTime.now());
    final paid = SubCompat.isPremium;
    final nSrv = MatchOverrides.serverCount(m.id);
    final qs = MatchOverrides.qualities(m.id);
    final predOpen = Predictions.isOpen(m) && !m.isOff;
    final scored = m.isLive || m.isDone;

    Widget team(FxTeam t) => Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 64, height: 64, padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withOpacity(0.06),
            border: Border.all(color: Colors.white.withOpacity(0.08))),
        child: _NetLogo(url: SportsFeed.url(t.logo), size: 46, fallback: t.label)),
      const SizedBox(height: 8),
      Text(t.label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
          style: T.cairo(s: 15, w: FontWeight.w800, c: Colors.white)),
    ]);

    final center = scored
        ? Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: [
              _LiveScore(m, home: true, big: true),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text('-', style: TextStyle(color: Colors.white.withOpacity(.5), fontSize: 26, fontWeight: FontWeight.w800))),
              _LiveScore(m, home: false, big: true),
            ]),
            const SizedBox(height: 4),
            if (m.isLive) Row(mainAxisSize: MainAxisSize.min, children: [_LivePill(), _LiveScore(m, clock: true)])
            else Text('انتهت', style: T.cairo(s: 12, w: FontWeight.w700, c: Colors.white54)),
          ])
        : Column(mainAxisSize: MainAxisSize.min, children: [
            Text(m.time, textDirection: TextDirection.ltr,
                style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, height: 1.05,
                    fontFeatures: [FontFeature.tabularFigures()])),
            const SizedBox(height: 4),
            if (today && m.upcoming)
              MatchCountdown(target: m.kick, style: TextStyle(color: C.gold, fontSize: 12.5, fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()]))
            else
              Text(m.isOff ? m.offLabel : (today ? 'اليوم' : m.dateLabel),
                  style: T.cairo(s: 12, w: FontWeight.w700, c: Colors.white60)),
          ]);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SizedBox(
        width: width, height: height,
        child: Material(
          color: const Color(0xFF131318),
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => MatchPage.open(context, m),
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: m.isLive ? const Color(0xFFE50914).withOpacity(.55) : Colors.white.withOpacity(0.07)),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, .55],
                    colors: [lgC.withOpacity(.42), const Color(0xFF131318)]),
              ),
              child: Column(children: [
                // ── البطولة ──
                Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Row(children: [
                  _NetLogo(url: SportsFeed.url(lg?.logo ?? ''), size: 22, round: false, tint: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(child: Text(lg?.ar ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: T.cairo(s: 13, w: FontWeight.w700, c: Colors.white.withOpacity(.85)))),
                  if (m.rd.isNotEmpty) Text(m.rd, maxLines: 1, style: T.cairo(s: 11.5, w: FontWeight.w600, c: Colors.white38)),
                ])),
                // ── الفريقان + النتيجة/الوقت ──
                Expanded(child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    Expanded(child: team(m.h)),
                    SizedBox(width: 104, child: Center(child: center)),
                    Expanded(child: team(m.a)),
                  ]),
                )),
                // ── التفاصيل ──
                Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: Colors.black.withOpacity(.25),
                      border: Border(top: BorderSide(color: Colors.white.withOpacity(.06)))),
                  child: Row(children: [
                    if (nSrv > 0) ...[
                      for (final q in (qs.isEmpty ? ['$nSrv سيرفر'] : qs.take(3))) Padding(
                        padding: const EdgeInsetsDirectional.only(end: 4), child: _qChip(q)),
                    ],
                    if (predOpen) GestureDetector(
                      onTap: () => MatchPage.open(context, m),
                      child: _chip(Icons.sports_score_rounded, 'توقّع واربح')),
                    const Spacer(),
                    if (m.watchable) paid
                        ? Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(12)),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.play_arrow_rounded, size: 18, color: Colors.black),
                              const SizedBox(width: 2),
                              Text('شاهد', style: T.cairo(s: 13, w: FontWeight.w900, c: Colors.black)),
                            ]))
                        : _chip(Icons.lock_rounded, 'اشترك وشاهد', gold: true)
                    else Icon(Icons.chevron_left_rounded, color: Colors.white.withOpacity(.4)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  static Widget _qChip(String q) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(0.06),
      borderRadius: BorderRadius.circular(7),
      border: Border.all(color: Colors.white.withOpacity(0.18), width: 1)),
    child: Text(q, textDirection: TextDirection.ltr,
        style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900, height: 1.2)),
  );

  static Widget _chip(IconData i, String t, {bool gold = false}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: gold ? C.gold : Colors.white.withOpacity(0.08),
      borderRadius: BorderRadius.circular(12)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(i, size: 14, color: gold ? Colors.black : C.gold),
      const SizedBox(width: 4),
      Text(t, style: T.cairo(s: 12, w: FontWeight.w900, c: gold ? Colors.black : Colors.white)),
    ]),
  );
}

/// صف أفقي من بطاقات المباريات بعنوان (يُستخدم في الرياضة والرئيسية)
class MatchCardsRow extends StatelessWidget {
  final String title;
  final List<FxMatch> matches;
  final VoidCallback? onMore;
  const MatchCardsRow({super.key, required this.title, required this.matches, this.onMore});

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) return const SizedBox.shrink();
    final list = LiveScores.ordered(matches);   // ⭐ أهم بطاقة أولاً
    final w = math.min(MediaQuery.of(context).size.width * 0.86, 380.0);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
          child: Row(children: [
            Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: T.cairo(s: 21, w: FontWeight.w800, c: Colors.white))),
            if (onMore != null)
              GestureDetector(onTap: onMore,
                child: Text('عرض الكل', style: T.cairo(s: FS.sm, w: FontWeight.w700, c: C.gold))),
          ]),
        ),
        SizedBox(
          height: TodMatchCard.height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            physics: const BouncingScrollPhysics(),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => TodMatchCard(match: list[i], width: w),
          ),
        ),
      ]),
    );
  }
}

/// «أهم مباريات الأسبوع» في الرئيسية
class HomeMatchesRow extends StatefulWidget {
  const HomeMatchesRow({super.key});
  @override State<HomeMatchesRow> createState() => _HomeMatchesRowState();
}

class _HomeMatchesRowState extends State<HomeMatchesRow> {
  @override
  void initState() { super.initState(); SportsFeed.rev.addListener(_r); SportsFeed.load(); }
  @override
  void dispose() { SportsFeed.rev.removeListener(_r); super.dispose(); }
  void _r() { if (mounted) setState(() {}); }

  @override
  Widget build(BuildContext context) {
    final act = SportsFeed.active;
    final live = act.where((m) => m.isLive).toList();
    var top = act.where((m) => m.imp && !m.isLive).toList();
    if (top.length < 3) top = act.where((m) => !m.isLive).take(8).toList();
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (live.isNotEmpty)
        MatchCardsRow(title: 'تُلعب الآن', matches: live, onMore: () => ShellNav.go(3)),
      MatchCardsRow(title: 'أفضل مباريات كرة القدم هذا الأسبوع',
          matches: top.take(10).toList(), onMore: () => ShellNav.go(3)),
    ]);
  }
}

// ════════════════════════════════════════════════════════════════════
//  معلومات شريحة «إعلان مباراة» داخل بانر الرئيسية
// ════════════════════════════════════════════════════════════════════
class PromoHeroInfo extends StatelessWidget {
  final MatchPromo promo;
  const PromoHeroInfo({super.key, required this.promo});

  @override
  Widget build(BuildContext context) {
    if (promo.ad) return _PromoAdInfo(promo: promo);
    final m = promo.match;
    final kick = promo.kick ?? m?.kick;
    final title = promo.title.isNotEmpty ? promo.title
        : (m != null ? '${m.h.label} × ${m.a.label}' : '');
    final lg = m != null ? SportsFeed.leagues[m.lg] : null;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 44),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(6)),
              child: Text('مباراة مرتقبة', style: T.cairo(s: FS.xs, w: FontWeight.w900, c: Colors.black)),
            ),
            if (lg != null) ...[
              const SizedBox(width: 8),
              Text(lg.ar, style: T.cairo(s: FS.sm, w: FontWeight.w700, c: Colors.white70)),
            ],
          ]),
          if (title.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: T.cairo(s: 26, w: FontWeight.w900, c: Colors.white)
                    .copyWith(shadows: const [Shadow(blurRadius: 16, color: Colors.black)])),
          ],
          if (kick != null) ...[
            const SizedBox(height: 10),
            _BigCountdown(target: kick),
          ],
          const SizedBox(height: 14),
          SizedBox(
            height: 46, width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: (m?.watchable ?? false) ? C.gold : Colors.white,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              onPressed: () => m != null ? MatchPage.open(context, m) : SportsActions.openPromo(context, promo),
              icon: Icon((m?.watchable ?? false) ? Icons.play_arrow_rounded : Icons.sports_soccer_rounded, size: 22),
              label: Text((m?.watchable ?? false) ? 'شاهد الآن' : (m != null ? 'تفاصيل المباراة' : 'جدول المباريات'),
                  style: T.cairo(s: FS.md, w: FontWeight.w900, c: Colors.black)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// إعلان عام: الصورة تتكلم عن نفسها — زر واحد فقط
class _PromoAdInfo extends StatelessWidget {
  final MatchPromo promo;
  const _PromoAdInfo({required this.promo});
  @override
  Widget build(BuildContext context) {
    final paid = SubCompat.isPremium;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 44),
        child: SizedBox(
          height: 48, width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: paid ? Colors.white : C.gold, foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            onPressed: () => SportsActions.openPromo(context, promo),
            icon: Icon(paid ? Icons.sports_soccer_rounded : Icons.workspace_premium_rounded, size: 22),
            label: Text(paid ? 'مباريات الأسبوع' : 'اشترك الآن',
                style: T.cairo(s: FS.md, w: FontWeight.w900, c: Colors.black)),
          ),
        ),
      ),
    );
  }
}

/// صورة إعلان أفقية تظهر كاملة بلا قص: الصورة نفسها مموّهة خلفها تملأ المساحة
class PromoImageFill extends StatelessWidget {
  final String url;
  final Alignment align;
  const PromoImageFill({super.key, required this.url, this.align = Alignment.center});
  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final dpr = MediaQuery.of(context).devicePixelRatio;
    final px = (w * dpr).round().clamp(480, 1600);
    Widget img(BoxFit fit, {int? cache}) => CachedNetworkImage(
      imageUrl: url, fit: fit, memCacheWidth: cache, filterQuality: FilterQuality.medium,
      fadeInDuration: const Duration(milliseconds: 250),
      placeholder: (_, __) => const ColoredBox(color: Color(0xFF101014)),
      errorWidget: (_, __, ___) => const ColoredBox(color: Color(0xFF101014)),
    );
    return Stack(fit: StackFit.expand, children: [
      // ★ «تمويه» بلا فلتر: صورة مصغّرة تُكبَّر (أخف بكثير أثناء الحركة)
      img(BoxFit.cover, cache: 28),
      const ColoredBox(color: Color(0x73000000)),
      Align(alignment: align, child: img(BoxFit.contain, cache: px)),
    ]);
  }
}

/// عدّاد كبير بخانات: أيام · ساعات · دقائق · ثوانٍ
class _BigCountdown extends StatefulWidget {
  final DateTime target;
  const _BigCountdown({required this.target});
  @override State<_BigCountdown> createState() => _BigCountdownState();
}

class _BigCountdownState extends State<_BigCountdown> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) { if (mounted) setState(() {}); });
  }
  @override void dispose() { _t?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final d = widget.target.difference(DateTime.now());
    if (d.isNegative) {
      return d.inMinutes > -115 ? _LivePill(big: true)
          : Text('انتهت المباراة', style: T.cairo(s: FS.md, c: Colors.white70, w: FontWeight.w700));
    }
    Widget cell(int v, String l) => Container(
      width: 58, padding: const EdgeInsets.symmetric(vertical: 6),
      margin: const EdgeInsetsDirectional.only(end: 8),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.55),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(children: [
        Text(v.toString().padLeft(2, '0'), style: const TextStyle(color: Colors.white,
            fontSize: 22, fontWeight: FontWeight.w900, fontFeatures: [FontFeature.tabularFigures()])),
        Text(l, style: T.cairo(s: 10.5, c: Colors.white70, w: FontWeight.w700)),
      ]),
    );
    return Row(children: [
      if (d.inDays > 0) cell(d.inDays, 'يوم'),
      cell(d.inHours % 24, 'ساعة'),
      cell(d.inMinutes % 60, 'دقيقة'),
      cell(d.inSeconds % 60, 'ثانية'),
    ]);
  }
}

/// شريط إعلانات المباريات أعلى صفحة الرياضة
class _PromoStrip extends StatefulWidget {
  final List<MatchPromo> promos;
  const _PromoStrip({required this.promos});
  @override State<_PromoStrip> createState() => _PromoStripState();
}

class _PromoStripState extends State<_PromoStrip> {
  final _pc = PageController(viewportFraction: 0.92);
  Timer? _auto;
  int _i = 0;

  @override
  void initState() {
    super.initState();
    _auto = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || !_pc.hasClients || widget.promos.length < 2) return;
      _pc.animateToPage((_i + 1) % widget.promos.length,
          duration: const Duration(milliseconds: 700), curve: Curves.easeInOutCubic);
    });
  }
  @override void dispose() { _auto?.cancel(); _pc.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    return Column(children: [
      SizedBox(
        height: w * 0.92 * 9 / 16 + 8,
        child: PageView.builder(
          controller: _pc,
          itemCount: widget.promos.length,
          onPageChanged: (i) => setState(() => _i = i),
          itemBuilder: (_, i) {
            final p = widget.promos[i];
            final k = p.kick ?? p.match?.kick;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
              child: GestureDetector(
                onTap: () => SportsActions.openPromo(context, p),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(fit: StackFit.expand, children: [
                    PromoImageFill(url: p.img),
                    if (k != null)
                      PositionedDirectional(
                        start: 10, bottom: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.7),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.timer_outlined, size: 15, color: C.gold),
                            const SizedBox(width: 5),
                            MatchCountdown(target: k, startedLabel: 'تُلعب الآن',
                                style: const TextStyle(color: Colors.white, fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: [FontFeature.tabularFigures()])),
                          ]),
                        ),
                      ),
                  ]),
                ),
              ),
            );
          },
        ),
      ),
      if (widget.promos.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (int i = 0; i < widget.promos.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: i == _i ? 20 : 6, height: 4,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                    color: i == _i ? Colors.white : Colors.white24,
                    borderRadius: BorderRadius.circular(2)),
              ),
          ]),
        ),
    ]);
  }
}

// ════════════════════════════════════════════════════════════════════
//  العرض الكبير أعلى صفحة الرياضة (أسلوب TOD)
//  شرائح: إعلانات المباريات + أهم المباريات القادمة (بوستر تلقائي)
//  + الإعلانات العامة. كل شريحة: صورة كاملة، الشعاران، العنوان، العدّاد،
//  التاريخ • الوقت • الملعب • البطولة، «منطقة المشجعين» و«اشتراك/شاهد».
// ════════════════════════════════════════════════════════════════════
class _HeroSlide {
  final String img;
  final FxMatch? match;
  final MatchPromo? promo;
  const _HeroSlide({required this.img, this.match, this.promo});
  bool get isAd => promo?.ad ?? false;
}

class _SportsHero extends StatefulWidget {
  final List<_HeroSlide> slides;
  const _SportsHero({required this.slides});

  static List<_HeroSlide> slidesFrom(List<MatchPromo> promos, List<FxMatch> active) {
    final out = <_HeroSlide>[];
    final used = <int>{};
    for (final p in promos.where((p) => !p.ad)) {
      final m = p.match;
      if (m != null) used.add(m.id);
      out.add(_HeroSlide(img: p.img, match: m, promo: p));
    }
    // أهم المباريات القادمة (بوستر الخادم التلقائي) حتى 4 شرائح للمباريات
    final top = LiveScores.ordered(active.where((m) => !used.contains(m.id) && m.poster.isNotEmpty
        && (m.imp || m.isLive || LiveScores.prio(m) >= 2)).toList());
    for (final m in top) {
      if (out.length >= 4) break;
      out.add(_HeroSlide(img: SportsFeed.url(m.poster), match: m));
    }
    for (final p in promos.where((p) => p.ad)) { out.add(_HeroSlide(img: p.img, promo: p)); }
    return out;
  }

  @override State<_SportsHero> createState() => _SportsHeroState();
}

class _SportsHeroState extends State<_SportsHero> {
  final _pc = PageController();
  Timer? _auto;
  int _i = 0;

  @override
  void initState() {
    super.initState();
    _auto = Timer.periodic(const Duration(seconds: 7), (_) {
      if (!mounted || !_pc.hasClients || widget.slides.length < 2 || kShellTab.value != 3) return;
      _pc.animateToPage((_i + 1) % widget.slides.length,
          duration: const Duration(milliseconds: 800), curve: Curves.easeInOutCubic);
    });
  }

  @override
  void dispose() { _auto?.cancel(); _pc.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final h = math.min(size.height * .66, size.width * 1.55);
    return SizedBox(height: h, child: Stack(children: [
      PageView.builder(
        controller: _pc,
        itemCount: widget.slides.length,
        onPageChanged: (i) => setState(() => _i = i),
        itemBuilder: (_, i) => _slide(widget.slides[i]),
      ),
      if (widget.slides.length > 1) Positioned(bottom: 10, left: 0, right: 0, child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [for (int k = 0; k < widget.slides.length; k++) AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: k == _i ? 22 : 6, height: 4,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(color: k == _i ? Colors.white : Colors.white30, borderRadius: BorderRadius.circular(2)),
        )],
      )),
    ]));
  }

  Widget _slide(_HeroSlide s) {
    final m = s.match;
    final paid = SubCompat.isPremium;
    return GestureDetector(
      onTap: () {
        if (s.promo != null) { SportsActions.openPromo(context, s.promo!); }
        else if (m != null) { MatchPage.open(context, m); }
      },
      child: Stack(fit: StackFit.expand, children: [
        s.isAd ? PromoImageFill(url: s.img) : CachedNetworkImage(imageUrl: s.img, fit: BoxFit.cover,
            fadeInDuration: const Duration(milliseconds: 300),
            placeholder: (_, __) => const ColoredBox(color: Color(0xFF0E0E11)),
            errorWidget: (_, __, ___) => const ColoredBox(color: Color(0xFF0E0E11))),
        const IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Color(0xB3000000), Color(0x00000000), Color(0x00000000), Color(0xE6000000), Colors.black],
          stops: [0, .22, .42, .78, 1])))),
        Positioned(left: 16, right: 16, bottom: 26, child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (m != null) ...[
              Row(children: [
                _NetLogo(url: SportsFeed.url(m.h.logo), size: 62, fallback: m.h.label),
                const SizedBox(width: 10),
                Text('-', style: T.cairo(s: 22, w: FontWeight.w900, c: Colors.white70)),
                const SizedBox(width: 10),
                _NetLogo(url: SportsFeed.url(m.a.logo), size: 62, fallback: m.a.label),
              ]),
              const SizedBox(height: 10),
              Text(s.promo != null && s.promo!.title.isNotEmpty && !RegExp(r'^[a-z0-9 ]+$', caseSensitive: false).hasMatch(s.promo!.title)
                  ? s.promo!.title : '${m.h.label} ضد ${m.a.label}',
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: T.cairo(s: 22, w: FontWeight.w900, c: Colors.white, h: 1.3)
                      .copyWith(shadows: const [Shadow(color: Colors.black, blurRadius: 12)])),
              const SizedBox(height: 10),
              _HeroClock(target: m.kick, live: m.isLive),
              const SizedBox(height: 10),
              Text([m.dateLabel, m.time, if (m.venue.isNotEmpty) m.venue,
                  if ((SportsFeed.leagues[m.lg]?.ar ?? '').isNotEmpty) SportsFeed.leagues[m.lg]!.ar].join('  •  '),
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: T.cairo(s: 13.5, w: FontWeight.w600, c: Colors.white.withOpacity(.85))),
              const SizedBox(height: 12),
              Row(children: [
                SizedBox(height: 40, child: OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: C.gold, side: const BorderSide(color: C.gold, width: 1.4),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                  onPressed: () => MatchPage.open(context, m),
                  child: Text('منطقة المشجعين', style: T.cairo(s: 14, w: FontWeight.w800, c: C.gold)),
                )),
              ]),
              const SizedBox(height: 12),
            ] else if (s.promo != null && s.promo!.kick != null) ...[
              if (s.promo!.title.isNotEmpty) Text(s.promo!.title, maxLines: 2,
                  style: T.cairo(s: 22, w: FontWeight.w900, c: Colors.white)),
              const SizedBox(height: 10),
              _HeroClock(target: s.promo!.kick!, live: s.promo!.kick!.isBefore(DateTime.now())),
              const SizedBox(height: 14),
            ],
            SizedBox(height: 54, width: double.infinity, child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.gold, foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () {
                if (m != null) { MatchPage.open(context, m); return; }   // صفحة المباراة أولاً
                if (!paid) { PayPlansSheet.show(context); return; }
                if (s.promo != null) SportsActions.openPromo(context, s.promo!);
              },
              child: Text(!paid ? 'اشتراك' : (m != null && m.watchable ? 'شاهد الآن' : (m != null ? 'تفاصيل المباراة' : 'المباريات')),
                  style: T.cairo(s: 19, w: FontWeight.w900, c: Colors.black)),
            )),
          ]),
        )),
      ]),
    );
  }
}

/// عدّاد TOD: صناديق (ساعات · دقائق · ثواني) — يعيد رسم نفسه فقط
class _HeroClock extends StatefulWidget {
  final DateTime target;
  final bool live;
  const _HeroClock({required this.target, this.live = false});
  @override State<_HeroClock> createState() => _HeroClockState();
}

class _HeroClockState extends State<_HeroClock> {
  Timer? _t;
  @override
  void initState() { super.initState(); _t = Timer.periodic(const Duration(seconds: 1), (_) { if (mounted) setState(() {}); }); }
  @override
  void dispose() { _t?.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final d = widget.target.difference(DateTime.now());
    if (widget.live || d.isNegative) return const _LivePill(big: true);
    Widget cell(int v, String l) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(color: Colors.white.withOpacity(.14), borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(v.toString().padLeft(2, '0'), style: const TextStyle(color: C.gold, fontSize: 22, fontWeight: FontWeight.w900,
            fontFeatures: [FontFeature.tabularFigures()])),
        const SizedBox(width: 6),
        Text(l, style: T.cairo(s: 12.5, w: FontWeight.w700, c: Colors.white)),
      ]),
    );
    Widget sep() => Padding(padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(':', style: T.cairo(s: 18, w: FontWeight.w900, c: C.gold)));
    return Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (d.inDays > 0) ...[cell(d.inDays, 'أيام'), sep()],
      cell(d.inHours % 24, 'ساعات'), sep(),
      cell(d.inMinutes % 60, 'دقائق'),
      if (d.inDays == 0) ...[sep(), cell(d.inSeconds % 60, 'ثواني')],
    ]);
  }
}

// ════════════════════════════════════════════════════════════════════
//  الصفحة
// ════════════════════════════════════════════════════════════════════
class SportsHubPage extends StatefulWidget {
  const SportsHubPage({super.key});
  @override State<SportsHubPage> createState() => _SportsHubPageState();
}

class _SportsHubPageState extends State<SportsHubPage>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  @override bool get wantKeepAlive => true;

  int    _seg = 0;          // 0 المباريات · 1 القنوات المباشرة
  int    _league = 0;       // 0 = الكل
  Timer? _tick;

  static String _dKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SportsFeed.rev.addListener(_onFeed);
    SportsFeed.openChannels.addListener(_onOpenChannels);
    kShellTab.addListener(_onTab);
    SportsFeed.load();
    // إعادة ترتيب الأقسام كل دقيقة (مباراة بدأت ⇐ «تُلعب الآن»)
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && kShellTab.value == 3) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    SportsFeed.rev.removeListener(_onFeed);
    SportsFeed.openChannels.removeListener(_onOpenChannels);
    kShellTab.removeListener(_onTab);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && kShellTab.value == 3) SportsFeed.load();
  }

  void _onTab() { if (kShellTab.value == 3) SportsFeed.load(); }
  void _onFeed() { if (mounted) setState(() {}); }
  void _onOpenChannels() { if (mounted) setState(() => _seg = 1); }

  String _dayTitle(String key, FxMatch first) {
    final now = DateTime.now();
    if (key == _dKey(now)) return 'مباريات اليوم';
    if (key == _dKey(now.add(const Duration(days: 1)))) return 'مباريات الغد';
    return '${first.weekday} • ${first.kick.day}/${first.kick.month}';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        // ★ TOD: عرض كبير في الأعلى ⇐ تحته «المباريات | القنوات المباشرة»
        body: IndexedStack(index: _seg, children: [
          _matchesView(),
          Column(children: [
            const SectionTopBar(current: 3),
            _segments(),
            Expanded(child: MediaQuery.removePadding(
              context: context, removeTop: true,
              child: const Directionality(textDirection: TextDirection.ltr, child: LivePage()))),
          ]),
        ]),
      ),
    );
  }

  Widget _segments() {
    Widget seg(int i, String label) {
      final on = _seg == i;
      return Expanded(child: GestureDetector(
        onTap: () { if (_seg != i) { Sound.nav(); setState(() => _seg = i); if (i == 1) SportsFeed.refreshLiveIfStale(); } },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(label, style: T.cairo(s: 15, w: FontWeight.w800,
              c: on ? Colors.black : Colors.white70)),
        ),
      ));
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF141418),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFF222228)),
      ),
      child: Row(children: [
        seg(0, 'المباريات'),
        const SizedBox(width: 4),
        seg(1, 'القنوات المباشرة'),
      ]),
    );
  }

  Widget _matchesView() {
    Widget head(Widget body) => Column(children: [
      const SectionTopBar(current: 3), _segments(), Expanded(child: body)]);
    if (!SportsFeed.configured) {
      return head(_empty(Icons.link_off_rounded, 'جدول المباريات غير مفعّل بعد',
          'يمكنك المشاهدة الآن من القنوات المباشرة'));
    }
    if (SportsFeed.matches.isEmpty) {
      if (SportsFeed.loading || SportsFeed.error.isEmpty) return head(_skeleton());
      return head(_empty(Icons.wifi_off_rounded, 'تعذّر تحميل المباريات',
          'تحقّق من الاتصال ثم اسحب للتحديث', retry: true));
    }

    final all = SportsFeed.active;
    final lgIds = all.map((m) => m.lg).toSet().toList()
      ..sort((a, b) => (SportsFeed.leagues[a]?.order ?? 99).compareTo(SportsFeed.leagues[b]?.order ?? 99));
    final list  = _league == 0 ? all : all.where((m) => m.lg == _league).toList();
    final live  = list.where((m) => m.isLive).toList();
    final byDay = <String, List<FxMatch>>{};
    for (final m in list.where((m) => !m.isLive)) {
      byDay.putIfAbsent(_dKey(m.kick), () => []).add(m);
    }
    final days = byDay.keys.toList()..sort();
    final slides = _SportsHero.slidesFrom(SportsFeed.activePromos, all);

    return RefreshIndicator(
      color: C.gold, backgroundColor: const Color(0xFF141418),
      onRefresh: () => SportsFeed.load(force: true),
      child: ListView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: const EdgeInsets.only(bottom: 120),
        children: [
          if (slides.isNotEmpty)
            Stack(children: [
              _SportsHero(slides: slides),
              const Positioned(top: 0, left: 0, right: 0, child: SectionTopBar(current: 3)),
            ])
          else
            const SectionTopBar(current: 3),
          _segments(),
          // ★ قناة TOTV Live (حين يظهرها الأدمن)
          const TotvLiveCard(margin: EdgeInsets.fromLTRB(16, 4, 16, 10), tab: 3),
          // ★ v3.9.3: أنديتي — نتائج لحظية وإشعارات الأهداف
          const MyClubsStrip(),

          if (lgIds.length > 1) ...[
            const SizedBox(height: 6),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: lgIds.length + 1,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final id = i == 0 ? 0 : lgIds[i - 1];
                  final on = _league == id;
                  final lg = SportsFeed.leagues[id];
                  return GestureDetector(
                    onTap: () { Sound.nav(); setState(() => _league = id); },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: on ? Colors.white : const Color(0xFF141418),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: on ? Colors.white : const Color(0xFF26262C)),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (id != 0) ...[
                          _NetLogo(url: SportsFeed.url(lg?.logo ?? ''), size: 18, round: false),
                          const SizedBox(width: 6),
                        ],
                        Text(id == 0 ? 'الكل' : (lg?.ar ?? ''), style: T.cairo(s: FS.sm,
                            w: FontWeight.w800, c: on ? Colors.black : Colors.white70)),
                      ]),
                    ),
                  );
                },
              ),
            ),
          ],

          if (live.isNotEmpty) MatchCardsRow(title: 'تُلعب الآن', matches: live),
          for (final d in days)
            MatchCardsRow(title: _dayTitle(d, byDay[d]!.first), matches: byDay[d]!),

          if (live.isEmpty && days.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 60),
              child: Column(children: [
                const Icon(Icons.event_busy_rounded, color: Colors.white24, size: 46),
                const SizedBox(height: 10),
                Text('لا توجد مباريات قادمة هذا الأسبوع',
                    textAlign: TextAlign.center,
                    style: T.cairo(s: FS.md, c: Colors.white60, w: FontWeight.w600)),
              ]),
            ),
        ],
      ),
    );
  }

  Widget _skeleton() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
    children: [
      _SkelBox(height: 190, radius: 16),
      const SizedBox(height: 18),
      _SkelBox(height: 24, radius: 6),
      const SizedBox(height: 10),
      _SkelBox(height: TodMatchCard.height, radius: 18),
      const SizedBox(height: 18),
      _SkelBox(height: TodMatchCard.height, radius: 18),
    ],
  );

  Widget _empty(IconData icon, String title, String sub, {bool retry = false}) => Center(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(28, 0, 28, 100),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: Colors.white24, size: 54),
        const SizedBox(height: 14),
        Text(title, textAlign: TextAlign.center,
            style: T.cairo(s: FS.lg, w: FontWeight.w800, c: Colors.white)),
        const SizedBox(height: 6),
        Text(sub, textAlign: TextAlign.center, style: T.cairo(s: FS.sm, c: Colors.white60)),
        const SizedBox(height: 20),
        Row(mainAxisSize: MainAxisSize.min, children: [
          if (retry) ...[
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.white24),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              onPressed: () => SportsFeed.load(force: true),
              child: Text('إعادة المحاولة', style: T.cairo(s: FS.sm, c: Colors.white, w: FontWeight.w700)),
            ),
            const SizedBox(width: 10),
          ],
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            onPressed: () => setState(() => _seg = 1),
            child: Text('القنوات المباشرة', style: T.cairo(s: FS.sm, c: Colors.black, w: FontWeight.w800)),
          ),
        ]),
      ]),
    ),
  );
}

/// ★ v4.0: النتيجة الحية (والدقيقة) على بطاقة المباراة — من live/live.json ويتجدد كل 30 ثانية
class _LiveScore extends StatefulWidget {
  final FxMatch m;
  final bool home, clock, big;
  const _LiveScore(this.m, {this.home = true, this.clock = false, this.big = false});
  @override State<_LiveScore> createState() => _LiveScoreState();
}

class _LiveScoreState extends State<_LiveScore> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    LiveScores.rev.addListener(_r);
    LiveScores.load();
    if (widget.m.isLive) _t = Timer.periodic(const Duration(seconds: 30), (_) => LiveScores.load());
  }
  @override
  void dispose() { _t?.cancel(); LiveScores.rev.removeListener(_r); super.dispose(); }
  void _r() { if (mounted) setState(() {}); }

  @override
  Widget build(BuildContext context) {
    final g = LiveScores.forFx(widget.m);
    if (g == null || g.state == 'pre') return const SizedBox.shrink();
    if (widget.clock) {
      final c = g.clock.trim();
      if (c.isEmpty || !g.live) return const SizedBox.shrink();
      return Padding(padding: const EdgeInsetsDirectional.only(start: 6),
        child: Text(c, textDirection: TextDirection.ltr,
            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)));
    }
    final t = widget.home ? g.h : g.a;
    if (widget.big) {
      return Text('${t.score}', textDirection: TextDirection.ltr,
          style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900, height: 1.05,
              fontFeatures: [FontFeature.tabularFigures()]));
    }
    return Container(
      margin: const EdgeInsetsDirectional.only(start: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.35), borderRadius: BorderRadius.circular(8)),
      child: Text('${t.score}', textDirection: TextDirection.ltr,
          style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, height: 1.15,
              fontFeatures: [FontFeature.tabularFigures()])),
    );
  }
}

class _LivePill extends StatelessWidget {
  final bool big;
  const _LivePill({this.big = false});
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: big ? 12 : 8, vertical: big ? 5 : 2),
    decoration: BoxDecoration(color: const Color(0xFFE50914), borderRadius: BorderRadius.circular(6)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: big ? 7 : 5, height: big ? 7 : 5,
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
      SizedBox(width: big ? 6 : 4),
      Text('تُلعب الآن', textDirection: TextDirection.rtl,
          style: T.cairo(s: big ? FS.md : FS.xs, w: FontWeight.w800, c: Colors.white)),
    ]),
  );
}

/// شعار من الخلاصة مع بديل أنيق (أول حرف) إن غاب
class _NetLogo extends StatelessWidget {
  final String url;
  final double size;
  final bool round;
  final String fallback;
  final Color? tint;     // لشعارات البطولات: أبيض موحّد فوق الشريط الملوّن
  const _NetLogo({required this.url, required this.size, this.round = true,
      this.fallback = '', this.tint});

  @override
  Widget build(BuildContext context) {
    Widget fb() => fallback.isEmpty
        ? SizedBox(width: size, height: size)
        : Container(
            width: size, height: size,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: Color(0x33FFFFFF), shape: BoxShape.circle),
            child: Text(fallback.characters.first,
                style: T.cairo(s: size * 0.42, w: FontWeight.w800, c: Colors.white)),
          );
    if (url.isEmpty) return fb();
    return SizedBox(
      width: size, height: size,
      child: CachedNetworkImage(
        imageUrl: url, fit: BoxFit.contain,
        color: tint, colorBlendMode: tint != null ? BlendMode.srcIn : null,
        memCacheWidth: (size * 3).round(),
        fadeInDuration: const Duration(milliseconds: 200),
        placeholder: (_, __) => SizedBox(width: size, height: size),
        errorWidget: (_, __, ___) => fb(),
      ),
    );
  }
}

class _SkelBox extends StatelessWidget {
  final double height, radius;
  const _SkelBox({required this.height, required this.radius});
  @override
  Widget build(BuildContext context) => Shimmer.fromColors(
    baseColor: const Color(0xFF131317),
    highlightColor: const Color(0xFF1F1F25),
    child: Container(height: height, decoration: BoxDecoration(
        color: Colors.white, borderRadius: BorderRadius.circular(radius))),
  );
}
