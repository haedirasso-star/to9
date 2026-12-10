part of '../../main.dart';

// ════════════════════════════════════════════════════════════════════
//  📢 «أعلن معنا» — v3.9.2 تصميم أبيض/أسود مرتب بلمسات تيك توك ويوتيوب
//
//  الصفحة الرئيسية  ⇐ الجمهور · كيف يعمل · الأسعار · «ابدأ حملتك»
//  إنشاء حملة      ⇐ 4 خطوات واضحة: الميزانية ← الإعلان ← الزر والجمهور ← المراجعة
//  الدفع           ⇐ بأسلوب التطبيقات البنكية: ملخص الطلب · نسخ الرقم · صورة التحويل · تأكيد
//  إعلاناتي        ⇐ الحالة والأرقام الدقيقة يوماً بيوم (للمعلن فقط)
//  المكان (ريلز/مشغّل/عام) تحدده الإدارة عند الموافقة، والإعلان يظهر للجميع فور الموافقة.
// ════════════════════════════════════════════════════════════════════
const _aBg = Color(0xFF000000);
const _aCard = Color(0xFF0F0F11);
const _aLine = Color(0xFF222226);
const _aMute = Color(0x99FFFFFF);
const _aDim = Color(0x55FFFFFF);

void _adToast(BuildContext ctx, String m, {bool err = false}) {
  ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: err ? const Color(0xFF3A1214) : const Color(0xFF1C1C21),
    content: Text(m, textDirection: TextDirection.rtl, style: T.cairo(s: 13, c: Colors.white, w: FontWeight.w700)),
  ));
}

AppBar _aBar(String t, {List<Widget>? actions}) => AppBar(
  backgroundColor: _aBg, foregroundColor: Colors.white, elevation: 0, scrolledUnderElevation: 0, centerTitle: true,
  title: Text(t, style: T.cairo(s: 17, w: FontWeight.w900, c: Colors.white)), actions: actions,
  bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider(height: 1, thickness: 1, color: _aLine)),
);

Widget _aTitle(String t, {String? sub}) => Padding(
  padding: const EdgeInsets.fromLTRB(2, 22, 2, 10),
  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(t, style: T.cairo(s: 16, w: FontWeight.w900, c: Colors.white)),
    if (sub != null) Text(sub, style: T.cairo(s: 12.5, c: _aMute, h: 1.5)),
  ]),
);

Widget _aBox({required Widget child, EdgeInsets pad = const EdgeInsets.all(16), Color? border}) => Container(
  padding: pad,
  decoration: BoxDecoration(color: _aCard, borderRadius: BorderRadius.circular(18), border: Border.all(color: border ?? _aLine)),
  child: child,
);

/// زر أساسي بأسلوب تيك توك: أبيض كامل العرض بحواف دائرية
Widget _aPrimary(String label, VoidCallback? onTap, {IconData? icon, bool busy = false, double h = 52}) => SizedBox(
  height: h, width: double.infinity,
  child: FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: Colors.white, foregroundColor: Colors.black,
      disabledBackgroundColor: const Color(0xFF1C1C1F), disabledForegroundColor: Colors.white30,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(h / 2)),
    ),
    onPressed: busy ? null : onTap,
    child: busy
        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.black))
        : Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 19), const SizedBox(width: 8)],
            Text(label, style: T.cairo(s: 15, w: FontWeight.w900, c: onTap == null ? Colors.white30 : Colors.black)),
          ]),
  ),
);

/// زر ثانوي: إطار رمادي (مثل أزرار يوتيوب)
Widget _aSecondary(String label, VoidCallback? onTap, {IconData? icon, double h = 48}) => SizedBox(
  height: h, width: double.infinity,
  child: OutlinedButton(
    style: OutlinedButton.styleFrom(
      foregroundColor: Colors.white, side: const BorderSide(color: Color(0xFF34343A)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(h / 2)),
    ),
    onPressed: onTap,
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
      Text(label, style: T.cairo(s: 14, w: FontWeight.w800, c: Colors.white)),
    ]),
  ),
);

/// شريحة اختيار (المختار = أبيض)
Widget _aChip(String label, bool on, VoidCallback f, {IconData? icon}) => GestureDetector(
  onTap: () { HapticFeedback.selectionClick(); f(); },
  child: AnimatedContainer(
    duration: const Duration(milliseconds: 150),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
    decoration: BoxDecoration(
      color: on ? Colors.white : _aCard, borderRadius: BorderRadius.circular(22),
      border: Border.all(color: on ? Colors.white : _aLine)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      if (icon != null) ...[Icon(icon, size: 16, color: on ? Colors.black : Colors.white70), const SizedBox(width: 6)],
      Text(label, style: T.cairo(s: 13, w: FontWeight.w800, c: on ? Colors.black : Colors.white)),
    ]),
  ),
);

Widget _aField(TextEditingController c, String label, {String? hint, int lines = 1, int? max, TextInputType? kb, bool ltr = false,
    ValueChanged<String>? onChanged}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: TextField(
    controller: c, maxLines: lines, maxLength: max, keyboardType: kb, onChanged: onChanged,
    textDirection: ltr ? TextDirection.ltr : null,
    style: T.cairo(s: 14.5, c: Colors.white, w: FontWeight.w600),
    cursorColor: Colors.white,
    decoration: InputDecoration(
      labelText: label, hintText: hint, counterText: '',
      labelStyle: T.cairo(s: 13, c: _aMute), hintStyle: T.cairo(s: 12.5, c: _aDim),
      floatingLabelStyle: T.cairo(s: 13, c: Colors.white),
      filled: true, fillColor: _aCard,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _aLine)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _aLine)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Colors.white, width: 1.3)),
    ),
  ),
);

Widget _aRow(String k, String v, {bool strong = false, bool ltr = false}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 7),
  child: Row(children: [
    Text(k, style: T.cairo(s: 13, c: _aMute)),
    const SizedBox(width: 12),
    Expanded(child: Text(v, textAlign: TextAlign.end, textDirection: ltr ? TextDirection.ltr : null, maxLines: 2, overflow: TextOverflow.ellipsis,
        style: T.cairo(s: strong ? 15 : 13.5, w: strong ? FontWeight.w900 : FontWeight.w700, c: Colors.white))),
  ]),
);

/// يتأكد من تسجيل الدخول (الإعلان مرتبط بحساب المعلن وتقاريره)
Future<bool> _adEnsureLogin(BuildContext context) async {
  if (FirebaseAuth.instance.currentUser != null) return true;
  final ok = await showModalBottomSheet<bool>(
    context: context, backgroundColor: _aCard,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => Directionality(textDirection: TextDirection.rtl, child: SafeArea(child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('سجّل الدخول لتعلن معنا', style: T.cairo(s: 18, w: FontWeight.w900, c: Colors.white)),
        const SizedBox(height: 4),
        Text('حسابك يحفظ حملاتك وتقاريرها ووصولاتك', textAlign: TextAlign.center, style: T.cairo(s: 13, c: _aMute)),
        const SizedBox(height: 18),
        _aPrimary('المتابعة بحساب Google', () async {
          final r = await AuthService.signInGoogle();
          if (!c.mounted) return;
          if (r.ok) { Navigator.pop(c, true); } else { _adToast(c, r.msg, err: true); }
        }, icon: FontAwesomeIcons.google),
      ]),
    ))),
  );
  return ok == true;
}

// ════════════════════════════════════════════════════════════════════
//  الصفحة الرئيسية للمعلن
// ════════════════════════════════════════════════════════════════════
class AdvertisePage extends StatefulWidget {
  const AdvertisePage({super.key});
  @override State<AdvertisePage> createState() => _AdvertisePageState();
}

class _AdvertisePageState extends State<AdvertisePage> {
  AdRates? _r;
  String _err = '';
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _err = ''; });
    if (FirebaseAuth.instance.currentUser == null) { setState(() => _loading = false); return; }
    try { _r = await AdsApi.loadRates(); } catch (e) { _err = '$e'; }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _go(Widget page) async {
    if (!await _adEnsureLogin(context)) return;
    if (_r == null) await _load();
    if (!mounted || _r == null) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    final a = AdsApi.audience;
    final vd = (a['views_day'] as num?)?.toInt() ?? 0, rd = (a['reach_day'] as num?)?.toInt() ?? 0;
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      backgroundColor: _aBg,
      appBar: _aBar('أعلن معنا', actions: [
        IconButton(tooltip: 'إعلاناتي', icon: const Icon(Icons.insights_rounded), onPressed: () => _go(const MyAdsPage())),
      ]),
      body: RefreshIndicator(
        color: Colors.black, backgroundColor: Colors.white, onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 18, 18, 130), children: [
          Text('اعرض نشاطك\nأمام جمهور TOTV+', style: T.cairo(s: 28, w: FontWeight.w900, c: Colors.white, h: 1.25)),
          const SizedBox(height: 10),
          Text('فيديو قصير مع زر «اطلب الآن» أو رابط موقعك، يظهر بين الريلز وقبل الأفلام والمباريات. '
              'تدفع فقط مقابل المشاهدات الحقيقية أو الضغطات، وتتابع أرقامك يوماً بيوم.',
              style: T.cairo(s: 14, c: _aMute, h: 1.7)),
          const SizedBox(height: 18),
          Row(children: [
            _stat(vd > 0 ? fmtN(vd) : '—', 'مشاهدة يومياً'),
            const SizedBox(width: 8),
            _stat(rd > 0 ? fmtN(rd) : '—', 'شخص يومياً'),
            const SizedBox(width: 8),
            _stat(r == null ? '—' : fmtN(r.cpm('reels')), 'د.ع لكل 1000'),
          ]),
          if (r != null && AdsApi.first && r.bonusFirst > 0) Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _aBox(pad: const EdgeInsets.all(14), child: Row(children: [
              const Icon(Icons.card_giftcard_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(child: Text('هدية أول حملة: +${r.bonusFirst}% مشاهدات مجانية', style: T.cairo(s: 13.5, w: FontWeight.w800, c: Colors.white))),
            ])),
          ),
          if (_loading) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)))
          else if (FirebaseAuth.instance.currentUser == null) Padding(padding: const EdgeInsets.only(top: 18),
              child: _aPrimary('سجّل الدخول للمتابعة', () async { if (await _adEnsureLogin(context)) _load(); }))
          else if (_err.isNotEmpty) Padding(padding: const EdgeInsets.all(20),
              child: Text(_err, textAlign: TextAlign.center, style: T.cairo(s: 13, c: Colors.redAccent)))
          else if (r != null) ...[
            if (!r.enabled) Padding(padding: const EdgeInsets.only(top: 12), child: _aBox(child:
                Text('استقبال الإعلانات الجديدة متوقف مؤقتاً — يمكنك متابعة حملاتك', style: T.cairo(s: 13, w: FontWeight.w700, c: Colors.white)))),
            _aTitle('كيف يعمل'),
            _aBox(pad: const EdgeInsets.fromLTRB(16, 8, 16, 8), child: Column(children: [
              for (final (i, t, d) in [
                (1, 'صمّم إعلانك', 'الميزانية · الفيديو · زر الإجراء'),
                (2, 'ادفع بسهولة', 'تحويل وصورة الحوالة — وصل رسمي فوراً'),
                (3, 'نراجعه ونختار أفضل مكان', 'الريلز أو قبل الأفلام والمباريات'),
                (4, 'يظهر للجميع وتتابع النتائج', 'مشاهدات · وصول · ضغطات · المصروف'),
              ]) Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Row(children: [
                  Container(width: 30, height: 30, alignment: Alignment.center,
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white54)),
                      child: Text('$i', style: T.cairo(s: 13, w: FontWeight.w900, c: Colors.white))),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t, style: T.cairo(s: 14, w: FontWeight.w800, c: Colors.white)),
                    Text(d, style: T.cairo(s: 12, c: _aMute)),
                  ])),
                ]),
              ),
            ])),
            _aTitle('الأسعار', sub: 'لكل 1000 مشاهدة حقيقية (3 ثوانٍ فأكثر) أو لكل ضغطة على زرك'),
            _aBox(pad: const EdgeInsets.fromLTRB(16, 6, 16, 6), child: Column(children: [
              _priceRow('ريلز ممول', r.cpm('reels'), r.cpc('reels')),
              const Divider(color: _aLine, height: 1),
              _priceRow('إعلان عام (ريلز + مشغّل)', r.cpm('both'), r.cpc('both')),
              const Divider(color: _aLine, height: 1),
              _priceRow('قبل الأفلام والقنوات', r.cpm('player'), r.cpc('player')),
            ])),
            const SizedBox(height: 8),
            Text('أقل ميزانية ${fmtIqd(r.minBudget)} · نختار المكان الأنسب لإعلانك عند مراجعته', style: T.cairo(s: 12, c: _aDim)),
            _aTitle('سياسة الإعلانات'),
            Text('لا نقبل: القمار والمراهنات · المحتوى الجنسي · الأدوية غير المرخّصة · الاحتيال والربح السريع · '
                'الإعلانات السياسية · خدمات IPTV المنافسة.', style: T.cairo(s: 12.5, c: _aMute, h: 1.7)),
          ],
        ]),
      ),
      bottomNavigationBar: r == null ? null : SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
        child: _aPrimary('ابدأ حملتك', r.enabled ? () => _go(const AdCreatePage()) : null, icon: Icons.add_rounded, h: 54),
      )),
    ));
  }

  Widget _priceRow(String t, int cpm, int cpc) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 11),
    child: Row(children: [
      Expanded(child: Text(t, style: T.cairo(s: 13.5, w: FontWeight.w800, c: Colors.white))),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(fmtIqd(cpm), style: T.cairo(s: 14, w: FontWeight.w900, c: Colors.white)),
        Text('أو ${fmtIqd(cpc)} للضغطة', style: T.cairo(s: 11, c: _aDim)),
      ]),
    ]),
  );

  Widget _stat(String v, String l) => Expanded(child: Container(
    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
    decoration: BoxDecoration(color: _aCard, borderRadius: BorderRadius.circular(16), border: Border.all(color: _aLine)),
    child: Column(children: [
      Text(v, maxLines: 1, style: T.cairo(s: 18, w: FontWeight.w900, c: Colors.white)),
      Text(l, style: T.cairo(s: 10.5, c: _aMute)),
    ]),
  ));
}

// ════════════════════════════════════════════════════════════════════
//  إنشاء حملة — 4 خطوات
// ════════════════════════════════════════════════════════════════════
class AdCreatePage extends StatefulWidget {
  /// ترويج فيديو موجود (لأصحاب صلاحية الرفع) بدل رفع فيديو جديد
  final Map<String, dynamic>? boost;
  const AdCreatePage({super.key, this.boost});
  @override State<AdCreatePage> createState() => _AdCreatePageState();
}

class _AdCreatePageState extends State<AdCreatePage> {
  AdRates get r => AdsApi.rates ?? const AdRates({});
  int _step = 0;
  String _obj = 'views', _aud = 'all', _cta = 'order';
  int _budget = 0, _days = 7;
  final Set<String> _interests = {};
  final _title = TextEditingController(), _desc = TextEditingController(), _brand = TextEditingController();
  final _ctaVal = TextEditingController(), _ctaLabel = TextEditingController();
  final _name = TextEditingController(), _phone = TextEditingController();
  final _budgetCtl = TextEditingController();
  XFile? _video;
  int _videoSize = 0, _videoSec = 0;
  VideoPlayerController? _prev;
  bool _agree = false, _busy = false;
  double? _progress;
  String _stage = '';

  static const _steps = ['الميزانية', 'الإعلان', 'الزر والجمهور', 'المراجعة'];

  @override
  void initState() {
    super.initState();
    _budget = r.packages.isNotEmpty ? ((r.packages.first['budget'] as num?)?.toInt() ?? r.minBudget) : r.minBudget;
    if (_budget < r.minBudget) _budget = r.minBudget;
    _budgetCtl.text = '$_budget';
    _name.text = (FirebaseAuth.instance.currentUser?.displayName ?? '').trim();
    final b = widget.boost;
    if (b != null) { _title.text = '${b['title'] ?? ''}'; _desc.text = '${b['desc'] ?? ''}'; }
  }

  @override
  void dispose() {
    for (final c in [_title, _desc, _brand, _ctaVal, _ctaLabel, _name, _phone, _budgetCtl]) { c.dispose(); }
    _prev?.dispose();
    super.dispose();
  }

  int get _bonus => AdsApi.first ? r.bonusFirst : 0;
  int get _estimate => r.estimate('both', _obj, _budget, _bonus);
  int get _price => _obj == 'clicks' ? r.cpc('both') : r.cpm('both');

  Future<void> _pickVideo() async {
    final x = await ImagePicker().pickVideo(source: ImageSource.gallery, maxDuration: Duration(seconds: r.maxLen));
    if (x == null || !mounted) return;
    final f = io.File(x.path);
    final size = await f.length();
    if (size > 300 * 1024 * 1024) { if (mounted) _adToast(context, 'الفيديو أكبر من 300MB', err: true); return; }
    final c = VideoPlayerController.file(f);
    try { await c.initialize(); } catch (_) {}
    final sec = c.value.duration.inSeconds;
    if (sec > r.maxLen + 1) {
      await c.dispose();
      if (mounted) _adToast(context, 'أقصى طول للإعلان ${r.maxLen} ثانية — قصّ الفيديو ثم أعد اختياره', err: true);
      return;
    }
    await _prev?.dispose();
    c.setLooping(true); c.setVolume(0); c.play();
    if (!mounted) { c.dispose(); return; }
    setState(() { _video = x; _videoSize = size; _videoSec = sec; _prev = c; });
  }

  String? _check(int step) {
    if (step == 0) {
      if (_budget < r.minBudget) return 'أقل ميزانية ${fmtIqd(r.minBudget)}';
      if (_budget > r.maxBudget) return 'أعلى ميزانية ${fmtIqd(r.maxBudget)}';
    }
    if (step == 1) {
      if (widget.boost == null && _video == null) return 'اختر فيديو الإعلان';
      if (_title.text.trim().length < 3) return 'اكتب عنوان الإعلان';
    }
    if (step == 2) {
      if (_cta.isNotEmpty && _ctaVal.text.trim().isEmpty) return 'اكتب ${AdCta.of(_cta)?.phone == true ? 'رقم الهاتف' : 'الرابط'} لزر الإعلان';
      if (_obj == 'clicks' && _cta.isEmpty) return 'الدفع بالضغطة يحتاج زر إجراء';
      if (_phone.text.replaceAll(RegExp(r'\D'), '').length < 9) return 'اكتب رقم هاتف للتواصل معك';
    }
    if (step == 3 && !_agree) return 'وافق على سياسة الإعلانات';
    return null;
  }

  void _next() {
    final e = _check(_step);
    if (e != null) { _adToast(context, e, err: true); return; }
    HapticFeedback.selectionClick();
    if (_step < 3) { setState(() => _step++); } else { _submit(); }
  }

  Future<void> _submit() async {
    for (int i = 0; i < 4; i++) { final e = _check(i); if (e != null) { setState(() => _step = i); _adToast(context, e, err: true); return; } }
    setState(() { _busy = true; _stage = 'تجهيز الحملة…'; _progress = null; });
    try {
      final ext = _video == null ? 'mp4' : (_video!.path.contains('.') ? _video!.path.split('.').last.toLowerCase() : 'mp4');
      final res = await Engage.call('ad_create', {
        'objective': _obj, 'budget': _budget, 'aud': _aud, 'interests': _interests.join(','), 'days': _days,
        'cta': _cta, 'cta_value': _ctaVal.text.trim(), 'link_label': _ctaLabel.text.trim(),
        'title': _title.text.trim(), 'desc': _desc.text.trim(), 'brand': _brand.text.trim(),
        'name': _name.text.trim(), 'phone': _phone.text.trim(),
        if (widget.boost != null) 'reel_id': widget.boost!['id'] else ...{'ext': ext, 'size': _videoSize},
      });
      final cid = (res['cid'] as num?)?.toInt() ?? 0;
      if (widget.boost == null) {
        final url = '${res['url']}';
        if (mounted) setState(() { _stage = 'رفع الفيديو'; _progress = 0; });
        _prev?.pause();
        await Dio(BaseOptions(connectTimeout: const Duration(seconds: 20), sendTimeout: const Duration(minutes: 30),
            receiveTimeout: const Duration(minutes: 2))).put(url,
          data: io.File(_video!.path).openRead(),
          options: Options(headers: {
            Headers.contentLengthHeader: _videoSize,
            Headers.contentTypeHeader: ext == 'mov' ? 'video/quicktime' : 'video/$ext',
          }),
          onSendProgress: (a, b) { if (mounted && b > 0) setState(() => _progress = a / b); },
        );
        if (mounted) setState(() { _stage = 'تجهيز الفيديو…'; _progress = null; });
        await Engage.call('ad_done', {'cid': cid});
      }
      if (!mounted) return;
      AdsApi.first = false;
      final camp = <String, dynamic>{'id': cid, 'code': '${res['code'] ?? ''}', 'budget': _budget, 'title': _title.text.trim(),
        'status': 'pending', 'pay_status': 'unpaid'};
      await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => AdPayPage(ad: camp, fresh: true)));
    } catch (e) {
      if (mounted) _adToast(context, 'تعذّر الإرسال: $e', err: true);
    }
    if (mounted) setState(() { _busy = false; _progress = null; _stage = ''; });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(textDirection: TextDirection.rtl, child: PopScope(
      canPop: !_busy && _step == 0,
      onPopInvokedWithResult: (did, _) { if (!did && !_busy && _step > 0) setState(() => _step--); },
      child: Scaffold(
        backgroundColor: _aBg,
        appBar: _aBar(widget.boost != null ? 'ترويج فيديو' : 'حملة جديدة'),
        body: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 4), child: Column(children: [
            Row(children: [
              for (int i = 0; i < 4; i++) Expanded(child: Container(
                height: 4, margin: EdgeInsetsDirectional.only(end: i < 3 ? 6 : 0),
                decoration: BoxDecoration(color: i <= _step ? Colors.white : _aLine, borderRadius: BorderRadius.circular(2)),
              )),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Text(_steps[_step], style: T.cairo(s: 13.5, w: FontWeight.w900, c: Colors.white)),
              const Spacer(),
              Text('الخطوة ${_step + 1} من 4', style: T.cairo(s: 12, c: _aMute)),
            ]),
          ])),
          Expanded(child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: ListView(key: ValueKey(_step), padding: const EdgeInsets.fromLTRB(18, 4, 18, 30),
                children: [_step == 0 ? _s0() : _step == 1 ? _s1() : _step == 2 ? _s2() : _s3()]),
          )),
        ]),
        bottomNavigationBar: SafeArea(child: Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
          decoration: const BoxDecoration(color: _aBg, border: Border(top: BorderSide(color: _aLine))),
          child: _busy
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_progress == null ? _stage : '$_stage ${(_progress! * 100).round()}%', style: T.cairo(s: 13, w: FontWeight.w800, c: Colors.white)),
                  const SizedBox(height: 8),
                  ClipRRect(borderRadius: BorderRadius.circular(3), child: LinearProgressIndicator(value: _progress, color: Colors.white,
                      backgroundColor: Colors.white12, minHeight: 5)),
                ])
              : Row(children: [
                  if (_step > 0) ...[
                    SizedBox(width: 110, child: _aSecondary('رجوع', () => setState(() => _step--))),
                    const SizedBox(width: 10),
                  ],
                  Expanded(child: _aPrimary(_step == 3 ? 'إرسال الطلب' : 'التالي', _next, icon: _step == 3 ? Icons.send_rounded : null)),
                ]),
        )),
      ),
    ));
  }

  // ── 1. الميزانية والهدف ──
  Widget _s0() {
    final pkgs = r.packages;
    final est = _estimate;
    final bonusN = _bonus > 0 ? est - r.estimate('both', _obj, _budget, 0) : 0;
    final sl = SliderTheme.of(context).copyWith(activeTrackColor: Colors.white, inactiveTrackColor: Colors.white12,
        thumbColor: Colors.white, overlayColor: Colors.white12, trackHeight: 3);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _aTitle('تدفع مقابل'),
      Row(children: [
        Expanded(child: _goalCard('views', 'المشاهدات', Icons.visibility_outlined)),
        const SizedBox(width: 10),
        Expanded(child: _goalCard('clicks', 'الضغطات', Icons.touch_app_outlined)),
      ]),
      _aTitle('الميزانية'),
      if (pkgs.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, children: [
        for (final p in pkgs) _aChip('${p['name']} · ${fmtN((p['budget'] as num?) ?? 0)}', _budget == ((p['budget'] as num?)?.toInt() ?? 0),
            () => setState(() { _budget = (p['budget'] as num?)?.toInt() ?? r.minBudget; _budgetCtl.text = '$_budget'; })),
      ]),
      const SizedBox(height: 12),
      _aField(_budgetCtl, 'المبلغ (د.ع)', hint: 'مثال 25000', kb: TextInputType.number, ltr: true,
          onChanged: (v) => setState(() => _budget = int.tryParse(v.replaceAll(RegExp(r'\D'), '')) ?? 0)),
      SliderTheme(data: sl, child: Slider(
        value: _budget.clamp(r.minBudget, math.max(r.minBudget + 1, math.min(r.maxBudget, 500000))).toDouble(),
        min: r.minBudget.toDouble(), max: math.max(r.minBudget + 1, math.min(r.maxBudget, 500000)).toDouble(),
        onChanged: (v) => setState(() { _budget = (v / 1000).round() * 1000; _budgetCtl.text = '$_budget'; }),
      )),
      _aBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('النتيجة المتوقعة', style: T.cairo(s: 12.5, c: _aMute)),
        const SizedBox(height: 2),
        Text('≈ ${fmtN(est)} ${_obj == 'clicks' ? 'ضغطة' : 'مشاهدة'}', style: T.cairo(s: 26, w: FontWeight.w900, c: Colors.white)),
        Text([
          if (bonusN > 0) 'منها ${fmtN(bonusN)} هدية أول حملة',
          '${fmtIqd(_price)} ${_obj == 'clicks' ? 'للضغطة' : 'لكل 1000'}',
        ].join(' · '), style: T.cairo(s: 12, c: _aMute)),
      ])),
      _aTitle('المدة', sub: 'تنتهي عند اكتمال النتيجة أو انتهاء المدة — أيهما أسبق'),
      Row(children: [
        Text('$_days يوم', style: T.cairo(s: 15, w: FontWeight.w900, c: Colors.white)),
        Expanded(child: SliderTheme(data: sl, child: Slider(value: _days.toDouble(), min: 1, max: r.maxDays.toDouble(),
            onChanged: (v) => setState(() => _days = v.round())))),
      ]),
    ]);
  }

  Widget _goalCard(String id, String t, IconData ic) {
    final on = _obj == id;
    return GestureDetector(
      onTap: () => setState(() { _obj = id; if (id == 'clicks' && _cta.isEmpty) _cta = 'order'; }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(color: on ? Colors.white : _aCard, borderRadius: BorderRadius.circular(16),
            border: Border.all(color: on ? Colors.white : _aLine)),
        child: Column(children: [
          Icon(ic, color: on ? Colors.black : Colors.white70),
          const SizedBox(height: 4),
          Text(t, style: T.cairo(s: 14, w: FontWeight.w900, c: on ? Colors.black : Colors.white)),
          Text(id == 'clicks' ? '${fmtIqd(r.cpc('both'))} للضغطة' : '${fmtIqd(r.cpm('both'))} لكل 1000',
              style: T.cairo(s: 11, c: on ? Colors.black54 : _aDim)),
        ]),
      ),
    );
  }

  // ── 2. الفيديو والنص ──
  Widget _s1() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _aTitle('الفيديو', sub: widget.boost != null ? 'فيديو موجود — بلا رفع' : 'عمودي يفضّل · حتى ${r.maxLen} ثانية'),
    if (widget.boost != null) _boostTile() else GestureDetector(
      onTap: _busy ? null : _pickVideo,
      child: Container(
        height: _prev == null ? 150 : 320,
        decoration: BoxDecoration(color: _aCard, borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _video == null ? const Color(0xFF34343A) : Colors.white, width: _video == null ? 1 : 1.4)),
        clipBehavior: Clip.antiAlias,
        child: _prev == null
            ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(width: 54, height: 54, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: const Icon(Icons.add_rounded, color: Colors.black, size: 30)),
                const SizedBox(height: 10),
                Text('اختر فيديو الإعلان', style: T.cairo(s: 14, w: FontWeight.w800, c: Colors.white)),
                Text('من معرض الصور', style: T.cairo(s: 11.5, c: _aMute)),
              ])
            : Stack(fit: StackFit.expand, children: [
                ColoredBox(color: Colors.black, child: Center(child: AspectRatio(
                    aspectRatio: _prev!.value.aspectRatio > 0 ? _prev!.value.aspectRatio : 9 / 16, child: VideoPlayer(_prev!)))),
                _previewOverlay(),
                PositionedDirectional(top: 10, end: 10, child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(12)),
                  child: Text('$_videoSec ث · ${(_videoSize / 1048576).toStringAsFixed(1)}MB · تغيير', style: T.cairo(s: 11, c: Colors.white)),
                )),
              ]),
      ),
    ),
    _aTitle('النص'),
    _aField(_brand, 'اسم النشاط التجاري', hint: 'يظهر مكان اسم الحساب', max: 60, onChanged: (_) => setState(() {})),
    _aField(_title, 'العنوان', hint: 'جملة قصيرة تجذب الانتباه', max: 80, onChanged: (_) => setState(() {})),
    _aField(_desc, 'الوصف (اختياري)', hint: 'العرض، السعر، المنطقة…', lines: 3, max: 400),
  ]);

  // ── 3. الزر والجمهور ──
  Widget _s2() {
    final cta = AdCta.of(_cta);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _aTitle('زر الإجراء', sub: 'يفتح رابط الهبوط مباشرة عند الضغط'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final c in AdCta.all) _aChip(c.label, _cta == c.id, () => setState(() { _cta = c.id; _ctaVal.clear(); }), icon: c.icon),
        _aChip('بلا زر', _cta.isEmpty, () => setState(() { _cta = ''; if (_obj == 'clicks') _obj = 'views'; })),
      ]),
      const SizedBox(height: 12),
      if (cta != null) ...[
        _aField(_ctaVal, cta.phone ? 'رقم الهاتف' : 'الرابط', hint: cta.hint, kb: cta.phone ? TextInputType.phone : TextInputType.url, ltr: true),
        _aField(_ctaLabel, 'نص الزر (اختياري)', hint: cta.label, max: 30),
      ],
      _aTitle('الجمهور'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        _aChip('الجميع', _aud == 'all', () => setState(() => _aud = 'all')),
        _aChip('غير المشتركين', _aud == 'free', () => setState(() => _aud = 'free')),
        _aChip('المشتركين', _aud == 'premium', () => setState(() => _aud = 'premium')),
      ]),
      const SizedBox(height: 12),
      Text('اهتمامات (اختياري)', style: T.cairo(s: 12.5, c: _aMute)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (id, l) in kAdInterests) _aChip(l, _interests.contains(id), () => setState(() {
          _interests.contains(id) ? _interests.remove(id) : _interests.add(id);
        })),
      ]),
      _aTitle('للتواصل معك', sub: 'لا يظهر في الإعلان — لمراجعة الطلب فقط'),
      _aField(_name, 'الاسم', max: 60),
      _aField(_phone, 'رقم الهاتف', hint: '07xxxxxxxxx', kb: TextInputType.phone, ltr: true, max: 20),
    ]);
  }

  // ── 4. المراجعة ──
  Widget _s3() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _aTitle('راجع طلبك'),
    _aBox(child: Column(children: [
      _aRow('العنوان', _title.text.trim()),
      if (_brand.text.trim().isNotEmpty) _aRow('النشاط', _brand.text.trim()),
      _aRow('الفيديو', widget.boost != null ? 'فيديو موجود' : '$_videoSec ثانية'),
      _aRow('الزر', _cta.isEmpty ? 'بلا زر' : (_ctaLabel.text.trim().isNotEmpty ? _ctaLabel.text.trim() : AdCta.of(_cta)?.label ?? '')),
      _aRow('الجمهور', _aud == 'free' ? 'غير المشتركين' : _aud == 'premium' ? 'المشتركين' : 'الجميع'),
      _aRow('المدة', '$_days يوم'),
      const Divider(color: _aLine, height: 18),
      _aRow('النتيجة المتوقعة', '≈ ${fmtN(_estimate)} ${_obj == 'clicks' ? 'ضغطة' : 'مشاهدة'}'),
      _aRow('المبلغ', fmtIqd(_budget), strong: true),
    ])),
    const SizedBox(height: 14),
    GestureDetector(
      onTap: () => setState(() => _agree = !_agree),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(_agree ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: Colors.white),
        const SizedBox(width: 8),
        Expanded(child: Text('أوافق على سياسة الإعلانات: لا قمار، لا محتوى جنسي، لا احتيال، لا منافسين لـ TOTV+',
            style: T.cairo(s: 12.5, c: _aMute, h: 1.6))),
      ]),
    ),
    const SizedBox(height: 10),
    Text('بعد الإرسال تدفع المبلغ، ونراجع الإعلان ونختار له أفضل مكان، ثم يبدأ بالظهور للجميع فور الموافقة.',
        style: T.cairo(s: 12, c: _aDim, h: 1.6)),
  ]);

  Widget _previewOverlay() {
    final cta = AdCta.of(_cta);
    return IgnorePointer(child: DecoratedBox(
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0x00000000), Color(0xCC000000)])),
      child: Padding(padding: const EdgeInsets.all(12), child: Column(mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(_brand.text.trim().isEmpty ? 'اسم نشاطك' : _brand.text.trim(), style: T.cairo(s: 14, w: FontWeight.w900, c: Colors.white)),
          const SizedBox(width: 6),
          Container(padding: const EdgeInsets.symmetric(horizontal: 5), decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(3)),
              child: Text('ممول', style: T.cairo(s: 10, w: FontWeight.w800, c: Colors.white))),
        ]),
        Text(_title.text.trim().isEmpty ? 'عنوان الإعلان' : _title.text.trim(), maxLines: 2, style: T.cairo(s: 12.5, c: Colors.white, w: FontWeight.w700)),
        if (cta != null) Container(
          margin: const EdgeInsets.only(top: 6), height: 36, padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
          child: Row(children: [
            Icon(cta.icon, size: 15, color: Colors.black), const SizedBox(width: 6),
            Expanded(child: Text(_ctaLabel.text.trim().isEmpty ? cta.label : _ctaLabel.text.trim(), style: T.cairo(s: 12.5, w: FontWeight.w900, c: Colors.black))),
            const Icon(Icons.chevron_left_rounded, size: 18, color: Colors.black),
          ]),
        ),
      ])),
    ));
  }

  Widget _boostTile() {
    final b = widget.boost!;
    final poster = '${b['poster'] ?? ''}';
    return _aBox(pad: const EdgeInsets.all(10), child: Row(children: [
      ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 56, height: 84,
          child: poster.isEmpty ? const ColoredBox(color: Colors.black) : CachedNetworkImage(imageUrl: poster, fit: BoxFit.cover))),
      const SizedBox(width: 12),
      Expanded(child: Text('${b['title'] ?? ''}', maxLines: 2, style: T.cairo(s: 14, w: FontWeight.w800, c: Colors.white))),
    ]));
  }
}

// ════════════════════════════════════════════════════════════════════
//  الدفع — بأسلوب التطبيقات البنكية
// ════════════════════════════════════════════════════════════════════
class AdPayPage extends StatefulWidget {
  final Map<String, dynamic> ad;
  final bool fresh;
  const AdPayPage({super.key, required this.ad, this.fresh = false});
  @override State<AdPayPage> createState() => _AdPayPageState();
}

class _AdPayPageState extends State<AdPayPage> {
  PayMethod? _m;
  String _b64 = '';
  final _txn = TextEditingController();
  bool _busy = false, _done = false;

  @override
  void initState() {
    super.initState();
    final l = PayMethod.visible.where((m) => m.kind == 'transfer').toList();
    if (l.isNotEmpty) _m = l.first;
    if (PayMethod.overrides.isEmpty) PayMethod.loadOverrides().then((_) { if (mounted) setState(() {}); });
  }

  @override
  void dispose() { _txn.dispose(); super.dispose(); }

  Future<void> _pick() async {
    final img = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80, maxWidth: 1600);
    if (img == null) return;
    final bytes = await img.readAsBytes();
    if (bytes.lengthInBytes > 4 * 1024 * 1024) { if (mounted) _adToast(context, 'الصورة كبيرة جداً', err: true); return; }
    setState(() => _b64 = base64Encode(bytes));
  }

  Future<void> _send() async {
    if (_m == null) { _adToast(context, 'اختر طريقة الدفع', err: true); return; }
    if (_b64.isEmpty) { _adToast(context, 'أرفق صورة التحويل', err: true); return; }
    setState(() => _busy = true);
    try {
      await Engage.call('ad_pay', {'cid': widget.ad['id'], 'method': _m!.liveLabel, 'txn': _txn.text.trim(), 'photo_b64': _b64});
      HapticFeedback.mediumImpact();
      if (mounted) setState(() => _done = true);
    } catch (e) {
      if (mounted) _adToast(context, '$e', err: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final ad = widget.ad;
    final budget = (ad['budget'] as num?)?.toInt() ?? 0;
    final methods = PayMethod.visible.where((m) => m.kind == 'transfer').toList();
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      backgroundColor: _aBg,
      appBar: _aBar(_done ? 'تم الإرسال' : 'الدفع'),
      body: _done ? _doneView(budget) : ListView(padding: const EdgeInsets.fromLTRB(18, 18, 18, 40), children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(widget.fresh ? 'طلب إعلان جديد' : 'دفع حملة', style: T.cairo(s: 13, w: FontWeight.w800, c: Colors.black54)),
              const Spacer(),
              Text('${ad['code'] ?? ''}', textDirection: TextDirection.ltr, style: T.cairo(s: 13, w: FontWeight.w900, c: Colors.black)),
            ]),
            const SizedBox(height: 10),
            Text(fmtIqd(budget), style: T.cairo(s: 32, w: FontWeight.w900, c: Colors.black)),
            Text('${ad['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.cairo(s: 13, c: Colors.black54)),
          ]),
        ),
        _aTitle('1. حوّل المبلغ إلى'),
        if (methods.isEmpty) Text('لا توجد طرق دفع متاحة — راسلنا من المحادثة', style: T.cairo(s: 13, c: _aMute)),
        for (final m in methods) GestureDetector(
          onTap: () => setState(() => _m = m),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: _aCard, borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _m?.id == m.id ? Colors.white : _aLine, width: _m?.id == m.id ? 1.4 : 1)),
            child: Row(children: [
              Icon(_m?.id == m.id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: _m?.id == m.id ? Colors.white : _aDim, size: 22),
              const SizedBox(width: 10),
              if (m.asset != null) ...[
                ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.asset(m.asset!, width: 36, height: 36, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(Icons.account_balance_wallet_outlined, color: Colors.white))),
                const SizedBox(width: 10),
              ],
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.liveLabel, style: T.cairo(s: 14, w: FontWeight.w900, c: Colors.white)),
                if (m.liveNumber.isNotEmpty) Text('${m.liveNumber}${m.liveName.isNotEmpty ? ' · ${m.liveName}' : ''}',
                    textDirection: TextDirection.ltr, style: T.cairo(s: 13, w: FontWeight.w700, c: _aMute)),
              ])),
              if (m.liveNumber.isNotEmpty) GestureDetector(
                onTap: () { Clipboard.setData(ClipboardData(text: m.liveNumber)); HapticFeedback.selectionClick(); _adToast(context, 'نُسخ الرقم'); },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(16)),
                  child: Text('نسخ', style: T.cairo(s: 12, w: FontWeight.w900, c: Colors.white)),
                ),
              ),
            ]),
          ),
        ),
        _aTitle('2. أرفق صورة التحويل'),
        GestureDetector(
          onTap: _busy ? null : _pick,
          child: Container(
            height: _b64.isEmpty ? 120 : 220,
            decoration: BoxDecoration(color: _aCard, borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _b64.isEmpty ? const Color(0xFF34343A) : Colors.white)),
            clipBehavior: Clip.antiAlias,
            child: _b64.isEmpty
                ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.add_photo_alternate_outlined, color: Colors.white, size: 32),
                    const SizedBox(height: 6),
                    Text('اختر صورة الحوالة', style: T.cairo(s: 14, w: FontWeight.w800, c: Colors.white)),
                  ])
                : Image.memory(base64Decode(_b64), fit: BoxFit.cover),
          ),
        ),
        const SizedBox(height: 12),
        _aField(_txn, 'رقم العملية (اختياري)', ltr: true),
        const SizedBox(height: 6),
        _aPrimary('تأكيد الدفع', _send, busy: _busy, icon: Icons.lock_rounded, h: 54),
        const SizedBox(height: 8),
        TextButton(onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const MyAdsPage())),
            child: Text('سأدفع لاحقاً', style: T.cairo(s: 13, c: _aMute))),
      ]),
    ));
  }

  Widget _doneView(int budget) => ListView(padding: const EdgeInsets.fromLTRB(22, 40, 22, 30), children: [
    Center(child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1), duration: const Duration(milliseconds: 600), curve: Curves.elasticOut,
      builder: (_, v, __) => Transform.scale(scale: v, child: Container(
        width: 86, height: 86, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
        child: const Icon(Icons.check_rounded, color: Colors.black, size: 48))),
    )),
    const SizedBox(height: 18),
    Text('وصلنا طلبك ودفعتك', textAlign: TextAlign.center, style: T.cairo(s: 22, w: FontWeight.w900, c: Colors.white)),
    const SizedBox(height: 6),
    Text('نراجع الإعلان عادةً خلال ساعات، ويبدأ بالظهور للجميع فور الموافقة مع إشعار لك.',
        textAlign: TextAlign.center, style: T.cairo(s: 13.5, c: _aMute, h: 1.6)),
    const SizedBox(height: 20),
    _aBox(child: Column(children: [
      _aRow('رقم الطلب', '${widget.ad['code'] ?? ''}', ltr: true),
      _aRow('المبلغ', fmtIqd(budget), strong: true),
      _aRow('طريقة الدفع', _m?.liveLabel ?? ''),
      _aRow('الحالة', 'قيد المراجعة'),
    ])),
    const SizedBox(height: 20),
    _aPrimary('متابعة إعلاناتي', () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const MyAdsPage()))),
    const SizedBox(height: 10),
    _aSecondary('الوصل الرسمي', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReceiptsPage())),
        icon: Icons.receipt_long_rounded),
  ]);
}

// ════════════════════════════════════════════════════════════════════
//  «إعلاناتي» — للمعلن فقط: الحالة والأرقام الدقيقة
// ════════════════════════════════════════════════════════════════════
class MyAdsPage extends StatefulWidget {
  const MyAdsPage({super.key});
  @override State<MyAdsPage> createState() => _MyAdsPageState();
}

class _MyAdsPageState extends State<MyAdsPage> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String _err = '';

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try { _items = await AdsApi.mine(); _err = ''; } catch (e) { _err = '$e'; }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    var views = 0, clicks = 0, spent = 0;
    for (final a in _items) { views += (a['views'] as num?)?.toInt() ?? 0; clicks += (a['clicks'] as num?)?.toInt() ?? 0; spent += (a['spent'] as num?)?.toInt() ?? 0; }
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      backgroundColor: _aBg,
      appBar: _aBar('إعلاناتي', actions: [
        IconButton(tooltip: 'وصولاتي', icon: const Icon(Icons.receipt_long_rounded),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReceiptsPage()))),
      ]),
      body: RefreshIndicator(color: Colors.black, backgroundColor: Colors.white, onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 16, 18, 120), children: [
          if (_loading) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)))
          else if (_err.isNotEmpty) Padding(padding: const EdgeInsets.all(24), child: Text(_err, textAlign: TextAlign.center, style: T.cairo(s: 13, c: Colors.redAccent)))
          else if (_items.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 60), child: Column(children: [
            const Icon(Icons.campaign_outlined, color: Colors.white24, size: 64),
            const SizedBox(height: 8),
            Text('لا توجد حملات بعد', style: T.cairo(s: 16, w: FontWeight.w800, c: Colors.white)),
            Text('ابدأ أول حملة لك الآن', style: T.cairo(s: 12.5, c: _aMute)),
          ]))
          else ...[
            Row(children: [
              _kpi('المشاهدات', fmtN(views)),
              const SizedBox(width: 8),
              _kpi('الضغطات', fmtN(clicks)),
              const SizedBox(width: 8),
              _kpi('المصروف', fmtN(spent)),
            ]),
            const SizedBox(height: 14),
            for (final a in _items) _tile(a),
          ],
        ])),
      bottomNavigationBar: SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
        child: _aPrimary('حملة جديدة', () async {
          if (AdsApi.rates == null) { try { await AdsApi.loadRates(); } catch (_) {} }
          if (!context.mounted) return;
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdCreatePage()));
          _load();
        }, icon: Icons.add_rounded),
      )),
    ));
  }

  Widget _kpi(String l, String v) => Expanded(child: Container(
    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
    decoration: BoxDecoration(color: _aCard, borderRadius: BorderRadius.circular(16), border: Border.all(color: _aLine)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(v, maxLines: 1, style: T.cairo(s: 18, w: FontWeight.w900, c: Colors.white)),
      Text(l, style: T.cairo(s: 11, c: _aMute)),
    ]),
  ));

  Widget _tile(Map<String, dynamic> a) {
    final st = '${a['status']}', pay = '${a['pay_status']}';
    final col = adStatusColor(st, pay);
    final prog = ((a['progress'] as num?)?.toDouble() ?? 0) / 100;
    final poster = '${a['poster'] ?? ''}';
    return GestureDetector(
      onTap: () async { await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AdDetailPage(ad: a))); _load(); },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: _aCard, borderRadius: BorderRadius.circular(18), border: Border.all(color: _aLine)),
        child: Row(children: [
          ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 58, height: 86,
              child: poster.isEmpty ? const ColoredBox(color: Colors.black, child: Icon(Icons.movie_outlined, color: Colors.white24))
                  : CachedNetworkImage(imageUrl: poster, fit: BoxFit.cover, errorWidget: (_, __, ___) => const ColoredBox(color: Colors.black)))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: col, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Text(adStatusLabel(st, pay), style: T.cairo(s: 12, w: FontWeight.w900, c: Colors.white)),
              const Spacer(),
              Text('${a['code'] ?? ''}', style: T.cairo(s: 10.5, c: _aDim)),
            ]),
            const SizedBox(height: 4),
            Text('${a['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.cairo(s: 14.5, w: FontWeight.w800, c: Colors.white)),
            Text('${fmtN((a['views'] as num?) ?? 0)} مشاهدة · ${fmtN((a['clicks'] as num?) ?? 0)} ضغطة', style: T.cairo(s: 12, c: _aMute)),
            const SizedBox(height: 8),
            ClipRRect(borderRadius: BorderRadius.circular(3), child: LinearProgressIndicator(value: prog.clamp(0.0, 1.0),
                minHeight: 4, color: Colors.white, backgroundColor: Colors.white12)),
          ])),
        ]),
      ),
    );
  }
}

class AdDetailPage extends StatefulWidget {
  final Map<String, dynamic> ad;
  const AdDetailPage({super.key, required this.ad});
  @override State<AdDetailPage> createState() => _AdDetailPageState();
}

class _AdDetailPageState extends State<AdDetailPage> {
  late Map<String, dynamic> a = widget.ad;
  String _metric = 'views';

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      backgroundColor: _aCard,
      title: Text('إلغاء الحملة؟', style: T.cairo(s: 17, w: FontWeight.w900, c: Colors.white)),
      content: Text('يُحذف الإعلان ولا يمكن التراجع', style: T.cairo(s: 13, c: _aMute)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('رجوع', style: TextStyle(color: Colors.white))),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('إلغاء الحملة', style: TextStyle(color: Colors.redAccent))),
      ],
    ));
    if (ok != true) return;
    try { await Engage.call('ad_cancel', {'cid': a['id']}); if (mounted) Navigator.pop(context); }
    catch (e) { if (mounted) _adToast(context, '$e', err: true); }
  }

  @override
  Widget build(BuildContext context) {
    final st = '${a['status']}', pay = '${a['pay_status']}';
    final col = adStatusColor(st, pay);
    final daily = [for (final d in (a['daily'] as List? ?? const [])) if (d is Map) Map<String, dynamic>.from(d)];
    int n(String k) => (a[k] as num?)?.toInt() ?? 0;
    final canPay = pay == 'unpaid' && !['rejected', 'cancelled', 'done'].contains(st);
    final canCancel = pay != 'paid' && ['pending', 'approved', 'paused'].contains(st);
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      backgroundColor: _aBg,
      appBar: _aBar('${a['code'] ?? 'الحملة'}'),
      body: ListView(padding: const EdgeInsets.fromLTRB(18, 16, 18, 40), children: [
        _aBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 9, height: 9, decoration: BoxDecoration(color: col, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(adStatusLabel(st, pay), style: T.cairo(s: 13, w: FontWeight.w900, c: Colors.white)),
          ]),
          const SizedBox(height: 8),
          Text('${a['title'] ?? ''}', style: T.cairo(s: 18, w: FontWeight.w900, c: Colors.white)),
          if ('${a['reason'] ?? ''}'.isNotEmpty && st == 'rejected') Padding(padding: const EdgeInsets.only(top: 6),
              child: Text('سبب الرفض: ${a['reason']}', style: T.cairo(s: 13, c: Colors.redAccent, w: FontWeight.w700))),
          const SizedBox(height: 14),
          Row(children: [
            Text('${fmtN(n('delivered'))} من ${fmtN(n('goal'))} ${a['objective'] == 'clicks' ? 'ضغطة' : 'مشاهدة'}',
                style: T.cairo(s: 13, w: FontWeight.w800, c: Colors.white)),
            const Spacer(),
            Text('${(a['progress'] as num?)?.toStringAsFixed(1) ?? 0}%', style: T.cairo(s: 13, w: FontWeight.w900, c: Colors.white)),
          ]),
          const SizedBox(height: 6),
          ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(
              value: (((a['progress'] as num?)?.toDouble() ?? 0) / 100).clamp(0.0, 1.0), minHeight: 6, color: Colors.white, backgroundColor: Colors.white12)),
          const SizedBox(height: 8),
          Text('المصروف ${fmtIqd(n('spent'))} من ${fmtIqd(n('budget'))}', style: T.cairo(s: 12, c: _aMute)),
        ])),
        if (canPay) Padding(padding: const EdgeInsets.only(top: 12),
            child: _aPrimary('ادفع الآن', () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AdPayPage(ad: a)));
              if (mounted) Navigator.pop(context);
            }, icon: Icons.payments_rounded)),
        _aTitle('الأداء'),
        GridView.count(
          crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.2,
          children: [
            _m('ظهور', fmtN(n('impressions'))),
            _m('مشاهدات', fmtN(n('views'))),
            _m('وصول فريد', fmtN(n('uniq'))),
            _m('ضغطات', fmtN(n('clicks'))),
            _m('نسبة الضغط', '${a['ctr'] ?? 0}%'),
            _m('إكمال الفيديو', '${a['complete_rate'] ?? 0}%'),
          ],
        ),
        _aTitle('يوماً بيوم'),
        Wrap(spacing: 8, children: [
          for (final (k, l) in [('views', 'مشاهدات'), ('clicks', 'ضغطات'), ('uniq', 'وصول')])
            _aChip(l, _metric == k, () => setState(() => _metric = k)),
        ]),
        const SizedBox(height: 10),
        DailyBars(rows: daily, metric: _metric),
        _aTitle('التفاصيل'),
        _aBox(pad: const EdgeInsets.fromLTRB(16, 6, 16, 6), child: Column(children: [
          _aRow('الميزانية', fmtIqd(n('budget'))),
          _aRow('الجمهور', a['aud'] == 'free' ? 'غير المشتركين' : a['aud'] == 'premium' ? 'المشتركين' : 'الجميع'),
          if ('${a['link_label'] ?? ''}'.isNotEmpty) _aRow('الزر', '${a['link_label']}'),
          _aRow('الدفع', pay == 'paid' ? 'مدفوع' : pay == 'free' ? 'مجاني' : pay == 'submitted' ? 'نتحقق من الدفع' : 'غير مدفوع'),
        ])),
        const SizedBox(height: 16),
        _aSecondary('الوصل الرسمي', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReceiptsPage())),
            icon: Icons.receipt_long_rounded),
        if (canCancel) ...[
          const SizedBox(height: 8),
          TextButton(onPressed: _cancel, child: Text('إلغاء الحملة', style: T.cairo(s: 13.5, w: FontWeight.w800, c: Colors.redAccent))),
        ],
      ]),
    ));
  }

  Widget _m(String l, String v) => Container(
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(color: _aCard, borderRadius: BorderRadius.circular(14), border: Border.all(color: _aLine)),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Text(v, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.cairo(s: 16, w: FontWeight.w900, c: Colors.white)),
      Text(l, textAlign: TextAlign.center, style: T.cairo(s: 10.5, c: _aMute)),
    ]),
  );
}

/// أعمدة يومية (آخر 30 يوماً)
class DailyBars extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  final String metric;
  const DailyBars({super.key, required this.rows, required this.metric});
  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Container(height: 110, alignment: Alignment.center,
          decoration: BoxDecoration(color: _aCard, borderRadius: BorderRadius.circular(16), border: Border.all(color: _aLine)),
          child: Text('تظهر الأرقام هنا بعد بدء الحملة', style: T.cairo(s: 12.5, c: _aDim)));
    }
    final vals = [for (final r in rows) (r[metric] as num?)?.toInt() ?? 0];
    final peak = vals.fold<int>(1, math.max);
    return Container(
      height: 150, padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
      decoration: BoxDecoration(color: _aCard, borderRadius: BorderRadius.circular(16), border: Border.all(color: _aLine)),
      child: Directionality(textDirection: TextDirection.ltr, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (int i = 0; i < rows.length; i++) Expanded(child: Tooltip(
          message: '${rows[i]['day']}: ${vals[i]}',
          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            if (vals[i] == peak || i == rows.length - 1) Text(fmtN(vals[i]), style: T.cairo(s: 9, c: Colors.white70)),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              height: math.max(2, 100 * vals[i] / peak),
              decoration: BoxDecoration(color: i == rows.length - 1 ? Colors.white : Colors.white38,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(3))),
            ),
          ]),
        )),
      ])),
    );
  }
}
