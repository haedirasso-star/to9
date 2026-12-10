part of '../../main.dart';

// ════════════════════════════════════════════════════════════════════
//  خطوات الاشتراك (بلا صفحة تعليمات):
//   1) الباقة  →  2) طريقة الدفع  →  3) الاسم ورقم الهاتف
//   →  4) رقم التحويل + إرفاق صورة الحوالة  →  تم: رقم الطلب + تتبّع + شكوى
//  الطلب يُكتب في Firestore (orders) كما في النظام السابق تماماً،
//  فلوحة الإدارة وتتبّع الطلبات يعملان بلا أي تغيير.
// ════════════════════════════════════════════════════════════════════
class SubscribeFlowPage extends StatefulWidget {
  const SubscribeFlowPage({super.key});

  static void open(BuildContext ctx) {
    if (AuthService.currentUser == null) { showLoginGate(ctx); return; }
    PayMethod.loadOverrides();
    // ★ v4.0: صفحة معتمة بحركة عادية — كانت الصفحة السابقة تظهر خلفها أثناء التلاشي
    Navigator.push(ctx, MaterialPageRoute(builder: (_) => const SubscribeFlowPage()));
  }

  @override State<SubscribeFlowPage> createState() => _SubscribeFlowPageState();
}

class _SubscribeFlowPageState extends State<SubscribeFlowPage> {
  int _step = 0;                 // 0 باقة · 1 طريقة · 2 الاسم · 3 التحويل · 4 تم
  PayPlan _plan = PayPlan.all.first;
  String _device = 'android';   // ★ v4.0: جهاز المشاهدة (باقات 3 أشهر+ تشمل كل الأجهزة)
  String _period = PlanCatalog.defaultPeriod;   // ★ v3.6: شهري/سنوي (بأسلوب بطاقات TOD)
  PayMethod? _method;
  final _name  = TextEditingController();
  final _phone = TextEditingController();
  bool _busy = false, _uploading = false;
  String _err = '', _orderId = '', _receiptB64 = '', _receiptUrl = '';
  // ★ v3.8: قراءة الإيصال على الهاتف + حالة التفعيل الآلي
  String _ocrText = '', _imgSha = '', _imgDhash = '';
  bool _ocrFailed = false;
  String _rcStatus = '', _rcMsg = '';   // activated · pending · review
  Timer? _rcPoll;
  Future<void>? _upload;           // رفع الإيصال إلى Storage (احتياط للصور الكبيرة)
  // ★ v3.5: كارت الشحن (آسيا سيل أو أي طريقة نوعها card)
  final _card = TextEditingController();
  Uint8List? _cardPhoto;
  String get _cardDigits => _card.text.replaceAll(RegExp(r'\D'), '');
  bool get _cardOk => _cardDigits.length >= 10 && _cardDigits.length <= 20 && _cardPhoto != null;
  bool get _isCard => _method?.kind == 'card';
  static const _kMaxB64 = 780000;  // حد آمن داخل مستند Firestore (الحد 1MiB)

  static const _steps = ['الباقة', 'الدفع', 'بياناتك', 'التحويل'];

  @override
  void initState() {
    super.initState();
    final u = FirebaseAuth.instance.currentUser;
    if ((u?.displayName ?? '').isNotEmpty) _name.text = u!.displayName!;
    PayMethod.rev.addListener(_r);
    UserCountry.rev.addListener(_r);
    PlanCatalog.rev.addListener(_onPlans);
    SportsFeed.rev.addListener(_r);
    PlanCatalog.load();
    SportsFeed.load();
    final t = PlanCatalog.tiers.firstWhere((x) => x.highlight, orElse: () => PlanCatalog.tiers.first);
    _plan = PlanCatalog.toPay(t, PlanCatalog.period(_period));
  }

  void _onPlans() {
    if (!mounted) return;
    setState(() {
      if (!PlanCatalog.periods.any((p) => p.id == _period)) _period = PlanCatalog.defaultPeriod;
    });
  }

  void _r() { if (mounted) setState(() {}); }

  @override
  void dispose() {
    _rcPoll?.cancel();
    PayMethod.rev.removeListener(_r);
    UserCountry.rev.removeListener(_r);
    PlanCatalog.rev.removeListener(_onPlans);
    SportsFeed.rev.removeListener(_r);
    _name.dispose(); _phone.dispose(); _card.dispose();
    super.dispose();
  }

  void _go(int s) { Sound.hapticL(); FocusScope.of(context).unfocus(); setState(() { _step = s; _err = ''; }); }

  void _back() {
    if (_step == 0 || _step == 4) { Navigator.pop(context); return; }
    _go(_step - 1);
  }

  bool get _phoneOk => _phone.text.replaceAll(RegExp(r'\D'), '').length >= 10;
  bool get _nameOk  => _name.text.trim().length >= 2;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: PopScope(
        canPop: _step == 0 || _step == 4,
        onPopInvokedWithResult: (did, _) { if (!did) _back(); },
        child: Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(child: Column(children: [
            _header(),
            Expanded(child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(
                position: Tween(begin: const Offset(-0.04, 0), end: Offset.zero).animate(a), child: c)),
              child: KeyedSubtree(key: ValueKey(_step), child: switch (_step) {
                0 => _plans(),
                1 => _methods(),
                2 => _details(),
                3 => _isCard ? _cardForm() : _transfer(),
                _ => _done(),
              }),
            )),
          ])),
        ),
      ),
    );
  }

  // ── الترويسة + شريط الخطوات ─────────────────────────────────────
  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
    child: Column(children: [
      Row(children: [
        IconButton(
          icon: Icon(_step == 4 || _step == 0 ? Icons.close_rounded : Icons.arrow_forward_ios_rounded,
              color: Colors.white, size: _step == 4 || _step == 0 ? 26 : 18),
          onPressed: _back),
        Expanded(child: Text(_step == 4 ? 'تم إرسال طلبك' : 'الاشتراك في TOTV+',
            style: T.cairo(s: FS.lg, w: FontWeight.w800, c: Colors.white))),
        if (_step < 4)
          Text('${_step + 1} / 4', style: T.cairo(s: FS.sm, c: Colors.white54, w: FontWeight.w700)),
      ]),
      if (_step < 4) ...[
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 8),
          child: Row(children: [
            for (int i = 0; i < 4; i++) ...[
              Expanded(child: Column(children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: 4,
                  decoration: BoxDecoration(
                    color: i <= _step ? C.gold : Colors.white12,
                    borderRadius: BorderRadius.circular(2)),
                ),
                const SizedBox(height: 5),
                Text(_steps[i], style: T.cairo(s: 11.5, w: FontWeight.w700,
                    c: i == _step ? Colors.white : Colors.white38)),
              ])),
              if (i < 3) const SizedBox(width: 6),
            ],
          ]),
        ),
      ],
    ]),
  );

  Widget _bottomBtn(String label, VoidCallback? onTap, {bool busy = false}) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
    child: SizedBox(
      height: 56, width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: C.gold, foregroundColor: Colors.black,
          disabledBackgroundColor: const Color(0xFF3A3424), disabledForegroundColor: Colors.white38,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        onPressed: busy ? null : onTap,
        child: busy
            ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black))
            : Text(label, style: T.cairo(s: FS.lg, w: FontWeight.w900, c: onTap == null ? Colors.white38 : Colors.black)),
      ),
    ),
  );

  // ══ 1) الباقة ════════════════════════════════════════════════════
  Widget _plans() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
    children: [
      Center(child: Text('اختر باقتك', style: T.cairo(s: 26, w: FontWeight.w900, c: Colors.white))),
      const SizedBox(height: 14),
      _periodToggle(),
      const SizedBox(height: 18),
      for (final t in PlanCatalog.tiers) _todCard(t),
      _trust(),
      TextButton.icon(
        onPressed: () { final nav = Navigator.of(context); nav.pop(); RedeemCodeSheet.show(nav.context); },
        icon: const Icon(Icons.vpn_key_rounded, color: C.gold, size: 18),
        label: Text('لديك كود تفعيل؟ فعّله فوراً',
            style: T.cairo(s: FS.md, c: C.gold, w: FontWeight.w700)),
      ),
    ],
  );

  // ── المدة: شهر · 3 أشهر · 6 أشهر · سنة ─────────────────────────────
  Widget _periodToggle() => Container(
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(color: const Color(0xFF1C1C1E), borderRadius: BorderRadius.circular(40)),
    child: Row(children: [
      for (final p in PlanCatalog.periods)
        Expanded(child: GestureDetector(
          onTap: () { Sound.hapticL(); setState(() => _period = p.id); },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: _period == p.id ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(32)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(p.label,
                  style: T.cairo(s: 15.5, w: FontWeight.w900, c: _period == p.id ? Colors.black : Colors.white70))),
              if (PlanCatalog.freeNote(p).isNotEmpty)
                FittedBox(fit: BoxFit.scaleDown, child: Text(PlanCatalog.freeNote(p),
                    style: T.cairo(s: 10.5, w: FontWeight.w800,
                        c: _period == p.id ? const Color(0xFFB8860B) : const Color(0xFFFFC107)))),
            ]),
          ),
        )),
    ]),
  );

  // ── بطاقة الباقة (بأسلوب TOD) ───────────────────────────────────────
  Widget _todCard(PlanTier t) {
    final p = PlanCatalog.period(_period);
    final price = PlanCatalog.priceMap(t)[p.id];
    if (price == null || price <= 0) return const SizedBox.shrink();
    final hi = t.highlight;
    final note = PlanCatalog.freeNote(p, t);
    final leagues = t.showLeagues ? PlanCatalog.leaguesOf(t) : const <FxLeague>[];
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: const Color(0xFF0E0E10),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: hi ? const Color(0xFFFFC107) : Colors.white70, width: hi ? 1.6 : 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (t.badge.isNotEmpty) Container(
          color: hi ? const Color(0xFFFFC107) : Colors.white12,
          padding: const EdgeInsets.symmetric(vertical: 9),
          alignment: Alignment.center,
          child: Text(t.badge, style: T.cairo(s: 17, w: FontWeight.w800, c: hi ? Colors.black : Colors.white)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart,
                    child: Text(t.name, style: T.cairo(s: 26, w: FontWeight.w900, c: Colors.white, h: 1.15))),
                if (note.isNotEmpty) Text(note, style: T.cairo(s: 15, w: FontWeight.w600, c: Colors.white54)),
              ])),
              const SizedBox(width: 10),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Directionality(textDirection: TextDirection.ltr, child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                    Text(PlanCatalog.fmt(price), style: T.cairo(s: 30, w: FontWeight.w900,
                        c: hi ? const Color(0xFFFFC107) : Colors.white, h: 1.0)),
                    const SizedBox(width: 4),
                    Padding(padding: const EdgeInsets.only(bottom: 3),
                        child: Text(PlanCatalog.cur, style: T.cairo(s: 13, w: FontWeight.w900,
                            c: hi ? const Color(0xFFFFC107) : Colors.white))),
                  ])),
                Text(p.unit, style: T.cairo(s: 15, w: FontWeight.w600, c: Colors.white54)),
              ]),
            ]),
            const SizedBox(height: 18),
            for (final f in t.features) Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                Icon(f.$2 ? Icons.check_rounded : Icons.close_rounded, size: 26,
                    color: f.$2 ? const Color(0xFFFFC107) : const Color(0xFFE53935)),
                const SizedBox(width: 10),
                Expanded(child: Text(f.$1, style: T.cairo(s: 16, w: FontWeight.w600, c: Colors.white70))),
              ]),
            ),
            if (leagues.isNotEmpty) ...[
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 4, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10, crossAxisSpacing: 10,
                children: [
                  for (final (i, l) in leagues.indexed) _leagueTile(l, hi, i),
                  _moreTile(),
                ],
              ),
            ],
            if (!t.showLeagues && t.sports.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                decoration: BoxDecoration(color: const Color(0xFF2A2A2D), borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  Text('جميع الرياضات', style: T.cairo(s: 15, w: FontWeight.w800, c: const Color(0xFFFFC107))),
                  const SizedBox(width: 14),
                  Expanded(child: Text(t.sports, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: T.cairo(s: 13.5, w: FontWeight.w600, c: Colors.white54))),
                ]),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(height: 56, child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: hi ? const Color(0xFFFFC107) : Colors.white, foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              onPressed: () {
                Sound.hapticL();
                setState(() => _plan = PlanCatalog.toPay(t, p));
                _go(1);
              },
              child: Text('اشترك الآن', style: T.cairo(s: 19, w: FontWeight.w900, c: Colors.black)),
            )),
          ]),
        ),
      ]),
    );
  }

  static const _tileColors = [Color(0xFF3D1A78), Color(0xFF1F3A93), Color(0xFFE63946), Color(0xFF0B6E4F),
    Color(0xFFB5121B), Color(0xFF0B3D91), Color(0xFF7A1630)];

  Widget _leagueTile(FxLeague l, bool hi, int i) => Container(
    decoration: BoxDecoration(
      color: hi ? (l.color ?? _tileColors[i % _tileColors.length]) : const Color(0xFF2A2A2D),
      borderRadius: BorderRadius.circular(18),
    ),
    padding: const EdgeInsets.all(14),
    child: ColorFiltered(
      colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
      child: CachedNetworkImage(imageUrl: SportsFeed.url(l.logo), fit: BoxFit.contain, memCacheWidth: 160,
          errorWidget: (_, __, ___) => Center(child: Text(l.ar, maxLines: 2, textAlign: TextAlign.center,
              style: T.cairo(s: 10, w: FontWeight.w800, c: Colors.white)))),
    ),
  );

  Widget _moreTile() => Container(
    decoration: BoxDecoration(color: const Color(0xFF2A2A2D), borderRadius: BorderRadius.circular(18)),
    alignment: Alignment.center,
    child: Text('&\nالمزيد', textAlign: TextAlign.center,
        style: T.cairo(s: 16, w: FontWeight.w700, c: Colors.white70, h: 1.2)),
  );

  // ── شريط الثقة ────────────────────────────────────────────────────
  Widget _trust() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
      for (final (i, t) in const [
        (Icons.lock_rounded, 'دفع آمن'), (Icons.bolt_rounded, 'تفعيل خلال دقائق'), (Icons.support_agent_rounded, 'دعم مباشر'),
      ]) Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(i, size: 15, color: Colors.white54),
        const SizedBox(width: 4),
        Text(t, style: T.cairo(s: 11.5, c: Colors.white54, w: FontWeight.w700)),
      ]),
    ]),
  );

  // ── ملخص الطلب (أعلى خطوات الدفع) ───────────────────────────────────
  Widget _summary() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: const Color(0xFF15120A), borderRadius: BorderRadius.circular(14),
      border: Border.all(color: C.gold.withOpacity(0.35))),
    child: Row(children: [
      const Icon(Icons.workspace_premium_rounded, color: C.gold, size: 24),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('باقة ${_plan.title}', style: T.cairo(s: FS.md, w: FontWeight.w900, c: Colors.white)),
        Text('TOTV+ Premium', style: T.cairo(s: 11.5, c: Colors.white54, w: FontWeight.w600)),
      ])),
      Text('${_plan.price} ${_plan.currency}', style: T.cairo(s: 18, w: FontWeight.w900, c: C.gold)),
      const SizedBox(width: 6),
      GestureDetector(onTap: () => _go(0),
          child: Text('تغيير', style: T.cairo(s: FS.sm, c: Colors.white70, w: FontWeight.w800)
              .copyWith(decoration: TextDecoration.underline))),
    ]),
  );

  // ══ 2) طريقة الدفع ═══════════════════════════════════════════════
  Widget _methods() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
    children: [
      _summary(),
      const SizedBox(height: 16),
      DeviceChoice(value: _device, days: _plan.days, onChanged: (v) => setState(() => _device = v)),
      const SizedBox(height: 18),
      Text('اختر طريقة الدفع', style: T.cairo(s: 22, w: FontWeight.w900, c: Colors.white)),
      if (UserCountry.code.isNotEmpty) Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text('الطرق المتاحة في ${UserCountry.name}',
            style: T.cairo(s: FS.sm, c: Colors.white54, w: FontWeight.w600))),
      const SizedBox(height: 16),
      for (final m in PayMethod.visible) _methodCard(m),
      _trust(),
    ],
  );

  Widget _methodCard(PayMethod m) {
    final c = Color(m.color);
    return GestureDetector(
      onTap: () {
        Sound.hapticL();
        if (m.kind == 'whatsapp') {
          final wa = (m.liveNumber.isNotEmpty ? m.liveNumber : RC.whatsapp).replaceAll(RegExp(r'[^0-9]'), '');
          final u = FirebaseAuth.instance.currentUser;
          final msg = Uri.encodeComponent('مرحباً، أريد الاشتراك في TOTV+\n'
              'الباقة: ${_plan.title} (${_plan.price} ${_plan.currency})\nالبريد: ${u?.email ?? '—'}');
          if (wa.isNotEmpty) {
            launchUrl(Uri.parse('https://wa.me/$wa?text=$msg'), mode: LaunchMode.externalApplication);
          }
          return;
        }
        setState(() => _method = m);
        _go(2);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF141417),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF26262C)),
        ),
        child: Row(children: [
          Container(
            width: 58, height: 50, padding: EdgeInsets.all(m.id == 'asiacell' ? 0 : 6),
            decoration: BoxDecoration(
              color: m.id == 'asiacell' ? Colors.transparent : m.asset != null ? Colors.white : c.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10)),
            child: m.asset != null
                ? Image.asset(m.asset!, fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Icon(Icons.account_balance_wallet_rounded, color: c))
                : Icon(m.kind == 'card' ? Icons.credit_card_rounded
                    : m.kind == 'whatsapp' ? Icons.chat_rounded : Icons.account_balance_wallet_rounded, color: c),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(m.liveLabel, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: T.cairo(s: FS.lg, w: FontWeight.w800, c: Colors.white))),
              if ((m.liveBadge ?? '').isNotEmpty) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(5)),
                  child: Text(m.liveBadge!, style: T.cairo(s: 10.5, c: Colors.white70, w: FontWeight.w700)),
                ),
              ],
            ]),
            Text(m.liveSub, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: T.cairo(s: FS.sm, c: Colors.white54)),
          ])),
          const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white38, size: 16),
        ]),
      ),
    );
  }

  // ══ 3) الاسم ورقم الهاتف ═════════════════════════════════════════
  Widget _details() => Column(children: [
    Expanded(child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      children: [
        Text('اكتب اسمك', style: T.cairo(s: 24, w: FontWeight.w900, c: Colors.white)),
        const SizedBox(height: 4),
        Text('نستخدمه لمطابقة الحوالة مع طلبك', style: T.cairo(s: FS.sm, c: Colors.white60)),
        const SizedBox(height: 18),
        _field(_name, 'الاسم الكامل', Icons.person_outline_rounded),
        const SizedBox(height: 12),
        _field(_phone, 'رقم الهاتف (07XX XXX XXXX)', Icons.phone_iphone_rounded, phone: true),
        if (_err.isNotEmpty) Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(_err, style: T.cairo(s: FS.sm, c: Colors.redAccent)),
        ),
      ],
    )),
    _bottomBtn('متابعة', (_nameOk && _phoneOk) ? () => _go(3) : null),
  ]);

  Widget _field(TextEditingController c, String hint, IconData icon, {bool phone = false}) => TextField(
    controller: c,
    keyboardType: phone ? TextInputType.phone : TextInputType.name,
    textDirection: phone ? TextDirection.ltr : TextDirection.rtl,
    textAlign: TextAlign.right,
    onChanged: (_) => setState(() {}),
    style: T.cairo(s: FS.lg, w: FontWeight.w700, c: Colors.white),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: T.cairo(s: FS.md, c: Colors.white38),
      prefixIcon: Icon(icon, color: Colors.white54),
      filled: true, fillColor: const Color(0xFF141417),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF2A2A30))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: C.gold, width: 1.5)),
    ),
  );

  // ══ 4) التحويل + الإيصال ════════════════════════════════════════
  Widget _transfer() {
    final m = _method!;
    final c = Color(m.color);
    final hasReceipt = _receiptB64.isNotEmpty;
    return Column(children: [
      Expanded(child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        children: [
          _summary(),
          const SizedBox(height: 16),
          Text('حوّل المبلغ', style: T.cairo(s: 24, w: FontWeight.w900, c: Colors.white)),
          const SizedBox(height: 4),
          Text('حوّل المبلغ كاملاً إلى الرقم أدناه ثم أرفق صورة الحوالة',
              style: T.cairo(s: FS.sm, c: Colors.white60)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Color(m.bg),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.withOpacity(0.35)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                if (m.asset != null)
                  Container(width: 70, height: 40, padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                    child: Image.asset(m.asset!, fit: BoxFit.contain)),
                const SizedBox(width: 10),
                Expanded(child: Text(m.liveLabel, style: T.cairo(s: FS.lg, w: FontWeight.w900, c: c))),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('المبلغ', style: T.cairo(s: 11, c: Colors.white54)),
                  Text('${_plan.price} ${_plan.currency}', style: T.cairo(s: 20, w: FontWeight.w900, c: Colors.white)),
                ]),
              ]),
              const SizedBox(height: 16),
              Text('الرقم — اضغط للنسخ', style: T.cairo(s: FS.xs, c: Colors.white54)),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () => _copy(m.liveNumber),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.withOpacity(0.3))),
                  child: Row(children: [
                    Expanded(child: Text(m.liveNumber, textDirection: TextDirection.ltr,
                        textAlign: TextAlign.right,
                        style: T.cairo(s: 22, w: FontWeight.w900, c: Colors.white, ls: 1.2))),
                    Icon(Icons.copy_rounded, color: c, size: 20),
                  ]),
                ),
              ),
              if (m.liveName.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text('باسم: ${m.liveName}', style: T.cairo(s: FS.md, c: Colors.white70, w: FontWeight.w700)),
              ],
            ]),
          ),
          const SizedBox(height: 18),
          Text('صورة الحوالة', style: T.cairo(s: FS.md, w: FontWeight.w800, c: Colors.white)),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: _uploading ? null : _pickReceipt,
            child: Container(
              height: hasReceipt ? 180 : 130,
              decoration: BoxDecoration(
                color: const Color(0xFF141417),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: hasReceipt ? C.green : C.gold.withOpacity(0.5), width: 1.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: _uploading
                  ? const Center(child: CircularProgressIndicator(color: C.gold))
                  : hasReceipt
                      ? Stack(fit: StackFit.expand, children: [
                          Image.memory(base64Decode(_receiptB64), fit: BoxFit.cover),
                          Positioned(bottom: 8, left: 8, child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(8)),
                            child: Text('✓ تم الإرفاق — اضغط للتغيير',
                                style: T.cairo(s: FS.xs, c: C.green, w: FontWeight.w700)),
                          )),
                        ])
                      : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const Icon(Icons.add_photo_alternate_outlined, color: C.gold, size: 36),
                          const SizedBox(height: 6),
                          Text('أرفق صورة الحوالة', style: T.cairo(s: FS.md, w: FontWeight.w800, c: Colors.white)),
                          Text('من معرض الصور', style: T.cairo(s: FS.xs, c: Colors.white54)),
                        ]),
            ),
          ),
          if (_err.isNotEmpty) Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_err, style: T.cairo(s: FS.sm, c: Colors.redAccent)),
          ),
        ],
      )),
      _bottomBtn('إرسال طلب الاشتراك', hasReceipt ? _submit : null, busy: _busy),
    ]);
  }

  Future<void> _pickReceipt() async {
    Sound.hapticL();
    try {
      final img = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80, maxWidth: 1600);
      if (img == null) return;
      setState(() { _uploading = true; _err = ''; });
      final bytes = await img.readAsBytes();
      if (bytes.lengthInBytes > 4 * 1024 * 1024) {
        setState(() { _uploading = false; _err = 'الصورة كبيرة جداً — اختر صورة أصغر'; });
        return;
      }
      _receiptB64 = base64Encode(bytes);
      _receiptUrl = '';
      // ★ v3.8: قراءة الأرقام على الهاتف نفسه (مجاناً، بلا إنترنت) — للمطابقة الآلية مع التحويل
      _ocrText = ''; _imgSha = ''; _imgDhash = ''; _ocrFailed = false;
      if (Plat.isAndroid) {
        try {
          final r = await const MethodChannel('totv_secure').invokeMethod<Map>('receiptScan', {'path': img.path})
              .timeout(const Duration(seconds: 20));
          _ocrText = '${r?['text'] ?? ''}';
          _imgSha = '${r?['sha'] ?? ''}';
          _imgDhash = '${r?['dhash'] ?? ''}';
          if (_ocrText.trim().isEmpty && r?['error'] != null) {
            // أول استخدام: قد يكون نموذج القراءة قيد التنزيل ⇐ محاولة ثانية
            await Future.delayed(const Duration(seconds: 3));
            final r2 = await const MethodChannel('totv_secure').invokeMethod<Map>('receiptScan', {'path': img.path})
                .timeout(const Duration(seconds: 20));
            _ocrText = '${r2?['text'] ?? ''}';
          }
        } catch (e) { debugPrint('[receipt ocr] $e'); }
        _ocrFailed = _ocrText.trim().isEmpty;
      } else {
        _ocrFailed = true;
      }
      if (mounted) setState(() => _uploading = false);
    } catch (e) {
      if (mounted) setState(() { _uploading = false; _err = 'تعذّر إرفاق الصورة — حاول مجدداً'; });
    }
  }

  String _fnv(String s) {
    int h = 0x811c9dc5;
    for (int i = 0; i < s.length; i++) { h ^= s.codeUnitAt(i); h = (h * 0x01000193) & 0xFFFFFFFF; }
    return '${h.toRadixString(16)}_${s.length}';
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() { _busy = true; _err = ''; });
    final m = _method!;
    try {
      // ★ v3.8: الإيصال إلى Supabase ⇐ مطابقة آلية مع التحويلات الواصلة ⇐ تفعيل فوري
      final r = await Engage.call('receipt_submit', {
        'plan': _plan.id, 'plan_title': _plan.title, 'device': _plan.days >= 85 ? 'android' : _device,
        if (_plan.tier.isNotEmpty) 'tier': _plan.tier,
        'days': _plan.days > 0 ? _plan.days : 30,
        'price_num': _plan.priceNum,
        'currency': _plan.currency == 'د.ع' ? 'IQD' : 'USD',
        'method_id': m.id, 'method_name': m.liveLabel,
        'name': _name.text.trim(), 'phone': _phone.text.trim(),
        'ocr_text': _ocrText, 'ocr_unavailable': _ocrFailed,
        'sha': _imgSha, 'dhash': _imgDhash,
        'photo_b64': _receiptB64,
      });
      final st = '${r['status'] ?? ''}';
      final msg = '${r['message'] ?? ''}';
      if (r['ok'] != true || st == 'rejected') {
        // ★ الصورة مرفوضة: مكررة · غير واضحة · ليست إيصالاً · قديمة · مبلغ أقل · ليست لحسابنا
        Sound.hapticM();
        if (mounted) setState(() {
          _busy = false;
          _err = msg.isNotEmpty ? msg : 'تعذّر قبول الإيصال — أرسل صورة الإيصال';
          _receiptB64 = ''; _ocrText = ''; _imgSha = ''; _imgDhash = '';
        });
        return;
      }
      _orderId = 'RC-${r['id'] ?? ''}';
      _rcStatus = st;
      _rcMsg = msg;
      if (st == 'activated') {
        await ActivationService.restoreFromCloud();
        unawaited(AppState.loadAll(force: true));
      } else {
        _watchReceipt();
      }
    } catch (e) {
      if (mounted) setState(() { _busy = false; _err = e is EngageErr ? e.msg : 'تعذّر إرسال الإيصال — تحقّق من الاتصال وحاول مجدداً'; });
      return;
    }
    await Sound.hapticOk();
    Sound.cash();
    if (mounted) setState(() { _busy = false; _step = 4; });
  }

  /// متابعة حيّة: يتفعّل الاشتراك تلقائياً فور وصول التحويل (بلا إعادة فتح)
  void _watchReceipt() {
    _rcPoll?.cancel();
    var n = 0;
    _rcPoll = Timer.periodic(const Duration(seconds: 8), (t) async {
      if (!mounted || ++n > 45) { t.cancel(); return; }
      try {
        final r = await Engage.call('receipt_status');
        final rows = (r['rows'] as List? ?? const []);
        if (rows.isEmpty) return;
        final st = '${(rows.first as Map)['status'] ?? ''}';
        if (st == 'matched' || st == 'unverified') {
          t.cancel();
          await ActivationService.restoreFromCloud();
          unawaited(AppState.loadAll(force: true));
          if (mounted) setState(() { _rcStatus = 'activated'; _rcMsg = 'تم تأكيد التحويل وتفعيل اشتراكك ✅'; });
          Sound.cash();
        } else if (st == 'rejected') {
          t.cancel();
          if (mounted) setState(() { _rcStatus = 'rejected'; _rcMsg = '${(rows.first as Map)['reason'] ?? 'لم يُقبل الإيصال'}'; });
        }
      } catch (_) {}
    });
  }

  // ══ 4ب) كارت الشحن: رقم الكارت + صورة الكارت ⇐ الإدارة (Supabase) ════════
  Widget _cardForm() {
    final m = _method!;
    final c = Color(m.color);
    final amount = m.id == 'asiacell' ? PayMethod.asiaAmountFor(_plan) : _plan.price;
    return Column(children: [
      Expanded(child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        children: [
          _summary(),
          const SizedBox(height: 16),
          Text(m.liveLabel, style: T.cairo(s: 24, w: FontWeight.w900, c: Colors.white)),
          const SizedBox(height: 4),
          Text(m.liveNote.isNotEmpty ? m.liveNote
              : 'اشترِ كارت شحن بقيمة $amount د.ع، اكتب رقمه السري هنا وأرفق صورة واضحة للكارت. لا تشحن الكارت على رقمك.',
              style: T.cairo(s: FS.sm, c: Colors.white60, h: 1.6)),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Color(m.bg), borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.withOpacity(0.35))),
            child: Row(children: [
              if (m.asset != null) Container(width: 64, height: 40, padding: EdgeInsets.all(m.id == 'asiacell' ? 0 : 5),
                  decoration: BoxDecoration(color: m.id == 'asiacell' ? Colors.transparent : Colors.white,
                      borderRadius: BorderRadius.circular(8)),
                  child: Image.asset(m.asset!, fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Icon(Icons.credit_card_rounded, color: c))),
              const SizedBox(width: 10),
              Expanded(child: Text('قيمة الكارت المطلوبة', style: T.cairo(s: FS.md, c: Colors.white70, w: FontWeight.w700))),
              Text('$amount د.ع', style: T.cairo(s: 20, w: FontWeight.w900, c: Colors.white)),
            ]),
          ),
          const SizedBox(height: 16),
          Text('رقم الكارت', style: T.cairo(s: FS.md, w: FontWeight.w800, c: Colors.white)),
          const SizedBox(height: 8),
          TextField(
            controller: _card,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            maxLength: 24,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]'))],
            onChanged: (_) => setState(() {}),
            style: T.cairo(s: 22, w: FontWeight.w900, c: Colors.white, ls: 2),
            decoration: InputDecoration(
              hintText: '0000 0000 0000 000', counterText: '',
              hintStyle: T.cairo(s: 20, c: Colors.white24, ls: 2),
              filled: true, fillColor: const Color(0xFF141417),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFF2A2A30))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: c, width: 1.5)),
            ),
          ),
          if (_card.text.isNotEmpty && (_cardDigits.length < 10 || _cardDigits.length > 20))
            Padding(padding: const EdgeInsets.only(top: 6),
                child: Text('رقم الكارت بين 10 و 20 رقماً', style: T.cairo(s: FS.sm, c: Colors.orangeAccent))),
          const SizedBox(height: 16),
          Text('صورة الكارت', style: T.cairo(s: FS.md, w: FontWeight.w800, c: Colors.white)),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: _uploading ? null : _pickCard,
            child: Container(
              height: _cardPhoto != null ? 190 : 130,
              decoration: BoxDecoration(
                color: const Color(0xFF141417),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _cardPhoto != null ? C.green : c.withOpacity(0.5), width: 1.5)),
              clipBehavior: Clip.antiAlias,
              child: _uploading
                  ? const Center(child: CircularProgressIndicator(color: C.gold))
                  : _cardPhoto != null
                      ? Stack(fit: StackFit.expand, children: [
                          Image.memory(_cardPhoto!, fit: BoxFit.cover),
                          Positioned(bottom: 8, left: 8, child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(8)),
                            child: Text('✓ تم الإرفاق — اضغط للتغيير',
                                style: T.cairo(s: FS.xs, c: C.green, w: FontWeight.w700)),
                          )),
                        ])
                      : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(Icons.add_a_photo_outlined, color: c, size: 36),
                          const SizedBox(height: 6),
                          Text('صوّر الكارت أو اختر صورته', style: T.cairo(s: FS.md, w: FontWeight.w800, c: Colors.white)),
                          Text('يجب أن يظهر الرقم بوضوح', style: T.cairo(s: FS.xs, c: Colors.white54)),
                        ]),
            ),
          ),
          if (_err.isNotEmpty) Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_err, style: T.cairo(s: FS.sm, c: Colors.redAccent)),
          ),
        ],
      )),
      _bottomBtn('إرسال الكارت للتفعيل', _cardOk ? _submitCard : null, busy: _busy),
    ]);
  }

  Future<void> _pickCard() async {
    Sound.hapticL();
    final src = await showModalBottomSheet<ImageSource>(
      context: context, backgroundColor: const Color(0xFF141417),
      builder: (s) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.photo_camera_rounded, color: C.gold),
            title: Text('تصوير الكارت', style: T.cairo(s: FS.md, c: Colors.white, w: FontWeight.w700)),
            onTap: () => Navigator.pop(s, ImageSource.camera)),
        ListTile(leading: const Icon(Icons.photo_library_rounded, color: C.gold),
            title: Text('من معرض الصور', style: T.cairo(s: FS.md, c: Colors.white, w: FontWeight.w700)),
            onTap: () => Navigator.pop(s, ImageSource.gallery)),
        const SizedBox(height: 8),
      ])),
    );
    if (src == null) return;
    try {
      final img = await ImagePicker().pickImage(source: src, imageQuality: 62, maxWidth: 1280);
      if (img == null) return;
      setState(() => _uploading = true);
      final bytes = await img.readAsBytes();
      if (!mounted) return;
      if (bytes.lengthInBytes > 3 * 1024 * 1024) {
        setState(() { _uploading = false; _err = 'الصورة كبيرة جداً — اختر صورة أصغر'; });
        return;
      }
      setState(() { _cardPhoto = bytes; _uploading = false; _err = ''; });
    } catch (e) {
      if (mounted) setState(() { _uploading = false; _err = 'تعذّر إرفاق الصورة — حاول مجدداً'; });
    }
  }

  Future<void> _submitCard() async {
    if (_busy || !_cardOk) return;
    setState(() { _busy = true; _err = ''; });
    final m = _method!;
    try {
      _orderId = await CardPay.submit(
        method: m, plan: _plan, name: _name.text.trim(), phone: _phone.text.trim(),
        card: _cardDigits, photo: _cardPhoto!, device: _plan.days >= 85 ? 'android' : _device,
        amount: m.id == 'asiacell' ? PayMethod.asiaAmountFor(_plan) : _plan.price,
      );
    } on EngageErr catch (e) {
      if (mounted) setState(() { _busy = false; _err = e.msg; });
      return;
    } catch (e) {
      debugPrint('[card] $e');
      if (mounted) setState(() { _busy = false; _err = 'تعذّر إرسال الكارت — تحقّق من الاتصال وحاول مجدداً'; });
      return;
    }
    await Sound.hapticOk();
    Sound.sent();
    if (mounted) setState(() { _busy = false; _step = 4; });
  }

  Future<void> _copy(String v) async {
    await Clipboard.setData(ClipboardData(text: v));
    Sound.hapticM();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating, backgroundColor: C.gold,
      content: Text('تم نسخ الرقم', style: T.cairo(s: FS.sm, c: Colors.black, w: FontWeight.w700))));
  }

  // ══ تم ═══════════════════════════════════════════════════════════
  Widget _done() => ListView(
    padding: const EdgeInsets.fromLTRB(20, 30, 20, 30),
    children: [
      Center(child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1), duration: const Duration(milliseconds: 650), curve: Curves.elasticOut,
        builder: (_, v, __) => Transform.scale(scale: v, child: Container(
          width: 96, height: 96,
          decoration: BoxDecoration(shape: BoxShape.circle, color: C.green.withOpacity(0.12),
              border: Border.all(color: C.green, width: 2)),
          child: const Icon(Icons.check_rounded, color: C.green, size: 52))),
      )),
      const SizedBox(height: 18),
      Center(child: Text(!_isCard && _rcStatus == 'activated' ? 'تم تفعيل اشتراكك 🎉'
          : !_isCard && _rcStatus == 'rejected' ? 'لم يُقبل الإيصال' : 'تم إرسال طلب الاشتراك',
          style: T.cairo(s: 22, w: FontWeight.w900, c: Colors.white))),
      const SizedBox(height: 6),
      Center(child: Text(_isCard ? 'سنتحقق من الكارت ونفعّل اشتراكك خلال دقائق — يصلك إشعار فور التفعيل'
          : (_rcMsg.isNotEmpty ? _rcMsg : 'يُفعَّل اشتراكك تلقائياً فور تأكيد وصول التحويل'),
          textAlign: TextAlign.center, style: T.cairo(s: FS.md, c: Colors.white60))),
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: const Color(0xFF141417), borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF26262C))),
        child: Column(children: [
          _kv('رقم الطلب', _orderId, copy: true),
          _kv('الباقة', '${_plan.title} — ${_plan.price} ${_plan.currency}'),
          _kv('طريقة الدفع', _method?.liveLabel ?? ''),
          if (_isCard) _kv('الكارت', '•••• ${_cardDigits.length > 4 ? _cardDigits.substring(_cardDigits.length - 4) : _cardDigits}'),
          _kv('الحالة', _isCard ? '⏳ نتحقق من الكارت'
              : _rcStatus == 'activated' ? '✅ مفعّل' : _rcStatus == 'rejected' ? '❌ مرفوض' : '⏳ ننتظر وصول التحويل…'),
        ]),
      ),
      const SizedBox(height: 22),
      SizedBox(height: 54, child: FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: C.gold, foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        onPressed: () => _isCard ? Navigator.pushReplacement(context, _fade(const OrderTrackingPage()))
            : Navigator.pop(context),
        icon: const Icon(Icons.track_changes_rounded),
        label: Text(_isCard ? 'تتبّع الطلب' : (_rcStatus == 'activated' ? 'ابدأ المشاهدة' : 'حسناً'),
            style: T.cairo(s: FS.lg, w: FontWeight.w900, c: Colors.black)),
      )),
      if (!_isCard && _rcStatus != 'rejected') ...[
        const SizedBox(height: 10),
        // ★ v3.9: الوصل الرسمي
        SizedBox(height: 52, child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(side: const BorderSide(color: C.gold),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          onPressed: () => Navigator.push(context, _fade(const ReceiptsPage())),
          icon: const Icon(Icons.receipt_long_rounded, color: C.gold),
          label: Text('عرض الوصل الرسمي', style: T.cairo(s: FS.md, w: FontWeight.w800, c: C.gold)),
        )),
      ],
      const SizedBox(height: 10),
      SizedBox(height: 52, child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.white24),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        onPressed: () => ComplaintSheet.show(context),
        icon: const Icon(Icons.report_gmailerrorred_rounded, color: Colors.white70),
        label: Text('تقديم شكوى', style: T.cairo(s: FS.md, w: FontWeight.w800, c: Colors.white)),
      )),
      const SizedBox(height: 10),
      Center(child: TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text('العودة للتطبيق', style: T.cairo(s: FS.md, c: Colors.white60, w: FontWeight.w700)),
      )),
      const SizedBox(height: 6),
      Center(child: Text('تجد «تتبّع طلب الاشتراك» و«تقديم شكوى» دائماً في قائمة المزيد',
          textAlign: TextAlign.center, style: T.cairo(s: FS.xs, c: Colors.white38))),
    ],
  );

  Widget _kv(String k, String v, {bool copy = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(children: [
      Text(k, style: T.cairo(s: FS.sm, c: Colors.white54)),
      const Spacer(),
      GestureDetector(
        onTap: copy ? () => _copy(v) : null,
        child: Row(children: [
          Text(v, textDirection: TextDirection.ltr,
              style: T.cairo(s: FS.md, w: FontWeight.w800, c: copy ? C.gold : Colors.white)),
          if (copy) ...[const SizedBox(width: 6), const Icon(Icons.copy_rounded, size: 15, color: C.gold)],
        ]),
      ),
    ]),
  );
}
