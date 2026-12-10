part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  🧠 البوابة (v3.9.8) — المشترك لا يملك هوست/يوزر/باسوورد
//  ──────────────────────────────────────────────────────────────────
//  • عند فتح التطبيق يُعار خط من «العقل المدبر» (Cloudflare Worker) ويبقى في الجهاز
//    طوال الجلسة ⇐ كل رابط تشغيل يُبنى داخل الهاتف فوراً (كأنه يملك خطاً خاصاً)
//  • أثناء المشاهدة يُجدَّد الحجز كل ~8 دقائق؛ بعد الإغلاق يرجع الخط للمخزن وحده
//  • الخط لا يعمل ⇐ يُبلَغ عنه ويُعار خط آخر فوراً (مرة واحدة لكل تشغيل)
// ════════════════════════════════════════════════════════════════════
class Brain {
  Brain._();
  static const kDefaultUrl = 'https://totv-brain.haedirasso.workers.dev';
  static String get url {
    final u = RC.brainUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return u.isNotEmpty ? u : kDefaultUrl;
  }

  static String host = '', user = '', pass = '';
  static int line = 0;
  static DateTime? _at;
  static int _renewS = 480;
  static Future<bool>? _busy;
  static Timer? _beat;
  static int _holds = 0;
  static final Set<String> _known = {};      // يوزرات خطوط سابقة (لتبديلها داخل الروابط القديمة)
  static String lastReason = '';
  static String _did = '';
  static Future<String> _devId() async {
    if (_did.isNotEmpty) return _did;
    try { _did = (await DeviceId.get()).replaceAll(RegExp(r'[^A-Za-z0-9_-]'), ''); } catch (_) {}
    if (_did.length > 48) _did = _did.substring(0, 48);
    return _did;
  }
  /// ★ v4.0: رسالة واضحة عند تجاوز عدد الأجهزة المتزامنة
  static String get limitMsg => 'وصلت للحد الأقصى من الأجهزة التي تشاهد معاً — أغلق المشاهدة على جهاز آخر ثم أعد المحاولة';
  /// تفعيل جديد ⇐ الطلب التالي يتجاوز ذاكرة العقل المدبر المؤقتة (يقرأ Supabase مباشرة)
  static bool freshNext = false;

  static bool get has => host.isNotEmpty && user.isNotEmpty && pass.isNotEmpty;

  static Dio? _dio;
  static Dio get _http => _dio ??= Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 5),
        receiveTimeout: const Duration(seconds: 6),
        sendTimeout: const Duration(seconds: 5),
        validateStatus: (_) => true,
        responseType: ResponseType.json,
      ));

  static String _k(String b) {
    String u = 'anon';
    try { u = FirebaseAuth.instance.currentUser?.uid ?? 'anon'; } catch (_) {}
    return 'brain_${b}__$u';
  }

  // ★ v4.6: بيانات الخط لا تُحفظ نصاً مقروءاً في الهاتف — تُخلط بمفتاح خاص بهذا الحساب
  static List<int> _mix(List<int> data) {
    final k = utf8.encode('${_k('seal')}|tv+7q');
    var st = 0x5f;
    for (final c in k) { st = (st * 31 + c) & 0xff; }
    return [for (var i = 0; i < data.length; i++) data[i] ^ k[i % k.length] ^ ((st + i * 13) & 0xff)];
  }
  static String _seal(String v) => v.isEmpty ? '' : 'x1:${base64Url.encode(_mix(utf8.encode(v)))}';
  static String _open(String v) {
    if (!v.startsWith('x1:')) return v;          // نسخة قديمة محفوظة نصاً ⇐ تُقرأ كما هي ثم تُحفظ مخلوطة
    try { return utf8.decode(_mix(base64Url.decode(v.substring(3)))); } catch (_) { return ''; }
  }

  /// استعادة الخط المعار من الجلسة السابقة (فوري — بلا شبكة)
  static Future<void> restore() async {
    try {
      final p = await SPref.i;
      host = _open(p.getString(_k('h')) ?? '');
      user = _open(p.getString(_k('u')) ?? '');
      pass = _open(p.getString(_k('p')) ?? '');
      line = p.getInt(_k('l')) ?? 0;
      final at = p.getString(_k('at'));
      _at = at == null ? null : DateTime.tryParse(at);
      if (user.isNotEmpty) _known.add(user);
    } catch (_) {}
  }

  static Future<void> _save() async {
    try {
      final p = await SPref.i;
      await p.setString(_k('h'), _seal(host));
      await p.setString(_k('u'), _seal(user));
      await p.setString(_k('p'), _seal(pass));
      await p.setInt(_k('l'), line);
      await p.setString(_k('at'), (_at ?? DateTime.now()).toIso8601String());
    } catch (_) {}
  }

  static Future<void> clear() async {
    host = ''; user = ''; pass = ''; line = 0; _at = null;
    _beat?.cancel(); _beat = null; _holds = 0;
    try {
      final p = await SPref.i;
      for (final b in const ['h', 'u', 'p', 'l', 'at']) { await p.remove(_k(b)); }
    } catch (_) {}
  }

  /// الحجز حديث؟ (أقل من مدة التجديد)
  static bool get fresh => _at != null && DateTime.now().difference(_at!).inSeconds < _renewS;

  /// يضمن وجود خط معار. الخط المحفوظ يُستخدم فوراً، والتجديد يتم بطلب واحد سريع.
  static Future<bool> ensure({bool force = false, int? bad}) {
    if (!force && bad == null && has && fresh) return Future.value(true);
    final b = _busy;
    if (b != null && bad == null) return b;
    final f = _lease(bad: bad).whenComplete(() => _busy = null);
    _busy = f;
    return f;
  }

  static Future<bool> _lease({int? bad}) async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return has;
    try {
      final tok = await u.getIdToken();
      final r = await _http.post('$url/lease',
          data: {if (bad != null && bad > 0) 'bad': bad, if (freshNext) 'fresh': true, 'dev': Plat.isTV ? 'tv' : Plat.name,
              'did': await _devId(), 'v': AppVersion.version},
          options: Options(headers: {'Authorization': 'Bearer $tok', 'Content-Type': 'application/json'}));
      final d = r.data is Map ? r.data as Map : const {};
      if (d['ok'] == true) {
        freshNext = false;
        host = '${d['host'] ?? ''}'.trim().replaceAll(RegExp(r'/+$'), '');
        user = '${d['username'] ?? ''}';
        pass = '${d['password'] ?? ''}';
        line = (d['line'] as num?)?.toInt() ?? 0;
        _renewS = ((d['renew'] as num?)?.toInt() ?? 480).clamp(120, 1200);
        _at = DateTime.now();
        lastReason = '';
        if (user.isNotEmpty) _known.add(user);
        await _save();
        // ★ v4.0: حجز من التصفح (بلا مشغّل مفتوح) ⇐ يرجع للمخزن بعد 90 ثانية وحده
        if (_holds == 0) { _relT?.cancel(); _relT = Timer(const Duration(seconds: 90), () { _relT = null; if (_holds == 0) unawaited(release()); }); }
        return true;
      }
      lastReason = '${d['reason'] ?? r.statusCode}';
      if (lastReason == 'sub') {
        freshNext = true;
        await clear();             // لا اشتراك ⇐ لا خط محفوظ في الهاتف إطلاقاً
        // الاشتراك انتهى/أُلغي من الإدارة ⇐ مزامنة حالة الاشتراك
        unawaited(Sub.load().catchError((_) {}));
      }
      return false;
    } catch (e) {
      debugPrint('[brain] lease: $e');
      lastReason = 'net';
      return has;      // الشبكة متعثّرة ⇐ نكمل بالخط المحفوظ
    }
  }

  /// الخط الحالي لا يعمل ⇐ خط آخر فوراً
  static Future<bool> rotate() async {
    final old = user;
    final ok = await ensure(bad: line > 0 ? line : -1);
    return ok && has && user != old;
  }

  /// بدء/إيقاف مشاهدة ⇐ يُجدَّد الحجز دورياً ما دام الفيديو يعمل فعلاً
  ///  • «إشارة المرور»: الخروج من المشغّل ⇐ الخط يرجع للمخزن بعد دقيقة
  ///    (الحلقة التالية خلال الدقيقة تبقى على نفس الخط)
  ///  • فيديو متوقف/التطبيق في الخلفية ⇐ لا تجديد ⇐ يرجع الخط وحده
  static DateTime? _aliveAt;
  static Timer? _relT;
  static void alive() => _aliveAt = DateTime.now();

  static void hold() {
    _holds++;
    _relT?.cancel(); _relT = null;
    _aliveAt = DateTime.now();
    _beat ??= Timer.periodic(Duration(seconds: _renewS), (_) {
      final a = _aliveAt;
      if (_holds > 0 && a != null && DateTime.now().difference(a).inMinutes < 3) unawaited(ensure(force: true));
    });
  }

  static void unhold() {
    _holds = math.max(0, _holds - 1);
    if (_holds > 0) return;
    _beat?.cancel(); _beat = null;
    _relT?.cancel();
    _relT = Timer(const Duration(seconds: 60), () { _relT = null; if (_holds == 0) unawaited(release()); });
  }

  /// التطبيق اختفى (خلفية/إغلاق) ولا يوجد مشغّل مفتوح (ولا PiP) ⇐ إرجاع الخط فوراً
  static void onHide() {
    if (_holds > 0 || !has) return;
    _relT?.cancel(); _relT = null;
    unawaited(release());
  }

  static Future<void> release() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;
    _at = null;                    // ★ v4.6: الحجز أُرجع ⇐ التشغيل القادم يطلب حجزاً جديداً (والبيانات تبقى للتصفح)
    try {
      final tok = await u.getIdToken();
      await _http.post('$url/release', data: {'did': await _devId()},
          options: Options(headers: {'Authorization': 'Bearer $tok', 'Content-Type': 'application/json'}));
    } catch (_) {}
  }

  /// يستبدل بيانات الخط داخل رابط مبني سابقاً بالخط المعار الحالي
  /// (روابط Xtream: host/type/user/pass/id.ext و player_api.php?username&password)
  static String swap(String u) {
    if (!has || u.isEmpty) return u;
    final m = RegExp(r'^(https?://[^/]+)/(live|movie|series|timeshift)/([^/]*)/([^/]*)/(.+)$').firstMatch(u);
    if (m != null) {
      final uu = m.group(3) ?? '';
      if (uu.isNotEmpty && uu != user && !_known.contains(uu)) return u;   // سيرفر آخر (مباريات خارجية) — لا نلمسه
      return '$host/${m.group(2)}/$user/$pass/${m.group(5)}';
    }
    if (u.contains('player_api.php') || u.contains('get.php') || u.contains('xmltv.php')) {
      final p = Uri.tryParse(u);
      if (p == null) return u;
      final uu = p.queryParameters['username'] ?? '';
      if (uu.isNotEmpty && uu != user && !_known.contains(uu)) return u;
      final h = Uri.tryParse(host);
      if (h == null) return u;
      return p.replace(scheme: h.scheme, host: h.host, port: h.port,
          queryParameters: {...p.queryParameters, 'username': user, 'password': pass}).toString();
    }
    return u;
  }
}
