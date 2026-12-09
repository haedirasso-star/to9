part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  المزيد — الحسابات · إعدادات المشغّل · الشروط والخصوصية · التواصل
// ════════════════════════════════════════════════════════════════════
const kSupportEmail = 'support@totv.app';

class MorePage extends StatefulWidget {
  const MorePage({super.key});
  @override
  State<MorePage> createState() => _MorePageState();
}

class _MorePageState extends State<MorePage> {
  @override
  void initState() { super.initState(); Xt.rev.addListener(_on); }
  @override
  void dispose() { Xt.rev.removeListener(_on); super.dispose(); }
  void _on() { if (mounted) setState(() {}); }

  @override
  Widget build(BuildContext context) {
    final a = Accounts.current.value;
    final top = MediaQuery.of(context).padding.top;
    final au = Xt.auth;
    return ListView(padding: EdgeInsets.fromLTRB(16, top + 14, 16, 120), children: [
      const Align(alignment: AlignmentDirectional.centerStart, child: BrandLogo(size: FS.x2l)),
      const SizedBox(height: 18),
      if (a != null) Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [C.goldBg, C.card], begin: Alignment.topRight, end: Alignment.bottomLeft),
          borderRadius: BorderRadius.circular(R.xl), border: Border.all(color: C.gold.withValues(alpha: .35)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.dns_rounded, color: C.gold),
            const SizedBox(width: 10),
            Expanded(child: Text(a.label, style: T.cairo(s: FS.lg, w: FontWeight.w900))),
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: C.green.withValues(alpha: .18), borderRadius: BorderRadius.circular(R.sm)),
                child: Text('متصل', style: T.cairo(s: FS.sm, w: FontWeight.w800, c: C.green))),
          ]),
          const SizedBox(height: 10),
          _kvRow('السيرفر', a.host),
          _kvRow('المستخدم', a.user),
          if (au?.expiry != null) _kvRow('ينتهي في', '${au!.expiry!.year}/${au.expiry!.month}/${au.expiry!.day}'),
          if ((au?.maxCons ?? 0) > 0) _kvRow('الاتصالات المسموحة', '${au!.maxCons}'),
          _kvRow('المحتوى', '${Xt.live.length} قناة · ${Xt.vod.length} فيلم · ${Xt.series.length} مسلسل'),
        ]),
      ),
      _sec('الحسابات'),
      _box([
        for (final x in Accounts.list) ListTile(
          leading: Icon(x.id == a?.id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: x.id == a?.id ? C.gold : C.textDim),
          title: Text(x.label, style: T.cairo(w: FontWeight.w700)),
          subtitle: Text(x.user, textDirection: TextDirection.ltr, textAlign: TextAlign.end, style: T.caption()),
          onTap: () => Accounts.use(x),
          trailing: IconButton(icon: const Icon(Icons.delete_outline_rounded, color: C.textSec), onPressed: () async {
            final ok = await _confirm('حذف الحساب', 'سيُحذف «${x.label}» من هذا الجهاز.');
            if (ok) await Accounts.remove(x);
            if (mounted) setState(() {});
          }),
        ),
        ListTile(
          leading: const Icon(Icons.add_circle_outline_rounded, color: C.gold),
          title: Text('إضافة حساب آخر', style: T.cairo(c: C.gold, w: FontWeight.w800)),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const LoginPage(adding: true))),
        ),
      ]),
      _sec('المشغّل'),
      _box([
        _choice('صيغة البث المباشر', Settings.liveFormat, const [('auto', 'تلقائي (HLS أولاً)'), ('m3u8', 'HLS'), ('ts', 'MPEG-TS')],
            (v) async { await Settings.setLiveFormat(v); setState(() {}); }),
        _choice('محرك التشغيل', Settings.engine, const [('auto', 'تلقائي (الأفضل لكل صيغة)'), ('native', 'مشغّل آبل'), ('mpv', 'المحرك المتقدم (كل الصيغ)')],
            (v) async { await Settings.setEngine(v); setState(() {}); }),
        ListTile(
          leading: const Icon(Icons.refresh_rounded, color: C.textSec),
          title: Text('تحديث المحتوى من السيرفر', style: T.cairo()),
          onTap: () { Xt.loadAll(force: true); toast('جارٍ التحديث…'); },
        ),
        ListTile(
          leading: const Icon(Icons.cleaning_services_outlined, color: C.textSec),
          title: Text('مسح ذاكرة الصور', style: T.cairo()),
          onTap: () { PaintingBinding.instance.imageCache.clear(); PaintingBinding.instance.imageCache.clearLiveImages(); toast('تم'); },
        ),
      ]),
      _sec('حول'),
      _box([
        ListTile(leading: const Icon(Icons.info_outline_rounded, color: C.textSec), title: Text('عن TOTV Player', style: T.cairo()),
            onTap: () => showModalBottomSheet(context: context, builder: (_) => const _AboutSheet())),
        ListTile(leading: const Icon(Icons.description_outlined, color: C.textSec), title: Text('شروط الاستخدام', style: T.cairo()),
            onTap: () => Navigator.of(context).push(fadeRoute(const LegalPage.terms()))),
        ListTile(leading: const Icon(Icons.privacy_tip_outlined, color: C.textSec), title: Text('سياسة الخصوصية', style: T.cairo()),
            onTap: () => Navigator.of(context).push(fadeRoute(const LegalPage.privacy()))),
        ListTile(leading: const Icon(Icons.mail_outline_rounded, color: C.textSec), title: Text('تواصل معنا', style: T.cairo()),
            subtitle: Text(kSupportEmail, style: T.caption()),
            onTap: () => launchUrl(Uri.parse('mailto:$kSupportEmail?subject=TOTV%20Player'))),
      ]),
      const SizedBox(height: 20),
      if (a != null) Pressable(
        onTap: () async {
          if (await _confirm('تسجيل الخروج', 'سيُحذف هذا الحساب من الجهاز وتعود لشاشة إضافة السيرفر.')) await Accounts.remove(a);
        },
        child: Container(
          height: 50,
          decoration: BoxDecoration(color: C.red.withValues(alpha: .1), borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.red.withValues(alpha: .4))),
          child: Center(child: Text('تسجيل الخروج', style: T.cairo(s: FS.lg, w: FontWeight.w800, c: C.red))),
        ),
      ),
      const SizedBox(height: 16),
      Center(child: Text('TOTV Player · v$kAppVersion', style: T.caption())),
    ]);
  }

  Widget _kvRow(String k, String v) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(children: [
          Text(k, style: T.caption(c: C.textSec, s: FS.md)),
          const SizedBox(width: 10),
          Expanded(child: Text(v, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, textDirection: TextDirection.ltr,
              style: T.cairo(s: FS.md, w: FontWeight.w700))),
        ]),
      );

  Widget _sec(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 22, 4, 8), child: Text(t, style: T.cairo(s: FS.md, w: FontWeight.w800, c: C.textSec)));

  Widget _box(List<Widget> c) => Container(
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(R.xl), border: Border.all(color: C.border, width: .6)),
        child: Column(children: c),
      );

  Widget _choice(String title, String cur, List<(String, String)> opts, Future<void> Function(String) set) => ListTile(
        leading: const Icon(Icons.tune_rounded, color: C.textSec),
        title: Text(title, style: T.cairo()),
        subtitle: Text(opts.firstWhere((o) => o.$1 == cur, orElse: () => opts.first).$2, style: T.caption(c: C.gold)),
        onTap: () async {
          final v = await showModalBottomSheet<String>(context: context, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: const EdgeInsets.all(16), child: Text(title, style: T.cairo(s: FS.lg, w: FontWeight.w800))),
            for (final o in opts) ListTile(
              title: Text(o.$2, style: T.cairo(c: o.$1 == cur ? C.gold : C.textPri)),
              trailing: o.$1 == cur ? const Icon(Icons.check_rounded, color: C.gold) : null,
              onTap: () => Navigator.pop(c, o.$1),
            ),
          ])));
          if (v != null) await set(v);
        },
      );

  Future<bool> _confirm(String t, String m) async => await showDialog<bool>(context: context, builder: (c) => AlertDialog(
        backgroundColor: C.surface,
        title: Text(t, style: T.cairo(s: FS.lg, w: FontWeight.w800)),
        content: Text(m, style: T.body()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text('إلغاء', style: T.cairo(c: C.textSec))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text('تأكيد', style: T.cairo(c: C.red, w: FontWeight.w800))),
        ],
      )) ?? false;
}

// ════════════════════════════════════════════════════════════════════
//  الشروط والخصوصية (داخل التطبيق — ونفس النص منشور على الموقع)
// ════════════════════════════════════════════════════════════════════
class LegalPage extends StatelessWidget {
  final bool privacy;
  const LegalPage.terms({super.key}) : privacy = false;
  const LegalPage.privacy({super.key}) : privacy = true;

  static const _terms = '''
آخر تحديث: ديسمبر 2026

1) ما هو التطبيق
TOTV Player مشغّل وسائط يتيح لك تشغيل المحتوى من سيرفر Xtream Codes تملك بيانات الدخول إليه. التطبيق لا يحتوي ولا يوفّر ولا يبيع أي قنوات أو أفلام أو مسلسلات أو اشتراكات.

2) مسؤولية المحتوى
أنت مسؤول عن التأكد من أن لديك الحق في مشاهدة المحتوى الذي تضيفه. مزوّد الخدمة الذي تحصل منه على بيانات الدخول هو المسؤول وحده عن المحتوى الذي يقدّمه وعن ترخيصه. لا نتحكم بأي سيرفر يضيفه المستخدم.

3) الريلز
قسم الريلز يعرض مقاطع قصيرة ينشرها فريق TOTV وصنّاع محتوى متعاونون معه (ترفيه وأخبار). لا نتسامح مع أي محتوى مسيء أو يحض على الكراهية أو العنف أو المحتوى الجنسي. يمكنك الإبلاغ عن أي مقطع أو إخفاؤه أو حظر صانعه من زر «المزيد» على المقطع، ويُخفى المقطع المبلَّغ عنه فوراً عندك ويراجعه فريقنا خلال 24 ساعة ويُحذف إن خالف هذه الشروط.

4) الاستخدام المقبول
يُمنع استخدام التطبيق لأي غرض مخالف للقانون، أو لمحاولة الوصول إلى سيرفرات لا تملك إذناً باستخدامها.

5) إخلاء المسؤولية
يُقدَّم التطبيق «كما هو» دون ضمانات. لا نتحمل مسؤولية انقطاع أي سيرفر خارجي أو جودة محتواه.

6) التواصل
للاستفسارات والبلاغات: $kSupportEmail
''';

  static const _privacy = '''
آخر تحديث: ديسمبر 2026

• لا نطلب إنشاء حساب ولا نجمع اسمك أو بريدك أو رقمك.
• بيانات السيرفر (الرابط واسم المستخدم وكلمة المرور) تُحفظ على جهازك فقط، وتُرسل إلى السيرفر الذي أضفته أنت لا إلى غيره.
• المفضلة وسجل المشاهدة والإعدادات تُحفظ على جهازك فقط.
• الريلز تُحمَّل من خوادم TOTV دون أي معرّف شخصي. الإعجابات تُحفظ على جهازك.
• عند الإبلاغ عن مقطع نرسل رقم المقطع وسبب البلاغ فقط.
• لا نستخدم أدوات تتبع إعلاني ولا نبيع أي بيانات.
• حذف التطبيق يحذف كل بياناته من جهازك.

للتواصل: $kSupportEmail
''';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(privacy ? 'سياسة الخصوصية' : 'شروط الاستخدام')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          child: Text(privacy ? _privacy.trim() : _terms.trim(), style: T.cairo(s: FS.md + 1, w: FontWeight.w500, c: C.textSec, h: 1.8)),
        ),
      );
}
