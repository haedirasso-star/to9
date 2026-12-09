part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  البث المباشر — تصنيفات + قائمة قنوات + المفضلة (التنقل بين القنوات داخل المشغّل)
// ════════════════════════════════════════════════════════════════════
class LivePage extends StatefulWidget {
  const LivePage({super.key});
  @override
  State<LivePage> createState() => _LivePageState();
}

class _LivePageState extends State<LivePage> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  String _cat = '';   // '' الكل · '*' المفضلة
  final _q = TextEditingController();

  @override
  void initState() {
    super.initState();
    Xt.rev.addListener(_on);
    Favs.rev.addListener(_on);
  }

  @override
  void dispose() {
    Xt.rev.removeListener(_on);
    Favs.rev.removeListener(_on);
    _q.dispose();
    super.dispose();
  }

  void _on() { if (mounted) setState(() {}); }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final counts = <String, int>{};
    for (final e in Xt.live) { counts.update('${e['category_id'] ?? ''}', (v) => v + 1, ifAbsent: () => 1); }
    final favs = [for (final f in Favs.mine('live')) f.$2];
    var list = _cat == '*' ? favs : _cat.isEmpty ? Xt.live : Xt.inCat('live', _cat);
    final q = Xt.norm(_q.text);
    if (q.isNotEmpty) list = list.where((e) => Xt.norm(XItem.name(e)).contains(q)).toList();
    return Column(children: [
      SectionTopBar(current: 1, onGo: Shell.go),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
        child: TextField(
          controller: _q,
          onChanged: (_) => setState(() {}),
          style: T.cairo(s: FS.md + 1),
          decoration: InputDecoration(
            hintText: 'ابحث عن قناة',
            hintStyle: T.caption(s: FS.md),
            prefixIcon: const Icon(Icons.search_rounded, color: C.textSec),
            filled: true, fillColor: C.card, isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide.none),
          ),
        ),
      ),
      SizedBox(height: 46, child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        physics: const BouncingScrollPhysics(),
        children: [
          _chip('', 'الكل', Xt.live.length),
          if (favs.isNotEmpty) _chip('*', '★ المفضلة', favs.length),
          for (final c in Xt.liveCats) if ((counts[c.id] ?? 0) > 0) _chip(c.id, c.name, counts[c.id] ?? 0),
        ],
      )),
      Expanded(child: list.isEmpty
          ? (Xt.loading && Xt.live.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : const EmptyState(icon: Icons.live_tv_outlined, title: 'لا توجد قنوات هنا'))
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 120),
              physics: const BouncingScrollPhysics(),
              itemCount: list.length,
              itemExtent: 74,
              itemBuilder: (_, i) => _tile(list[i], list),
            )),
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
          decoration: BoxDecoration(color: on ? C.gold : C.card, borderRadius: BorderRadius.circular(R.pill), border: Border.all(color: on ? C.gold : C.border)),
          child: Text('$name  $n', style: T.cairo(s: FS.md, w: FontWeight.w700, c: on ? Colors.black : C.textPri)),
        ),
      ),
    );
  }

  Widget _tile(Map<String, dynamic> ch, List<Map<String, dynamic>> from) {
    final fav = Favs.has('live', ch);
    final no = XItem.s(ch, 'num');
    return Pressable(
      onTap: () => openItem(context, 'live', ch, playlist: from),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.border, width: .5)),
        child: Row(children: [
          Container(width: 50, height: 50, padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(color: C.raised, borderRadius: BorderRadius.circular(10)),
              child: Img(XItem.poster(ch), fit: BoxFit.contain, memW: 140,
                  fallback: const Icon(Icons.live_tv_rounded, color: C.textDim))),
          const SizedBox(width: 12),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(XItem.name(ch), maxLines: 1, overflow: TextOverflow.ellipsis, style: T.cairo(s: FS.md + 1, w: FontWeight.w700)),
            Row(children: [
              Container(width: 6, height: 6, decoration: const BoxDecoration(color: C.live, shape: BoxShape.circle)),
              const SizedBox(width: 5),
              Text(no.isEmpty ? 'مباشر' : 'مباشر · $no', style: T.caption(c: C.textSec)),
            ]),
          ])),
          IconButton(
            onPressed: () => Favs.toggle('live', ch),
            icon: Icon(fav ? Icons.star_rounded : Icons.star_border_rounded, color: fav ? C.gold : C.textDim),
          ),
        ]),
      ),
    );
  }
}
