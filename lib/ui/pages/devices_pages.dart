part of '../../main.dart';

// ════════════════════════════════════════════════════════════════════
//  📱🖥 v4.0 — الأجهزة
//  • اختيار نوع الجهاز عند الشراء/الكود (أندرويد · آيفون) — 3 أشهر فأكثر تشمل أندرويد + شاشة + آيفون
//  • «اشتراكي»: الأجهزة · بيانات خط الآيفون (لتطبيق المشغّل) · الشاشات المرتبطة · ربط شاشة بالباركود
//  • الشاشة: باركود + رمز ⇐ الهاتف يمسحه ⇐ الشاشة تدخل بنفس الحساب وتطلب الخط من العقل المدبر
// ════════════════════════════════════════════════════════════════════

/// اختيار الجهاز — يظهر في الشراء والكود
class DeviceChoice extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final int days;                // 0 = غير معروف (الكود) · ≥85 = الباقة تشمل كل الأجهزة
  const DeviceChoice({super.key, required this.value, required this.onChanged, this.days = 0});

  @override
  Widget build(BuildContext context) {
    if (days >= 85) {
      return _note(Icons.devices_rounded, 'هذه الباقة تشمل: أندرويد + شاشة واحدة + آيفون واحد',
          'جهازان يشاهدان معاً كحد أقصى');
    }
    Widget opt(String v, IconData i, String t, String sub) {
      final on = value == v;
      return Expanded(child: GestureDetector(
        onTap: () { Sound.hapticL(); onChanged(v); },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          decoration: BoxDecoration(
            color: on ? C.gold.withOpacity(0.12) : const Color(0xFF111113),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: on ? C.gold : const Color(0xFF2A2A2E), width: on ? 1.6 : 1),
          ),
          child: Column(children: [
            Icon(i, color: on ? C.gold : Colors.white60, size: 26),
            const SizedBox(height: 6),
            Text(t, style: T.cairo(s: 14, w: FontWeight.w900, c: on ? Colors.white : Colors.white70)),
            Text(sub, textAlign: TextAlign.center, style: T.cairo(s: 10.5, c: Colors.white38, h: 1.3)),
          ]),
        ),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('جهاز المشاهدة', style: T.cairo(s: 13.5, w: FontWeight.w800, c: Colors.white70)),
      const SizedBox(height: 8),
      Row(children: [
        opt('android', Icons.android_rounded, 'أندرويد', 'من تطبيق TOTV+'),
        const SizedBox(width: 10),
        opt('iphone', Icons.phone_iphone_rounded, 'آيفون', 'هوست ويوزر لتطبيق المشغّل'),
      ]),
      const SizedBox(height: 6),
      Text('باقات 3 أشهر فأكثر تشمل الأندرويد والشاشة والآيفون معاً', style: T.cairo(s: 11, c: Colors.white38)),
    ]);
  }

  static Widget _note(IconData i, String t, String sub) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: C.gold.withOpacity(0.08), borderRadius: BorderRadius.circular(14),
        border: Border.all(color: C.gold.withOpacity(0.35))),
    child: Row(children: [
      Icon(i, color: C.gold),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: T.cairo(s: 13, w: FontWeight.w800, c: Colors.white)),
        Text(sub, style: T.cairo(s: 11.5, c: Colors.white54)),
      ])),
    ]),
  );
}

// ── «اشتراكي»: الأجهزة وبيانات الآيفون والشاشات ─────────────────────
class MySubPage extends StatefulWidget {
  const MySubPage({super.key});
  static void open(BuildContext c) => Navigator.of(c).push(MaterialPageRoute(builder: (_) => const MySubPage()));
  @override State<MySubPage> createState() => _MySubPageState();
}

class _MySubPageState extends State<MySubPage> {
  Map<String, dynamic>? _d;
  List<Map<String, dynamic>> _tvs = [];
  String _err = '';
  bool _showPass = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final r = await Engage.call('my_sub');
      final dv = await Engage.call('my_devices');
      _d = r;
      _tvs = [for (final x in (dv['items'] as List? ?? const [])) if (x is Map) Map<String, dynamic>.from(x)];
      _err = '';
    } catch (e) { _err = '$e'; }
    if (mounted) setState(() {});
  }

  bool _requesting = false;
  Future<void> _requestIphone() async {
    setState(() => _requesting = true);
    try {
      await Engage.call('iphone_line_request');
      await _load();
    } catch (e) {
      if (mounted) _adToast(context, '$e'.replaceFirst('Exception: ', ''), err: true);
    }
    if (mounted) setState(() => _requesting = false);
  }

  Future<void> _removeTv(Map<String, dynamic> t) async {
    try { await Engage.call('my_devices', {'remove': t['id']}); _load(); } catch (e) { if (mounted) _adToast(context, '$e', err: true); }
  }

  @override
  Widget build(BuildContext context) {
    final sub = (_d?['sub'] is Map) ? Map<String, dynamic>.from(_d!['sub'] as Map) : null;
    final devices = [for (final x in (sub?['devices'] as List? ?? const [])) '$x'];
    final ip = (_d?['iphone'] is Map) ? Map<String, dynamic>.from(_d!['iphone'] as Map) : null;
    final exp = DateTime.tryParse('${sub?['expiry_date'] ?? ''}')?.toLocal();
    final agent = (_d?['agent'] is Map) ? Map<String, dynamic>.from(_d!['agent'] as Map) : null;
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      backgroundColor: const Color(0xFF0B0B0D),
      appBar: AppBar(backgroundColor: const Color(0xFF0B0B0D), foregroundColor: Colors.white, elevation: 0,
          title: Text('اشتراكي وأجهزتي', style: T.cairo(s: 18, w: FontWeight.w900, c: Colors.white))),
      body: RefreshIndicator(color: C.gold, onRefresh: _load, child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
        if (_d == null && _err.isEmpty) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: C.gold))),
        if (_err.isNotEmpty) Padding(padding: const EdgeInsets.all(20), child: Text(_err, textAlign: TextAlign.center, style: T.cairo(s: 13, c: Colors.redAccent))),
        if (_d != null && sub == null) _card(Column(children: [
          const Icon(Icons.workspace_premium_outlined, color: Colors.white38, size: 48),
          const SizedBox(height: 8),
          Text('لا يوجد اشتراك فعّال', style: T.cairo(s: 16, w: FontWeight.w800, c: Colors.white)),
          const SizedBox(height: 12),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: C.gold, foregroundColor: Colors.black),
              onPressed: () => SubscribeFlowPage.open(context), child: Text('اشترك الآن', style: T.cairo(s: 14, w: FontWeight.w900, c: Colors.black))),
        ])),
        if (sub != null) ...[
          _card(Row(children: [
            Container(width: 46, height: 46, decoration: BoxDecoration(color: C.gold.withOpacity(0.14), borderRadius: BorderRadius.circular(13)),
                child: const Icon(Icons.workspace_premium_rounded, color: C.gold)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('اشتراك فعّال', style: T.cairo(s: 15.5, w: FontWeight.w900, c: Colors.white)),
              if (exp != null) Text('ينتهي ${exp.year}/${exp.month}/${exp.day}', style: T.cairo(s: 12.5, c: Colors.white60)),
              if (agent != null) Text('عبر الوكيل ${agent['name'] ?? ''}', style: T.cairo(s: 12, c: Colors.white54)),
            ])),
            Text('${sub['max_streams'] ?? 1} ${(sub['max_streams'] ?? 1) == 1 ? 'جهاز' : 'أجهزة'} معاً', style: T.cairo(s: 12, w: FontWeight.w800, c: C.gold)),
          ])),
          _title('الأجهزة المشمولة'),
          _card(Wrap(spacing: 8, runSpacing: 8, children: [
            for (final d in const ['android', 'tv', 'iphone'])
              _chip(d == 'android' ? Icons.android_rounded : d == 'tv' ? Icons.tv_rounded : Icons.phone_iphone_rounded,
                  d == 'android' ? 'أندرويد' : d == 'tv' ? 'شاشة' : 'آيفون', devices.contains(d)),
          ])),
          if (devices.contains('iphone')) ...[
            _title('بيانات الآيفون (تطبيق المشغّل)'),
            _card(ip != null && ip['ok'] != true && ip['error'] == 'NOT_REQUESTED'
                // ★ v4.1: البيانات لا تُحجز إلا عند الطلب (من يستخدم الآيفون فعلاً)
                ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('باقتك تشمل الآيفون. إن أردت المشاهدة على آيفون بتطبيق مشغّل (IPTV)، اطلب بياناتك الخاصة:',
                        style: T.cairo(s: 13, c: Colors.white70, h: 1.5)),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: C.gold, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(46)),
                      onPressed: _requesting ? null : _requestIphone,
                      icon: _requesting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                          : const Icon(Icons.phone_iphone_rounded),
                      label: Text('طلب بيانات الآيفون', style: T.cairo(s: 14, w: FontWeight.w900, c: Colors.black))),
                  ])
                : ip == null || ip['ok'] != true
                ? Text(ip?['error'] == 'NO_STOCK' ? 'جاري تجهيز خطك — سيصلك إشعار خلال دقائق' : 'تعذّر جلب البيانات — اسحب للتحديث',
                    style: T.cairo(s: 13, c: Colors.white70))
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _cred('السيرفر (Host)', '${ip['host'] ?? ''}'),
                    _cred('اسم المستخدم', '${ip['username'] ?? ''}'),
                    _cred('كلمة المرور', '${ip['password'] ?? ''}', secret: !_showPass,
                        trailing: IconButton(icon: Icon(_showPass ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: Colors.white54, size: 20),
                            onPressed: () => setState(() => _showPass = !_showPass))),
                    const SizedBox(height: 8),
                    Container(padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: const Color(0x22E05252), borderRadius: BorderRadius.circular(10)),
                      child: Text('ضعها في أي مشغّل يدعم Xtream Codes (مثل IPTV Smarters أو iPlayTV) واختر «Xtream Codes API».\n⚠️ هذه البيانات خاصة بك — لا تشاركها؛ تعمل ضمن حد أجهزة باقتك.',
                          style: T.cairo(s: 11.5, c: const Color(0xFFFF9B9B), h: 1.5))),
                  ])),
          ],
          if (devices.contains('tv')) ...[
            _title('الشاشات المرتبطة'),
            _card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_tvs.isEmpty) Text('لا توجد شاشة مرتبطة بعد', style: T.cairo(s: 13, c: Colors.white60)),
              for (final t in _tvs) Row(children: [
                const Icon(Icons.tv_rounded, color: Colors.white70),
                const SizedBox(width: 10),
                Expanded(child: Text('${t['name'] ?? 'الشاشة'}', style: T.cairo(s: 14, w: FontWeight.w700, c: Colors.white))),
                TextButton(onPressed: () => _removeTv(t), child: Text('إزالة', style: T.cairo(s: 13, w: FontWeight.w800, c: const Color(0xFFE05252)))),
              ]),
              const SizedBox(height: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: C.gold, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(46)),
                onPressed: () async { await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PairScanPage())); _load(); },
                icon: const Icon(Icons.qr_code_scanner_rounded), label: Text('ربط شاشة بالباركود', style: T.cairo(s: 14, w: FontWeight.w900, c: Colors.black))),
            ])),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24), minimumSize: const Size.fromHeight(46)),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReceiptsPage())),
            icon: const Icon(Icons.receipt_long_rounded, size: 19), label: Text('وصولاتي', style: T.cairo(s: 14, w: FontWeight.w800, c: Colors.white))),
        ],
      ])),
    ));
  }

  Widget _title(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Text(t, style: T.cairo(s: 14, w: FontWeight.w900, c: Colors.white70)));
  Widget _card(Widget child) => Container(
    padding: const EdgeInsets.all(14), margin: const EdgeInsets.only(top: 8),
    decoration: BoxDecoration(color: const Color(0xFF141417), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF26262B))),
    child: child);
  Widget _chip(IconData i, String t, bool on) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(color: on ? C.gold.withOpacity(0.12) : Colors.white.withOpacity(0.04), borderRadius: BorderRadius.circular(12),
        border: Border.all(color: on ? C.gold.withOpacity(0.6) : Colors.white12)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(i, size: 18, color: on ? C.gold : Colors.white30),
      const SizedBox(width: 6),
      Text(t, style: T.cairo(s: 13, w: FontWeight.w800, c: on ? Colors.white : Colors.white38)),
      if (!on) ...[const SizedBox(width: 4), const Icon(Icons.lock_rounded, size: 13, color: Colors.white24)],
    ]));
  Widget _cred(String k, String v, {bool secret = false, Widget? trailing}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(children: [
      SizedBox(width: 108, child: Text(k, style: T.cairo(s: 12, c: Colors.white54))),
      Expanded(child: Text(secret ? '••••••••' : v, textDirection: TextDirection.ltr, textAlign: TextAlign.left,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white))),
      if (trailing != null) trailing,
      IconButton(icon: const Icon(Icons.copy_rounded, size: 18, color: C.gold), tooltip: 'نسخ',
          onPressed: () { Clipboard.setData(ClipboardData(text: v)); _adToast(context, 'نُسخ $k'); }),
    ]));
}

// ── الهاتف: مسح باركود الشاشة (أو كتابة رمزها) ──────────────────────
class PairScanPage extends StatefulWidget {
  const PairScanPage({super.key});
  @override State<PairScanPage> createState() => _PairScanPageState();
}

class _PairScanPageState extends State<PairScanPage> {
  final _code = TextEditingController();
  bool _busy = false, _done = false;
  String _err = '';

  Future<void> _claim(String raw) async {
    if (_busy || _done) return;
    final m = RegExp(r'(\d{6})').firstMatch(raw);
    if (m == null) { setState(() => _err = 'رمز غير صحيح — امسح الباركود الظاهر على الشاشة'); return; }
    setState(() { _busy = true; _err = ''; });
    try {
      await Engage.call('tv_pair_claim', {'code': m.group(1), 'name': 'الشاشة'});
      Sound.check();
      setState(() => _done = true);
    } catch (e) { setState(() => _err = '$e'); }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, elevation: 0,
        title: Text('ربط شاشة', style: T.cairo(s: 18, w: FontWeight.w900, c: Colors.white))),
    body: _done
        ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF22C55E), size: 72),
            const SizedBox(height: 12),
            Text('تم ربط الشاشة ✓', style: T.cairo(s: 20, w: FontWeight.w900, c: Colors.white)),
            Text('ستفتح الشاشة باشتراكك خلال ثوانٍ', style: T.cairo(s: 13, c: Colors.white60)),
            const SizedBox(height: 20),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: C.gold, foregroundColor: Colors.black),
                onPressed: () => Navigator.pop(context), child: Text('تم', style: T.cairo(s: 14, w: FontWeight.w900, c: Colors.black))),
          ]))
        : ListView(padding: const EdgeInsets.all(16), children: [
            if (!kIsWeb) ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(height: 300, child: MobileScanner(
                onDetect: (cap) {
                  for (final b in cap.barcodes) {
                    final v = b.rawValue ?? '';
                    if (v.isNotEmpty) { _claim(v); break; }
                  }
                },
              )),
            ),
            const SizedBox(height: 14),
            Text('وجّه الكاميرا نحو الباركود الظاهر على الشاشة', textAlign: TextAlign.center, style: T.cairo(s: 14, w: FontWeight.w700, c: Colors.white)),
            const SizedBox(height: 18),
            Text('أو اكتب الرمز المكوّن من 6 أرقام', style: T.cairo(s: 12.5, c: Colors.white54)),
            const SizedBox(height: 8),
            TextField(
              controller: _code, keyboardType: TextInputType.number, maxLength: 6, textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 26, letterSpacing: 8, color: Colors.white, fontWeight: FontWeight.w900),
              decoration: InputDecoration(counterText: '', filled: true, fillColor: const Color(0xFF111113),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF2A2A2E)))),
              onChanged: (v) { if (v.length == 6) _claim(v); },
            ),
            if (_err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10),
                child: Text(_err, textAlign: TextAlign.center, style: T.cairo(s: 13, c: const Color(0xFFE05252)))),
            if (_busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(color: C.gold))),
          ]),
  ));
}

// ── الشاشة: وضع «الشاشة فقط» — باركود + رمز + تفعيل بكود ──────────
class TvPairScreen extends StatefulWidget {
  const TvPairScreen({super.key});
  @override State<TvPairScreen> createState() => _TvPairScreenState();
}

class _TvPairScreenState extends State<TvPairScreen> {
  String _code = '', _secret = '', _link = '', _err = '';
  Timer? _poll, _renew;
  bool _signing = false;

  @override
  void initState() { super.initState(); _new(); }
  @override
  void dispose() { _poll?.cancel(); _renew?.cancel(); super.dispose(); }

  Future<void> _new() async {
    _poll?.cancel(); _renew?.cancel();
    try {
      final r = await Engage.pub('tv_pair_new', {'name': 'TV'});
      if (!mounted) return;
      setState(() { _code = '${r['code']}'; _secret = '${r['secret']}'; _link = '${r['link']}'; _err = ''; });
      _poll = Timer.periodic(const Duration(seconds: 3), (_) => _check());
      _renew = Timer(Duration(seconds: ((r['ttl'] as num?)?.toInt() ?? 600) - 20), _new);
    } catch (e) {
      if (mounted) setState(() => _err = 'تعذّر الاتصال — تأكد من الإنترنت');
      _renew = Timer(const Duration(seconds: 8), _new);
    }
  }

  Future<void> _check() async {
    if (_signing || _code.isEmpty) return;
    try {
      final r = await Engage.pub('tv_pair_poll', {'code': _code, 'secret': _secret});
      if (r['ok'] == true && '${r['token'] ?? ''}'.isNotEmpty) {
        _signing = true;
        _poll?.cancel(); _renew?.cancel();
        await FirebaseAuth.instance.signInWithCustomToken('${r['token']}');
        await Sub.load();
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const Splash()), (_) => false);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    backgroundColor: const Color(0xFF07070A),
    body: Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 24), child: Row(children: [
      Expanded(flex: 5, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('TOTV+', style: T.cairo(s: 40, w: FontWeight.w900, c: C.gold)),
        const SizedBox(height: 8),
        Text('فعّل الشاشة من هاتفك', style: T.cairo(s: 30, w: FontWeight.w900, c: Colors.white)),
        const SizedBox(height: 18),
        for (final (i, t) in const [
          (1, 'افتح تطبيق TOTV+ على هاتفك'),
          (2, 'المزيد ← اشتراكي وأجهزتي ← ربط شاشة بالباركود'),
          (3, 'امسح الباركود — تفتح الشاشة باشتراكك فوراً'),
        ]) Padding(padding: const EdgeInsets.only(bottom: 12), child: Row(children: [
          Container(width: 34, height: 34, alignment: Alignment.center,
              decoration: const BoxDecoration(color: C.gold, shape: BoxShape.circle),
              child: Text('$i', style: T.cairo(s: 16, w: FontWeight.w900, c: Colors.black))),
          const SizedBox(width: 14),
          Expanded(child: Text(t, style: T.cairo(s: 19, w: FontWeight.w700, c: Colors.white70))),
        ])),
        const SizedBox(height: 18),
        Text('أو اكتب هذا الرمز في الهاتف', style: T.cairo(s: 16, c: Colors.white54)),
        Text(_code.isEmpty ? '— — — — — —' : _code.split('').join(' '), textDirection: TextDirection.ltr,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 44, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 6)),
        if (_err.isNotEmpty) Text(_err, style: T.cairo(s: 15, c: const Color(0xFFE05252))),
        const SizedBox(height: 22),
        Row(children: [
          FilledButton.icon(
            autofocus: true,
            style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16)),
            onPressed: () => RedeemCodeSheet.show(context),
            icon: const Icon(Icons.vpn_key_rounded), label: Text('تفعيل بكود', style: T.cairo(s: 17, w: FontWeight.w900, c: Colors.black))),
          const SizedBox(width: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24), padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16)),
            onPressed: _new, icon: const Icon(Icons.refresh_rounded), label: Text('رمز جديد', style: T.cairo(s: 17, w: FontWeight.w800, c: Colors.white))),
          const SizedBox(width: 12),
          TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FirebaseLoginPage())),
            child: Text('دخول بالبريد', style: T.cairo(s: 16, w: FontWeight.w700, c: Colors.white60))),
        ]),
      ])),
      const SizedBox(width: 40),
      Expanded(flex: 4, child: AspectRatio(aspectRatio: 1, child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
        child: _link.isEmpty
            ? const Center(child: CircularProgressIndicator(color: Colors.black))
            : QrImageView(data: _link, version: QrVersions.auto, backgroundColor: Colors.white,
                eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
                dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Colors.black)),
      ))),
    ]))),
  ));
}

/// ★ إعداد «وضع الشاشة»: الشاشة تبدأ بشاشة الباركود إن لم يكن هناك حساب
class TvMode {
  static const _k = 'tv_pair_mode_v1';
  static bool on = false;
  static Future<void> load() async { try { on = (await SPref.i).getBool(_k) ?? false; } catch (_) {} }
  static Future<void> set(bool v) async { on = v; try { await (await SPref.i).setBool(_k, v); } catch (_) {} }
}
