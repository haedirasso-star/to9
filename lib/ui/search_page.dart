part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  البحث — في القنوات والأفلام والمسلسلات معاً (بلا حساسية للهمزات والتشكيل)
// ════════════════════════════════════════════════════════════════════
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final _q = TextEditingController();
  final _f = FocusNode();
  Timer? _deb;
  String _term = '';
  List<Map<String, dynamic>> _live = [], _movies = [], _series = [];
  int _idxKey = -1;
  final Map<String, List<String>> _norm = {};
  List<String> _recent = [];

  @override
  void initState() {
    super.initState();
    _recent = Store.p.getStringList('recent_search') ?? [];
  }

  @override
  void dispose() { _deb?.cancel(); _q.dispose(); _f.dispose(); super.dispose(); }

  void _index() {
    final k = Xt.live.length * 31 + Xt.vod.length * 7 + Xt.series.length;
    if (k == _idxKey) return;
    _idxKey = k;
    _norm['live'] = [for (final e in Xt.live) Xt.norm(XItem.name(e))];
    _norm['movie'] = [for (final e in Xt.vod) Xt.norm(XItem.name(e))];
    _norm['series'] = [for (final e in Xt.series) Xt.norm(XItem.name(e))];
  }

  void _run(String v) {
    _deb?.cancel();
    _deb = Timer(const Duration(milliseconds: 220), () {
      _index();
      final q = Xt.norm(v);
      List<Map<String, dynamic>> f(String t, List<Map<String, dynamic>> src, int max) {
        if (q.length < 2) return const [];
        final n = _norm[t] ?? const [];
        final starts = <Map<String, dynamic>>[], has = <Map<String, dynamic>>[];
        for (var i = 0; i < src.length && i < n.length; i++) {
          if (n[i].startsWith(q)) { starts.add(src[i]); } else if (n[i].contains(q)) { has.add(src[i]); }
          if (starts.length >= max) break;
        }
        return [...starts, ...has].take(max).toList();
      }
      if (!mounted) return;
      setState(() {
        _term = v.trim();
        _live = f('live', Xt.live, 30);
        _movies = f('movie', Xt.vod, 60);
        _series = f('series', Xt.series, 60);
      });
    });
  }

  void _remember() {
    final t = _q.text.trim();
    if (t.length < 2) return;
    _recent.remove(t);
    _recent.insert(0, t);
    if (_recent.length > 10) _recent = _recent.take(10).toList();
    Store.p.setStringList('recent_search', _recent);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final top = MediaQuery.of(context).padding.top;
    final pw = posterW(context);
    final none = _term.length >= 2 && _live.isEmpty && _movies.isEmpty && _series.isEmpty;
    return Column(children: [
      Padding(
        padding: EdgeInsets.fromLTRB(16, top + 12, 16, 8),
        child: TextField(
          controller: _q,
          focusNode: _f,
          onChanged: _run,
          onSubmitted: (_) => _remember(),
          textInputAction: TextInputAction.search,
          style: T.cairo(s: FS.lg),
          cursorColor: C.gold,
          decoration: InputDecoration(
            hintText: 'ابحث عن فيلم، مسلسل أو قناة',
            hintStyle: T.caption(s: FS.md + 1),
            prefixIcon: const Icon(Icons.search_rounded, color: C.textSec),
            suffixIcon: _q.text.isEmpty ? null : IconButton(onPressed: () { _q.clear(); _run(''); }, icon: const Icon(Icons.close_rounded, color: C.textSec)),
            filled: true, fillColor: C.card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide.none),
          ),
        ),
      ),
      Expanded(child: _term.length < 2
          ? ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 120), children: [
              if (_recent.isNotEmpty) ...[
                Row(children: [
                  Text('عمليات البحث الأخيرة', style: T.cairo(s: FS.lg, w: FontWeight.w800)),
                  const Spacer(),
                  TextButton(onPressed: () { setState(() => _recent = []); Store.p.remove('recent_search'); },
                      child: Text('مسح', style: T.cairo(c: C.gold))),
                ]),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final r in _recent) ActionChip(
                    label: Text(r, style: T.cairo(s: FS.md)), backgroundColor: C.card,
                    side: const BorderSide(color: C.border),
                    onPressed: () { _q.text = r; _run(r); },
                  ),
                ]),
              ] else
                const Padding(padding: EdgeInsets.only(top: 80), child: EmptyState(icon: Icons.manage_search_rounded,
                    title: 'ابحث في كل محتوى السيرفر', sub: 'القنوات والأفلام والمسلسلات معاً')),
            ])
          : none
              ? const EmptyState(icon: Icons.search_off_rounded, title: 'لا نتائج', sub: 'جرّب كلمة أخرى أو جزءاً من الاسم')
              : ListView(
                  padding: const EdgeInsets.only(bottom: 120),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    if (_live.isNotEmpty) ...[
                      SectionHdr('القنوات', sub: '${_live.length} نتيجة'),
                      SizedBox(height: 96, child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _live.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (_, i) => ChannelCard(item: _live[i], playlist: _live),
                      )),
                    ],
                    if (_movies.isNotEmpty) ...[
                      SectionHdr('الأفلام', sub: '${_movies.length} نتيجة'),
                      SizedBox(height: pw * 1.5 + 26, child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _movies.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (_, i) => PosterCard(item: _movies[i], type: 'movie', width: pw, showTitle: true, onTap: () { _remember(); openItem(context, 'movie', _movies[i]); }),
                      )),
                    ],
                    if (_series.isNotEmpty) ...[
                      SectionHdr('المسلسلات', sub: '${_series.length} نتيجة'),
                      SizedBox(height: pw * 1.5 + 26, child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _series.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (_, i) => PosterCard(item: _series[i], type: 'series', width: pw, showTitle: true, onTap: () { _remember(); openItem(context, 'series', _series[i]); }),
                      )),
                    ],
                  ],
                )),
    ]);
  }
}
