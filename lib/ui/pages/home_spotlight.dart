part of '../../main.dart';

// ════════════════════════════════════════════════════════════════════
//  ✨ عرض مميّز للمحتوى (v3.5)
//
//  مشكلة: بوسترات السيرفر غالباً صغيرة أو افتراضية ⇐ الواجهة تبدو تقليدية.
//  الحل:
//   • ArtBook: خلفيات TMDB عالية الجودة لكل عنوان (catalog/art.json على GitHub Pages
//     يجهّزها السكربت هناك — لا يتأثر بحجب TMDB) وتُطابَق بالاسم مع أي سيرفر.
//   • «اختيارات اليوم»: بطاقات سينمائية عريضة بالخلفية + القصة + التقييم.
//   • «تصفّح حسب المزاج»: مربعات ملوّنة لكل تصنيف ببوسترات مروحية.
// ════════════════════════════════════════════════════════════════════
class ArtBook {
  ArtBook._();
  static Map<String, dynamic> _m = {};
  static bool _loading = false;
  static DateTime? _at;
  static final ValueNotifier<int> rev = ValueNotifier(0);
  static const _k = 'artbook_v1', _kAt = 'artbook_at_v1';

  static Future<void> load() async {
    if (_loading || (_at != null && DateTime.now().difference(_at!).inHours < 6)) return;
    _loading = true;
    try {
      final p = await SPref.i;
      if (_m.isEmpty) {
        final raw = p.getString(_k) ?? '';
        if (raw.isNotEmpty) { _m = Map<String, dynamic>.from(await compute(_parseJsonAny, raw) as Map); rev.value++; }
      }
      final last = DateTime.fromMillisecondsSinceEpoch(p.getInt(_kAt) ?? 0);
      if (_m.isEmpty || DateTime.now().difference(last).inHours >= 12) {
        // ★ v3.6: من موقعنا بنسخة ⇐ لا يُنزَّل مرة ثانية ما لم يتغير
        final ver = await Cdn.catalogVer();
        final t = await Cdn.versioned('catalog/art.json', ver['art'] ?? '');
        final j = t == null ? null : await compute(_parseJsonAny, t.$1);
        if (j is Map && j.isNotEmpty) {
          _m = Map<String, dynamic>.from(j);
          await p.setString(_k, t!.$1);
          await p.setInt(_kAt, DateTime.now().millisecondsSinceEpoch);
          rev.value++;
        }
      }
      _at = DateTime.now();
    } catch (e) { debugPrint('[art] $e'); }
    _loading = false;
  }

  /// نفس تطبيع السكربت (scripts/catalog.mjs) حرفياً
  static String norm(String n) {
    var s = n.replaceFirst(RegExp(r'^\s*(\|[^|]*\||[A-Z]{2,3}\s*[-:|]\s*)', caseSensitive: false), '')
        .replaceAll(RegExp(r'\[[^\]]*\]|\{[^}]*\}'), '')
        .replaceAll(RegExp(r'\b(4K|FHD|HD|SD|UHD|HEVC|x265|MULTI|SUB|DUB|مدبلج|مترجم)\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
    s = s.replaceAll(RegExp(r'\((19|20)\d{2}\)'), '').replaceAll(RegExp(r'[^a-z0-9؀-ۿ]+'), ' ').trim();
    return s;
  }

  /// (خلفية، بوستر، قصة) لعنوان — من السيرفر نفسه إن وُجدت، وإلا من ArtBook
  static (String, String, String) of(dynamic item) {
    if (item is! Map) return ('', '', '');
    final bd = '${item['backdrop'] ?? item['bd'] ?? ''}';
    if (bd.startsWith('http')) return (bd, '${item['ps'] ?? ''}', '${item['ov'] ?? ''}');
    final tm = item['_tmdb'];
    if (tm is Map && '${tm['backdrop'] ?? ''}'.contains('/w1280')) {
      return ('${tm['backdrop']}', '${tm['poster'] ?? ''}', '${tm['overview'] ?? ''}');
    }
    final v = _m[norm('${item['name'] ?? ''}')];
    if (v is List && v.isNotEmpty) {
      return ('${v[0]}', v.length > 1 ? '${v[1]}' : '', v.length > 2 ? '${v[2]}' : '');
    }
    return ('', '', '');
  }

  static bool has(dynamic item) => of(item).$1.isNotEmpty;
}

String _yearOf(dynamic e) {
  final m = RegExp(r'\((19|20)\d{2}\)').firstMatch('${e['name'] ?? ''}');
  if (m != null) return m.group(0)!.replaceAll(RegExp(r'\D'), '');
  final rd = '${e['releaseDate'] ?? ''}';
  return rd.length >= 4 ? rd.substring(0, 4) : '';
}

String _cleanTitle(dynamic e) => '${e['name'] ?? ''}'
    .replaceFirst(RegExp(r'^\s*(\|[^|]*\||[A-Z]{2,3}\s*[-:|]\s*)', caseSensitive: false), '')
    .replaceAll(RegExp(r'\((19|20)\d{2}\)'), '').trim();

double _rateOf(dynamic e) {
  final r5 = double.tryParse('${e['rating_5based'] ?? ''}');
  if (r5 != null && r5 > 0) return r5 * 2;
  return double.tryParse('${e['rating'] ?? ''}') ?? 0;
}

// ── «اختيارات اليوم»: بطاقات سينمائية عريضة ──────────────────────────
class SpotlightRow extends StatelessWidget {
  final String title, type;
  final List<dynamic> items;
  final void Function(dynamic item, String type)? onTap;
  const SpotlightRow({super.key, required this.title, required this.items, required this.type, this.onTap});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final w = math.min(MediaQuery.of(context).size.width * 0.84, 420.0);
    final h = w * 9 / 16 + 64;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
          child: Row(children: [
            Container(width: 4, height: 22, decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: T.cairo(s: 20, w: FontWeight.w900, c: Colors.white))),
          ]),
        ),
        SizedBox(
          height: h,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            physics: const BouncingScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => _SpotCard(item: items[i], width: w, onTap: onTap,
                type: items[i] is Map && (items[i] as Map)['series_id'] != null ? 'series' : type),
          ),
        ),
      ]),
    );
  }
}

class _SpotCard extends StatelessWidget {
  final dynamic item;
  final String type;
  final double width;
  final void Function(dynamic item, String type)? onTap;
  const _SpotCard({required this.item, required this.type, required this.width, this.onTap});

  @override
  Widget build(BuildContext context) {
    final (bd, ps, ov) = ArtBook.of(item);
    final name = _cleanTitle(item);
    final year = _yearOf(item);
    final rate = _rateOf(item);
    final desc = ov.isNotEmpty ? ov : '${item['plot'] ?? ''}';
    return GestureDetector(
      onTap: onTap != null ? () => onTap!(item, type) : () => openDetail(context, item, type, tmdb: {
        if (bd.isNotEmpty) 'backdrop': bd, if (ps.isNotEmpty) 'poster': ps, if (desc.isNotEmpty) 'overview': desc,
        if (year.isNotEmpty) 'year': year,
      }),
      child: SizedBox(width: width, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: AspectRatio(aspectRatio: 16 / 9, child: Stack(fit: StackFit.expand, children: [
            CachedNetworkImage(imageUrl: bd.isNotEmpty ? bd : WatchHistory.posterOf(item), fit: BoxFit.cover,
                memCacheWidth: 800, fadeInDuration: const Duration(milliseconds: 250),
                placeholder: (_, __) => const ColoredBox(color: Color(0xFF15151A)),
                errorWidget: (_, __, ___) => const ColoredBox(color: Color(0xFF15151A))),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0x00000000), Color(0x22000000), Color(0xE6000000)], stops: [0, .45, 1]))),
            PositionedDirectional(start: 12, end: 12, bottom: 10, child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: T.cairo(s: 19, w: FontWeight.w900, c: Colors.white)
                        .copyWith(shadows: const [Shadow(color: Colors.black, blurRadius: 10)])),
                Row(children: [
                  if (rate > 0) ...[
                    const Icon(Icons.star_rounded, color: C.gold, size: 15),
                    const SizedBox(width: 2),
                    Text(rate.toStringAsFixed(1), style: T.cairo(s: 12.5, w: FontWeight.w800, c: Colors.white)),
                    const SizedBox(width: 10),
                  ],
                  if (year.isNotEmpty) Text(year, style: T.cairo(s: 12.5, w: FontWeight.w700, c: Colors.white70)),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.play_arrow_rounded, size: 16, color: Colors.black),
                      Text('شاهد', style: T.cairo(s: 12, w: FontWeight.w900, c: Colors.black)),
                    ]),
                  ),
                ]),
              ])),
          ])),
        ),
        if (desc.isNotEmpty) Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(desc, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: T.cairo(s: 12.5, c: Colors.white60, w: FontWeight.w500, h: 1.45)),
        ),
      ])),
    );
  }
}

// ── «تصفّح حسب المزاج»: تصنيفات ملوّنة ببوسترات مروحية ─────────────────
class MoodGrid extends StatelessWidget {
  final List<(String, List<dynamic>, String)> groups;   // (الاسم، العناوين، النوع)
  final void Function(String, List<dynamic>, String) onOpen;
  final Map<String, int> totals;                         // العدد الكلي لكل تصنيف (قبل تنزيل القوائم الكاملة)
  const MoodGrid({super.key, required this.groups, required this.onOpen, this.totals = const {}});

  static const _palette = [
    [Color(0xFF7B2FF7), Color(0xFF2A0B5E)], [Color(0xFFE63946), Color(0xFF4A0A12)],
    [Color(0xFF0FA3B1), Color(0xFF07343A)], [Color(0xFFF4A261), Color(0xFF5A2A0A)],
    [Color(0xFF2A9D8F), Color(0xFF0B2E2A)], [Color(0xFF3A86FF), Color(0xFF0B2350)],
    [Color(0xFFFF006E), Color(0xFF4A0322)], [Color(0xFFFFBE0B), Color(0xFF4A3A03)],
  ];

  @override
  Widget build(BuildContext context) {
    if (groups.isEmpty) return const SizedBox.shrink();
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
          child: Text('تصفّح حسب المزاج', style: T.cairo(s: 20, w: FontWeight.w900, c: Colors.white)),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.7),
          itemCount: groups.length,
          itemBuilder: (_, i) {
            final (name, items, type) = groups[i];
            final col = _palette[i % _palette.length];
            final posters = items.map(WatchHistory.posterOf).where((u) => u.isNotEmpty).take(3).toList();
            return GestureDetector(
              onTap: () => onOpen(name, items, type),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: LinearGradient(
                      begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: col)),
                  child: Stack(children: [
                    for (int k = posters.length - 1; k >= 0; k--)
                      PositionedDirectional(
                        end: -6 + k * 22.0, bottom: -10 + k * 4.0,
                        child: Transform.rotate(
                          angle: (k - 1) * 0.16,
                          child: Container(
                            width: 46, height: 68,
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(6),
                                boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 8)]),
                            clipBehavior: Clip.antiAlias,
                            child: CachedNetworkImage(imageUrl: posters[k], fit: BoxFit.cover, memCacheWidth: 140,
                                errorWidget: (_, __, ___) => const ColoredBox(color: Colors.black26)),
                          ),
                        ),
                      ),
                    PositionedDirectional(start: 12, top: 10, end: 70, child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: T.cairo(s: 15.5, w: FontWeight.w900, c: Colors.white, h: 1.25)),
                        Text('${totals[name] ?? items.length} عنوان', style: T.cairo(s: 11.5, w: FontWeight.w700, c: Colors.white70)),
                      ])),
                  ]),
                ),
              ),
            );
          },
        ),
      ]),
    );
  }
}

// ── ✨ شاشة العرض أعلى الصفحات (الرئيسية · أفلام · مسلسلات) ───────────────
//   محتوى هذه السنة أولاً (2026) ثم الأحدث إضافةً، وبخلفية سينمائية من الفهرس (ArtBook/TMDB)
//   ⇐ بلا انتظار TMDB على الجهاز (محجوب أحياناً في العراق) وبلا بوسترات عمودية مشوّهة.
class HeroPick {
  HeroPick._();

  /// ★ v4.0: نسخ التصوير من السينما (CAM/TS) لا تظهر في البانر الرئيسي
  static final _camRe = RegExp(r'(^|[\s\[\(\-_.])(hd)?(cam|camrip|ts|telesync|tc|hdts)([\s\]\)\-_.]|$)', caseSensitive: false);
  static bool lowQuality(dynamic e) => _camRe.hasMatch('${(e as Map)['name'] ?? e['title'] ?? ''}');

  static int _year(dynamic e) {
    final y = int.tryParse(_yearOf(e)) ?? 0;
    return y;
  }

  static double _score(dynamic e, int rank, int now) {
    final y = _year(e);
    var s = 0.0;
    if (ArtBook.has(e)) s += 5;
    if (y == now) s += 4; else if (y == now - 1) s += 2; else if (y > 0 && y < now - 3) s -= 2;
    final r = _rateOf(e);
    if (r >= 7) s += 1.2; else if (r >= 6) s += 0.6;
    s += math.max(0, 2.5 - rank / 40);   // الأحدث إضافةً
    return s;
  }

  /// أفضل [n] عناوين للعرض (يُخلط ترتيبها قليلاً كل يوم)
  static List<_HeroItem> build({List<dynamic> movies = const [], List<dynamic> series = const [], int n = 6}) {
    final now = DateTime.now().year;
    int added(dynamic e) => int.tryParse('${e['added'] ?? e['last_modified'] ?? ''}') ?? 0;
    final cand = <(dynamic, bool, double)>[];
    void take(List<dynamic> src, bool tv) {
      final l = src.where((e) => e is Map && '${e['stream_icon'] ?? e['cover'] ?? ''}'.isNotEmpty && !lowQuality(e)).toList()
        ..sort((a, b) => added(b).compareTo(added(a)));
      for (var i = 0; i < l.length && i < 400; i++) { cand.add((l[i], tv, _score(l[i], i, now))); }
    }
    take(movies, false);
    take(series, true);
    if (cand.isEmpty) return const [];
    final rnd = math.Random(DateTime.now().difference(DateTime(2024)).inDays);
    cand.sort((a, b) => (b.$3 + rnd.nextDouble() * 1.5).compareTo(a.$3 + rnd.nextDouble() * 1.5));
    final out = <_HeroItem>[];
    for (final (e, tv, _) in cand) {
      if (out.length >= n) break;
      final (bd, ps, ov) = ArtBook.of(e);
      final icon = '${e['stream_icon'] ?? e['cover'] ?? ''}';
      final y = _year(e);
      final r = _rateOf(e);
      out.add(_HeroItem(item: e, isTv: tv, backdrop: bd.isNotEmpty ? bd : icon, poster: ps.isNotEmpty ? ps : icon,
          title: _cleanTitle(e), overview: ov.isNotEmpty ? ov : '${e['plot'] ?? ''}', rating: r > 0 ? r.toStringAsFixed(1) : '',
          year: y > 0 ? '$y' : '', cast: '', director: '', needsSub: false));
    }
    return out;
  }

  /// هل لدينا خلفيات كافية (فلا حاجة لـ TMDB على الجهاز)
  static bool rich(List<_HeroItem> l) => l.where((h) => h.backdrop != h.poster).length >= 3;
}
