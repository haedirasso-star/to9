part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  ⬆️ التحديث من داخل التطبيق (v3.6.1) — زر واحد «تحديث» ثم يفتح الإصدار الجديد
//
//  • كل بناء على GitHub يُرفع إلى موقعنا (app/phone-<code>.apk · app/tv-<code>.apk)
//  • الإدارة ← «تحديث التطبيق» ← «إرسال للمستخدمين» ⇐ app/version.json
//  • التطبيق يقرأ version.json عند الفتح/العودة: رقم أحدث ⇐ شاشة «يتوفر إصدار جديد»
//    ⇐ ينزّل الملف بنسبة تقدّم ⇐ مثبّت أندرويد (ضغطة «تثبيت») ⇐ يفتح الإصدار الجديد
//  نفس التوقيع (totv_keystore) ⇐ يُثبَّت فوق القديم وتبقى كل البيانات وتسجيل الدخول.
// ════════════════════════════════════════════════════════════════════
class AppUpdate {
  final int code;
  final String version, notes, url;
  final int size;
  final bool force;
  const AppUpdate(this.code, this.version, this.notes, this.url, this.size, this.force);
}

class AppUpdater {
  AppUpdater._();
  static const _ch = MethodChannel('totv_secure');
  static DateTime? _checkedAt;
  static bool _showing = false;
  static String? _skipped;   // «لاحقاً» لهذا الإصدار خلال هذه الجلسة

  static Future<AppUpdate?> check() async {
    if (kIsWeb || !io.Platform.isAndroid || !AppVersion.known) return null;
    final j = await Cdn.json('app/version.json', bustMinutes: 10);
    if (j is! Map) return null;
    final code = (j['code'] as num?)?.toInt() ?? 0;
    if (code <= AppVersion.build) return null;
    final f = (appFlavor ?? 'phone') == 'tv' ? 'tv' : 'phone';
    final m = j[f] is Map ? j[f] as Map : const {};
    final url = '${m['url'] ?? ''}';
    if (!url.startsWith('http')) return null;
    final minCode = (j['min_code'] as num?)?.toInt() ?? 0;
    return AppUpdate(code, '${j['version'] ?? ''}', '${j['notes'] ?? ''}', url,
        (m['size'] as num?)?.toInt() ?? 0, j['force'] == true || AppVersion.build < minCode);
  }

  /// عند الفتح والعودة للتطبيق (مرة كل 30 دقيقة كحد أقصى)
  static Future<void> maybeShow(BuildContext context) async {
    if (kPlayer) return;   // التحديث من متجر آبل فقط
    if (_showing) return;
    if (_checkedAt != null && DateTime.now().difference(_checkedAt!).inMinutes < 30) return;
    _checkedAt = DateTime.now();
    try {
      final u = await check();
      if (u == null || !context.mounted) return;
      if (!u.force && _skipped == '${u.code}') return;
      _showing = true;
      await Navigator.of(context, rootNavigator: true).push(PageRouteBuilder(
        opaque: true, transitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, __, ___) => AppUpdatePage(update: u),
        transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
      ));
    } catch (e) { debugPrint('[update] $e'); }
    _showing = false;
  }

  /// تنزيل + فتح المثبّت ⇐ 'ok' · 'permission' (اسمح بالتثبيت ثم أعد الضغط) · 'error:…'
  static Future<String> install(AppUpdate u, void Function(double) onProgress) async {
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/totv-${u.code}.apk';
    final f = io.File(path);
    final ready = f.existsSync() && (u.size <= 0 || f.lengthSync() == u.size);
    if (!ready) {
      final tmp = '$path.part';
      await Dio(BaseOptions(connectTimeout: const Duration(seconds: 20), receiveTimeout: const Duration(minutes: 3)))
          .download(u.url, tmp, onReceiveProgress: (a, b) {
            final t = b > 0 ? b : u.size;
            if (t > 0) onProgress(a / t);
          });
      final t = io.File(tmp);
      if (u.size > 0 && t.lengthSync() != u.size) { t.deleteSync(); return 'error:الملف لم يكتمل — أعد المحاولة'; }
      if (f.existsSync()) f.deleteSync();
      t.renameSync(path);
    }
    onProgress(1);
    final r = await _ch.invokeMethod<String>('installApk', {'path': path});
    return r ?? 'error';
  }
}

class AppUpdatePage extends StatefulWidget {
  final AppUpdate update;
  const AppUpdatePage({super.key, required this.update});
  @override State<AppUpdatePage> createState() => _AppUpdatePageState();
}

class _AppUpdatePageState extends State<AppUpdatePage> {
  double? _p;
  String _msg = '';
  bool _busy = false;

  Future<void> _go() async {
    if (_busy) return;
    setState(() { _busy = true; _p = 0; _msg = ''; });
    try {
      final r = await AppUpdater.install(widget.update, (v) { if (mounted) setState(() => _p = v); });
      if (!mounted) return;
      if (r == 'permission') {
        setState(() => _msg = 'اسمح لـ TOTV+ بتثبيت التطبيقات من الإعدادات، ثم ارجع واضغط «تحديث» مرة أخرى');
      } else if (r.startsWith('error')) {
        setState(() => _msg = 'تعذّر التحديث ${r.length > 6 ? r.substring(6) : ''} — أعد المحاولة');
      } else {
        setState(() => _msg = 'اضغط «تثبيت» في النافذة التي ظهرت');
      }
    } catch (e) {
      if (mounted) setState(() => _msg = 'تعذّر التنزيل — تحقّق من الإنترنت وأعد المحاولة');
    }
    if (mounted) setState(() { _busy = false; });
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.update;
    return PopScope(
      canPop: !u.force && !_busy,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(fit: StackFit.expand, children: [
          const DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(
            center: Alignment(0, -0.35), radius: 1.1,
            colors: [Color(0xFF3A2C08), Color(0xFF120E04), Colors.black], stops: [0, .5, 1]))),
          Align(alignment: const Alignment(0, -0.35), child: Image.asset('assets/images/logo.png', width: 170,
              errorBuilder: (_, __, ___) => Text('TOTV+', style: T.cairo(s: 48, w: FontWeight.w900, c: C.gold)))),
          SafeArea(child: Directionality(textDirection: TextDirection.rtl, child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
            child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('يتوفر إصدار جديد من التطبيق', textAlign: TextAlign.center,
                  style: T.cairo(s: 22, w: FontWeight.w900, c: Colors.white)),
              const SizedBox(height: 6),
              Text(u.notes.isNotEmpty ? u.notes : 'اضغط «تحديث» لتثبيته — تبقى بياناتك وتسجيل دخولك كما هي',
                  textAlign: TextAlign.center, style: T.cairo(s: 15, w: FontWeight.w600, c: Colors.white70, h: 1.5)),
              if (u.version.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(
                  'الإصدار ${u.version}${u.size > 0 ? ' · ${(u.size / 1048576).toStringAsFixed(0)}MB' : ''}',
                  textAlign: TextAlign.center, style: T.cairo(s: 12.5, c: Colors.white38, w: FontWeight.w600))),
              const SizedBox(height: 18),
              if (_p != null && _busy) ...[
                ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(
                    value: _p, minHeight: 8, color: C.gold, backgroundColor: Colors.white12)),
                const SizedBox(height: 6),
                Text(_p! >= 1 ? 'جارٍ فتح المثبّت…' : 'جارٍ التنزيل ${(_p! * 100).toStringAsFixed(0)}%',
                    textAlign: TextAlign.center, style: T.cairo(s: 13, c: Colors.white70, w: FontWeight.w700)),
                const SizedBox(height: 12),
              ],
              if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_msg,
                  textAlign: TextAlign.center, style: T.cairo(s: 13.5, c: C.gold, w: FontWeight.w700, h: 1.5))),
              SizedBox(height: 56, child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: C.gold, foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                onPressed: _busy ? null : _go,
                child: Text(_busy ? 'جارٍ التحديث…' : 'تحديث', style: T.cairo(s: 19, w: FontWeight.w900, c: Colors.black)),
              )),
              if (!u.force) TextButton(
                onPressed: _busy ? null : () { AppUpdater._skipped = '${u.code}'; Navigator.of(context).pop(); },
                child: Text('لاحقاً', style: T.cairo(s: 14, c: Colors.white54, w: FontWeight.w700)),
              ),
            ]),
          ))),
        ]),
      ),
    );
  }
}
