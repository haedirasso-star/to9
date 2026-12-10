part of '../../main.dart';

// ════════════════════════════════════════════════════════════════════
//  TOTV Player — وضع المشغّل
//  نفس تطبيق TOTV+ بتصميمه كاملاً، لكن:
//   • لا حسابات ولا اشتراكات ولا دفع داخل التطبيق
//   • المستخدم يضيف سيرفره (رابط + اسم مستخدم + كلمة مرور) ⇐ المحتوى من سيرفره فقط
//   • الريلز (من صنّاع محتوى TOTV) مع إبلاغ/إخفاء/حظر — متطلبات آبل للمحتوى المنشور
//  التبديل كله من ثابت واحد: kPlayer (constants.dart)
// ════════════════════════════════════════════════════════════════════
const kPlayerSupportEmail = 'support@totv.app';
const kPlayerTermsUrl = 'https://totv.app/player/terms.html';
const kPlayerPrivacyUrl = 'https://totv.app/player/privacy.html';
const kPlayerReportUrls = ['https://api.totv.online/app/report', 'https://totv-brain.haedirasso.workers.dev/app/report'];

class PlayerAccount {
  PlayerAccount._();

  /// تنظيف رابط السيرفر: يضيف http:// إن غاب ويحذف المسارات الزائدة
  static String cleanHost(String h) {
    var s = h.trim().replaceAll(' ', '');
    if (s.isEmpty) return s;
    if (!s.startsWith('http://') && !s.startsWith('https://')) s = 'http://$s';
    final u = Uri.tryParse(s);
    if (u == null || u.host.isEmpty) return s.replaceAll(RegExp(r'/+$'), '');
    return '${u.scheme}://${u.host}${u.hasPort ? ':${u.port}' : ''}';
  }

  /// التحقق من البيانات عند السيرفر قبل الحفظ ⇐ رسالة واضحة أو null (نجاح)
  static Future<String?> verify(String host, String user, String pass) async {
    try {
      final r = await Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 20),
        responseType: ResponseType.plain,
        validateStatus: (s) => s != null && s < 500,
      )).get('$host/player_api.php', queryParameters: {'username': user, 'password': pass});
      final j = jsonDecode('${r.data}');
      final u = j is Map ? j['user_info'] : null;
      if (u is! Map) return 'الرابط لا يبدو سيرفر بث صحيحاً — تأكد منه ومن المنفذ';
      if ('${u['auth']}' != '1') return 'اسم المستخدم أو كلمة المرور غير صحيحة';
      final st = '${u['status'] ?? ''}'.toLowerCase();
      if (st == 'expired') return 'انتهت صلاحية هذا الحساب عند مزوّد الخدمة';
      if (st.isNotEmpty && st != 'active') return 'الحساب غير فعّال عند مزوّد الخدمة';
      return null;
    } on DioException catch (e) {
      return e.type == DioExceptionType.connectionTimeout || e.type == DioExceptionType.receiveTimeout
          ? 'السيرفر لا يستجيب — تأكد من الرابط والمنفذ'
          : 'تعذّر الاتصال بالسيرفر — تأكد من الرابط';
    } catch (_) {
      return 'رد غير متوقع من السيرفر — تأكد من الرابط';
    }
  }

  /// تسجيل الخروج: حذف بيانات السيرفر من الجهاز والعودة لشاشة الإضافة
  static Future<void> signOut(BuildContext context) async {
    try { await Sub.clearAll(); } catch (_) {}
    AppState.clearAll();
    ListCache.clear();
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        PageRouteBuilder(pageBuilder: (_, __, ___) => const PlayerLoginPage(),
            transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c)),
        (_) => false);
  }
}

// ════════════════════════════════════════════════════════════════════
//  شاشة إضافة السيرفر — بنفس أسلوب شاشة دخول TOTV+
// ════════════════════════════════════════════════════════════════════
class PlayerLoginPage extends StatefulWidget {
  const PlayerLoginPage({super.key});
  @override
  State<PlayerLoginPage> createState() => _PlayerLoginPageState();
}

class _PlayerLoginPageState extends State<PlayerLoginPage> with TickerProviderStateMixin {
  final _host = TextEditingController(), _user = TextEditingController(), _pass = TextEditingController();
  bool _busy = false, _obscure = true;
  String? _err;
  late final AnimationController _bg = AnimationController(vsync: this, duration: const Duration(seconds: 8))..repeat(reverse: true);
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..forward();

  @override
  void initState() {
    super.initState();
    for (final c in [_host, _user, _pass]) { c.addListener(() => setState(() {})); }
  }

  @override
  void dispose() {
    _bg.dispose(); _in.dispose();
    _host.dispose(); _user.dispose(); _pass.dispose();
    super.dispose();
  }

  bool get _ready => _host.text.trim().isNotEmpty && _user.text.trim().isNotEmpty && _pass.text.isNotEmpty;

  Future<void> _connect() async {
    if (!_ready || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _err = null; });
    final h = PlayerAccount.cleanHost(_host.text);
    final u = _user.text.trim(), p = _pass.text.trim();
    final bad = await PlayerAccount.verify(h, u, p);
    if (!mounted) return;
    if (bad != null) {
      Sound.hapticM();
      setState(() { _busy = false; _err = bad; });
      return;
    }
    await Sub.activateVip(host: h, username: u, password: p);
    AppState.clearAll();
    ListCache.clear();
    unawaited(AppState.loadAll(force: true).then((_) => AppState.notifyContent()));
    Sound.hapticOk();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        PageRouteBuilder(pageBuilder: (_, __, ___) => const Shell(),
            transitionDuration: const Duration(milliseconds: 500),
            transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c)),
        (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final compact = mq.viewInsets.bottom > 0;
    final heroH = compact ? mq.size.height * 0.20 : mq.size.height * 0.36;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: true,
        body: Column(children: [
          // ── المشهد العلوي: الشعار الذهبي مع توهّج هادئ ──
          AnimatedContainer(
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
            height: heroH,
            width: double.infinity,
            child: AnimatedBuilder(
              animation: _bg,
              builder: (_, __) => Stack(fit: StackFit.expand, children: [
                DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(
                  center: Alignment(0, -0.1 + _bg.value * 0.15), radius: 0.95,
                  colors: [C.gold.withOpacity(0.20 + _bg.value * 0.06), C.goldBg.withOpacity(0.5), Colors.black],
                  stops: const [0, 0.45, 1],
                ))),
                const IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  stops: [0.0, 0.7, 1.0],
                  colors: [Color(0x00000000), Color(0x22000000), Color(0xFF000000)],
                )))),
                Center(child: Padding(
                  padding: EdgeInsets.only(top: mq.padding.top),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    DecoratedBox(
                      decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                        BoxShadow(color: C.gold.withOpacity(0.35), blurRadius: 40, spreadRadius: 2),
                      ]),
                      child: Image.asset('assets/images/brand_t.png', height: compact ? 54 : 84,
                          filterQuality: FilterQuality.medium,
                          errorBuilder: (_, __, ___) => const Icon(Icons.play_circle_fill_rounded, color: C.gold, size: 64)),
                    ),
                    if (!compact) ...[
                      const SizedBox(height: 14),
                      Directionality(textDirection: TextDirection.ltr, child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('TOTV', style: T.cairo(s: 30, w: FontWeight.w900, c: Colors.white, ls: 3)),
                        const SizedBox(width: 8),
                        Text('PLAYER', style: T.cairo(s: 13, w: FontWeight.w800, c: C.gold, ls: 3)),
                      ])),
                    ],
                  ]),
                )),
              ]),
            ),
          ),
          // ── اللوحة ──
          Expanded(child: FadeTransition(
            opacity: CurvedAnimation(parent: _in, curve: Curves.easeOut),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(22, 4, 22, 20 + mq.padding.bottom),
              child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('أضف حسابك', textAlign: TextAlign.center, style: T.cairo(s: 24, w: FontWeight.w900, c: Colors.white)),
                  const SizedBox(height: 4),
                  Text('أدخل بيانات الحساب التي حصلت عليها من مزوّد الخدمة',
                      textAlign: TextAlign.center, style: T.cairo(s: FS.md, c: Colors.white60, w: FontWeight.w600)),
                  const SizedBox(height: 22),
                  _field(_host, 'رابط السيرفر', 'http://example.com:8080', Icons.dns_rounded, url: true),
                  const SizedBox(height: 12),
                  _field(_user, 'اسم المستخدم', 'username', Icons.person_rounded),
                  const SizedBox(height: 12),
                  _field(_pass, 'كلمة المرور', 'password', Icons.lock_rounded,
                      obscure: _obscure,
                      suffix: GestureDetector(
                        onTap: () => setState(() => _obscure = !_obscure),
                        child: Icon(_obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: C.dim, size: 19))),
                  if (_err != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(color: C.red.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.red.withOpacity(0.3))),
                      child: Row(children: [
                        const Icon(Icons.error_outline_rounded, color: C.red, size: 18),
                        const SizedBox(width: 9),
                        Expanded(child: Text(_err!, style: T.cairo(s: FS.sm, c: C.red))),
                      ])),
                  ],
                  const SizedBox(height: 22),
                  GestureDetector(
                    onTap: _ready && !_busy ? _connect : null,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: _ready ? 1 : 0.5,
                      child: Container(height: 56,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFFFFE27A), C.gold]),
                          borderRadius: BorderRadius.circular(R.md),
                          boxShadow: [BoxShadow(color: C.gold.withOpacity(0.35), blurRadius: 18, offset: const Offset(0, 4))]),
                        child: Center(child: _busy
                          ? Row(mainAxisSize: MainAxisSize.min, children: [
                              const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.black)),
                              const SizedBox(width: 11),
                              Text('جارٍ الاتصال بالسيرفر…', style: T.cairo(s: FS.sm, w: FontWeight.w800, c: Colors.black)),
                            ])
                          : Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.login_rounded, color: Colors.black, size: 21),
                              const SizedBox(width: 8),
                              Text('دخول', style: T.cairo(s: FS.lg, w: FontWeight.w900, c: Colors.black)),
                            ]))),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.lock_rounded, size: 12, color: C.dim),
                    const SizedBox(width: 5),
                    Text('تُحفظ بياناتك على جهازك فقط', style: T.caption(c: C.dim)),
                  ]),
                  const SizedBox(height: 14),
                  Center(child: GestureDetector(
                    onTap: () => PlayerAbout.show(context),
                    child: Text('ما هو TOTV Player؟', style: T.cairo(s: FS.md, c: C.gold, w: FontWeight.w800)))),
                  const SizedBox(height: 10),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    GestureDetector(onTap: () => PlayerLegalPage.open(context, privacy: false),
                        child: Text('شروط الاستخدام', style: T.caption(c: Colors.white54))),
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text('·', style: T.caption(c: Colors.white38))),
                    GestureDetector(onTap: () => PlayerLegalPage.open(context, privacy: true),
                        child: Text('الخصوصية', style: T.caption(c: Colors.white54))),
                  ]),
                ],
              ))),
            ),
          )),
        ]),
      ),
    );
  }

  Widget _field(TextEditingController c, String label, String hint, IconData icon,
      {bool obscure = false, Widget? suffix, bool url = false}) =>
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: T.cairo(s: FS.sm, w: FontWeight.w700, c: C.textSec)),
      const SizedBox(height: 7),
      Directionality(
        textDirection: TextDirection.ltr,
        child: TextField(
          controller: c,
          obscureText: obscure,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: url ? TextInputType.url : TextInputType.text,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) { if (_ready) _connect(); },
          style: T.cairo(s: FS.md, c: C.textPri),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: T.cairo(s: FS.sm, c: C.dim),
            prefixIcon: Icon(icon, color: C.gold, size: 19),
            suffixIcon: suffix == null ? null : Padding(padding: const EdgeInsetsDirectional.only(end: 12), child: suffix),
            suffixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            filled: true, fillColor: Colors.white.withOpacity(0.04),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md),
                borderSide: BorderSide(color: Colors.white.withOpacity(0.1))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md),
                borderSide: const BorderSide(color: C.gold, width: 1.5)),
          ),
        ),
      ),
    ]);
}

// ════════════════════════════════════════════════════════════════════
//  «ما هو TOTV Player؟»
// ════════════════════════════════════════════════════════════════════
class PlayerAbout {
  static void show(BuildContext context) => showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => Directionality(textDirection: TextDirection.rtl, child: Container(
      decoration: const BoxDecoration(color: Color(0xFF121214), borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
      child: SafeArea(top: false, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 18),
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(3)))),
        Text('ما هو TOTV Player؟', style: T.cairo(s: FS.xl, w: FontWeight.w900, c: Colors.white)),
        const SizedBox(height: 10),
        Text('TOTV Player مشغّل وسائط فقط، ولا يحتوي ولا يبيع أي قنوات أو أفلام أو اشتراكات.\n\n'
            'لتشغيل المحتوى تحتاج حساباً (رابط سيرفر + اسم مستخدم + كلمة مرور) من مزوّد خدمة تشترك لديه، '
            'والمزوّد وحده مسؤول عن المحتوى الذي يقدّمه.\n\n'
            'بياناتك تبقى على جهازك ولا تُرسل إلا إلى السيرفر الذي تضيفه.',
            style: T.cairo(s: FS.md, c: Colors.white70, w: FontWeight.w500, h: 1.75)),
      ])),
    )),
  );
}

// ════════════════════════════════════════════════════════════════════
//  الشروط والخصوصية (نفس النص المنشور على totv.app/player)
// ════════════════════════════════════════════════════════════════════
class PlayerLegalPage extends StatelessWidget {
  final bool privacy;
  const PlayerLegalPage({super.key, required this.privacy});

  static void open(BuildContext context, {required bool privacy}) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlayerLegalPage(privacy: privacy)));

  static const _terms = [
    ('ما هو التطبيق', 'TOTV Player مشغّل وسائط يتيح لك تشغيل المحتوى من سيرفر تملك بيانات الدخول إليه. التطبيق لا يحتوي ولا يوفّر ولا يبيع أي قنوات أو أفلام أو مسلسلات أو اشتراكات.'),
    ('مسؤولية المحتوى', 'أنت مسؤول عن التأكد من أن لديك الحق في مشاهدة المحتوى الذي تضيفه. مزوّد الخدمة هو المسؤول وحده عن المحتوى الذي يقدّمه وعن ترخيصه.'),
    ('الريلز', 'قسم الريلز يعرض مقاطع قصيرة ينشرها فريق TOTV وصنّاع محتوى متعاونون معه. لا نتسامح مع أي محتوى مسيء أو يحض على الكراهية أو العنف أو المحتوى الجنسي. يمكنك الإبلاغ عن أي مقطع أو إخفاؤه أو حظر صانعه، ويُخفى المقطع المبلَّغ عنه فوراً عندك ويراجعه فريقنا خلال 24 ساعة ويُحذف إن خالف هذه الشروط.'),
    ('الإعلانات', 'قد يعرض التطبيق إعلانات من رعاة ومعلنين. لا تُستخدم أي بيانات شخصية لاستهداف الإعلانات.'),
    ('الاستخدام المقبول', 'يُمنع استخدام التطبيق لأي غرض مخالف للقانون أو للوصول إلى سيرفرات لا تملك إذناً باستخدامها.'),
    ('إخلاء المسؤولية', 'يُقدَّم التطبيق «كما هو» دون ضمانات، ولا نتحمل مسؤولية أي سيرفر خارجي أو محتواه.'),
    ('التواصل', 'للاستفسارات والبلاغات: $kPlayerSupportEmail'),
  ];

  static const _privacy = [
    ('لا حسابات', 'لا نطلب إنشاء حساب ولا نجمع اسمك أو بريدك أو رقمك.'),
    ('بيانات السيرفر', 'رابط السيرفر واسم المستخدم وكلمة المرور تُحفظ على جهازك فقط، وتُرسل إلى السيرفر الذي أضفته أنت لا إلى غيره.'),
    ('على جهازك', 'المفضلة وسجل المشاهدة والتنزيلات والإعدادات تُحفظ على جهازك فقط.'),
    ('الريلز والإعلانات', 'تُحمَّل من خوادم TOTV دون أي معرّف شخصي. عند الإبلاغ عن مقطع نرسل رقم المقطع وسبب البلاغ فقط.'),
    ('لا تتبّع', 'لا نستخدم أدوات تتبع إعلاني ولا نبيع أي بيانات. حذف التطبيق يحذف كل بياناته من جهازك.'),
    ('التواصل', kPlayerSupportEmail),
  ];

  @override
  Widget build(BuildContext context) {
    final items = privacy ? _privacy : _terms;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          title: Text(privacy ? 'سياسة الخصوصية' : 'شروط الاستخدام', style: T.cairo(s: FS.xl, w: FontWeight.w900, c: Colors.white)),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: ListView(padding: const EdgeInsets.fromLTRB(22, 6, 22, 40), children: [
          Text('آخر تحديث: ديسمبر 2026', style: T.caption(c: Colors.white38)),
          for (final (h, b) in items) ...[
            const SizedBox(height: 20),
            Text(h, style: T.cairo(s: FS.lg, w: FontWeight.w800, c: C.gold)),
            const SizedBox(height: 6),
            Text(b, style: T.cairo(s: FS.md, w: FontWeight.w500, c: Colors.white70, h: 1.8)),
          ],
          const SizedBox(height: 26),
          GestureDetector(
            onTap: () => launchUrl(Uri.parse(privacy ? kPlayerPrivacyUrl : kPlayerTermsUrl), mode: LaunchMode.externalApplication),
            child: Text('النسخة المنشورة على الموقع', style: T.cairo(s: FS.sm, c: Colors.white54, w: FontWeight.w700)
                .copyWith(decoration: TextDecoration.underline, decorationColor: Colors.white38)),
          ),
        ]),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════
//  الريلز: إبلاغ · إخفاء · حظر صانع المحتوى (متطلبات آبل 1.2)
// ════════════════════════════════════════════════════════════════════
class ReelModeration {
  ReelModeration._();
  static const _k = 'reels_hidden_v1';
  static Set<String> _hidden = {};
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try { _hidden = ((await SPref.i).getStringList(_k) ?? const []).toSet(); } catch (_) {}
  }

  static String _authorOf(Reel r) => r.brand.trim();

  static bool isHidden(Reel r) =>
      _hidden.contains(r.id) || (_authorOf(r).isNotEmpty && _hidden.contains('a:${_authorOf(r)}'));

  static Future<void> _add(String key) async {
    _hidden.add(key);
    try { await (await SPref.i).setStringList(_k, _hidden.toList()); } catch (_) {}
    Reels.list.removeWhere(isHidden);
    Reels.rev.value++;
  }

  static Future<void> _report(Reel r, String reason) async {
    await _add(r.id);
    final dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 8), receiveTimeout: const Duration(seconds: 10),
        validateStatus: (_) => true));
    for (final u in kPlayerReportUrls) {
      try {
        final res = await dio.post(u, data: jsonEncode({'reel': r.id, 'reason': reason, 'title': r.title}),
            options: Options(contentType: 'application/json'));
        if ((res.statusCode ?? 500) < 300) break;
      } catch (_) {}
    }
  }

  static void _toast(BuildContext context, String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(m, style: T.cairo(s: FS.sm, c: Colors.black, w: FontWeight.w700)),
      backgroundColor: C.gold, behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 3)));

  static Widget _sheet(List<Widget> children) => Directionality(textDirection: TextDirection.rtl, child: Container(
    decoration: const BoxDecoration(color: Color(0xFF121214), borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    padding: const EdgeInsets.fromLTRB(10, 12, 10, 16),
    child: SafeArea(top: false, child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(3))),
      ...children,
    ])),
  ));

  static Widget _tile(IconData i, String t, VoidCallback f, {Color c = Colors.white}) => ListTile(
    leading: Icon(i, color: c), title: Text(t, style: T.cairo(s: FS.md + 1, w: FontWeight.w700, c: c)), onTap: f);

  static Future<void> show(BuildContext context, Reel r) async {
    final a = await showModalBottomSheet<String>(context: context, backgroundColor: Colors.transparent,
      builder: (c) => _sheet([
        _tile(Icons.flag_outlined, 'إبلاغ عن المقطع', () => Navigator.pop(c, 'report'), c: C.red),
        _tile(Icons.visibility_off_outlined, 'لست مهتماً — إخفاء', () => Navigator.pop(c, 'hide')),
        if (_authorOf(r).isNotEmpty) _tile(Icons.block_rounded, 'حظر ${_authorOf(r)}', () => Navigator.pop(c, 'block')),
        _tile(Icons.description_outlined, 'شروط الاستخدام', () => Navigator.pop(c, 'terms')),
      ]));
    if (a == null || !context.mounted) return;
    switch (a) {
      case 'hide':
        await _add(r.id);
        if (context.mounted) _toast(context, 'لن يظهر هذا المقطع مجدداً');
      case 'block':
        await _add('a:${_authorOf(r)}');
        if (context.mounted) _toast(context, 'حُظر ${_authorOf(r)} — لن تظهر مقاطعه بعد الآن');
      case 'terms':
        PlayerLegalPage.open(context, privacy: false);
      case 'report':
        final why = await showModalBottomSheet<String>(context: context, backgroundColor: Colors.transparent,
          builder: (c) => _sheet([
            Padding(padding: const EdgeInsets.all(10), child: Text('سبب الإبلاغ', style: T.cairo(s: FS.lg, w: FontWeight.w900, c: Colors.white))),
            for (final w in const ['محتوى مسيء أو يحض على الكراهية', 'عنف أو محتوى صادم', 'محتوى جنسي',
                'معلومات مضللة', 'انتهاك حقوق ملكية', 'سبب آخر'])
              _tile(Icons.chevron_left_rounded, w, () => Navigator.pop(c, w)),
          ]));
        if (why == null) return;
        await _report(r, why);
        if (context.mounted) _toast(context, 'شكراً لك — أُخفي المقطع وسيراجعه فريقنا خلال 24 ساعة');
    }
  }
}

// ════════════════════════════════════════════════════════════════════
//  السيرفر لم يُرجع محتوى ⇐ رسالة واضحة + إعادة المحاولة + تغيير الحساب
// ════════════════════════════════════════════════════════════════════
class PlayerNoContent extends StatelessWidget {
  final Future<void> Function() onRetry;
  const PlayerNoContent({super.key, required this.onRetry});
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: C.bg,
      body: Center(child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 78, height: 78,
            decoration: BoxDecoration(color: C.goldBg, shape: BoxShape.circle, border: Border.all(color: C.gold.withOpacity(0.35))),
            child: const Icon(Icons.wifi_tethering_error_rounded, color: C.gold, size: 34)),
          const SizedBox(height: 18),
          Text('لم يصل أي محتوى من السيرفر', textAlign: TextAlign.center, style: T.cairo(s: FS.xl, w: FontWeight.w900, c: Colors.white)),
          const SizedBox(height: 6),
          Text('تأكد من اتصالك بالإنترنت ومن أن حسابك فعّال عند مزوّد الخدمة',
              textAlign: TextAlign.center, style: T.cairo(s: FS.md, c: Colors.white60, w: FontWeight.w600)),
          const SizedBox(height: 22),
          GestureDetector(
            onTap: onRetry,
            child: Container(height: 50, width: 220,
              decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFE27A), C.gold]),
                  borderRadius: BorderRadius.circular(R.md)),
              child: Center(child: Text('إعادة المحاولة', style: T.cairo(s: FS.md, w: FontWeight.w900, c: Colors.black))))),
          const SizedBox(height: 12),
          TextButton(onPressed: () => PlayerAccount.signOut(context),
              child: Text('تغيير الحساب', style: T.cairo(s: FS.md, c: C.gold, w: FontWeight.w800))),
        ]),
      )),
    ),
  );
}

// ════════════════════════════════════════════════════════════════════
//  قسم «مباشر» (مكان «رياضة» في TOTV+): نفس صفحة القنوات المباشرة بلا المباريات
// ════════════════════════════════════════════════════════════════════
class _PlayerLiveTab extends StatelessWidget {
  const _PlayerLiveTab();
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: Colors.black,
      body: Column(children: [
        const SectionTopBar(current: 3),
        Expanded(child: MediaQuery.removePadding(
          context: context, removeTop: true,
          child: const Directionality(textDirection: TextDirection.ltr, child: LivePage()))),
      ]),
    ),
  );
}
