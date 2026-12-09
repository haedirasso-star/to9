part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  عناصر الواجهة المشتركة — بنفس أسلوب TOTV (بوسترات TOD، أفضل 10، متابعة المشاهدة)
// ════════════════════════════════════════════════════════════════════

/// فتح أي عنصر حسب نوعه
void openItem(BuildContext context, String type, Map<String, dynamic> item, {List<Map<String, dynamic>>? playlist}) {
  HapticFeedback.selectionClick();
  switch (type) {
    case 'live':
      Navigator.of(context).push(fadeRoute(PlayerPage.live(item, playlist: playlist)));
    case 'series':
      Navigator.of(context).push(fadeRoute(SeriesDetailPage(series: item)));
    default:
      Navigator.of(context).push(fadeRoute(MovieDetailPage(movie: item)));
  }
}

/// صورة من الشبكة مع بديل أنيق عند غيابها أو فشلها
class Img extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double? w, h;
  final int? memW;
  final Widget? fallback;
  const Img(this.url, {super.key, this.fit = BoxFit.cover, this.w, this.h, this.memW, this.fallback});

  @override
  Widget build(BuildContext context) {
    final fb = fallback ?? const ColoredBox(color: C.card);
    if (!url.startsWith('http')) return SizedBox(width: w, height: h, child: fb);
    return CachedNetworkImage(
      imageUrl: url, fit: fit, width: w, height: h,
      memCacheWidth: kIsWeb ? null : memW,
      fadeInDuration: const Duration(milliseconds: 250),
      placeholder: (_, __) => const ColoredBox(color: C.card),
      errorWidget: (_, __, ___) => fb,
    );
  }
}

class NoImg extends StatelessWidget {
  final String name;
  final IconData icon;
  const NoImg(this.name, {super.key, this.icon = Icons.movie_rounded});
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [C.raised, C.bg])),
        child: Center(child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: C.textDim, size: 24),
            const SizedBox(height: 6),
            Text(name, style: T.caption(), maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
          ]),
        )),
      );
}

/// ضغطة بتصغير خفيف (إحساس أصلي)
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap, onLong;
  const Pressable({super.key, required this.child, this.onTap, this.onLong});
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _d = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _d = true),
        onTapCancel: () => setState(() => _d = false),
        onTapUp: (_) => setState(() => _d = false),
        onTap: widget.onTap,
        onLongPress: widget.onLong,
        child: AnimatedScale(scale: _d ? .96 : 1, duration: const Duration(milliseconds: 120), child: widget.child),
      );
}

/// شعار TOTV الذهبي
class BrandLogo extends StatelessWidget {
  final double size;
  final bool player;
  const BrandLogo({super.key, this.size = FS.xl, this.player = true});
  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          ShaderMask(
            shaderCallback: (b) => C.goldText3.createShader(b),
            blendMode: BlendMode.srcIn,
            child: Text('TOTV', style: T.brand(s: size)),
          ),
          if (player) Padding(
            padding: EdgeInsets.only(left: 6, bottom: size * .14),
            child: Text('PLAYER', style: T.cairo(s: size * .42, w: FontWeight.w800, c: C.textSec, ls: 2)),
          ),
        ]),
      );
}

/// بوستر عمودي 2:3
class PosterCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final String type;
  final double width;
  final bool showTitle;
  final VoidCallback? onTap;
  const PosterCard({super.key, required this.item, required this.type, required this.width, this.showTitle = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final name = XItem.name(item);
    final r = XItem.rating(item);
    final id = XItem.idOf(item, type);
    final prog = type == 'movie' ? History.progressOf('movie', id) : 0.0;
    return Pressable(
      onTap: onTap ?? () => openItem(context, type, item),
      child: SizedBox(width: width, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(R.md),
          child: SizedBox(width: width, height: width * 1.5, child: Stack(fit: StackFit.expand, children: [
            Img(XItem.poster(item), memW: 300, fallback: NoImg(name, icon: type == 'series' ? Icons.tv_rounded : Icons.movie_rounded)),
            if (r >= 1) PositionedDirectional(top: 6, start: 6, child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: .65), borderRadius: BorderRadius.circular(R.sm)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.star_rounded, color: C.imdb, size: 11),
                const SizedBox(width: 2),
                Text(r.toStringAsFixed(1), style: T.cairo(s: 10, w: FontWeight.w800, c: C.imdb)),
              ]),
            )),
            if (prog > .02) Positioned(left: 0, right: 0, bottom: 0, child: LinearProgressIndicator(
                value: prog, minHeight: 3, color: C.gold, backgroundColor: Colors.white24)),
          ])),
        ),
        if (showTitle) Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.cairo(s: FS.sm, w: FontWeight.w700)),
        ),
      ])),
    );
  }
}

double posterW(BuildContext c) => math.min((MediaQuery.of(c).size.width - 32 - 20) / 2.9, 170.0);

class SectionHdr extends StatelessWidget {
  final String title;
  final VoidCallback? onMore;
  final String? sub;
  const SectionHdr(this.title, {super.key, this.onMore, this.sub});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onMore,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 12, 12),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.cairo(s: 20, w: FontWeight.w900)),
              if (sub != null) Text(sub!, style: T.caption()),
            ])),
            if (onMore != null) const Icon(Icons.chevron_left_rounded, color: Colors.white54, size: 26),
          ]),
        ),
      );
}

/// صف بوسترات أفقي (بلا أسماء — الصورة تتكلم)
class PosterRow extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  final String type;
  const PosterRow({super.key, required this.items, required this.type});
  @override
  Widget build(BuildContext context) {
    final pw = posterW(context);
    return SizedBox(
      height: pw * 1.5,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        physics: const BouncingScrollPhysics(),
        itemCount: math.min(items.length, 20),
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) => PosterCard(item: items[i], type: type, width: pw),
      ),
    );
  }
}

/// أفضل 10: رقم ذهبي كبير + بوستر
class Top10Row extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  final String type;
  const Top10Row({super.key, required this.items, required this.type});
  @override
  Widget build(BuildContext context) {
    final pw = posterW(context), ph = pw * 1.5;
    return SizedBox(
      height: ph,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        physics: const BouncingScrollPhysics(),
        itemCount: math.min(items.length, 10),
        itemBuilder: (_, i) => Pressable(
          onTap: () => openItem(context, type, items[i]),
          child: SizedBox(width: pw + 62, child: Stack(children: [
            PositionedDirectional(start: 0, bottom: -18, child: ShaderMask(
              shaderCallback: (b) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFD86B), Color(0xFFB8860B)]).createShader(b),
              blendMode: BlendMode.srcIn,
              child: Text('${i + 1}', textDirection: TextDirection.ltr,
                  style: TextStyle(fontSize: ph * .62, fontWeight: FontWeight.w900, height: 1, color: Colors.white, letterSpacing: -6)),
            )),
            PositionedDirectional(end: 4, top: 0, bottom: 0, width: pw, child: ClipRRect(
              borderRadius: BorderRadius.circular(R.md),
              child: Img(XItem.poster(items[i]), memW: 300, fallback: NoImg(XItem.name(items[i]))),
            )),
          ])),
        ),
      ),
    );
  }
}

/// متابعة المشاهدة: بطاقة عريضة + الوقت المتبقي + شريط التقدم
class ContinueRow extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  const ContinueRow({super.key, required this.rows});

  String _left(Map r) {
    final left = (((r['dur'] as num?) ?? 0) - ((r['pos'] as num?) ?? 0)).toInt();
    if (left <= 60) return 'اكتمل تقريباً';
    final m = left ~/ 60;
    return m < 60 ? '$m د متبقية' : '${m ~/ 60}س ${m % 60}د متبقية';
  }

  void _open(BuildContext context, Map<String, dynamic> r) {
    final item = Map<String, dynamic>.from(r['item'] as Map);
    if (r['type'] == 'episode' && r['series'] is Map) {
      final s = Map<String, dynamic>.from(r['series'] as Map);
      Navigator.of(context).push(fadeRoute(PlayerPage.episode(item, series: s, start: Duration(seconds: (r['pos'] as num?)?.toInt() ?? 0))));
    } else {
      Navigator.of(context).push(fadeRoute(PlayerPage.movie(item, start: Duration(seconds: (r['pos'] as num?)?.toInt() ?? 0))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final cardW = math.min(w * 0.78, 380.0), imgH = cardW * 9 / 16;
    return SizedBox(
      height: imgH + 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        physics: const BouncingScrollPhysics(),
        itemCount: rows.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final r = rows[i];
          final item = Map<String, dynamic>.from(r['item'] as Map);
          final s = r['series'] is Map ? Map<String, dynamic>.from(r['series'] as Map) : null;
          final img = s != null ? XItem.poster(s) : XItem.poster(item);
          final title = s != null ? XItem.name(s) : XItem.name(item);
          final sub = s != null ? XItem.name(item) : '';
          final prog = ((((r['pos'] as num?) ?? 0) / math.max(1, ((r['dur'] as num?) ?? 1)))).clamp(0.0, 1.0).toDouble();
          return Pressable(
            onTap: () => _open(context, r),
            onLong: () async {
              final ok = await showModalBottomSheet<bool>(context: context, builder: (c) => SafeArea(child: ListTile(
                  leading: const Icon(Icons.delete_outline_rounded, color: C.red),
                  title: Text('إزالة من متابعة المشاهدة', style: T.cairo()), onTap: () => Navigator.pop(c, true))));
              if (ok == true) History.remove(r);
            },
            child: SizedBox(width: cardW, child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: ColoredBox(color: const Color(0xFF121214), child: Column(children: [
                SizedBox(height: imgH, child: Stack(fit: StackFit.expand, children: [
                  Img(img, memW: 40),
                  const ColoredBox(color: Color(0x59000000)),
                  Img(img, fit: BoxFit.contain, memW: 500, fallback: NoImg(title)),
                  const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0x00000000), Color(0xCC000000)], stops: [0, .55, 1]))),
                  PositionedDirectional(start: 14, end: 14, bottom: 12, child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Row(children: [
                      Text(_left(r), style: T.cairo(s: 13.5, w: FontWeight.w800, c: Colors.white)),
                      const Spacer(),
                      const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 34),
                    ]),
                    const SizedBox(height: 6),
                    ClipRRect(borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(value: prog, minHeight: 4, color: Colors.white, backgroundColor: Colors.white24)),
                  ])),
                ])),
                Expanded(child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Align(alignment: AlignmentDirectional.centerStart, child: Text(sub.isNotEmpty ? '$title · $sub' : title,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: T.cairo(s: 15, w: FontWeight.w800))),
                )),
              ])),
            )),
          );
        },
      ),
    );
  }
}

/// بطاقة قناة (شعار + اسم)
class ChannelCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final List<Map<String, dynamic>>? playlist;
  final double size;
  const ChannelCard({super.key, required this.item, this.playlist, this.size = 64});
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: () => openItem(context, 'live', item, playlist: playlist),
        child: SizedBox(width: size + 18, child: Column(children: [
          Container(
            width: size, height: size,
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.border, width: .6)),
            child: Stack(children: [
              Positioned.fill(child: Padding(
                padding: const EdgeInsets.all(8),
                child: Img(XItem.poster(item), fit: BoxFit.contain, memW: 160,
                    fallback: const Center(child: Icon(Icons.live_tv_rounded, color: C.textDim, size: 24))),
              )),
              Positioned(bottom: 5, right: 5, child: Container(width: 7, height: 7, decoration: const BoxDecoration(shape: BoxShape.circle, color: C.live))),
            ]),
          ),
          const SizedBox(height: 5),
          Text(XItem.name(item), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: T.cairo(s: FS.xs + 1, c: C.textSec)),
        ])),
      );
}

class GoldButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool busy;
  const GoldButton({super.key, required this.label, this.icon, this.onTap, this.busy = false});
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: busy ? null : onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: onTap == null ? .5 : 1,
          child: Container(
            height: 54,
            decoration: BoxDecoration(gradient: C.playGrad, borderRadius: BorderRadius.circular(R.md),
                boxShadow: [BoxShadow(color: C.gold.withValues(alpha: .28), blurRadius: 18, offset: const Offset(0, 6))]),
            child: Center(child: busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.black))
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    if (icon != null) ...[Icon(icon, color: Colors.black, size: 22), const SizedBox(width: 8)],
                    Text(label, style: T.cairo(s: FS.lg, w: FontWeight.w900, c: Colors.black)),
                  ])),
          ),
        ),
      );
}

class GlassBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final Color color;
  final String? tip;
  const GlassBtn(this.icon, {super.key, this.onTap, this.color = C.textPri, this.tip});
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Container(
          width: 46, height: 46,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), borderRadius: BorderRadius.circular(R.md),
              border: Border.all(color: Colors.white.withValues(alpha: .25), width: .8)),
          child: Icon(icon, color: color, size: 21),
        ),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? sub;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.title, this.sub, this.action});
  @override
  Widget build(BuildContext context) => Center(child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 74, height: 74, decoration: BoxDecoration(color: C.goldBg, shape: BoxShape.circle, border: Border.all(color: C.gold.withValues(alpha: .3))),
              child: Icon(icon, color: C.gold, size: 32)),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: T.cairo(s: FS.lg, w: FontWeight.w800)),
          if (sub != null) ...[const SizedBox(height: 6), Text(sub!, textAlign: TextAlign.center, style: T.body())],
          if (action != null) ...[const SizedBox(height: 18), action!],
        ]),
      ));
}

/// هيكل تحميل لامع
class Shimmer extends StatefulWidget {
  final double w, h, r;
  const Shimmer({super.key, required this.w, required this.h, this.r = R.md});
  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Container(
          width: widget.w, height: widget.h,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.r),
            gradient: LinearGradient(
              begin: Alignment(-1 + _c.value * 2, 0), end: Alignment(1 + _c.value * 2, 0),
              colors: const [C.card, C.raised, C.card],
            ),
          ),
        ),
      );
}

/// الأقسام العلوية: مباشر · أفلام · مسلسلات (بأسلوب TOD)
class TopSectionTabs extends StatelessWidget {
  final int current;
  final void Function(int) onGo;
  const TopSectionTabs({super.key, required this.current, required this.onGo});
  static const items = [(1, 'مباشر'), (2, 'أفلام'), (3, 'مسلسلات')];

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 40,
        child: Row(children: [
          for (final (i, label) in items)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onGo(current == i ? 0 : i),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 22),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(label, style: T.cairo(s: 18, w: FontWeight.w800, c: current == i ? Colors.white : Colors.white.withValues(alpha: .78))
                      .copyWith(shadows: const [Shadow(color: Colors.black54, blurRadius: 8)])),
                  const SizedBox(height: 3),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    height: 2.5, width: current == i ? 22 : 0,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2)),
                  ),
                ]),
              ),
            ),
        ]),
      );
}

/// شريط علوي: الشعار + الأقسام
class SectionTopBar extends StatelessWidget {
  final int current;
  final void Function(int) onGo;
  final Widget? trailing;
  const SectionTopBar({super.key, required this.current, required this.onGo, this.trailing});
  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, top + 10, 16, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const BrandLogo(size: FS.xl),
          const Spacer(),
          if (trailing != null) trailing!,
        ]),
        const SizedBox(height: 8),
        TopSectionTabs(current: current, onGo: onGo),
      ]),
    );
  }
}
