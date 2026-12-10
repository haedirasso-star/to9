part of '../../main.dart';

// ════════════════════════════════════════════════════════════════════
//  📤 رفع فيديوهات الريلز من التطبيق (v3.6) — لمن منحته الإدارة الصلاحية
//
//  الإدارة ← «صلاحيات الرفع» ← تضيف بريد أي أدمن أو مستخدم.
//  الفيديو يُرفع مباشرة إلى Cloudflare R2 (رابط موقّع مؤقت من دالة push)
//  ⇐ يُضغط تلقائياً على GitHub (540p) ⇐ يظهر في الريلز.
//  فيديوهات «الرافعين» تنتظر موافقة الأدمن ما لم يُمنح «نشر مباشر».
// ════════════════════════════════════════════════════════════════════
class StaffRole {
  StaffRole._();
  static String _role = '', _email = '';
  static bool _upload = false;
  static DateTime? _at;

  /// '' · 'uploader' · 'admin'
  static Future<bool> canUpload() async {
    final u = AuthService.currentUser;
    if (u == null) return false;
    final email = (u.email ?? '').toLowerCase();
    if (_at != null && _email == email && DateTime.now().difference(_at!).inMinutes < 30) return _upload;
    try {
      final p = await SPref.i;
      final cached = p.getString('staff_role_v1') ?? '';
      final at = p.getInt('staff_role_at_v1') ?? 0;
      if (cached.startsWith('$email|') && DateTime.now().millisecondsSinceEpoch - at < 6 * 3600 * 1000) {
        final parts = cached.split('|');
        _email = email; _role = parts.length > 1 ? parts[1] : ''; _upload = parts.length > 2 && parts[2] == '1';
        _at = DateTime.now();
        return _upload;
      }
      final r = await Engage.call('me_role');
      _email = email; _role = '${r['role'] ?? ''}'; _upload = r['upload'] == true;
      _at = DateTime.now();
      await p.setString('staff_role_v1', '$email|$_role|${_upload ? 1 : 0}');
      await p.setInt('staff_role_at_v1', DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
    return _upload;
  }

  static bool get isAdmin => _role == 'admin';
}

class StaffGate extends StatelessWidget {
  final Widget child;
  const StaffGate({super.key, required this.child});
  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: StaffRole.canUpload(),
    builder: (_, s) => !kPlayer && s.data == true ? child : const SizedBox.shrink(),
  );
}

class UploadReelsPage extends StatefulWidget {
  const UploadReelsPage({super.key});
  @override State<UploadReelsPage> createState() => _UploadReelsPageState();
}

class _UploadReelsPageState extends State<UploadReelsPage> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true, _auto = false;
  String _err = '';
  double? _progress;          // رفع جارٍ
  String _stage = '';
  Timer? _poll;

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _poll?.cancel(); super.dispose(); }

  Future<void> _load() async {
    try {
      final r = await Engage.call('media_mine');
      final l = r['items'];
      _items = [for (final e in (l is List ? l : const [])) if (e is Map) Map<String, dynamic>.from(e)];
      _auto = r['auto'] == true;
      _err = '';
    } catch (e) { _err = '$e'; }
    if (!mounted) return;
    setState(() => _loading = false);
    _poll?.cancel();
    if (_items.any((e) => e['status'] == 'encoding' || e['status'] == 'uploading')) {
      _poll = Timer(const Duration(seconds: 8), _load);
    }
  }

  Future<void> _pick() async {
    final x = await ImagePicker().pickVideo(source: ImageSource.gallery, maxDuration: const Duration(minutes: 5));
    if (x == null || !mounted) return;
    final f = io.File(x.path);
    final size = await f.length();
    if (size > 600 * 1024 * 1024) { _snack('الفيديو أكبر من 600MB'); return; }
    if (!mounted) return;
    final meta = await showModalBottomSheet<Map<String, String>>(
      context: context, isScrollControlled: true, backgroundColor: const Color(0xFF141417),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => const _ReelMetaSheet(),
    );
    if (meta == null || !mounted) return;
    final ext = x.path.contains('.') ? x.path.split('.').last.toLowerCase() : 'mp4';
    setState(() { _progress = 0; _stage = 'تجهيز الرفع…'; });
    try {
      final init = await Engage.call('media_init', {...meta, 'ext': ext, 'size': size});
      final id = '${init['id']}', url = '${init['url']}';
      if (mounted) setState(() => _stage = 'جارٍ الرفع…');
      await Dio(BaseOptions(connectTimeout: const Duration(seconds: 20), sendTimeout: const Duration(minutes: 30),
          receiveTimeout: const Duration(minutes: 2))).put(url,
        data: f.openRead(),
        options: Options(headers: {
          Headers.contentLengthHeader: size,
          Headers.contentTypeHeader: ext == 'mov' ? 'video/quicktime' : 'video/$ext',
        }),
        onSendProgress: (a, b) { if (mounted && b > 0) setState(() => _progress = a / b); },
      );
      if (mounted) setState(() { _progress = null; _stage = 'جارٍ الضغط…'; });
      await Engage.call('media_done', {'id': id});
      _snack(_auto ? 'تم الرفع ✓ يُضغط الآن ويظهر خلال دقائق' : 'تم الرفع ✓ سيظهر بعد موافقة الإدارة');
    } catch (e) {
      _snack('تعذّر الرفع: $e');
    }
    if (!mounted) return;
    setState(() { _progress = null; _stage = ''; });
    _load();
  }

  Future<void> _delete(Map<String, dynamic> r) async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      backgroundColor: const Color(0xFF1A1A1E),
      title: Text('حذف الفيديو؟', style: T.cairo(s: FS.lg, w: FontWeight.w800, c: Colors.white)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف', style: TextStyle(color: Colors.redAccent))),
      ],
    ));
    if (ok != true) return;
    try { await Engage.call('media_delete', {'id': r['id']}); } catch (e) { _snack('$e'); }
    _load();
  }

  void _snack(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t, style: T.cairo(s: FS.sm, c: Colors.white))));
  }

  (String, Color) _status(Map<String, dynamic> r) {
    switch ('${r['status']}') {
      case 'uploading': return ('لم يكتمل الرفع', Colors.orangeAccent);
      case 'encoding': return ('يُضغط…', Colors.lightBlueAccent);
      case 'failed': return ('فشل: ${r['error'] ?? ''}', Colors.redAccent);
    }
    if (r['approved'] == false) return ('بانتظار موافقة الإدارة', C.gold);
    if (r['active'] == false) return ('مخفي', Colors.white38);
    return ('منشور · ${r['views'] ?? 0} مشاهدة', C.green);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white,
            title: Text('فيديوهاتي في الريلز', style: T.cairo(s: FS.lg, w: FontWeight.w800, c: Colors.white))),
        floatingActionButton: _progress != null || _stage.isNotEmpty ? null : FloatingActionButton.extended(
          backgroundColor: C.gold, foregroundColor: Colors.black, onPressed: _pick,
          icon: const Icon(Icons.video_call_rounded),
          label: Text('رفع فيديو', style: T.cairo(s: FS.md, w: FontWeight.w900, c: Colors.black)),
        ),
        body: RefreshIndicator(
          color: C.gold,
          onRefresh: _load,
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 120), children: [
            if (_stage.isNotEmpty) Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xFF15120A), borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: C.gold.withOpacity(0.4))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_progress == null ? _stage : '$_stage ${(_progress! * 100).toStringAsFixed(0)}%',
                    style: T.cairo(s: FS.md, w: FontWeight.w800, c: Colors.white)),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: _progress, color: C.gold, backgroundColor: Colors.white12),
                const SizedBox(height: 6),
                Text('لا تغلق التطبيق حتى يكتمل الرفع', style: T.cairo(s: 11.5, c: Colors.white54)),
              ]),
            ),
            Text('عمودي 9:16 · أقل من دقيقة يفضَّل · يُضغط تلقائياً لتوفير بيانات المشاهدين',
                style: T.cairo(s: FS.sm, c: Colors.white54)),
            const SizedBox(height: 12),
            if (_loading) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: C.gold))),
            if (!_loading && _err.isNotEmpty) Text(_err, style: T.cairo(s: FS.sm, c: Colors.redAccent)),
            if (!_loading && _items.isEmpty && _err.isEmpty)
              Padding(padding: const EdgeInsets.all(40), child: Center(child: Text('لم ترفع أي فيديو بعد',
                  style: T.cairo(s: FS.md, c: Colors.white54)))),
            for (final r in _items) Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(color: const Color(0xFF141417), borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                ClipRRect(
                  borderRadius: const BorderRadiusDirectional.horizontal(start: Radius.circular(14)),
                  child: SizedBox(width: 70, height: 110, child: '${r['poster'] ?? ''}'.startsWith('http')
                      ? CachedNetworkImage(imageUrl: '${r['poster']}', fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => const ColoredBox(color: Colors.white10))
                      : const ColoredBox(color: Colors.white10, child: Icon(Icons.movie_rounded, color: Colors.white24))),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: T.cairo(s: FS.md, w: FontWeight.w800, c: Colors.white)),
                  const SizedBox(height: 4),
                  Builder(builder: (_) {
                    final (t, c) = _status(r);
                    return Text(t, maxLines: 2, style: T.cairo(s: 12, w: FontWeight.w700, c: c));
                  }),
                  // ★ v3.9: أرقام دقيقة لكل فيديو (مشاهدات · وصول فريد · إعجابات · ضغطات · مشاركات)
                  if (r['ready'] == true) Padding(padding: const EdgeInsets.only(top: 4), child: Text(
                      '👁 ${fmtN((r['views'] as num?) ?? 0)} · 👤 ${fmtN((r['uniq'] as num?) ?? 0)} · ❤ ${fmtN((r['likes'] as num?) ?? 0)}'
                      ' · 🔗 ${fmtN((r['clicks'] as num?) ?? 0)} · ↗ ${fmtN((r['shares'] as num?) ?? 0)}',
                      style: T.cairo(s: 11.5, c: Colors.white60))),
                ])),
                if (r['ready'] == true && '${r['kind']}' != 'ad' && ((r['cid'] as num?) ?? 0) == 0) IconButton(
                  tooltip: 'روّج هذا الفيديو',
                  icon: const Icon(Icons.rocket_launch_rounded, color: C.gold),
                  onPressed: () async {
                    try { if (AdsApi.rates == null) await AdsApi.loadRates(); } catch (_) {}
                    if (!context.mounted) return;
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AdCreatePage(boost: r)));
                    _load();
                  }),
                IconButton(icon: const Icon(Icons.delete_outline_rounded, color: Colors.white38), onPressed: () => _delete(r)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _ReelMetaSheet extends StatefulWidget {
  const _ReelMetaSheet();
  @override State<_ReelMetaSheet> createState() => _ReelMetaSheetState();
}

class _ReelMetaSheetState extends State<_ReelMetaSheet> {
  final _t = TextEditingController(), _d = TextEditingController(), _g = TextEditingController(),
      _l = TextEditingController(), _ll = TextEditingController();

  @override
  void dispose() { for (final c in [_t, _d, _g, _l, _ll]) { c.dispose(); } super.dispose(); }

  Widget _f(TextEditingController c, String label, {int lines = 1, String hint = ''}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: c, maxLines: lines, style: T.cairo(s: FS.md, c: Colors.white),
      decoration: InputDecoration(labelText: label, hintText: hint, filled: true, fillColor: Colors.white.withOpacity(0.05),
          labelStyle: T.cairo(s: FS.sm, c: Colors.white60), hintStyle: T.cairo(s: FS.sm, c: Colors.white30),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
    ),
  );

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('بيانات الفيديو', style: T.cairo(s: FS.lg, w: FontWeight.w900, c: Colors.white)),
        const SizedBox(height: 12),
        _f(_t, 'العنوان *'),
        _f(_d, 'الوصف', lines: 3),
        _f(_g, 'الوسوم', hint: 'مثل: كوميدي، ريال مدريد، أفلام'),
        _f(_l, 'رابط (اختياري)', hint: 'https://…'),
        _f(_ll, 'نص زر الرابط', hint: 'شاهد الآن'),
        const SizedBox(height: 4),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: C.gold, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          onPressed: () {
            if (_t.text.trim().isEmpty) return;
            Navigator.pop(context, {'title': _t.text.trim(), 'desc': _d.text.trim(), 'tags': _g.text.trim(),
              'link': _l.text.trim(), 'link_label': _ll.text.trim()});
          },
          child: Text('ارفع الفيديو', style: T.cairo(s: FS.md, w: FontWeight.w900, c: Colors.black)),
        ),
      ])),
    ),
  );
}
