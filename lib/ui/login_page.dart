part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  إضافة سيرفر Xtream — أول شاشة في التطبيق
//  التطبيق مشغّل فقط: لا محتوى مدمج، ولا شراء، ولا روابط اشتراك
// ════════════════════════════════════════════════════════════════════
class LoginPage extends StatefulWidget {
  final bool adding;   // من «إضافة حساب آخر» داخل التطبيق
  const LoginPage({super.key, this.adding = false});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  final _host = TextEditingController(), _user = TextEditingController(), _pass = TextEditingController(), _name = TextEditingController();
  bool _hide = true, _busy = false;
  String _err = '';
  late final AnimationController _glow = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    for (final c in [_host, _user, _pass]) { c.addListener(() => setState(() {})); }
  }

  @override
  void dispose() {
    _glow.dispose();
    for (final c in [_host, _user, _pass, _name]) { c.dispose(); }
    super.dispose();
  }

  bool get _ready => _host.text.trim().isNotEmpty && _user.text.trim().isNotEmpty && _pass.text.isNotEmpty;

  Future<void> _go() async {
    if (!_ready || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _err = ''; });
    final a = XAccount(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: _name.text.trim(),
      host: XAccount.cleanHost(_host.text),
      user: _user.text.trim(),
      pass: _pass.text.trim(),
    );
    final r = await Xt.login(a);
    if (!mounted) return;
    if (!r.ok) {
      HapticFeedback.heavyImpact();
      setState(() { _busy = false; _err = r.message; });
      return;
    }
    HapticFeedback.mediumImpact();
    await Accounts.add(a);
    Xt.auth = r;
    if (widget.adding && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: C.bg,
      body: Stack(children: [
        // توهّج ذهبي خلف الشعار
        AnimatedBuilder(animation: _glow, builder: (_, __) => Positioned(
          top: -120 + _glow.value * 20, left: 0, right: 0,
          child: IgnorePointer(child: Container(height: 520, decoration: BoxDecoration(gradient: RadialGradient(
            colors: [C.gold.withValues(alpha: .16 + _glow.value * .05), Colors.transparent], radius: .75)))),
        )),
        SafeArea(child: Center(child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (widget.adding) Align(alignment: AlignmentDirectional.centerStart,
                child: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded))),
            SizedBox(height: widget.adding ? 0 : math.max(0, 40 - top * .3)),
            Center(child: Image.asset('assets/brand_t.png', height: 92)),
            const SizedBox(height: 14),
            const Center(child: BrandLogo(size: 30)),
            const SizedBox(height: 22),
            Text('مرحباً بك في TOTV Player', textAlign: TextAlign.center, style: T.cairo(s: FS.x2l, w: FontWeight.w900)),
            const SizedBox(height: 6),
            Text('أضف حساب Xtream Codes من مزوّد الخدمة الخاص بك', textAlign: TextAlign.center, style: T.body(s: FS.md + 1)),
            const SizedBox(height: 28),
            _field(_host, 'رابط السيرفر', Icons.dns_rounded, hint: 'http://example.com:8080', ltr: true, type: TextInputType.url),
            _field(_user, 'اسم المستخدم', Icons.person_outline_rounded, ltr: true),
            _field(_pass, 'كلمة المرور', Icons.lock_outline_rounded, ltr: true, secret: true),
            _field(_name, 'اسم القائمة (اختياري)', Icons.playlist_play_rounded),
            AnimatedSize(duration: const Duration(milliseconds: 220), child: _err.isEmpty ? const SizedBox(width: double.infinity) : Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: C.red.withValues(alpha: .12), borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.red.withValues(alpha: .4))),
              child: Row(children: [
                const Icon(Icons.error_outline_rounded, color: C.red, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(_err, style: T.cairo(s: FS.md, c: C.textPri))),
              ]),
            )),
            const SizedBox(height: 4),
            GoldButton(label: 'تسجيل الدخول', icon: Icons.login_rounded, busy: _busy, onTap: _ready ? _go : null),
            const SizedBox(height: 18),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.shield_outlined, color: C.textSec, size: 16),
              const SizedBox(width: 6),
              Text('بياناتك محفوظة على جهازك فقط', style: T.body()),
            ]),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => showModalBottomSheet(context: context, builder: (_) => const _AboutSheet()),
              child: Text('ما هو TOTV Player؟', style: T.cairo(s: FS.md, c: C.gold, w: FontWeight.w700)),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              TextButton(onPressed: () => Navigator.of(context).push(fadeRoute(const LegalPage.terms())),
                  child: Text('شروط الاستخدام', style: T.caption(c: C.textSec))),
              Text('·', style: T.caption()),
              TextButton(onPressed: () => Navigator.of(context).push(fadeRoute(const LegalPage.privacy())),
                  child: Text('الخصوصية', style: T.caption(c: C.textSec))),
            ]),
            Text('TOTV Player · v$kAppVersion', textAlign: TextAlign.center, style: T.caption()),
          ])),
        ))),
      ]),
    );
  }

  Widget _field(TextEditingController c, String label, IconData icon, {String? hint, bool ltr = false, bool secret = false, TextInputType? type}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: c,
          obscureText: secret && _hide,
          keyboardType: type,
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.none,
          textDirection: ltr ? TextDirection.ltr : null,
          style: T.cairo(s: FS.lg, w: FontWeight.w600),
          cursorColor: C.gold,
          onSubmitted: (_) => _go(),
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            hintTextDirection: TextDirection.ltr,
            labelStyle: T.body(s: FS.lg),
            floatingLabelStyle: T.cairo(s: FS.md, c: C.gold),
            hintStyle: T.caption(s: FS.md),
            prefixIcon: Icon(icon, color: C.textSec),
            suffixIcon: secret ? IconButton(onPressed: () => setState(() => _hide = !_hide),
                icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: C.textSec)) : null,
            filled: true,
            fillColor: C.card,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: C.border)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: C.gold, width: 1.2)),
          ),
        ),
      );
}

class _AboutSheet extends StatelessWidget {
  const _AboutSheet();
  @override
  Widget build(BuildContext context) => SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('ما هو TOTV Player؟', style: T.cairo(s: FS.xl, w: FontWeight.w900)),
          const SizedBox(height: 10),
          Text('TOTV Player مشغّل وسائط فقط. لا يحتوي التطبيق ولا يبيع أي قنوات أو أفلام أو اشتراكات.\n\n'
              'لاستخدامه تحتاج حساب Xtream Codes (رابط سيرفر + اسم مستخدم + كلمة مرور) من مزوّد خدمة تشترك لديه. '
              'المزوّد وحده مسؤول عن المحتوى الذي يقدّمه.\n\n'
              'بياناتك تُحفظ على جهازك فقط ولا تُرسل لأي جهة غير السيرفر الذي تضيفه.',
              style: T.body(s: FS.md + 1).copyWith(height: 1.7)),
          const SizedBox(height: 16),
          GoldButton(label: 'فهمت', onTap: () => Navigator.pop(context)),
        ]),
      ));
}
