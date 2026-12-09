part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  الأفلام / المسلسلات — تصنيفات علوية + شبكة بوسترات + ترتيب
// ════════════════════════════════════════════════════════════════════
class BrowsePage extends StatefulWidget {
  final String type;   // movie | series
  const BrowsePage({super.key, required this.type});
  @override
  State<BrowsePage> createState() => _BrowsePageState();
}

class _BrowsePageState extends State<BrowsePage> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  String _cat = '';
  String _sort = 'new';

  @override
  void initState() { super.initState(); Xt.rev.addListener(_on); }
  @override
  void dispose() { Xt.rev.removeListener(_on); super.dispose(); }
  void _on() { if (mounted) setState(() {}); }

  List<XCat> get _cats => widget.type == 'series' ? Xt.seriesCats : Xt.vodCats;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final all = Xt.listOf(widget.type);
    final counts = <String, int>{};
    for (final e in all) { counts.update('${e['category_id'] ?? ''}', (v) => v + 1, ifAbsent: () => 1); }
    final cats = _cats.where((c) => (counts[c.id] ?? 0) > 0).toList();
    var items = _cat.isEmpty ? all : Xt.inCat(widget.type, _cat);
    items = sortItems(items, _sort);
    return Column(children: [
      SectionTopBar(current: widget.type == 'series' ? 3 : 2, onGo: Shell.go, trailing: _sortBtn()),
      SizedBox(height: 46, child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        physics: const BouncingScrollPhysics(),
        children: [
          _chip('', 'الكل', all.length),
          for (final c in cats) _chip(c.id, c.name, counts[c.id] ?? 0),
        ],
      )),
      Expanded(child: items.isEmpty
          ? (Xt.loading
              ? const Center(child: CircularProgressIndicator())
              : EmptyState(icon: widget.type == 'series' ? Icons.tv_off_rounded : Icons.movie_filter_outlined,
                  title: widget.type == 'series' ? 'لا توجد مسلسلات في هذا السيرفر' : 'لا توجد أفلام في هذا السيرفر'))
          : ItemsGrid(items: items, type: widget.type)),
    ]);
  }

  Widget _chip(String id, String name, int n) {
    final on = _cat == id;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Pressable(
        onTap: () => setState(() => _cat = id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? C.gold : C.card,
            borderRadius: BorderRadius.circular(R.pill),
            border: Border.all(color: on ? C.gold : C.border),
          ),
          child: Text('$name  $n', style: T.cairo(s: FS.md, w: FontWeight.w700, c: on ? Colors.black : C.textPri)),
        ),
      ),
    );
  }

  Widget _sortBtn() => PopupMenuButton<String>(
        color: C.raised,
        initialValue: _sort,
        onSelected: (v) => setState(() => _sort = v),
        icon: const Icon(Icons.sort_rounded, color: Colors.white),
        itemBuilder: (_) => [
          for (final (k, t) in const [('new', 'الأحدث'), ('top', 'الأعلى تقييماً'), ('az', 'أبجدياً')])
            PopupMenuItem(value: k, child: Text(t, style: T.cairo(c: _sort == k ? C.gold : C.textPri))),
        ],
      );
}

List<Map<String, dynamic>> sortItems(List<Map<String, dynamic>> l, String sort) {
  if (sort == 'new') return l;
  final out = List<Map<String, dynamic>>.from(l);
  if (sort == 'top') out.sort((a, b) => XItem.rating(b).compareTo(XItem.rating(a)));
  if (sort == 'az') out.sort((a, b) => XItem.name(a).compareTo(XItem.name(b)));
  return out;
}

/// شبكة بوسترات (3 أعمدة على الهاتف، أكثر على الآيباد)
class ItemsGrid extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  final String type;
  final EdgeInsets padding;
  const ItemsGrid({super.key, required this.items, required this.type, this.padding = const EdgeInsets.fromLTRB(12, 6, 12, 120)});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, bc) {
        final cols = math.max(3, (bc.maxWidth / 150).floor());
        final w = (bc.maxWidth - padding.horizontal - (cols - 1) * 10) / cols;
        return GridView.builder(
          padding: padding,
          physics: const BouncingScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, crossAxisSpacing: 10, mainAxisSpacing: 14,
              childAspectRatio: w / (w * 1.5 + 26)),
          itemCount: items.length,
          itemBuilder: (_, i) => PosterCard(item: items[i], type: type, width: w, showTitle: true),
        );
      });
}

class GridPage extends StatelessWidget {
  final String title, type;
  final List<Map<String, dynamic>> items;
  const GridPage({super.key, required this.title, required this.type, required this.items});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ItemsGrid(items: items, type: type, padding: const EdgeInsets.fromLTRB(12, 6, 12, 40)),
      );
}
