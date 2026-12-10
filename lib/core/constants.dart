part of '../main.dart';

// ════════════════════════════════════════════════════════════════
//  TOTV+ — constants.dart
//  الإصدار: 1.0.0  (مصدر الحقيقة الوحيد هو pubspec.yaml)
//  كل ثوابت التطبيق + نظام الإعدادات + الاشتراك
// ════════════════════════════════════════════════════════════════

// ── إصدار التطبيق — لا تعدّل هنا، يُقرأ من package_info ──────
// kAppVersion يُملأ في runtime من PackageInfo لضمان التطابق
// مع pubspec.yaml دائماً. انظر AppVersion.init() في main.dart
String _kAppVersion = '1.0.0'; // قيمة أولية فقط — تُحدَّث عند الإقلاع

// ════════════════════════════════════════════════════════════════
//  Top-level functions for compute() — MUST be top-level
//  compute() يتطلب دوال top-level أو static لتشغيلها في Isolate
// ════════════════════════════════════════════════════════════════
List<dynamic> _parseJsonList(dynamic data) {
  if (data is List) return List<dynamic>.from(data);
  return [];
}

List<dynamic> _parseJsonString(String raw) {
  if (raw.isEmpty) return [];
  try { return jsonDecode(raw) as List; } catch (_) { return []; }
}

/// JSON عام (قائمة أو كائن) على Isolate منفصل
dynamic _parseJsonAny(String raw) {
  if (raw.isEmpty) return null;
  try { return jsonDecode(raw); } catch (_) { return null; }
}

String _encodeJsonList(List<dynamic> l) {
  try { return jsonEncode(l); } catch (_) { return '[]'; }
}


// ── وضع المشغّل (TOTV Player لمتجر آبل) ──────────────────────
/// true ⇐ تطبيق مشغّل فارغ: لا حسابات ولا اشتراكات ولا دفع — المستخدم يضيف سيرفره
const bool kPlayer = true;

// ── ثوابت ثابتة ───────────────────────────────────────────────
const kPkgName     = 'app.totv.player';
const kTgChannel   = 'https://t.me/O_2828';
// ★ رابط خلاصة المباريات (GitHub Pages) — الأفضل ضبطه من Firestore:
//   app_config/remote_config → sports_feed  (بدون إعادة بناء التطبيق)
const kSportsFeed  = 'https://haedirasso-star.github.io/totv-sports';   // افتراضي يعمل دائماً — Firestore يغيّره إن لزم
// (أُزيلت معرّفات الإعلانات — التطبيق بلا إعلانات)

// ════════════════════════════════════════════════════════════════
//  SPref — SharedPreferences Singleton
//  28 getInstance() calls → 1 shared instance
// ════════════════════════════════════════════════════════════════
class SPref {
  static SharedPreferences? _instance;
  static bool _loading = false;
  static final List<Completer<SharedPreferences>> _waiters = [];

  // ★ Single-flight getInstance — لا recursion ولا استدعاءات متوازية
  static Future<SharedPreferences> get i async {
    if (_instance != null) return _instance!;
    if (_loading) {
      // انتظر حتى ينتهي الاستدعاء الحالي
      final c = Completer<SharedPreferences>();
      _waiters.add(c);
      return c.future;
    }
    _loading = true;
    try {
      _instance = await SharedPreferences.getInstance();
      for (final w in _waiters) w.complete(_instance!);
      _waiters.clear();
      return _instance!;
    } catch (e) {
      _loading = false;
      for (final w in _waiters) w.completeError(e);
      _waiters.clear();
      rethrow;
    }
  }

  static SharedPreferences? get cached => _instance;

  static Future<void> preload() async {
    if (_instance != null) return;
    await i;
  }
}


// ════════════════════════════════════════════════════════════════
//  AppVersion — قراءة الإصدار الحقيقي من package_info
// ════════════════════════════════════════════════════════════════
class AppVersion {
  static String _version = '2.0.0';
  static int    _build   = 2;
  static bool   _known   = false;   // لم نقرأ رقم البناء ⇒ لا نجبر على التحديث
  static bool   get known => _known;

  static String get version => _version;
  static int    get build   => _build;
  /// الرقم الرئيسي فقط (1.0.0 → 1) للمقارنة مع min_version
  static int    get major   => int.tryParse(_version.split('.').first) ?? 1;

  static Future<void> init() async {
    try {
      final info = await PackageInfo.fromPlatform();
      _version = info.version;
      _build   = int.tryParse(info.buildNumber) ?? 1;
      _known   = int.tryParse(info.buildNumber) != null;
      _kAppVersion = _version;
      debugPrint('AppVersion: $_version+$_build');
    } catch (e) {
      debugPrint('AppVersion.init error: $e');
    }
  }
}

// ════════════════════════════════════════════════════════════════
//  AppUrls — جميع الروابط الثابتة في مكان واحد
//  سبب: 33 رابط مكتوب يدوياً في الكود — صعب التغيير
//  الحل: مصدر حقيقة واحد لكل رابط
// ════════════════════════════════════════════════════════════════
class AppUrls {
  static const payment    = 'https://payment-totv.vercel.app/';
  static const tmdbBase   = 'https://api.themoviedb.org/3';
  static const tmdbImg    = 'https://image.tmdb.org/t/p';
  static const tgApi      = 'https://api.telegram.org/bot';
  static const anthropic  = 'https://api.anthropic.com/v1/messages';
  static const youtubeWatch = 'https://www.youtube.com/watch?v=';
  static const youtubeEmbed = 'https://www.youtube.com/embed/';

  static String whatsapp(String number, [String? msg]) {
    final n = number.replaceAll('+', '').replaceAll(' ', '');
    final base = 'https://wa.me/$n';
    if (msg == null || msg.isEmpty) return base;
    return '$base?text=${Uri.encodeComponent(msg)}';
  }
}

// ════════════════════════════════════════════════════════════════
//  SharedPrefs — Singleton لـ SharedPreferences
//  سبب: 28 استدعاء getInstance() = 28 async round-trip
//  الحل: تهيئة مرة واحدة وإعادة الاستخدام
// ════════════════════════════════════════════════════════════════
class SharedPrefs {
  static SharedPreferences? _prefs;

  static Future<SharedPreferences> get instance async {
    _prefs ??= await SPref.i;
    return _prefs!;
  }

  static SharedPreferences? get sync => _prefs;

  static Future<void> init() async {
    _prefs ??= await SPref.i;
  }
}



// ════════════════════════════════════════════════════════════════
//  DioClient — Singleton لجميع طلبات الشبكة
//  سبب: إنشاء Dio جديد لكل طلب = connection pool جديد = بطيء
//  الحل: singleton واحد يُعيد استخدام الاتصالات
// ════════════════════════════════════════════════════════════════
class DioClient {
  static Dio? _instance;
  static Dio? _tmdbInstance;
  static Dio? _telegramInstance;

  /// للسيرفر والـ API العام
  static Dio get instance {
    _instance ??= Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 20),
      sendTimeout:    const Duration(seconds: 6),
    ))..interceptors.add(_RetryInterceptor());
    return _instance!;
  }

  /// خاص بـ TMDB — timeout أقصر
  static Dio get tmdb {
    _tmdbInstance ??= Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 8),
    ));
    return _tmdbInstance!;
  }

  /// خاص بـ Telegram — خفيف وسريع
  static Dio get telegram {
    _telegramInstance ??= Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 6),
    ));
    return _telegramInstance!;
  }

  /// مسح الـ instances عند تغيير الإعدادات
  static void reset() {
    _instance?.close(force: true);
    _tmdbInstance?.close(force: true);
    _telegramInstance?.close(force: true);
    _instance = null;
    _tmdbInstance = null;
    _telegramInstance = null;
  }
}

// ════════════════════════════════════════════════════════════════
//  SharedPrefsClient — Singleton لمنع 28 استدعاء getInstance()
//  كل استدعاء getInstance() يفتح SQLite — singleton يفتحه مرة واحدة
// ════════════════════════════════════════════════════════════════
class SP {
  static SharedPreferences? _prefs;

  static Future<SharedPreferences> get instance async {
    _prefs ??= await SPref.i;
    return _prefs!;
  }

  static Future<String?> getString(String key) async =>
      (await instance).getString(key);

  static Future<bool> setString(String key, String value) async =>
      (await instance).setString(key, value);

  static Future<bool?> getBool(String key) async =>
      (await instance).getBool(key);

  static Future<bool> setBool(String key, bool value) async =>
      (await instance).setBool(key, value);

  static Future<int?> getInt(String key) async =>
      (await instance).getInt(key);

  static Future<bool> setInt(String key, int value) async =>
      (await instance).setInt(key, value);

  static Future<bool> remove(String key) async =>
      (await instance).remove(key);
}



// ════════════════════════════════════════════════════════════════
//  PLATFORM HELPER
// ════════════════════════════════════════════════════════════════
class Plat {
  static bool get isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static bool get isIOS     => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  static bool get isMobile  => isAndroid || isIOS;
  static bool get isTV {
    if (kIsWeb) return false;
    final size = WidgetsBinding.instance.platformDispatcher.views.first.physicalSize;
    final dpr  = WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
    return size.shortestSide / dpr >= 700;
  }
  static String get name {
    if (kIsWeb)     return 'web';
    if (isAndroid)  return 'android';
    if (isIOS)      return 'ios';
    return 'unknown';
  }
}

// ════════════════════════════════════════════════════════════════
//  DEVICE ID
// ════════════════════════════════════════════════════════════════
class DeviceId {
  static String? _id;
  static Future<String> get() async {
    if (_id != null) return _id!;
    try {
      final prefs = await SPref.i;
      _id = prefs.getString('_dev_id');
      if (_id != null && _id!.isNotEmpty) return _id!;
      // توليد ID فريد
      if (Plat.isAndroid) {
        final info = await DeviceInfoPlugin().androidInfo;
        _id = info.id.isNotEmpty ? info.id : _generateId();
      } else if (Plat.isIOS) {
        final info = await DeviceInfoPlugin().iosInfo;
        _id = info.identifierForVendor ?? _generateId();
      } else {
        _id = _generateId();
      }
      await prefs.setString('_dev_id', _id!);
    } catch (_) {
      _id = _generateId();
    }
    return _id!;
  }
  static String _generateId() =>
      DateTime.now().millisecondsSinceEpoch.toRadixString(36) +
      math.Random().nextInt(0xFFFFFF).toRadixString(36);
}

// ════════════════════════════════════════════════════════════════
//  DESIGN TOKENS — نظام تصميم موحّد 2026
//  مبدأ: مصدر حقيقة واحد لكل قيمة — لا ألوان مكتوبة خارج هذا الملف
// ════════════════════════════════════════════════════════════════
class C {
  // ── Backgrounds — أسود مطفأ تماماً (سينمائي) ────────────────
  //  ★ v2: أُزيلت المسحة الدافئة. الخلفية سوداء صافية تماماً
  //  فتبدو الشاشة "مطفأة" على شاشات OLED ويظهر المحتوى وحده.
  static const bg      = Color(0xFF000000); // أسود صافٍ — الخلفية الأساسية
  static const surface = Color(0xFF0A0A0B); // سطح البطاقات والـ modals
  static const card    = Color(0xFF121213); // بطاقات المحتوى
  static const raised  = Color(0xFF1A1A1C); // مستوى مرفوع — hover/selected
  static const border  = Color(0xFF232326); // حواف وفواصل — رمادي محايد
  static const hairline= Color(0xFF1A1A1C); // فاصل شعري خفيف جداً

  // ── Accent — ذهب سينمائي دافئ (عنبري) ─────────────────────
  static const gold    = Color(0xFFF5A623); // الذهب الرئيسي
  static const goldDim = Color(0xFFB07A18); // ذهب خافت
  static const goldBg  = Color(0xFF1C1508); // خلفية ذهبية داكنة
  static const goldText= Color(0xFFFFCC66); // ذهب للنصوص الصغيرة

  // ── Text ──────────────────────────────────────────────────────
  static const textPri = Color(0xFFF5F5F7); // نص رئيسي — أبيض محايد
  static const textSec = Color(0xFF9B9BA1); // نص ثانوي
  static const textDim = Color(0xFF5A5A61); // نص خافت / disabled

  // ── Status ───────────────────────────────────────────────────
  static const red     = Color(0xFFE05252); // خطأ وإلغاء
  static const green   = Color(0xFF4DAF7C); // نجاح واشتراك نشط
  static const blue    = Color(0xFF4A9EDA); // معلومات
  static const live    = Color(0xFFE05252); // Live indicator

  // ── Brands (ثابتة لا تتغير) ──────────────────────────────────
  static const whatsapp = Color(0xFF25D366); // WhatsApp green
  // ★ v2: تلجرام بلون التطبيق — الأزرق كان ينشز عن الهوية الذهبية.
  //   نُبقي الأزرق الأصلي باسم منفصل لمن يحتاجه.
  static const telegram    = Color(0xFFF5A623); // ذهبي — يطابق هوية التطبيق
  static const telegramRaw = Color(0xFF229ED9); // أزرق تلجرام الأصلي
  static const imdb     = Color(0xFFF5C518); // IMDb yellow

  // ── Gradients ────────────────────────────────────────────────
  static const playGrad = LinearGradient(
    colors: [Color(0xFFF5A623), Color(0xFFC8860A)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
  static const darkGrad = LinearGradient(
    colors: [Colors.transparent, Color(0xFF000000)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
  static const heroGrad = LinearGradient(
    begin: Alignment.topCenter, end: Alignment.bottomCenter,
    stops: [0.0, 0.3, 0.65, 1.0],
    colors: [
      Color(0x00000000),
      Color(0x1A000000),
      Color(0xCC000000),
      Color(0xFF000000),
    ],
  );

  // ── Glass — زجاجي موحّد ─────────────────────────────────────
  static const glass    = Color(0x12FFFFFF);
  static const glassBdr = Color(0x1EFFFFFF);
  static const glassHvr = Color(0x1CF2EDEA);

  // ★ Backward-compat aliases — يُستخدمان في الكود القديم
  static const grey     = textSec;   // C.grey → C.textSec
  static const dim      = textDim;   // C.dim  → C.textDim
  static const white70  = textSec;   // C.white70 → C.textSec
}

// ════════════════════════════════════════════════════════════════
//  R — نظام الـ Radii (3 قيم فقط — لا استثناءات)
//  sm=6  md=12  xl=20  pill=100
//  tiny=3 لـ dots وprogress bars فقط
// ════════════════════════════════════════════════════════════════
class R {
  static const double tiny = 3.0;  // dots, progress bars
  static const double sm   = 6.0;  // chips, badges, صغير
  static const double md   = 12.0; // بطاقات، أزرار، inputs
  static const double xl   = 20.0; // sheets، modals، nav
  static const double pill = 100.0;// pills كاملة

  static BorderRadius get rSm  => BorderRadius.circular(sm);
  static BorderRadius get rMd  => BorderRadius.circular(md);
  static BorderRadius get rXl  => BorderRadius.circular(xl);
  static BorderRadius get rPill=> BorderRadius.circular(pill);
}

// ════════════════════════════════════════════════════════════════
//  S — نظام الـ Spacing (8-point grid)
//  كل مسافة مضاعف لـ 4 — لا قيم عشوائية
// ════════════════════════════════════════════════════════════════
class S {
  static const double x1 =  4.0;
  static const double x2 =  8.0;
  static const double x3 = 12.0;
  static const double x4 = 16.0;
  static const double x5 = 20.0;
  static const double x6 = 24.0;
  static const double x8 = 32.0;

  static EdgeInsets h(double v)   => EdgeInsets.symmetric(horizontal: v);
  static EdgeInsets v(double v)   => EdgeInsets.symmetric(vertical: v);
  static EdgeInsets all(double v) => EdgeInsets.all(v);
  static EdgeInsets page = const EdgeInsets.symmetric(horizontal: 16);

  // ★ Named helpers — backward compat
  static const double xs   = x1;   // 4px — micro gaps
  static const double rSm  = R.sm;
  static const double rMd  = R.md;
  static const double rLg  = R.md; // alias — rLg = rMd (12px)
  static const double rXl  = R.xl;
  static const double rPill = R.pill;
}

// ════════════════════════════════════════════════════════════════
//  FS — نظام الـ Font Scale (7 درجات)
//  مبني على نسبة 1.25 (Major Third)
// ════════════════════════════════════════════════════════════════
class FS {
  static const double xs   =  9.0;  // timestamps, meta صغير
  static const double sm   = 11.0;  // captions, labels
  static const double md   = 13.0;  // body text
  static const double lg   = 16.0;  // subheadings
  static const double xl   = 20.0;  // section titles
  static const double x2l  = 26.0;  // hero metadata
  static const double x3l  = 34.0;  // hero titles
  static const double logo  = 48.0; // TOTV+ logo
}

class T {
  static final _cairo  = GoogleFonts.cairo().fontFamily;

  static TextStyle cairo({
    double s = FS.md,
    FontWeight w = FontWeight.w600,
    Color c = const Color(0xFFF5F5F7),
    double? h,
    double? ls,
  }) =>
      TextStyle(fontFamily: _cairo, fontSize: s, fontWeight: w, color: c,
          height: h, letterSpacing: ls);

  static TextStyle body({Color c = const Color(0xFF9E9893), double s = FS.md}) =>
      cairo(s: s, w: FontWeight.w400, c: c);

  static TextStyle caption({Color c = const Color(0xFF5C5854), double s = FS.sm}) =>
      cairo(s: s, w: FontWeight.w400, c: c);

  static TextStyle heading({double s = FS.lg}) =>
      cairo(s: s, w: FontWeight.w700, c: C.textPri);

  // الأسماء القديمة — للتوافق مع الكود الموجود
  static const double rSm  = R.sm;
  static const double rMd  = R.md;
  static const double rLg  = R.md;
  static const double rXl  = R.xl;
}

// ════════════════════════════════════════════════════════════════
//  RC — Remote Config من Firestore مباشرة
//  مصدر الحقيقة الوحيد لجميع الإعدادات
//  Collections:
//    app_config/remote_control  → maintenance, locked, guest_only
//    app_config/remote_config   → server_host, whatsapp, telegram
//    app_config/version         → min_version (int), force_update, store_url
//    app_config/settings        → tmdb_key, support_whatsapp
//    servers                    → (محذوف — السيرفر الآن في remote_config)
// ════════════════════════════════════════════════════════════════
// ════════════════════════════════════════════════════════════════
//  GlobalHost — هوست عام محفوظ محلياً (يعمل حتى لو Firebase معطّل)
//  • القيمة الافتراضية الثابتة: http://max.m950.org:2052
//  • الأدمن يغيّره من app_config/remote_config → server_host
//  • يُحفظ على الجهاز مرة واحدة، ويُستخدم دائماً بلا سؤال متكرر لـ Firebase.
// ════════════════════════════════════════════════════════════════
class GlobalHost {
  static const String _kKey     = 'global_host_v2';
  static const String fallback  = 'http://max.m950.org:2052';
  static String _value = fallback;
  static bool   _loaded = false;

  /// القيمة الحالية (هوست المستخدم العام) — دائماً غير فارغة.
  static String get value {
    final v = _value.trim().replaceAll(RegExp(r'/+$'), '');
    return v.isNotEmpty ? v : fallback;
  }

  /// تحميل من التخزين المحلي عند الإقلاع (قبل أي اتصال بالشبكة).
  static Future<void> load() async {
    if (_loaded) return;
    try {
      final p = await SPref.i;
      final saved = p.getString(_kKey) ?? '';
      if (saved.isNotEmpty) _value = saved;
      _loaded = true;
    } catch (_) {}
  }

  /// ضبط الهوست (من الأدمن عبر Firestore) وحفظه محلياً للأبد.
  static Future<void> set(String host) async {
    var h = host.trim();
    if (h.isEmpty) return;
    if (!h.startsWith('http://') && !h.startsWith('https://')) h = 'http://$h';
    h = h.replaceAll(RegExp(r'/+$'), '');
    if (h == _value) return; // لا تغيير
    _value = h;
    try {
      final p = await SPref.i;
      await p.setString(_kKey, h);
      debugPrint('GlobalHost: saved $h');
    } catch (_) {}
  }
}

// ════════════════════════════════════════════════════════════════
class RC {

  // ★ مرجع Firestore (كان مفقوداً → سبب فشل البناء)
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  // ── Subscriptions ──────────────────────────────────────────
  static StreamSubscription<DocumentSnapshot>? _ctrlSub;
  static StreamSubscription<DocumentSnapshot>? _confSub;
  static StreamSubscription<DocumentSnapshot>? _verSub;
  static StreamSubscription<DocumentSnapshot>? _settingsSub;
  static StreamSubscription<QuerySnapshot>?    _notifSub;
  static Timer? _heartbeatTimer;

  // ── State — يُحمَّل من Firestore حصراً ────────────────────
  // السيرفر الافتراضي — لعرض المحتوى للجميع (ضيف + مسجّل)
  static String _defaultHost  = '';  // app_config/remote_config → default_server_host
  static String _defUser      = '';  // اسم المستخدم الافتراضي
  static String _defPass      = '';  // كلمة المرور الافتراضية
  static String _serverHost   = '';  // host فقط بدون /
  static bool   _maintenance  = false;
  static String _maintMsg    = '';
  static bool   _locked      = false;
  static String _lockMsg     = '';
  static bool   _guestOnly   = false;
  static int    _minVersion  = 0;    // int مقارنة صحيحة
  static bool   _forceUpdate = false;
  static String _updateUrl   = '';
  static String _updateMsg   = '';
  static String _whatsapp    = '9647714415816';
  static String _telegram    = kTgChannel;
  static String _sportsFeed  = kSportsFeed;
  static String _heroTrailers = 'on';   // on = إعلانات الفيديو في الواجهة · off = صور فقط (أخف)
  static String _playerEngine = 'pro';   // pro = المشغّل الجديد · legacy = القديم (احتياط)
  static String _aiKey       = '';  // Claude API key (from Firestore settings)
  static String _tmdbKey     = '';
  static String _adminNotifTitle = '';
  static String _adminNotifBody  = '';
  static bool   _adminNotifShow  = false;
  // رابط الشراء — يُقرأ من Firestore (app_config/remote_config → buy_url)
  static String _buyUrl = 'https://payment-totv.vercel.app/';

  // ── Cache Keys (SharedPreferences) ────────────────────────
  static const _kCtrl = 'rc_ctrl_v1';
  static const _kConf = 'rc_conf_v1';
  static const _kVer  = 'rc_ver_v1';

  // ── Getters ────────────────────────────────────────────────
  static String get serverHost      => _serverHost.replaceAll(RegExp(r'/$'), '');
  // السيرفر الافتراضي — لعرض المحتوى للجميع
  static String get defaultHost     => _defaultHost.replaceAll(RegExp(r'/$'), '');
  static String get defaultUser     => _defUser;
  static String get defaultPass     => _defPass;
  static bool   get hasDefaultServer => _defaultHost.isNotEmpty;
  static bool   get maintenance     => _maintenance;
  static String get maintMsg     => _maintMsg;
  static bool   get locked       => _locked;
  static String get lockMsg      => _lockMsg;
  static bool   get guestOnly    => _guestOnly;
  static int    get minVersion   => _minVersion;
  static bool   get forceUpdate  => _forceUpdate;
  static String get updateUrl    => _updateUrl;
  static String get updateMsg    => _updateMsg;
  static String get whatsapp     => _whatsapp;
  static String get telegram     => _telegram.isNotEmpty ? _telegram : kTgChannel;
  static String get sportsFeed   => _sportsFeed;
  static String get playerEngine => _playerEngine;
  /// ★ v3.5: هوية المشغّل عند سيرفرات Xtream. كثير من السيرفرات تبطّئ أو ترفض
  ///   الهويات غير المعروفة (كانت «TOTV+/x») بينما تخدم VLC والمتصفحات بأقصى سرعة.
  ///   قابلة للتغيير من remote_config.stream_ua بلا تحديث.
  static String _streamUa = 'VLC/3.0.20 LibVLC/3.0.20';
  static String get streamUa => _streamUa;
  /// ★ v3.5: مصدر الريلز وإعلانات المشغّل — قابل للتغيير من remote_config (reels_feed / ads_feed)
  ///   بلا تحديث للتطبيق: أي رابط يعيد {"items":[...]} بنفس الصيغة (Bunny اليوم، أي مزوّد غداً)
  static String _reelsFeed = '', _adsFeed = '';
  /// ★ v3.6: موقعنا الموحّد (Cloudflare R2) — config.json · الفهرس · الريلز · الباقات (cdn_base في remote_config)
  static String _cdnBase = '';
  static String get cdnBase => _cdnBase;
  /// ★ تطبيق الويب (آيفون): وسيط https لبيانات السيرفر النصية فقط (حلقات المسلسل، فحص الاشتراك).
  ///   البث لا يمر عبره أبداً — يبقى من جهاز المشترك إلى خطه مباشرة. (web_relay في remote_config)
  static String _webRelay = 'https://93-185-167-60.sslip.io';
  static String get webRelay => _webRelay;
  // ★ v3.9.8: رابط العقل المدبر (Cloudflare Worker) — قابل للتغيير من الإعدادات
  static String _brainUrl = '';
  static String get brainUrl => _brainUrl;
  /// ★ v3.6: المشترك يأخذ القوائم من الفهرس المنشور بدل سيرفره (تشغيل فقط من السيرفر) — catalog_for_subs
  static bool _catalogForSubs = false;
  static bool get catalogForSubs => kIsWeb || _catalogForSubs || Sub.gateway;   // البوابة: التصفح من الفهرس فقط   // الويب: القوائم دائماً من فهرسنا (https)
  static bool _cdnMode = false;
  /// ★ v3.6.1: السماح للزائر بجلب القوائم من السيرفر إن غاب الفهرس (معطّل افتراضياً لحماية السيرفر)
  static bool _guestFallback = false;
  static bool get guestServerFallback => _guestFallback;
  /// ★ v3.7: معاينة قناة TOTV داخل بطاقة الرئيسية (live_preview=false في remote_config لإيقافها)
  static bool _livePreview = true;
  static bool get livePreview => _livePreview;
  static bool get cdnMode => _cdnMode;
  static String get reelsFeed => _reelsFeed.isNotEmpty ? _reelsFeed : '$kSupaUrl/functions/v1/push/reels';
  static String get adsFeed => _adsFeed.isNotEmpty ? _adsFeed : '$kSupaUrl/functions/v1/push/ads';
  static String get heroTrailers => _heroTrailers;
  static String get aiKey        => _aiKey;
  static String get tmdbKey      => _tmdbKey;
  static String get adminNotifTitle => _adminNotifTitle;
  static String get adminNotifBody  => _adminNotifBody;
  static bool   get adminNotifShow  => _adminNotifShow;
  /// رابط الشراء — قابل للتغيير من Firestore، fallback ثابت
  static String get buyUrl => _buyUrl.isNotEmpty
      ? _buyUrl : 'https://payment-totv.vercel.app/';

  /// هل يحتاج التطبيق تحديثاً؟
  /// min_version في قاعدة البيانات = رقم البناء (الرقم بعد + في pubspec)
  /// مثال: version: 2.8.1+11  ← اكتب 11 لإجبار كل من لديه بناء أقدم على التحديث.
  static bool get needsUpdate {
    if (_minVersion <= 0 || !AppVersion.known) return false;
    return _minVersion > AppVersion.build;
  }

  // ── Callbacks ──────────────────────────────────────────────
  static VoidCallback? onConfigChanged;
  static VoidCallback? onVersionChanged;
  static VoidCallback? onAdminNotification;

  // ══════════════════════════════════════════════════════════
  //  INIT
  // ══════════════════════════════════════════════════════════
  /// ★ وضع المشغّل (بلا Firebase): الإعدادات العامة من موقعنا فقط — الإعلانات والبوسترات والريلز
  static Future<void> playerBoot() async {
    if (_cdnBase.isEmpty) _cdnBase = 'https://cdn.totv.app';
    await Cdn.loadConfigCache();
    final ok = await Cdn.loadConfig().timeout(const Duration(seconds: 6), onTimeout: () => false);
    if (ok) _cdnMode = true;
  }

  static Future<void> init() async {
    // ★ cache load with 2s timeout — never blocks UI
    await _loadFromCache()
        .timeout(const Duration(seconds: 2), onTimeout: () {});
    await Cdn.loadConfigCache();
    // ★ v3.6: الإعدادات من موقعنا (config.json على R2) بدل مستمعات Firestore الدائمة لكل مستخدم
    if (_cdnBase.isNotEmpty) {
      final ok = await Cdn.loadConfig().timeout(const Duration(seconds: 4), onTimeout: () => false);
      if (ok) {
        _cdnMode = true;
        // Firestore مرة يومياً فقط (للحقول غير المنشورة علناً)
        if (FsLite.reads) Future.delayed(const Duration(seconds: 3), () => _refreshColdDocs(maxAgeH: 24, notif: false));
        Future.delayed(const Duration(seconds: 2), _startHeartbeat);
        debugPrint('RC: initialized from CDN config — 0 Firestore listeners');
        return;
      }
    }
    // ★ FIX: Stagger Firestore listeners — 100ms between each
    // Modern Android network stack can't handle 5 simultaneous WebSocket connections
    // Staggering prevents NETWORK_BLOCKED and the subsequent ANR
    // ★ توفير القراءات: remote_control فقط يبقى بثاً حياً (الصيانة/القفل
    //   يجب أن تصل فوراً). البقية تُقرأ من الكاش المحلي وتُحدَّث كل 6 ساعات.
    //   كان هذا يكلّف 5 قراءات في كل فتح × كل مستخدم.
    _listenCtrl();
    Future.delayed(const Duration(milliseconds: 200), _refreshColdDocs);
    Future.delayed(const Duration(seconds: 2), _startHeartbeat);
    debugPrint('RC: initialized — host=$_serverHost');
  }

  // ── تحديث بارد للمستندات غير الحرجة (كل 6 ساعات فقط) ────
  static const String _kColdAt = 'rc_cold_at_v1';

  static Future<void> _refreshColdDocs({int maxAgeH = 6, bool notif = true}) async {
    try {
      final p = await SPref.i;
      final last = p.getInt(_kColdAt) ?? 0;
      final age  = DateTime.now().millisecondsSinceEpoch - last;
      // ★ إن كان التحديث حديثاً (< 6 ساعات) فالقيم المحمّلة من الكاش تكفي
      if (age < maxAgeH * 3600 * 1000) {
        debugPrint('RC: cold docs from cache (age ${age ~/ 60000}m) — 0 reads');
        if (notif) _listenNotif();
        return;
      }

      final db = FirebaseFirestore.instance.collection('app_config');
      final results = await Future.wait([
        db.doc('remote_config').get(),
        db.doc('version').get(),
        db.doc('settings').get(),
      ]).timeout(const Duration(seconds: 10));

      if (results[0].exists) { _applyConf(results[0].data()!);     await _cacheDoc(_kConf, results[0].data()!); }
      if (results[1].exists) { _applyVer(results[1].data()!);      await _cacheDoc(_kVer,  results[1].data()!); }
      if (results[2].exists) { _applySettings(results[2].data()!); }

      await p.setInt(_kColdAt, DateTime.now().millisecondsSinceEpoch);
      debugPrint('RC: cold docs refreshed — 3 reads (once per ${maxAgeH}h)');
    } catch (e) {
      debugPrint('RC._refreshColdDocs: $e');
    }
    if (notif) _listenNotif();
  }

  /// ★ v3.6: عند العودة للتطبيق — إعدادات موقعنا (الصيانة/القفل/الإشعار) كل 5 دقائق كحد أقصى
  static void onResume() {
    if (_cdnMode) unawaited(Cdn.loadConfig());
  }

  /// ★ v3.6: تطبيق config.json (نسخة عامة من مستندات app_config تنشرها دالة push)
  static void _applyFromCdn(Map<String, dynamic> rc, Map<String, dynamic> ctrl, Map<String, dynamic> ver,
      Map<String, dynamic> settings, Map<String, dynamic>? notif) {
    if (rc.isNotEmpty) {
      // يوزر/باسوورد السيرفر الافتراضي لا يُنشران علناً ⇐ نُبقي المحفوظ
      if (!rc.containsKey('username') && _defUser.isNotEmpty) rc['username'] = _defUser;
      if (!rc.containsKey('password') && _defPass.isNotEmpty) rc['password'] = _defPass;
      _applyConf(rc);
    }
    // ★ وضع المشغّل: قفل/صيانة/تحديثات/إشعارات TOTV+ لا تخص هذا التطبيق
    if (ctrl.isNotEmpty && !kPlayer) { _applyCtrl(ctrl); _cacheDoc(_kCtrl, ctrl); onConfigChanged?.call(); }
    if (ver.isNotEmpty && !kPlayer) _applyVer(ver);
    if (settings.isNotEmpty) {
      if (!settings.containsKey('tmdb_key')) settings['tmdb_key'] = _tmdbKey;
      _applySettings(settings);
    }
    if (kPlayer) {
      // لا إشعارات إدارة في المشغّل
    } else if (notif != null && notif['active'] == true) {
      _adminNotifTitle = notif['title']?.toString() ?? '';
      _adminNotifBody  = notif['body']?.toString()  ?? '';
      final was = _adminNotifShow;
      _adminNotifShow  = _adminNotifTitle.isNotEmpty;
      if (_adminNotifShow && !was) onAdminNotification?.call();
    } else if (notif == null) {
      _adminNotifShow = false;
    }
  }

  static void _applyCtrl(Map<String, dynamic> d) {
    _maintenance = d['maintenance'] == true;
    _locked      = d['locked']      == true;
    _guestOnly   = d['guest_only']  == true;
    _maintMsg    = d['maint_msg']?.toString() ?? '';
    _lockMsg     = d['lock_msg']?.toString()  ?? '';
    final pe = d['player_engine']?.toString() ?? '';
    if (pe.isNotEmpty) _playerEngine = pe;
    final ht = d['hero_trailers']?.toString() ?? '';
    if (ht.isNotEmpty) _heroTrailers = ht;
  }

  // ── Listener: remote_control ─────────────────────────────
  static void _listenCtrl() {
    _ctrlSub?.cancel();
    _ctrlSub = _db.collection('app_config').doc('remote_control')
        .snapshots().listen((s) {
      if (!s.exists) return;
      final d = s.data()!;
      _maintenance = d['maintenance'] == true;
      _locked      = d['locked']      == true;
      _guestOnly   = d['guest_only']  == true;
      _maintMsg    = d['maint_msg']?.toString() ?? '';
      _lockMsg     = d['lock_msg']?.toString()  ?? '';
      // ★ مفتاح طوارئ فوري للمشغّل: pro (الجديد) أو legacy (القديم)
      final pe = d['player_engine']?.toString() ?? '';
      if (pe.isNotEmpty) _playerEngine = pe;
      final ht = d['hero_trailers']?.toString() ?? '';
      if (ht.isNotEmpty) _heroTrailers = ht;
      _cacheDoc(_kCtrl, d);
      onConfigChanged?.call();
    }, onError: (_) {});
  }

  // ── Listener: remote_config — سيرفر + معلومات تواصل ──────
  // Firestore doc fields:
  //   server_host: "http://example.com:8080"  ← الهوست الكامل
  //   whatsapp: "9647714415816"
  //   telegram: "https://t.me/..."
  static void _applyConf(Map<String, dynamic> d) {
      _serverHost  = _str(d, 'server_host',         _serverHost);
      _defaultHost = _str(d, 'default_server_host', _defaultHost);
      _defUser     = _str(d, 'username',             _defUser);
      _defPass     = _str(d, 'password',             _defPass);
      _whatsapp    = _str(d, 'whatsapp',             _whatsapp);
      _telegram    = _str(d, 'telegram',             _telegram);
      _sportsFeed  = _str(d, 'sports_feed',          _sportsFeed);
      _playerEngine = _str(d, 'player_engine',       _playerEngine);
      _streamUa    = _str(d, 'stream_ua',            _streamUa);
      _reelsFeed   = _str(d, 'reels_feed',           _reelsFeed);
      _adsFeed     = _str(d, 'ads_feed',             _adsFeed);
      _cdnBase     = _str(d, 'cdn_base',             _cdnBase);
      _webRelay    = _str(d, 'web_relay',            _webRelay);
      _brainUrl    = _str(d, 'brain_url',            _brainUrl);
      _catalogForSubs = d['catalog_for_subs'] == true || '${d['catalog_for_subs']}' == 'true';
      _guestFallback = d['guest_server_fallback'] == true || '${d['guest_server_fallback']}' == 'true';
      _livePreview = d['live_preview'] != false && '${d['live_preview']}' != 'false';
      _updateUrl   = _str(d, 'update_url',           _updateUrl);
      _buyUrl      = _str(d, 'buy_url',              _buyUrl);
      // ★ حدّث الهوست العام المحفوظ محلياً (يُفضّل server_host ثم default)
      final adminHost = _serverHost.isNotEmpty ? _serverHost : _defaultHost;
      if (adminHost.isNotEmpty) unawaited(GlobalHost.set(adminHost));
      _cacheDoc(_kConf, d);
      onConfigChanged?.call();
      debugPrint('RC[conf]: host=$_serverHost defaultHost=$_defaultHost user=$_defUser');
  }

  // ── Listener: version — فحص التحديث الإجباري ─────────────
  // Firestore doc fields:
  //   min_version: 2        ← int — الحد الأدنى للإصدار الرئيسي
  //   force_update: true    ← bool
  //   store_url: "https://..." ← رابط التحميل
  //   update_msg: "..."     ← رسالة للمستخدم
  static void _applyVer(Map<String, dynamic> d) {
      // min_version يجب أن يكون int في Firestore
      final mv = (d['min_version'] as num?)?.toInt() ?? 0;
      if (mv > 0) _minVersion = mv;
      _forceUpdate = d['force_update'] == true;
      _updateUrl   = _str(d, 'store_url',   _str(d, 'update_url', _updateUrl));
      _updateMsg   = _str(d, 'update_msg',  _updateMsg);
      _cacheDoc(_kVer, d);
      onVersionChanged?.call();
      debugPrint('RC[ver]: min=$_minVersion force=$_forceUpdate needsUpdate=${needsUpdate}');
  }

  // ── Listener: settings — TMDB key ─────────────────────────
  static void _applySettings(Map<String, dynamic> d) {
    _tmdbKey  = d['tmdb_key']?.toString() ?? '';
    final wa = d['support_whatsapp']?.toString() ?? '';
    if (wa.isNotEmpty) _whatsapp = wa;
    final ak = d['ai_key']?.toString() ?? '';
    if (ak.isNotEmpty) _aiKey = ak;
    onConfigChanged?.call();
  }

  // ── Listener: notifications ────────────────────────────────
  static void _listenNotif() {
    _notifSub?.cancel();
    _notifSub = _db.collection('notifications')
        .where('active', isEqualTo: true)
        .orderBy('sent_at', descending: true).limit(1)
        .snapshots().listen((snap) {
      if (snap.docs.isEmpty) { _adminNotifShow = false; return; }
      final d = snap.docs.first.data();
      _adminNotifTitle = d['title']?.toString() ?? '';
      _adminNotifBody  = d['body']?.toString()  ?? '';
      _adminNotifShow  = _adminNotifTitle.isNotEmpty;
      if (_adminNotifShow) onAdminNotification?.call();
    }, onError: (_) {});
  }

  // ── Heartbeat — نبضة واحدة فقط عند فتح التطبيق ──────────────
  //   (أُلغيت النبضات الدورية لمنع مراسلة Firebase يومياً لكل مستخدم.
  //    Firebase للمعلومات فقط، لا لتشغيل المحتوى.)
  static void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    // نبضة واحدة بعد الفتح ليعرف الأدمن آخر ظهور — بلا تكرار دوري
    Future.delayed(const Duration(seconds: 6), _beat);
  }

  // آخر وقت heartbeat ناجح — لمنع التكرار المفرط
  static DateTime? _lastBeat;

  static Future<void> _beat() async {
    // ★ v3.8: لا كتابة Firestore في كل فتح (حصة Firebase المجانية) — Supabase بدلها
    FsLite.track();
    if (!FsLite.writes) return;
    try {
      final u = FirebaseAuth.instance.currentUser;
      if (u == null) return;
      // debounce: لا تكتب إذا مضى أقل من 4 دقائق
      final now = DateTime.now();
      if (_lastBeat != null &&
          now.difference(_lastBeat!).inMinutes < 4) return;
      _lastBeat = now;
      // update() بدل set() — لا يُطلق snapshot على كل الحقول
      await _db.collection('users').doc(u.uid).update({
        'last_seen':   FieldValue.serverTimestamp(),
        'is_online':   true,
      });
    } catch (_) {
      // إذا فشل update (مستخدم جديد) اكتب مرة واحدة فقط
      try {
        final u = FirebaseAuth.instance.currentUser;
        if (u == null) return;
        await _db.collection('users').doc(u.uid).set({
          'email': (u.email ?? '').toLowerCase(),
          'display_name': u.displayName ?? '',
          'last_seen': FieldValue.serverTimestamp(),
          'is_online': true,
        }, SetOptions(merge: true));
      } catch (e) { debugPrint('[constants] $e'); }
    }
  }

  static Future<void> markOffline() async {
    if (!FsLite.writes) return;
    try {
      final u = FirebaseAuth.instance.currentUser;
      if (u == null) return;
      await _db.collection('users').doc(u.uid).update({
        'is_online':  false,
        'last_seen':  FieldValue.serverTimestamp(),
      });
    } catch (e) { debugPrint('[constants] $e'); }
  }

  // ── Cache — offline support ───────────────────────────────
  static Future<void> _loadFromCache() async {
    try {
      final p = await SPref.i;
      _applyMap(p.getString(_kCtrl), (d) {
        _maintenance = d['maintenance'] == true;
        _locked      = d['locked']      == true;
        _guestOnly   = d['guest_only']  == true;
        _maintMsg    = d['maint_msg']?.toString() ?? '';
        _lockMsg     = d['lock_msg']?.toString()  ?? '';
        final pe = d['player_engine']?.toString() ?? '';
        if (pe.isNotEmpty) _playerEngine = pe;
        final ht = d['hero_trailers']?.toString() ?? '';
        if (ht.isNotEmpty) _heroTrailers = ht;
      });
      _applyMap(p.getString(_kConf), (d) {
        _serverHost  = _str(d, 'server_host',         _serverHost);
        _defaultHost = _str(d, 'default_server_host', _defaultHost);
        _defUser     = _str(d, 'username',             _defUser);
        _defPass     = _str(d, 'password',             _defPass);
        _whatsapp    = _str(d, 'whatsapp',             _whatsapp);
        _telegram    = _str(d, 'telegram',             _telegram);
      _sportsFeed  = _str(d, 'sports_feed',          _sportsFeed);
        _playerEngine = _str(d, 'player_engine',       _playerEngine);
        _streamUa    = _str(d, 'stream_ua',            _streamUa);
        _reelsFeed   = _str(d, 'reels_feed',           _reelsFeed);
        _adsFeed     = _str(d, 'ads_feed',             _adsFeed);
        _cdnBase     = _str(d, 'cdn_base',             _cdnBase);
        _webRelay    = _str(d, 'web_relay',            _webRelay);
        _brainUrl    = _str(d, 'brain_url',            _brainUrl);
        _catalogForSubs = d['catalog_for_subs'] == true || '${d['catalog_for_subs']}' == 'true';
        _updateUrl   = _str(d, 'update_url',           _updateUrl);
        _buyUrl      = _str(d, 'buy_url',              _buyUrl);
      });
      _applyMap(p.getString(_kVer), (d) {
        final mv = (d['min_version'] as num?)?.toInt() ?? 0;
        if (mv > 0) _minVersion = mv;
        _forceUpdate = d['force_update'] == true;
        _updateUrl   = _str(d, 'store_url', _str(d, 'update_url', _updateUrl));
        _updateMsg   = _str(d, 'update_msg', _updateMsg);
      });
    } catch (e) { debugPrint('[constants] $e'); }
  }

  static Future<void> _cacheDoc(String key, Map<String, dynamic> d) async {
    try {
      final clean = <String, dynamic>{};
      d.forEach((k, v) {
        if (v is Timestamp) {
          clean[k] = v.millisecondsSinceEpoch;
        } else if (v is! DateTime) {
          clean[k] = v;
        }
      });
      (await SPref.i).setString(key, jsonEncode(clean));
    } catch (e) { debugPrint('[constants] $e'); }
  }

  static void _applyMap(String? raw, void Function(Map<String, dynamic>) fn) {
    if (raw == null) return;
    try { fn(jsonDecode(raw) as Map<String, dynamic>); } catch (e) { debugPrint('[constants] $e'); }
  }

  static String _str(Map d, String k, String fb) {
    final v = d[k];
    return (v != null && v.toString().isNotEmpty) ? v.toString() : fb;
  }

  static void dispose() {
    _ctrlSub?.cancel();
    _confSub?.cancel();
    _verSub?.cancel();
    _settingsSub?.cancel();
    _notifSub?.cancel();
    _heartbeatTimer?.cancel();
    // أوقف المستمع الشامل لبيانات المستخدم
    UserDataWatcher.stopListening();
    // مسح كاش البوسترات
    SmartPosterCache.clear();
    markOffline();
  }
}

// ════════════════════════════════════════════════════════════════
//  SERVER — الهوست الواحد الذي يُقرأ من Firestore
//  بنية URL: {RC.serverHost}/player_api.php?username=X&password=Y&action=Z
//  بنية Stream: {RC.serverHost}/{type}/{username}/{password}/{id}.{ext}
// ════════════════════════════════════════════════════════════════
class Server {
  // ★ النظام الجديد: هوست المستخدم الخاص (من الأدمن/VIP) ثم الهوست العام المحفوظ.
  //   الهوست العام محفوظ محلياً ويعمل حتى لو Firebase معطّل.
  static String get host {
    final userHost = Sub.host.replaceAll(RegExp(r'/$'), '');
    if (userHost.isNotEmpty) return userHost;
    return GlobalHost.value; // محفوظ محلياً + fallback ثابت
  }
  static bool   get hasHost => host.isNotEmpty;

  // ── بناء URL للـ API ──────────────────────────────────────
  static String apiUrl(String action, {
    required String username,
    required String password,
    Map<String, String>? extra,
    String? hostOverride,
  }) {
    final effectiveHost = (hostOverride ?? host).replaceAll(RegExp(r'/\$'), '');
    if (effectiveHost.isEmpty) return '';
    final params = <String, String>{
      'username': username,
      'password': password,
      'action':   action,
      ...?extra,
    };
    final query = params.entries
        .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
        .join('&');
    return '$effectiveHost/player_api.php?$query';
  }

  /// ★ الويب: سفاري يمنع طلبات http من صفحة https ⇐ بيانات السيرفر النصية تمر بالوسيط.
  ///   (للنصوص فقط: حلقات المسلسل وفحص الاشتراك — روابط البث لا تُمرَّر هنا)
  static String webSafe(String url) {
    if (!kIsWeb || !url.startsWith('http://')) return url;
    final relay = RC.webRelay.trim().replaceAll(RegExp(r'/+$'), '');
    final u = Uri.tryParse(url);
    if (relay.isEmpty || u == null) return url;
    final origin = base64Url.encode(utf8.encode('${u.scheme}://${u.authority}')).replaceAll('=', '');
    return '$relay/x/$origin${u.path}${u.hasQuery ? '?${u.query}' : ''}';
  }

  // ── بناء رابط البث ────────────────────────────────────────
  // type: live | movie | series
  static String streamUrl(String type, String id, String ext, {
    required String username,
    required String password,
  }) {
    // ★ البوابة: الخط يُعار لحظة التشغيل ⇐ قالب يُكمله المشغّل (Brain.swap)
    if (Sub.gateway && (!Brain.has || username.isEmpty)) return 'http://lease/$type///$id.$ext';
    if (host.isEmpty) return '';
    return '$host/$type/$username/$password/$id.$ext';
  }

  // ── جلب قائمة ─────────────────────────────────────────────
  static Future<List<dynamic>> fetchList(String action, {
    required String username,
    required String password,
    String? hostOverride,
    Map<String, String>? extra,
    int timeoutSec = 20,
    CancelToken? cancelToken,
  }) async {
    // ★ الويب: كل القوائم من فهرسنا (https) — السيرفر للتشغيل فقط
    if (kIsWeb && !kPlayer) return AppState.catalogList(action, extra);
    // ★ v3.9.9 البوابة: التصفح من الفهرس دائماً (لا خط ولا سيرفر) — الخط يُطلب عند التشغيل فقط
    const catalogActions = {'get_live_streams', 'get_vod_streams', 'get_series',
      'get_live_categories', 'get_vod_categories', 'get_series_categories'};
    if (Sub.gateway && hostOverride == null && catalogActions.contains(action)) {
      return AppState.catalogList(action, extra);
    }
    var u0 = username, p0 = password;
    if (Sub.gateway && hostOverride == null && (u0.isEmpty || p0.isEmpty || !Brain.has)) {
      await Brain.ensure().timeout(const Duration(seconds: 6), onTimeout: () => false);
      u0 = Brain.user; p0 = Brain.pass;
    }
    final url = apiUrl(action, username: u0, password: p0,
        extra: extra, hostOverride: hostOverride);
    if (url.isEmpty) return [];

    // ★ v2: ثلاث محاولات بتباعد متزايد بدل محاولة واحدة.
    //   كان أي انقطاع لحظي يُرجع قائمة فارغة فيبدو المحتوى "غير موجود".
    //   شبكات الجوال تتعثّر كثيراً، ومحاولة واحدة لا تكفي إطلاقاً.
    Object? lastErr;
    for (int attempt = 1; attempt <= 3; attempt++) {
      try {
        final r = await DioClient.instance.get(
          url,
          cancelToken: cancelToken,
          options: Options(receiveTimeout: Duration(seconds: timeoutSec)),
        );
        if (r.data is List) {
          return await compute(_parseJsonList, r.data as List);
        }
        if (r.data is Map && r.data['data'] is List) {
          return await compute(_parseJsonList, r.data['data'] as List);
        }
        return [];   // ردّ صحيح لكن بلا بيانات — لا داعي للإعادة
      } on DioException catch (e) {
        if (e.type == DioExceptionType.cancel) return [];
        lastErr = e;
        // أخطاء لا تُصلحها الإعادة: مصادقة أو مسار غير موجود
        final code = e.response?.statusCode ?? 0;
        if (code == 401 || code == 403 || code == 404) break;
      } catch (e) {
        lastErr = e;
      }
      if (attempt < 3) {
        final wait = Duration(milliseconds: 600 * attempt);  // 0.6s ثم 1.2s
        debugPrint('Server.fetchList [$action]: retry $attempt after ${wait.inMilliseconds}ms');
        await Future.delayed(wait);
      }
    }
    debugPrint('Server.fetchList [$action] failed after 3 tries: $lastErr');
    return [];
  }
}

// ════════════════════════════════════════════════════════════════
//  Sub — نظام الاشتراك الموحّد
//  نوع واحد: المشترك يدخل username + password
//  يتصل مباشرة بـ RC.serverHost
// ════════════════════════════════════════════════════════════════
// ════════════════════════════════════════════════════════════════
//  كشف جودة القناة من اسمها (4K / HD / SD) — للفلترة حسب الباقة
// ════════════════════════════════════════════════════════════════
class ChQuality {
  static const sd  = 'sd';
  static const hd  = 'hd';
  static const uhd = '4k';

  static final _uhd = RegExp(r'\b(4k|uhd|2160p?|ultra\s*hd)\b', caseSensitive: false);
  static final _hd  = RegExp(r'\b(fhd|full\s*hd|hd|1080p?|720p?)\b', caseSensitive: false);
  static final _sd  = RegExp(r'\b(sd|480p?|360p?)\b', caseSensitive: false);

  /// يرجع 'sd' أو 'hd' أو '4k' حسب اسم القناة (الافتراضي sd)
  static String of(String name) {
    if (_uhd.hasMatch(name)) return uhd;
    if (_hd.hasMatch(name))  return hd;
    if (_sd.hasMatch(name))  return sd;
    return sd; // بلا وسم → يُعامل كـ SD (متاح للجميع)
  }

  static String label(String q) => switch (q) {
        uhd => '4K',
        hd  => 'HD',
        sd  => 'SD',
        _   => q.toUpperCase(),
      };
}

// ════════════════════════════════════════════════════════════════════
//  ★ UserDoc — ذاكرة مؤقتة مشتركة لمستند users/{uid}
//  كان التطبيق يقرأ نفس المستند 5 مرات في كل فتح من 5 أماكن مختلفة.
//  الآن: قراءة واحدة تُخدم الجميع لمدة 10 دقائق.
// ════════════════════════════════════════════════════════════════════
// ════════════════════════════════════════════════════════════════════
//  ★ v3.8 FsLite — حماية حصة Firestore المجانية (Blaze غير متاح في العراق)
//  • مستخدمون جدد (بعد 30/10/2026): لا قراءة ولا كتابة لمستند users في Firestore
//    — الاشتراك يُستعاد من Supabase، والظهور يُسجَّل في Supabase (app_installs)
//  • المستخدمون القدامى: قراءة مستندهم كما كانت، والكتابات الدورية أُلغيت
//    (نبضة الظهور · سجل المشاهدة كل دقيقتين · الدولة)
// ════════════════════════════════════════════════════════════════════
class FsLite {
  FsLite._();
  static final DateTime cutoff = DateTime.utc(2026, 10, 30);
  /// حساب أُنشئ قبل الانتقال (له مستند Firestore غالباً)
  static bool get legacy {
    final u = FirebaseAuth.instance.currentUser;
    final c = u?.metadata.creationTime;
    return u != null && c != null && c.isBefore(cutoff);
  }
  static bool get reads => legacy || AuthService.isAdmin;
  /// الكتابات الدورية متوقفة للجميع (عدا الأدمن)
  static bool get writes => AuthService.isAdmin;
  static DateTime? _tracked;
  /// ظهور المستخدم/الجهاز في Supabase (بلا حدود قراءة/كتابة) — مرة كل 6 ساعات
  static void track() {
    if (!kSupaReady) return;
    if (_tracked != null && DateTime.now().difference(_tracked!).inHours < 6) return;
    _tracked = DateTime.now();
    () async {
      try {
        final u = FirebaseAuth.instance.currentUser;
        await Supa.rpc('track_install', {
          'p_device': await DeviceId.get(), 'p_uid': u?.uid ?? '', 'p_email': u?.email ?? '',
          'p_platform': Plat.name, 'p_version': AppVersion.version,
        });
      } catch (_) {}
    }();
  }
}

class UserDoc {
  UserDoc._();
  static Map<String, dynamic>? _data;
  static String    _uid = '';
  static DateTime? _at;
  static Future<Map<String, dynamic>?>? _inflight;

  static const Duration ttl = Duration(minutes: 10);

  /// يضع بيانات جاهزة في الكاش (يستدعيها الـ listener بلا قراءة إضافية).
  static void put(String uid, Map<String, dynamic>? d) {
    _uid = uid; _data = d; _at = DateTime.now();
  }

  static void clear() { _data = null; _uid = ''; _at = null; }

  static Map<String, dynamic>? peek(String uid) =>
      (_uid == uid && _data != null) ? _data : null;

  /// قراءة واحدة مشتركة. الاستدعاءات المتزامنة تنتظر نفس الطلب.
  static Future<Map<String, dynamic>?> get(String uid,
      {bool force = false}) async {
    if (!force && _uid == uid && _data != null && _at != null &&
        DateTime.now().difference(_at!) < ttl) {
      return _data;
    }
    // ★ v3.8: المستخدمون الجدد بلا مستند Firestore — الاشتراك من Supabase فقط (لا قراءة)
    if (!FsLite.reads) return null;
    if (_inflight != null && _uid == uid && !force) return _inflight;

    _inflight = () async {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users').doc(uid).get()
            .timeout(const Duration(seconds: 8));
        put(uid, doc.exists ? doc.data() : null);
        return _data;
      } catch (e) {
        debugPrint('UserDoc.get: $e');
        return _uid == uid ? _data : null;
      } finally {
        _inflight = null;
      }
    }();
    return _inflight;
  }
}

// ════════════════════════════════════════════════════════════════
//  ★ v2 — علامة TOTV+ المائية
//  تُوضع خلف المحتوى بشفافية عالية جداً فتُعطي إحساس العلامة
//  دون أن تُنافس النص. تُستخدم في صفحات الحساب والاشتراك.
// ════════════════════════════════════════════════════════════════
class Watermark extends StatelessWidget {
  /// شدّة الظهور (0.03 – 0.07 هي المدى المريح على الأسود الصافي)
  final double opacity;
  /// حجم العلامة نسبةً لعرض الشاشة
  final double widthFactor;
  final Alignment align;
  final Widget? child;

  const Watermark({
    super.key,
    this.opacity     = 0.050,
    this.widthFactor = 0.92,
    this.align       = Alignment.center,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width * widthFactor;
    return Stack(children: [
      Positioned.fill(
        child: IgnorePointer(
          child: Align(
            alignment: align,
            child: Opacity(
              opacity: opacity,
              child: Image.asset(
                'assets/images/watermark.png',
                width: w, fit: BoxFit.contain,
                filterQuality: FilterQuality.low,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
      if (child != null) child!,
    ]);
  }
}

// ════════════════════════════════════════════════════════════════
//  ★ v2 — SelfHeal: طبقة التعافي الذاتي
//  ──────────────────────────────────────────────────────────────
//  الفكرة: معظم أعطال التطبيق عابرة (انقطاع شبكة لثانيتين، سيرفر
//  مشغول لحظياً). كان التطبيق يعرض خطأً نهائياً فوراً فيظنّ المستخدم
//  أنه معطّل. الآن نحاول الإصلاح بصمت أولاً، ولا نُظهر شيئاً إلا بعد
//  فشل كل المحاولات.
// ════════════════════════════════════════════════════════════════
class SelfHeal {
  SelfHeal._();

  static int _errCount = 0;
  static DateTime? _lastErr;
  static bool _healing = false;

  /// سجّل خطأً وقرّر إن كان يستحق محاولة إصلاح.
  static void report(Object error, {String where = ''}) {
    final now = DateTime.now();
    // نافذة دقيقتين — أخطاء قديمة لا تُحتسب
    if (_lastErr == null || now.difference(_lastErr!).inMinutes > 2) {
      _errCount = 0;
    }
    _lastErr = now;
    _errCount++;
    debugPrint('[SelfHeal] #$_errCount @$where → $error');
  }

  static bool get isStruggling => _errCount >= 3;

  /// هل الخطأ عابر ويستحق إعادة المحاولة؟
  static bool isTransient(Object e) {
    final t = e.toString().toLowerCase();
    return t.contains('timeout')    || t.contains('socket')      ||
           t.contains('connection') || t.contains('unreachable') ||
           t.contains('reset')      || t.contains('handshake')   ||
           t.contains('network')    || t.contains('502')         ||
           t.contains('503')        || t.contains('504');
  }

  /// نفّذ عملية مع إعادة محاولة تلقائية وتباعد متزايد.
  /// يُعيد null بدل رمي استثناء — فلا ينهار أي مسار يستدعيه.
  static Future<T?> guard<T>(
    Future<T> Function() task, {
    String where = '',
    int tries = 3,
    Duration base = const Duration(milliseconds: 700),
  }) async {
    for (int i = 1; i <= tries; i++) {
      try {
        return await task();
      } catch (e) {
        report(e, where: where);
        if (i == tries || !isTransient(e)) return null;
        await Future.delayed(base * i);
      }
    }
    return null;
  }

  /// إصلاح شامل — يُستدعى عند تكرار الأعطال.
  /// يمسح الكاش التالف ويعيد بناء الحالة من مصدرها.
  static Future<void> repair({bool hard = false}) async {
    if (_healing) return;
    _healing = true;
    debugPrint('[SelfHeal] repair started (hard=$hard)');
    try {
      ListCache.clear();
      if (hard) {
        AppState.clearAll();
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid != null) {
          UserDoc.clear();
          await ActivationService.restoreFromCloud(uid: uid);
        }
      }
      await AppState.loadAll(force: true);
      _errCount = 0;
      debugPrint('[SelfHeal] repair finished');
    } catch (e) {
      debugPrint('[SelfHeal] repair failed: $e');
    } finally {
      _healing = false;
    }
  }
}

class Sub {
  // ── SharedPreferences Keys ─────────────────────────────────
  static const _kUser   = 'sub_username_v1';
  static const _kPass   = 'sub_password_v1';
  static const _kHost   = 'sub_host_v1';
  static const _kExpiry = 'sub_expiry_v1';
  static const _kPlan   = 'sub_plan_v1';
  static const _kActive = 'sub_active_v1';
  // ★ كود التفعيل المستخدَم (نظام الأكواد الجديد)
  static const _kCode   = 'sub_code_v1';
  // ★ v3.9.8 البوابة: الاشتراك بلا خط ثابت (الخط يُعار من العقل المدبر)
  static const _kGw     = 'sub_gateway_v1';
  static bool _gw = false;
  /// المشترك على نظام البوابة (بلا هوست/يوزر/باسوورد خاصة)
  static bool get gateway => _gw && _active;

  // ── Plan names ────────────────────────────────────────────
  static const kFree      = 'free';
  static const kPremium   = 'premium';

  // ══════════════════════════════════════════════════════════
  //  ★ مفاتيح مرتبطة بالحساب — تمنع وراثة اشتراك حساب لحساب آخر
  //    على نفس الجهاز، وتمنع ضياعه عند تبديل الحسابات.
  // ══════════════════════════════════════════════════════════
  static String get _uidTag {
    try {
      final u = FirebaseAuth.instance.currentUser?.uid ?? '';
      return u.isNotEmpty ? u : 'anon';
    } catch (_) { return 'anon'; }
  }

  static String _key(String base) => '${base}__$_uidTag';

  /// كل المفاتيح التي تخص جلسة الاشتراك.
  static const List<String> _allKeys = [
    _kUser, _kPass, _kHost, _kPlan, _kExpiry, _kActive, _kCode, _kGw,
    _kTier, _kDays, '_s_ac',
  ];

  /// ترحيل لمرة واحدة من المفاتيح القديمة (بلا uid) إلى المفاتيح الجديدة.
  static bool _migrated = false;
  static Future<void> _migrateLegacyKeys() async {
    if (_migrated) return;
    _migrated = true;
    try {
      final p = await SPref.i;
      // إن كان المفتاح الجديد موجوداً فلا حاجة للترحيل
      if (p.containsKey(_key(_kUser))) return;
      if (!p.containsKey(_kUser)) return; // لا بيانات قديمة أصلاً
      for (final k in _allKeys) {
        final v = p.get(k);
        if (v == null) continue;
        if (v is String) { await p.setString(_key(k), v); }
        else if (v is bool) { await p.setBool(_key(k), v); }
        else if (v is int) { await p.setInt(_key(k), v); }
      }
      debugPrint('Sub: legacy keys migrated → $_uidTag');
    } catch (e) { debugPrint('[sub] migrate: $e'); }
  }

  // ── State ─────────────────────────────────────────────────
  static String    _username    = '';
  static String    _password    = '';
  static String    _host        = '';  // ★ هوست السيرفر الخاص بالمستخدم
  static bool      _active      = false;
  static String    _plan        = kFree;
  static String    _code        = '';  // ★ كود التفعيل المستخدَم
  static DateTime? _expiry;
  static DateTime? _activatedAt;

  // ── Getters ───────────────────────────────────────────────
  static String    get username  => _gw ? Brain.user : _username;
  static String    get password  => _gw ? Brain.pass : _password;
  static String    get host      => _gw ? Brain.host : _host;  // ★ هوست المستخدم (قد يكون فارغاً)
  /// كود التفعيل الذي فُعّل به الاشتراك (فارغ إن لم يُستخدم كود)
  static String    get activationCode => _code;
  /// عدد أيام الباقة كما جاءت من الكود/الأدمن (0 إن غير معروف)
  static int       get planDays  => _planDays;
  // ★ النظام الجديد: الهوست العام دائماً متاح، فالاتصال يحتاج user+pass فقط.
  static bool      get hasServer =>
      _gw ? _active : (_username.isNotEmpty && _password.isNotEmpty);
  static bool      get isActive  => _active;
  static bool      get isFree    => !_active;
  static bool      get isPremium => _active;
  static String    get plan      => _plan;
  static DateTime? get expiry    => _expiry;

  static int get daysLeft {
    if (_expiry == null) return 0;
    return _expiry!.difference(DateTime.now()).inDays.clamp(0, 9999);
  }

  static DateTime? get activatedAt => _activatedAt;

  // ════════════════════════════════════════════════════════════
  //  نظام الباقات (شهري/3 أشهر/سنوي) + صلاحية الجودة للبث المباشر
  // ════════════════════════════════════════════════════════════
  static const _kTier = 'sub_tier_v1';
  static const _kDays = 'sub_days_v1';
  static String _tier = '';   // monthly | quarterly | yearly
  static int    _planDays = 0;

  /// حفظ الباقة (من الأدمن/Firestore)
  static Future<void> setTierInfo({String? tier, int? days}) async {
    if (tier != null && tier.isNotEmpty) _tier = tier;
    if (days != null && days > 0) _planDays = days;
    try {
      final p = await SPref.i;
      if (_tier.isNotEmpty) await p.setString(_key(_kTier), _tier);
      if (_planDays > 0)    await p.setInt(_key(_kDays), _planDays);
    } catch (e) { debugPrint('[tier] $e'); }
  }

  /// الباقة الحالية — صريحة، أو مُستنتجة من المدة، أو من (الانتهاء - التفعيل)
  static String get tier {
    if (_tier == 'monthly' || _tier == 'quarterly' || _tier == 'yearly') return _tier;
    int d = _planDays;
    if (d <= 0 && _expiry != null && _activatedAt != null) {
      d = _expiry!.difference(_activatedAt!).inDays;
    }
    if (d <= 0 && _expiry != null) d = _expiry!.difference(DateTime.now()).inDays;
    if (d <= 0) return 'monthly';          // غير معروف → الأكثر تحفّظاً
    if (d <= 45)  return 'monthly';
    if (d <= 135) return 'quarterly';
    return 'yearly';
  }

  static bool get isMonthly   => tier == 'monthly';
  static bool get isQuarterly => tier == 'quarterly';
  static bool get isYearly    => tier == 'yearly';

  /// هل يحق للمستخدم مشاهدة قنوات 4K المباشرة؟ (3 أشهر أو سنوي فقط)
  static bool get canAccess4K => isPremium && (isQuarterly || isYearly);

  /// صلاحية قناة مباشرة حسب اسمها وباقة المستخدم
  static bool liveAllowed(String channelName) {
    if (!isPremium) return false;
    final q = ChQuality.of(channelName);
    if (q == ChQuality.uhd) return canAccess4K;  // 4K → 3 أشهر/سنوي
    return true;                                  // HD/SD → كل الباقات
  }

  /// قائمة الجودات المسموح بها للفلتر (للبث المباشر)
  static List<String> get allowedLiveQualities {
    if (canAccess4K) return const ['all', 'sd', 'hd', '4k'];
    return const ['all', 'sd', 'hd'];
  }

  static String get expiryStr {
    if (_expiry == null) return '';
    return '${_expiry!.day.toString().padLeft(2, "0")}/'
        '${_expiry!.month.toString().padLeft(2, "0")}/'
        '${_expiry!.year}';
  }

  /// ★ معلومات السيرفر — تُقرأ من SharedPreferences
  static Future<Map<String, String>> getServerInfo() async {
    try {
      final p = await SPref.i;
      return {
        'max_connections':    p.getString('_s_max_connections')    ?? '1',
        'active_connections': p.getString('_s_active_connections') ?? '0',
        'status':             p.getString('_s_status')             ?? 'Active',
        'is_trial':           p.getString('_s_is_trial')           ?? '0',
      };
    } catch (_) { return {}; }
  }

  // ── Load from local storage ────────────────────────────────
  // ★ استعادة محلية سريعة (SharedPreferences فقط — بلا Firestore)
  //   تُستدعى قبل بناء الواجهة لضمان أن isPremium صحيح فوراً عند الإقلاع.
  static bool _localRestored = false;
  static Future<void> quickRestore() async {
    try {
      await _migrateLegacyKeys();
      final p = await SPref.i;
      await _loadExpiredFlag();
      _username = p.getString(_key(_kUser)) ?? '';
      _password = p.getString(_key(_kPass)) ?? '';
      _host     = p.getString(_key(_kHost)) ?? '';
      _plan     = p.getString(_key(_kPlan)) ?? kFree;
      _code     = p.getString(_key(_kCode)) ?? '';
      _tier     = p.getString(_key(_kTier)) ?? '';
      _planDays = p.getInt(_key(_kDays)) ?? 0;
      _active   = p.getBool(_key(_kActive)) ?? false;
      _gw       = p.getBool(_key(_kGw)) ?? false;
      if (_gw) await Brain.restore();
      final ex  = p.getString(_key(_kExpiry));
      final ac  = p.getString(_key('_s_ac'));
      if (ex != null) _expiry = DateTime.tryParse(ex);
      if (ac != null) _activatedAt = DateTime.tryParse(ac);
      // انتهاء فعلي فقط (تاريخ ماضٍ مؤكّد)
      if (_active && _expiry != null && _expiry!.isBefore(DateTime.now())) {
        await _setExpiredFlag(true);
        await _clearLocal();
      }
      _localRestored = true;
      debugPrint('Sub.quickRestore: active=$_active user=$_username code=$_code');
    } catch (e) { debugPrint('Sub.quickRestore error: $e'); }
  }

  static Future<void> load() async {
    try {
      // 1) استعادة محلية سريعة (هي مصدر الحقيقة)
      await quickRestore();
      // 2) مزامنة Firestore في الخلفية فقط — لا تُسقط الحالة المحلية
      // 2) ★ v3.9.9: Supabase وحده مرجع الاشتراك (Firestore لم يعد يُقرأ للاشتراك)
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await syncFromSupabase();
        _pollT ??= Timer.periodic(const Duration(minutes: 10), (_) => unawaited(syncFromSupabase()));
        // ★ عند كل رجوع للتطبيق ⇐ فحص فوري (التفعيل من الإدارة يظهر لحظة فتح التطبيق)
        _life ??= AppLifecycleListener(onResume: () {
          if (_lastSync == null || DateTime.now().difference(_lastSync!).inSeconds > 15) unawaited(syncFromSupabase());
        }, onHide: Brain.onHide);   // ★ v4.0: التطبيق خرج للخلفية بلا مشاهدة ⇐ الخط يرجع للمخزن فوراً
      }
    } catch (e) {
      debugPrint('Sub.load error: $e');
    }
  }

  // ════════════════════════════════════════════════════════════
  //  ★ تطبيق اشتراك قادم من كود تفعيل (ActivationService)
  //    يحفظ كل شيء محلياً فوراً — لا يُسأل المستخدم عن الكود مرة أخرى.
  // ════════════════════════════════════════════════════════════
  static Future<void> applyFromCode({
    required String   code,
    required String   host,
    required String   username,
    required String   password,
    required String   tier,
    required int      days,
    required DateTime expiry,
  }) async {
    if (username.trim().isEmpty || password.trim().isEmpty) {
      _code = code; _tier = tier; _planDays = days;
      await enterGateway(expiry: expiry, plan: kPremium);
      try {
        final p = await SPref.i;
        await p.setString(_key(_kCode), _code);
        await p.setString(_key(_kTier), _tier);
        await p.setInt(_key(_kDays), _planDays);
      } catch (_) {}
      return;
    }
    _gw          = false;
    _code        = code;
    _host        = host.trim().replaceAll(RegExp(r'/+$'), '');
    _username    = username.trim();
    _password    = password.trim();
    _active      = true;
    _plan        = kPremium;
    _tier        = tier;
    _planDays    = days;
    _expiry      = expiry;
    _activatedAt = DateTime.now();

    try {
      final p = await SPref.i;
      await p.setString(_key(_kCode),   _code);
      await p.setString(_key(_kHost),   _host);
      await p.setString(_key(_kUser),   _username);
      await p.setString(_key(_kPass),   _password);
      await p.setString(_key(_kPlan),   kPremium);
      await p.setString(_key(_kTier),   _tier);
      await p.setInt(_key(_kDays),      _planDays);
      await p.setBool(_key(_kActive),   true);
      await p.setString(_key(_kExpiry), expiry.toIso8601String());
      await p.setString(_key('_s_ac'),  _activatedAt!.toIso8601String());
    } catch (e) { debugPrint('[sub] applyFromCode: $e'); }

    await _setExpiredFlag(false);
    debugPrint('Sub.applyFromCode: code=$code host=$_host tier=$tier expires=$expiry');
  }

  // ── تفعيل الاشتراك ────────────────────────────────────────
  /// المشترك يدخل username + password → يتصل بالسيرفر → يحفظ محلياً
  // ════════════════════════════════════════════════════════════
  //  VIP — تفعيل يدوي بسيرفر خاص (host + user + pass) يُحفظ محلياً
  // ════════════════════════════════════════════════════════════
  static Future<SubResult> activateVip({
    required String host,
    required String username,
    required String password,
  }) async {
    var h = host.trim();
    final u = username.trim();
    final p = password.trim();
    if (h.isEmpty || u.isEmpty || p.isEmpty) {
      return SubResult(false, 'يرجى إدخال السيرفر واسم المستخدم وكلمة المرور');
    }
    // ضبط البروتوكول إن نُسي
    if (!h.startsWith('http://') && !h.startsWith('https://')) h = 'http://$h';
    h = h.replaceAll(RegExp(r'/$'), '');

    // تفعيل مباشر — احفظ البيانات واتصل بسيرفر المستخدم فوراً (بلا تحقّق صارم)
    _host = h;
    _username = u;
    _password = p;
    _active = true;
    _plan = kPremium;
    // صلاحية افتراضية سنة (السيرفر هو من يحدّد الصلاحية الفعلية عند التشغيل)
    _expiry = DateTime.now().add(const Duration(days: 365));
    _activatedAt = DateTime.now();

    try {
      final sp = await SPref.i;
      await sp.setString(_key(_kHost),   h);
      await sp.setString(_key(_kUser),   u);
      await sp.setString(_key(_kPass),   p);
      await sp.setString(_key(_kPlan),   kPremium);
      await sp.setBool(_key(_kActive),   true);
      await sp.setString(_key(_kExpiry), _expiry!.toIso8601String());
      await sp.setString(_key('_s_ac'),  _activatedAt!.toIso8601String());
    } catch (_) {}

    ListCache.clear(); // امسح محتوى السيرفر القديم
    unawaited(_setExpiredFlag(false)); // ★ ألغِ علامة الانتهاء
    unawaited(_backupVipToCloud(h, u, p)); // ★ نسخة احتياطية سحابية
    unawaited(_logActivation(host: h, username: u, source: 'vip_self')); // ★ مستند لفايبرسي
    // محاولة تحقّق اختيارية في الخلفية (لا توقف التفعيل)
    _verifyVipInBackground(h, u, p);
    return SubResult(true, 'تم تفعيل اشتراكك والاتصال بسيرفرك');
  }

  // ★ نسخة احتياطية لاشتراك VIP في السحابة تحت حقل vip (يملكه المستخدم).
  //   بدونها كان اشتراك VIP يضيع نهائياً عند الخروج أو إعادة التثبيت.
  static Future<void> _backupVipToCloud(String h, String u, String p) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'vip': {
          'plan':        kPremium,
          'host':        h,
          'server_host': h,
          'username':    u,
          'password':    p,
          'source':      'vip_self',
          'expiry_date': _expiry != null ? Timestamp.fromDate(_expiry!) : null,
          'updated_at':  FieldValue.serverTimestamp(),
        },
      }, SetOptions(merge: true));
      debugPrint('Sub: VIP backed up to cloud');
    } catch (e) { debugPrint('Sub._backupVipToCloud: $e'); }
  }

  // تحقّق خلفي اختياري — يحدّث الصلاحية إن نجح، ولا يلغي التفعيل إن فشل
  static Future<void> _verifyVipInBackground(String h, String u, String p) async {
    try {
      final url = Server.webSafe('$h/player_api.php?username=$u&password=$p');
      final r = await DioClient.instance.get(
        url, options: Options(receiveTimeout: const Duration(seconds: 12)));
      if (r.data is Map) {
        final ui = (r.data as Map)['user_info'];
        if (ui is Map) {
          final expTs = ui['exp_date']?.toString() ?? '';
          final ms = int.tryParse(expTs);
          // ★ الإصلاح: لا تعتمد إلا تاريخ انتهاء صالح ومستقبلي.
          //   كثير من سيرفرات Xtream تُرجع exp_date = null/0 للحسابات غير المحدودة،
          //   وهذا كان يحوّل الصلاحية إلى 1970 فيُنسى الاشتراك عند إعادة الفتح.
          if (ms != null && ms > 0) {
            final serverExp = DateTime.fromMillisecondsSinceEpoch(ms * 1000);
            if (serverExp.isAfter(DateTime.now())) {
              _expiry = serverExp;
              final sp = await SPref.i;
              await sp.setString(_key(_kExpiry), _expiry!.toIso8601String());
            }
            // إن كان السيرفر يقول إنه منتهٍ، نُبقي الافتراضي (سنة) — السيرفر
            // نفسه سيرفض البث إن كان منتهياً فعلاً، فلا نُسقط الاشتراك محلياً هنا.
          }
          // ms == null أو 0 ⇒ حساب غير محدود ⇒ نُبقي صلاحية السنة الافتراضية
        }
      }
    } catch (_) {/* تجاهل — التفعيل تمّ بالفعل */}
  }

  static Future<SubResult> activate({
    required String username,
    required String password,
  }) async {
    final u = username.trim();
    final p = password.trim();
    if (u.isEmpty || p.isEmpty) {
      return SubResult(false, 'يرجى إدخال اسم المستخدم وكلمة المرور');
    }
    if (!Server.hasHost) {
      return SubResult(false, 'السيرفر غير متاح حالياً، حاول لاحقاً');
    }

    // الاتصال بالسيرفر للتحقق
    try {
      final url = Server.webSafe(Server.apiUrl(
        'get_live_categories',
        username: u,
        password: p,
      ));
      // ★ DioClient.instance — لا إنشاء جديد
      final r = await DioClient.instance.get(
        url,
        options: Options(receiveTimeout: const Duration(seconds: 15)),
      );

      // إذا رجع خطأ مصادقة
      if (r.data is Map) {
        final d = r.data as Map;
        if (d['user_info'] != null) {
          final ui   = d['user_info'] as Map;
          final auth = ui['auth'];
          if (auth == 0 || auth == '0' || auth == false) {
            return SubResult(false, 'اسم المستخدم أو كلمة المرور غير صحيحة');
          }
          // قراءة تاريخ الانتهاء من السيرفر
          final expTs = ui['exp_date']?.toString() ?? '';
          DateTime? expiry;
          if (expTs.isNotEmpty) {
            final ms = int.tryParse(expTs);
            if (ms != null) {
              expiry = DateTime.fromMillisecondsSinceEpoch(ms * 1000);
            }
          }
          if (expiry != null && expiry.isBefore(DateTime.now())) {
            return SubResult(false, 'انتهت صلاحية اشتراكك، تواصل مع الدعم');
          }
          // ★ جلب معلومات إضافية من السيرفر
          final maxConn   = ui['max_connections']?.toString() ?? '1';
          final activeConn= ui['active_cons']?.toString() ?? '0';
          final status    = ui['status']?.toString() ?? 'Active';
          final isTrial   = ui['is_trial']?.toString() == '1';
          await _saveSession(username: u, password: p, expiry: expiry,
              extra: {
                'max_connections': maxConn,
                'active_connections': activeConn,
                'status': status,
                'is_trial': isTrial ? '1' : '0',
              });
          return SubResult(true, 'تم تفعيل الاشتراك بنجاح',
              expiry: expiry, plan: kPremium);
        }
      }

      // قائمة فارغة = بيانات صحيحة لكن لا محتوى
      if (r.data is List) {
        await _saveSession(username: u, password: p);
        return SubResult(true, 'تم تفعيل الاشتراك بنجاح', plan: kPremium);
      }

      return SubResult(false, 'لم يتم التحقق من الاشتراك، حاول مجدداً');
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.connectionError) {
        return SubResult(false, 'تعذّر الاتصال بالسيرفر، تحقق من الإنترنت');
      }
      if (e.response?.statusCode == 401 || e.response?.statusCode == 403) {
        return SubResult(false, 'اسم المستخدم أو كلمة المرور غير صحيحة');
      }
      return SubResult(false, 'خطأ في الاتصال، حاول مجدداً');
    } catch (e) {
      debugPrint('Sub.activate error: $e');
      return SubResult(false, 'حدث خطأ غير متوقع');
    }
  }

  // ── مزامنة من Firestore ────────────────────────────────────
  // ★ أُعيدت كتابتها بالكامل: لا تُسقط الحالة المحلية أبداً عند فشل الشبكة،
  //   ولا تمسح الاشتراك من السحابة. الأحدث صلاحيةً هو الذي يفوز.
  static Future<void> _syncFromFirestore(String uid) async {
    // ★ يستخدم الكاش المشترك — لا قراءة إضافية إن كان أحدهم قرأه للتو
    final d = await UserDoc.get(uid);
    if (d == null) return;

    try {
      // subscription الرسمي (من الأدمن/الكود) أو vip الاحتياطي الذي يملكه المستخدم
      final sub = (d['subscription'] as Map<String, dynamic>?)
               ?? (d['vip'] as Map<String, dynamic>?);
      if (sub == null) return;

      final savedPlan = sub['plan']?.toString() ?? kFree;
      // ★ لا نمسح المحلي بناءً على free — قد تكون كتابة قديمة أو سباق كتابة
      if (savedPlan == kFree) return;

      final expiryTs = sub['expiry_date'];
      DateTime? expiry;
      if (expiryTs is Timestamp) expiry = expiryTs.toDate();

      // انتهاء مؤكّد: السحابة والمحلي كلاهما منتهيان
      if (expiry != null && expiry.isBefore(DateTime.now())) {
        final localAlive = _expiry != null && _expiry!.isAfter(DateTime.now());
        if (!localAlive) {
          await _setExpiredFlag(true);
          await _clearLocal();   // ★ محلي فقط — لا نمسح السحابة أبداً
        }
        return;
      }

      // ★ إن كان المحلي أطول صلاحية فلا تُنزله
      if (_active && _expiry != null && expiry != null && _expiry!.isAfter(expiry)) {
        return;
      }

      final savedUser = sub['username']?.toString() ?? d['username']?.toString() ?? '';
      final savedPass = sub['password']?.toString() ?? d['password']?.toString() ?? '';
      final savedHost = (sub['host']?.toString()
                      ?? sub['server_host']?.toString() ?? _host)
          .trim().replaceAll(RegExp(r'/+$'), '');
      final savedCode = sub['code']?.toString() ?? '';
      final savedTier = sub['tier']?.toString() ?? '';
      final savedDays = (sub['duration_days'] is num)
          ? (sub['duration_days'] as num).toInt() : 0;

      if (savedCode.isNotEmpty) _code = savedCode;
      if (savedTier.isNotEmpty || savedDays > 0) {
        await setTierInfo(tier: savedTier, days: savedDays);
      }

      await _restoreDirectly(
          username: savedUser, password: savedPass,
          host: savedHost, expiry: expiry, plan: kPremium);
      debugPrint('Sub: restored from Firestore — user=$savedUser host=$savedHost '
                 'code=$savedCode expires=$expiry');
    } catch (e) {
      debugPrint('Sub._syncFromFirestore parse error: $e');
    }
  }

  static Timer? _pollT;
  static AppLifecycleListener? _life;
  static DateTime? _lastSync;
  static bool _syncing = false;

  /// ★ v3.9.9: حالة الاشتراك من Supabase (المرجع الوحيد) — تفعيل/تمديد/إيقاف الإدارة يصل خلال 10 دقائق
  static Future<void> syncFromSupabase() async {
    if (_syncing || !kSupaReady) return;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) return;
    _syncing = true;
    _lastSync = DateTime.now();
    try {
      final r = await Supa.rpc('get_subscription', {'p_uid': uid}, timeout: const Duration(seconds: 10));
      if (r == null) return;                       // لا شبكة ⇐ نبقي الحالة المحلية
      if (r['ok'] == true) {
        final expiry = DateTime.tryParse('${r['expiry'] ?? ''}');
        if (expiry != null && expiry.isBefore(DateTime.now())) { await _expireGateway(); return; }
        final code = '${r['code'] ?? ''}';
        if (code.isNotEmpty && code != 'null') _code = code;
        final tier = '${r['tier'] ?? ''}';
        final days = (r['days'] as num?)?.toInt() ?? 0;
        if ((tier.isNotEmpty && tier != 'null') || days > 0) await setTierInfo(tier: tier == 'null' ? '' : tier, days: days);
        String v(String k) { final x = '${r[k] ?? ''}'.trim(); return x == 'null' ? '' : x; }
        await _restoreDirectly(username: v('username'), password: v('password'),
            host: v('host').isEmpty ? null : v('host'), expiry: expiry, plan: kPremium);
      } else {
        final err = '${r['error'] ?? ''}';
        if (err == 'EXPIRED' || err == 'NONE') await _expireGateway();
      }
    } catch (e) {
      debugPrint('Sub.syncFromSupabase: $e');
    } finally { _syncing = false; }
  }

  /// انتهى/أُلغي من الإدارة ⇐ إيقاف محلي (فقط لمشترك البوابة — حساب VIP اليدوي لا يُلمس)
  static Future<void> _expireGateway() async {
    if (!_gw || !_active) return;
    debugPrint('Sub: gateway subscription ended');
    await _setExpiredFlag(true);
    await _clearLocal();
    try { AppState.notifyContent(); } catch (_) {}
  }

  /// ★ v3.9.8: الدخول لنظام البوابة — حذف أي خط قديم من الجهاز والإبقاء على الاشتراك وتواريخه
  static Future<void> enterGateway({DateTime? expiry, String plan = kPremium}) async {
    final was = _gw && _active;
    _gw = true;
    _username = ''; _password = ''; _host = '';
    _active = true;
    _plan = plan == kFree ? kPremium : plan;
    if (expiry != null) _expiry = expiry;
    _activatedAt ??= DateTime.now();
    unawaited(_setExpiredFlag(false));
    try {
      final p = await SPref.i;
      await p.remove(_key(_kUser));
      await p.remove(_key(_kPass));
      await p.remove(_key(_kHost));
      await p.setBool(_key(_kGw), true);
      await p.setString(_key(_kPlan), _plan);
      await p.setBool(_key(_kActive), true);
      if (_expiry != null) await p.setString(_key(_kExpiry), _expiry!.toIso8601String());
    } catch (e) { debugPrint('[gw] $e'); }
    if (!was) {
      Brain.freshNext = true;      // تفعيل جديد ⇐ العقل المدبر يقرأ الاشتراك مباشرة
      await Brain.restore();
      debugPrint('Sub.enterGateway: catalog browsing, line on first play');
      {
        try {
          AppState.clearAll();
          ListCache.clear();
          SmartContentLoader.cancelAll();
          unawaited(AppState.loadAll(force: true).then((_) => AppState.notifyContent()).catchError((_) {}));
        } catch (_) {}
      }
    }
  }

  // ── FIX: استعادة الاشتراك من Firestore بشكل آمن ─────────────
  // لا تكتب في Firestore (تمنع الحلقة المفرغة)
  // لا تستدعي AppState.clearAll (تمنع التجميد)
  static Future<void> _restoreDirectly({
    required String username,
    required String password,
    String? host,
    DateTime? expiry,
    String plan = kPremium,
  }) async {
    if (username.isEmpty || password.isEmpty) {
      if (plan != kFree && (expiry == null || expiry.isAfter(DateTime.now()))) {
        await enterGateway(expiry: expiry, plan: plan);
      }
      return;
    }
    _gw = false;
    // ★ حدّث الهوست إن جاء من الأدمن/Firestore
    final newHost = (host ?? '').trim().replaceAll(RegExp(r'/$'), '');
    final hostChanged = newHost.isNotEmpty && newHost != _host;
    if (hostChanged) _host = newHost;
    // إذا نفس البيانات تماماً (بما فيها الهوست)، لا شيء يتغير
    if (_active && _username == username && _password == password && !hostChanged) return;
    debugPrint('Sub._restoreDirectly: user=$username host=$_host expires=$expiry');
    _username    = username;
    _password    = password;
    _active      = true;
    _plan        = plan;
    _expiry      = expiry;
    _activatedAt ??= DateTime.now();
    unawaited(_setExpiredFlag(false)); // ★ اشتراك نشط → ألغِ علامة الانتهاء
    try {
      final p = await SPref.i;
      await p.setString(_key(_kUser),  username);
      await p.setString(_key(_kPass),  password);
      await p.setString(_key(_kHost),  _host);
      await p.setString(_key(_kPlan),  plan);
      await p.setBool(_key(_kActive),  true);
      if (_code.isNotEmpty) await p.setString(_key(_kCode), _code);
      if (expiry != null) await p.setString(_key(_kExpiry), expiry.toIso8601String());
    } catch (e) { debugPrint('[constants] $e'); }
  }

  // ── حفظ الجلسة ────────────────────────────────────────────
  static Future<void> _saveSession({
    required String username,
    required String password,
    DateTime? expiry,
    String plan = kPremium,
    Map<String, String> extra = const {},
  }) async {
    _username    = username;
    _password    = password;
    _active      = true;
    _plan        = plan;
    _expiry      = expiry;
    _activatedAt ??= DateTime.now();

    try {
      final p = await SPref.i;
      await p.setString(_key(_kUser),   username);
      await p.setString(_key(_kPass),   password);
      await p.setString(_key(_kHost),   _host);
      await p.setString(_key(_kPlan),   plan);
      await p.setBool(_key(_kActive),   true);
      if (expiry != null) await p.setString(_key(_kExpiry), expiry.toIso8601String());
      await p.setString(_key('_s_ac'), (_activatedAt ?? DateTime.now()).toIso8601String());
      // ★ حفظ معلومات السيرفر الإضافية
      for (final e in extra.entries) {
        await p.setString('_s_${e.key}', e.value);
      }
    } catch (e) { debugPrint('[constants] $e'); }

    // حفظ في Firestore للمزامنة
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      unawaited(_saveToFirestore(user.uid, username, password, expiry, plan));
    }

    // لا نستدعي AppState.clearAll() هنا — تُستدعى فقط عند تغيير السيرفر
    // لأن clearAll() يسبب إعادة تحميل كامل وبطء
  }

  static Future<void> _saveToFirestore(
    String uid, String username, String password,
    DateTime? expiry, String plan,
  ) async {
    try {
      final deviceId = await DeviceId.get();
      final platform = Plat.name;
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'subscription': {
          'plan':        plan,
          'username':    username,
          'password':    password,
          'expiry_date': expiry != null ? Timestamp.fromDate(expiry) : null,
          'updated_at':  FieldValue.serverTimestamp(),
          'activated_at': FieldValue.serverTimestamp(),
        },
        'device_id':  deviceId,
        'platform':   platform,
        'app_version': AppVersion.version,
        'last_seen':  FieldValue.serverTimestamp(),
        'is_online':  true,
      }, SetOptions(merge: true));
    } catch (e) { debugPrint('[constants] $e'); }
  }

  // ════════════════════════════════════════════════════════════
  //  ★ تسجيل الخروج — إنهاء الجلسة فقط، لا مساس بالاشتراك
  //    الاشتراك يبقى محفوظاً في users/{uid}.subscription وفي مستند
  //    الكود activation_codes/{CODE}، ويُستعاد كاملاً عند إعادة الدخول.
  // ════════════════════════════════════════════════════════════
  static Future<void> endSession() async {
    await _clearLocal();
    // ★ لا _clearFirestore  ولا AppState.clearAll()
    //   الكاش يبقى ليكون الدخول التالي فورياً، والسحابة تبقى مصدر الحقيقة.
  }

  /// ⚠️ إلغاء اشتراك فعلي (يمسح السحابة أيضاً) — للإدارة فقط.
  /// لا تستدعِ هذه من زر «تسجيل الخروج» أبداً.
  static Future<void> cancelSubscriptionPermanently() async {
    await _clearLocal();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) await _clearFirestore(user.uid);
    AppState.clearAll();
  }

  /// ★ وضع المشغّل: حذف السيرفر من الجهاز (تسجيل الخروج)
  static Future<void> clearAll() => _clearLocal();

  static Future<void> _clearLocal() async {
    _username = ''; _password = ''; _host = ''; _active = false;
    if (_gw) { _gw = false; unawaited(Brain.clear()); }
    _plan = kFree; _expiry = null; _code = '';
    _tier = ''; _planDays = 0; _activatedAt = null;
    try {
      final p = await SPref.i;
      // ★ تُمسح كل المفاتيح (بما فيها host/tier/days/code التي كانت منسيّة)
      for (final k in _allKeys) {
        await p.remove(_key(k));
      }
    } catch (e) { debugPrint('[constants] $e'); }
  }

  // ── علامة انتهاء الاشتراك (للتمييز: لم يشترك أبداً / انتهى اشتراكه) ──
  static const _kExpired = 'sub_expired_v1';
  static bool _expiredFlag = false;
  static bool get wasExpired => _expiredFlag;

  static Future<void> _setExpiredFlag(bool v) async {
    _expiredFlag = v;
    try { final p = await SPref.i; await p.setBool(_kExpired, v); } catch (_) {}
  }

  static Future<void> _loadExpiredFlag() async {
    try { final p = await SPref.i; _expiredFlag = p.getBool(_kExpired) ?? false; }
    catch (_) {}
  }

  // ── إرسال مستند تفعيل إلى Firebase عند كل اشتراك ──────────────
  /// يكتب في activations/{auto} معلومات المشترك (دون منح نفسه premium في users).
  static Future<void> _logActivation({
    required String host,
    required String username,
    String source = 'app',
  }) async {
    try {
      final u = FirebaseAuth.instance.currentUser;
      if (u == null) return;
      String deviceId = '';
      try { deviceId = await DeviceId.get(); } catch (_) {}
      await FirebaseFirestore.instance.collection('activations').add({
        'uid':        u.uid,
        'email':      (u.email ?? '').toLowerCase(),
        'name':       u.displayName ?? '',
        'username':   username,
        'host':       host,
        'plan':       kPremium,
        'source':     source, // vip_self / admin
        'device_id':  deviceId,
        'app_version': AppVersion.version,
        'created_at': FieldValue.serverTimestamp(),
      });
      debugPrint('Sub: activation logged → Firebase');
    } catch (e) {
      debugPrint('Sub._logActivation: $e');
    }
  }

  static Future<void> _clearFirestore(String uid) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'subscription': {
          'plan':       kFree,
          'updated_at': FieldValue.serverTimestamp(),
        },
      }, SetOptions(merge: true));
    } catch (e) { debugPrint('[constants] $e'); }
  }
}

// ════════════════════════════════════════════════════════════════
//  SubResult — نتيجة عملية الاشتراك
// ════════════════════════════════════════════════════════════════

class SubResult {
  final bool      ok;
  final String    msg;
  final String    plan;
  final DateTime? expiry;
  const SubResult(this.ok, this.msg, {
    this.plan = Sub.kFree,
    this.expiry,
  });
}

// ════════════════════════════════════════════════════════════════
//  AppState — تحميل المحتوى من السيرفر الواحد
//  مصدر البيانات الوحيد: Server.fetchList()
// ════════════════════════════════════════════════════════════════
class AppState {
  static List<dynamic> allMovies  = [];
  static List<dynamic> allSeries  = [];
  static List<dynamic> allLive    = [];
  static List<dynamic> movieCats  = [];
  static List<dynamic> seriesCats = [];
  static List<dynamic> liveCats   = [];
  static bool isLoaded  = false;
  static bool _loading  = false;

  // ── Cache Keys ─────────────────────────────────────────────
  static const _kMovies = 'as_movies_v1';
  static const _kSeries = 'as_series_v1';
  static const _kLive   = 'as_live_v1';
  static const _kMCats  = 'as_mcats_v1';
  static const _kSCats  = 'as_scats_v1';
  static const _kLCats  = 'as_lcats_v1';
  static const _kTime   = 'as_time_v1';

  static const int _cacheTtlMs = 24 * 3600 * 1000; // ★ يوم كامل — تحديث يومي فقط

  static VoidCallback? onPartialLoad;

  // ★ نظام إشعار متعدّد — تستمع له كل الصفحات لتحدّث نفسها تلقائياً
  //   (يحلّ مشكلة الحاجة للتحديث اليدوي بعد التفعيل/تحميل المحتوى)
  static final List<VoidCallback> _listeners = <VoidCallback>[];
  static void addListener(VoidCallback cb) { if (!_listeners.contains(cb)) _listeners.add(cb); }
  static void removeListener(VoidCallback cb) => _listeners.remove(cb);
  static void notifyContent() {
    try { onPartialLoad?.call(); } catch (_) {}
    for (final l in List<VoidCallback>.of(_listeners)) {
      try { l(); } catch (_) {}
    }
  }

  // ── التحميل الرئيسي — مُحسَّن بـ SmartContentLoader ──────────
  static Future<void> loadAll({bool force = false}) async {
    if (_loading && !force) return;
    if (isLoaded && !force && _hasData) return;

    // ★ النظام الجديد: لا سيرفر افتراضي. المحتوى من سيرفر المستخدم حصراً.
    final bool hasUserServer = Sub.hasServer && Server.hasHost;

    // ★ لا يوجد سيرفر للمستخدم بعد → اعرض الكاش المحلي فقط (إن وُجد)
    if (!hasUserServer) {
      debugPrint('AppState: no user server — waiting briefly then disk-only');
      // مهلة قصيرة في حال كان Sub.load()/المزامنة قيد التنفيذ
      for (int i = 0; i < 4; i++) {
        await Future.delayed(const Duration(milliseconds: 300));
        if (Sub.hasServer && Server.hasHost) break;
      }
      if (!(Sub.hasServer && Server.hasHost)) {
        await _loadFromDisk();
        if (_hasData) notifyContent();   // ما حُفظ سابقاً يظهر فوراً
        // ★ غير مشترك: الفهرس المنشور (فحص نسخة صغير جداً — والملفات من الجهاز إن لم تتغير)
        await _fetchShowcase();
        isLoaded = true;
        if (_hasData) notifyContent();
        debugPrint('AppState: disk-only mode (no user server connected)');
        return;
      }
    }

    _loading = true;

    bool wasShowcase = false;
    try {
      // 1. عرض الكاش المحلي فوراً للاستجابة السريعة
      if (!force) {
        await _loadFromDisk();
        // ★ كاش «العرض» لغير المشترك لا يصلح لمشترك (معرّفات سيرفر مختلف)
        wasShowcase = (await SPref.i).getBool(_kShowcase) ?? false;
        if (_hasData && !_cacheExpired() && !wasShowcase) {
          // ★ الكاش حديث (أقل من يوم) → اعرضه فوراً بلا أي اتصال بالسيرفر
          //   (سرعة فائقة + تخفيف الحمل عن السيرفر). التحديث يتم يومياً فقط
          //   أو يدوياً بالسحب للأسفل (force).
          isLoaded = true;
          _loading = false;
          notifyContent();
          debugPrint('AppState: served from cache (fresh < 24h)');
          return;
        }
      }

      // 2. ★ v3.6: القوائم من الفهرس المنشور (إن فعّلته الإدارة: catalog_for_subs) — السيرفر للتشغيل فقط
      if (!kPlayer && RC.catalogForSubs) {   // ★ المشغّل: سيرفر المستخدم فقط
        if (await _loadFull(await Cdn.catalogVer(), forSub: true)) return;
      }
      // 3. جلب من سيرفر المستخدم الخاص (الكاش منتهٍ أو force)
      await SmartContentLoader.loadWithPriority(
        force: force || wasShowcase,
        onFirstBatch: () => notifyContent(),
      );
    } finally {
      // ضمان إعادة تعيين _loading دائماً
      _loading = false;
    }
  }

  static bool get _hasData => allMovies.isNotEmpty || allLive.isNotEmpty;

  static bool _cacheExpired() {
    final ts = _cacheTs;
    if (ts == 0) return true;
    return DateTime.now().millisecondsSinceEpoch - ts > _cacheTtlMs;
  }
  static int _cacheTs = 0;

  static Future<void> _fetchFromServer() async {
    try {
      // ★ النظام الجديد: سيرفر المستخدم الخاص فقط — لا افتراضي
      if (!Sub.hasServer) { await _fetchShowcase(); return; }
      showcase = false;
      final u = Sub.username;
      final p = Sub.password;
      final results = await Future.wait([
        Server.fetchList('get_vod_categories', username: u, password: p),
        Server.fetchList('get_series_categories', username: u, password: p),
        Server.fetchList('get_live_categories', username: u, password: p),
        Server.fetchList('get_vod_streams', username: u, password: p),
        Server.fetchList('get_series', username: u, password: p),
        Server.fetchList('get_live_streams', username: u, password: p),
      ]);
      // ★ v2: لا تدُس بيانات سليمة بقائمة فارغة.
      //   لو فشل طلب واحد فقط، كان المحتوى القديم يُمحى ويظهر القسم فارغاً.
      List<dynamic> keep(List<dynamic> fresh, List<dynamic> old) =>
          fresh.isNotEmpty ? fresh : old;

      movieCats  = keep(results[0], movieCats);
      seriesCats = keep(results[1], seriesCats);
      liveCats   = keep(results[2], liveCats);
      allMovies  = keep(results[3], allMovies);
      allSeries  = keep(results[4], allSeries);
      allLive    = keep(results[5], allLive);
      isLoaded   = true;

      final gotAny = results.any((r) => r.isNotEmpty);
      if (gotAny) {
        await _saveToDisk();   // احفظ فقط عند وجود بيانات فعلية
        try { await (await SPref.i).setBool(_kShowcase, false); } catch (_) {}
      }
      notifyContent();
      debugPrint('AppState: loaded — movies=${allMovies.length} series=${allSeries.length} live=${allLive.length}');
    } catch (e) {
      debugPrint('AppState._fetchFromServer error: $e');
      isLoaded = true; // لا نبقى في وضع التحميل إلى الأبد
    }
  }

  /// ★ v3 — واجهة عرض لغير المشتركين: أفلام ومسلسلات حقيقية من السيرفر
  ///   الافتراضي (app_config/remote_config → default_server_host + username +
  ///   password). العرض فقط: روابط التشغيل تُبنى من حساب المشترك وحده
  ///   (Api.movieUrls تتطلب Sub.isActive)، فزر المشاهدة يفتح صفحة الاشتراك.
  ///   لا قنوات مباشرة هنا.
  static bool showcase = false;
  static const _kShowcase = 'appstate_showcase_v1';

  /// ★ v3.6: الفهرس المنشور على موقعنا (scripts/catalog.mjs) — بلا أي طلب على سيرفر Xtream.
  ///   1) «الرئيسية» من ملف صغير (catalog/home.json ~60KB، صوره عندنا) ⇐ تظهر فوراً للمستخدم الجديد
  ///   2) القوائم الكاملة تُنزَّل فقط عند فتح الأفلام/المسلسلات/البحث (ensureFull)،
  ///      وتُحفظ بنسختها ⇐ لا تُنزَّل مرة ثانية حتى تتغير فعلاً.
  static bool partial = false;                 // المعروض الآن = «الرئيسية» فقط
  static const _kPartial = 'appstate_partial_v1';
  static Future<void>? _fullJob;
  static DateTime? _webFullAt;
  static bool _tabHook = false;

  static List<dynamic> _lst(dynamic v) => v is List ? v : const [];
  /// يجهّز عناصر الفهرس: صور نسبية ⇐ روابط كاملة · بوستر TMDB حين يغيب بوستر السيرفر · الخلفية
  static List<dynamic> _fixItems(List<dynamic> l, String iconKey, String from) {
    for (final e in l) {
      if (e is! Map) continue;
      final ic = '${e[iconKey] ?? ''}'.trim();
      if (ic.isNotEmpty && !ic.startsWith('http')) e[iconKey] = Cdn.abs(ic, from);
      final ps = '${e['ps'] ?? ''}', bd = '${e['bd'] ?? ''}';
      if ('${e[iconKey] ?? ''}'.trim().isEmpty && ps.isNotEmpty) e[iconKey] = Cdn.abs(ps, from);
      if (bd.isNotEmpty) e['backdrop'] = Cdn.abs(bd, from);
    }
    return l;
  }

  static void _hookTabs() {
    if (_tabHook) return;
    _tabHook = true;
    // فتح الأفلام · المسلسلات · البحث ⇐ القوائم الكاملة (مرة واحدة)
    kShellTab.addListener(() { if (partial && const {1, 2, 4}.contains(kShellTab.value)) unawaited(ensureFull()); });
  }

  static Future<bool> _fetchCatalog() async {
    if (Cdn.bases.isEmpty) return false;
    _hookTabs();
    try {
      final ver = await Cdn.catalogVer();
      // القوائم الكاملة محفوظة بنفس النسخة؟ ⇐ منها مباشرة (صفر تنزيل)
      if (ver.isNotEmpty && await _fullFromCache(ver)) return true;
      final h = await Cdn.versioned('catalog/home.json', ver['home'] ?? '');
      final c = await Cdn.versioned('catalog/cats.json', ver['cats'] ?? '');
      // فهرس قديم بلا home.json (قبل أول تشغيل للسكربت الجديد) ⇐ القوائم الكاملة كما كان
      if (h == null) return _loadFull(ver);
      final home = await compute(_parseJsonAny, h.$1);
      if (home is! Map) return false;
      final mv = _fixItems(_lst(home['movies']), 'stream_icon', h.$2);
      final sr = _fixItems(_lst(home['series']), 'cover', h.$2);
      if (mv.isEmpty && sr.isEmpty) return false;
      final cats = c == null ? null : await compute(_parseJsonAny, c.$1);
      if (cats is Map) {
        movieCats = _lst(cats['movie']); seriesCats = _lst(cats['series']);
        if (_lst(cats['live']).isNotEmpty) liveCats = _lst(cats['live']);
      }
      final counts = home['counts'];
      if (counts is Map) {
        catCounts = {
          for (final t in const ['movie', 'series'])
            if (counts[t] is Map) t: (counts[t] as Map).map((k, v) => MapEntry('$k', (v as num?)?.toInt() ?? 0)),
        };
      }
      allMovies = mv; allSeries = sr;
      partial = true;
      showcase = true;
      isLoaded = true;
      await _saveToDisk();
      try { final p = await SPref.i; await p.setBool(_kShowcase, true); await p.setBool(_kPartial, true); } catch (_) {}
      notifyContent();
      debugPrint('AppState: catalog home — movies=${mv.length} series=${sr.length} (القوائم الكاملة عند الحاجة)');
      return true;
    } catch (e) {
      debugPrint('AppState._fetchCatalog: $e');
      return false;
    }
  }

  /// عدد العناوين في كل تصنيف (من home.json) — للعرض قبل تنزيل القوائم الكاملة
  static Map<String, Map<String, int>> catCounts = {};

  /// القوائم الكاملة من الملفات المحفوظة إن كانت كلها بنفس النسخة (بلا شبكة)
  static Future<bool> _fullFromCache(Map<String, String> ver) async {
    try {
      final p = await SPref.i;
      for (final f in const ['movies', 'series', 'live', 'cats']) {
        if ((ver[f] ?? '').isEmpty || p.getString('cdn_ver_catalog_$f.json') != ver[f]) return false;
      }
    } catch (_) { return false; }
    return _loadFull(ver, notify: true);
  }

  /// ★ الويب: أي طلب قائمة (قنوات تصنيف، أفلام، مسلسلات، تصنيفات) يُجاب من الفهرس المنشور
  static Future<List<dynamic>> catalogList(String action, Map<String, String>? extra) async {
    final now = DateTime.now();
    if ((partial || (allLive.isEmpty && allSeries.isEmpty)) &&
        (_webFullAt == null || now.difference(_webFullAt!).inMinutes >= 10)) {
      _webFullAt = now;   // محاولة واحدة كل 10 دقائق مهما كثرت الطلبات
      try { await ensureFull(forSub: !showcase); } catch (_) {}
    }
    final cat = extra?['category_id'];
    List<dynamic> byCat(List<dynamic> l) =>
        cat == null || cat.isEmpty ? l : l.where((x) => x is Map && '${x['category_id']}' == cat).toList();
    switch (action) {
      case 'get_live_streams':      return byCat(allLive);
      case 'get_vod_streams':       return byCat(allMovies);
      case 'get_series':            return byCat(allSeries);
      case 'get_live_categories':   return liveCats;
      case 'get_vod_categories':    return movieCats;
      case 'get_series_categories': return seriesCats;
    }
    return const [];
  }

  /// ★ القوائم الكاملة (للزائر عند فتح الأفلام/البحث · وللمشترك حين catalog_for_subs)
  static Future<void> ensureFull({bool forSub = false}) {
    if (!partial && !forSub) return Future.value();
    return _fullJob ??= () async {
      try { await _loadFull(await Cdn.catalogVer(), notify: true, forSub: forSub); } finally { _fullJob = null; }
    }();
  }

  static Future<bool> _loadFull(Map<String, String> ver, {bool notify = true, bool forSub = false}) async {
    try {
      final res = await Future.wait([
        Cdn.versioned('catalog/movies.json', ver['movies'] ?? ''),
        Cdn.versioned('catalog/series.json', ver['series'] ?? ''),
        Cdn.versioned('catalog/live.json', ver['live'] ?? ''),
        Cdn.versioned('catalog/cats.json', ver['cats'] ?? ''),
      ]);
      if (res[0] == null && res[1] == null) return false;
      final parsed = await Future.wait(res.map((r) async => r == null ? null : await compute(_parseJsonAny, r.$1)));
      final mv = _fixItems(_lst(parsed[0]), 'stream_icon', res[0]?.$2 ?? Cdn.base);
      final sr = _fixItems(_lst(parsed[1]), 'cover', res[1]?.$2 ?? Cdn.base);
      final lv = _lst(parsed[2]);
      if (mv.isEmpty && sr.isEmpty) return false;
      final c = parsed[3] is Map ? parsed[3] as Map : const {};
      allMovies = mv; allSeries = sr;
      if (lv.isNotEmpty) allLive = lv;
      if (_lst(c['movie']).isNotEmpty) movieCats = _lst(c['movie']);
      if (_lst(c['series']).isNotEmpty) seriesCats = _lst(c['series']);
      if (_lst(c['live']).isNotEmpty) liveCats = _lst(c['live']);
      partial = false;
      showcase = !forSub;
      isLoaded = true;
      await _saveToDisk();
      try { final p = await SPref.i; await p.setBool(_kShowcase, !forSub); await p.setBool(_kPartial, false); } catch (_) {}
      if (notify) notifyContent();
      debugPrint('AppState: catalog full — movies=${mv.length} series=${sr.length} live=${lv.length}${forSub ? ' (مشترك)' : ''}');
      return true;
    } catch (e) {
      debugPrint('AppState._loadFull: $e');
      return false;
    }
  }

  static Future<void> _fetchShowcase() async {
    if (await _fetchCatalog()) return;   // النسخة المنشورة على موقعنا — المصدر الوحيد للزائر
    // ★ v3.6.1: لا نطلب القوائم من سيرفر Xtream للزائر أبداً (يحمي السيرفر من آلاف المستخدمين الجدد)
    //   إلا إذا فعّلته الإدارة صراحة: remote_config.guest_server_fallback = true
    if (!RC.guestServerFallback) {
      isLoaded = true;
      Future.delayed(const Duration(seconds: 45), () { if (!_hasData) unawaited(_fetchCatalog()); });
      return;
    }
    try {
      // إعدادات Firestore قد تصل بعد ثوانٍ من الإقلاع
      for (int i = 0; i < 8 && (RC.defaultUser.isEmpty || RC.defaultPass.isEmpty); i++) {
        await Future.delayed(const Duration(milliseconds: 500));
      }
      final u = RC.defaultUser, p = RC.defaultPass;
      if (u.isEmpty || p.isEmpty) { isLoaded = true; return; }
      final host = RC.hasDefaultServer ? RC.defaultHost : null;
      final r = await Future.wait([
        Server.fetchList('get_vod_categories', username: u, password: p, hostOverride: host),
        Server.fetchList('get_series_categories', username: u, password: p, hostOverride: host),
        Server.fetchList('get_vod_streams', username: u, password: p, hostOverride: host),
        Server.fetchList('get_series', username: u, password: p, hostOverride: host),
      ]);
      List<dynamic> keep(List<dynamic> fresh, List<dynamic> old) => fresh.isNotEmpty ? fresh : old;
      movieCats  = keep(r[0], movieCats);
      seriesCats = keep(r[1], seriesCats);
      allMovies  = keep(r[2], allMovies);
      allSeries  = keep(r[3], allSeries);
      showcase   = true;
      isLoaded   = true;
      if (r[2].isNotEmpty || r[3].isNotEmpty) {
        await _saveToDisk();
        try { await (await SPref.i).setBool(_kShowcase, true); } catch (_) {}
      }
      notifyContent();
      debugPrint('AppState: showcase — movies=${allMovies.length} series=${allSeries.length}');
    } catch (e) {
      debugPrint('AppState._fetchShowcase: $e');
      isLoaded = true;
    }
  }

  static Future<void> _loadFromDisk() async {
    try {
      final p = await SPref.i;
      _cacheTs = p.getInt(_kTime) ?? 0;
      partial = (p.getBool(_kShowcase) ?? false) && (p.getBool(_kPartial) ?? false);
      if (partial) _hookTabs();
      // ★ compute() — JSON parsing للقوائم الكبيرة على Isolate منفصل
      final movRaw = p.getString(_kMovies) ?? '';
      final serRaw = p.getString(_kSeries) ?? '';
      final livRaw = p.getString(_kLive) ?? '';
      // قوائم صغيرة (فئات) — جلب مباشر بدون compute
      movieCats  = _dec(p.getString(_kMCats));
      seriesCats = _dec(p.getString(_kSCats));
      liveCats   = _dec(p.getString(_kLCats));
      // قوائم كبيرة — Isolate منفصل
      if (movRaw.isNotEmpty) allMovies = await compute(_parseJsonString, movRaw);
      if (serRaw.isNotEmpty) allSeries = await compute(_parseJsonString, serRaw);
      if (livRaw.isNotEmpty) allLive   = await compute(_parseJsonString, livRaw);
      if (_hasData) isLoaded = true;
    } catch (e) { debugPrint('[constants] $e'); }
  }

  static Future<void> _saveToDisk() async {
    unawaited(Future.microtask(() async {
      try {
        final p = await SPref.i;
        // ★ compute() لتشفير JSON الكبير على Isolate منفصل
        final movJson = await compute(_encodeJsonList, allMovies.take(3000).toList());
        final serJson = await compute(_encodeJsonList, allSeries.take(3000).toList());
        final livJson = await compute(_encodeJsonList, allLive.take(2000).toList());
        await p.setString(_kMovies, movJson);
        await p.setString(_kSeries, serJson);
        await p.setString(_kLive,   livJson);
        await p.setString(_kMCats,  _enc(movieCats));
        await p.setString(_kSCats,  _enc(seriesCats));
        await p.setString(_kLCats,  _enc(liveCats));
        await p.setInt(_kTime, DateTime.now().millisecondsSinceEpoch);
        _cacheTs = DateTime.now().millisecondsSinceEpoch;
      } catch (e) { debugPrint('[constants] $e'); }
    }));
  }

  static List<dynamic> _dec(String? s) {
    if (s == null || s.isEmpty) return [];
    try { return jsonDecode(s) as List; } catch (_) { return []; }
  }

  static String _enc(List<dynamic> l) {
    try { return jsonEncode(l); } catch (_) { return '[]'; }
  }

  /// مسح كل البيانات — عند تغيير الاشتراك أو السيرفر
  static void clearAll() {
    allMovies = []; allSeries = []; allLive = [];
    movieCats = []; seriesCats = []; liveCats = [];
    isLoaded = false;
    _cacheTs = 0;
    _clearDisk();
  }

  static void _clearDisk() {
    SPref.i.then((p) {
      for (final k in [_kMovies, _kSeries, _kLive, _kMCats, _kSCats, _kLCats, _kTime]) {
        p.remove(k);
      }
    }).catchError((_) {});
  }

  static Future<void> preloadPosters(BuildContext ctx) async {
    // ★ Step 1: حفظ روابط البوسترات في الكاش الدائم فوراً (بدون انتظار)
    unawaited(SmartPosterCache.prefetchAll(
      ctx,
      movies: allMovies,
      series: allSeries,
      live:   allLive,
    ));
    // ★ Step 2: احفظ بيانات القوائم للاستخدام offline
    unawaited(_saveToDisk());
  }
}

// ════════════════════════════════════════════════════════════════
//  Api — الواجهة الوحيدة لجلب البيانات من السيرفر
//  يستخدم Sub.username + Sub.password + RC.serverHost
// ════════════════════════════════════════════════════════════════
class Api {
  static final _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 6),
    receiveTimeout: const Duration(seconds: 20),
  ))..interceptors.add(_RetryInterceptor());

  // ── جلب قائمة ─────────────────────────────────────────────
  static Future<List<dynamic>> getList(String action, {
    bool force = false,
    Map<String, String>? extra,
  }) async {
    final cacheKey = '${Sub.username}_${action}_${extra?.toString() ?? ''}';
    if (!force) {
      final cached = ListCache.get(cacheKey);
      if (cached != null) return cached;
    }
    if (!Server.hasHost) return [];

    // ★ النظام الجديد: سيرفر المستخدم الخاص فقط — لا افتراضي
    final user = Sub.username;
    final pass = Sub.password;
    if (user.isEmpty || pass.isEmpty) return [];

    final list = await Server.fetchList(
      action,
      username: user,
      password: pass,
      extra: extra,
    );
    if (list.isNotEmpty) ListCache.put(cacheKey, list);
    return list;
  }

  // ── معلومات مسلسل ─────────────────────────────────────────
  static Future<Map<String, dynamic>> getSeriesInfo(String sid) async {
    final cached = _SeriesCache.get(sid);
    if (cached != null) return cached;
    // ★ ذاكرة على الجهاز: المسلسل الذي فُتح من قبل يظهر فوراً، ويُحدَّث في الخلفية
    final disk = await _SeriesCache.load(sid);
    if (disk != null) {
      if (_SeriesCache.stale(sid)) unawaited(_fetchSeriesInfo(sid));
      return disk;
    }
    return _fetchSeriesInfo(sid);
  }

  static Future<Map<String, dynamic>> _fetchSeriesInfo(String sid) async {
    // ★ v3.9.9: الحلقات من فهرسنا (CDN) بأرقامها — بلا سيرفر ولا خط
    final fromCat = kPlayer ? null : await CatalogEps.of(sid);   // ★ المشغّل: الحلقات من سيرفر المستخدم
    if (fromCat != null) {
      _SeriesCache.put(sid, fromCat);
      unawaited(_SeriesCache.save(sid, fromCat));
      return fromCat;
    }
    if (Sub.gateway && !Brain.has) await Brain.ensure().timeout(const Duration(seconds: 5), onTimeout: () => false);
    if (!Sub.isActive || !Server.hasHost) return {};
    final url = Server.webSafe(Server.apiUrl(
      'get_series_info',
      username: Sub.username,
      password: Sub.password,
      extra: {'series_id': sid},
    ));
    try {
      final r = await _dio.get(url).timeout(const Duration(seconds: 15));
      var data = r.data;
      if (data is String && data.trimLeft().startsWith('{')) data = jsonDecode(data);   // الوسيط قد يعيده نصاً
      if (data is Map && data['episodes'] != null) {
        final d = Map<String, dynamic>.from(data);
        _SeriesCache.put(sid, d);
        unawaited(_SeriesCache.save(sid, d));
        return d;
      }
    } catch (e) {
      debugPrint('Api.getSeriesInfo error: $e');
    }
    return {};
  }

  // ── بناء روابط البث ───────────────────────────────────────
  static List<String> liveUrls(dynamic item) {
    final id = item['stream_id'].toString();
    if (!Sub.isActive) return [];
    return [
      // الويب (سفاري): HLS فقط — بث ‎.ts المباشر لا يعمل في متصفح الآيفون
      if (!kIsWeb) Server.streamUrl('live', id, 'ts',   username: Sub.username, password: Sub.password),
      Server.streamUrl('live', id, 'm3u8', username: Sub.username, password: Sub.password),
    ].where((u) => u.isNotEmpty).toList();
  }

  static List<String> movieUrls(dynamic item) {
    final id  = item['stream_id'].toString();
    final ext = (item['container_extension']?.toString() ?? 'mp4')
        .toLowerCase().replaceAll('.', '');
    if (!Sub.isActive) return [];
    // ★ v3.9.9: رابط مباشر واحد بامتداده الحقيقي — بلا تجربة امتدادات أخرى
    return [Server.streamUrl('movie', id, ext, username: Sub.username, password: Sub.password)]
        .where((u) => u.isNotEmpty).toList();
  }

  static List<String> episodeUrls(dynamic ep) {
    final id  = ep['id'].toString();
    final ext = (ep['container_extension']?.toString() ?? 'mp4')
        .toLowerCase().replaceAll('.', '');
    if (!Sub.isActive) return [];
    return [Server.streamUrl('series', id, ext, username: Sub.username, password: Sub.password)]
        .where((u) => u.isNotEmpty).toList();
  }
}

class _RetryInterceptor extends Interceptor {
  static const _max = 2;
  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final retry = err.requestOptions.extra['_retry'] as int? ?? 0;
    if (retry < _max && (
      err.type == DioExceptionType.connectionTimeout ||
      err.type == DioExceptionType.receiveTimeout    ||
      err.type == DioExceptionType.connectionError   ||
      (err.response?.statusCode ?? 0) >= 500
    )) {
      await Future.delayed(Duration(milliseconds: 600 * (retry + 1)));
      err.requestOptions.extra['_retry'] = retry + 1;
      try {
        final resp = await Api._dio.fetch(err.requestOptions);
        handler.resolve(resp);
        return;
      } catch (e) { debugPrint('[constants] $e'); }
    }
    super.onError(err, handler);
  }
}

// ════════════════════════════════════════════════════════════════
//  In-Memory Caches
// ════════════════════════════════════════════════════════════════
class ListCache {
  static final Map<String, List<dynamic>> _d = {};
  static final Map<String, DateTime>      _t = {};
  static const int _ttlMin = 120; // دقيقتان

  static List<dynamic>? get(String k) {
    final t = _t[k];
    if (t == null || DateTime.now().difference(t).inMinutes > _ttlMin) return null;
    return _d[k];
  }
  static void put(String k, List<dynamic> v) {
    _d[k] = v; _t[k] = DateTime.now();
  }
  static void clear()      { _d.clear(); _t.clear(); }
  static void invalidate() { _d.clear(); _t.clear(); }
}

class _SeriesCache {
  static final Map<String, Map<String, dynamic>> _d = {};
  static final Map<String, DateTime>             _t = {};
  static const int _ttlMin = 25;
  // على الجهاز: آخر 25 مسلسلاً تُفتح فوراً (تتجدد في الخلفية بعد 6 ساعات)
  static const _kIdx = 'series_info_idx_v1', _kPre = 'series_info_v1_';
  static const _maxDisk = 25, _staleH = 6;
  static final Map<String, int> _savedAt = {};

  static bool stale(String id) {
    final at = _savedAt[id] ?? 0;
    return DateTime.now().millisecondsSinceEpoch - at > _staleH * 3600000;
  }

  static Future<Map<String, dynamic>?> load(String id) async {
    try {
      final p = await SPref.i;
      final raw = p.getString('$_kPre$id');
      if (raw == null) return null;
      final j = jsonDecode(raw) as Map;
      _savedAt[id] = (j['at'] as num?)?.toInt() ?? 0;
      final d = Map<String, dynamic>.from(j['d'] as Map);
      _d[id] = d; _t[id] = DateTime.now();
      return d;
    } catch (_) { return null; }
  }

  static Future<void> save(String id, Map<String, dynamic> v) async {
    try {
      final p = await SPref.i;
      final now = DateTime.now().millisecondsSinceEpoch;
      final idx = (p.getStringList(_kIdx) ?? <String>[])..remove(id)..insert(0, id);
      while (idx.length > _maxDisk) { await p.remove('$_kPre${idx.removeLast()}'); }
      await p.setString('$_kPre$id', jsonEncode({'at': now, 'd': v}));
      await p.setStringList(_kIdx, idx);
      _savedAt[id] = now;
    } catch (_) {}   // امتلاء ذاكرة المتصفح ⇐ نكتفي بذاكرة الجلسة
  }

  static Map<String, dynamic>? get(String id) {
    final t = _t[id];
    if (t == null || DateTime.now().difference(t).inMinutes > _ttlMin) return null;
    return _d[id];
  }
  static void put(String id, Map<String, dynamic> v) {
    _d[id] = v; _t[id] = DateTime.now();
  }
}

// رابط صورة المحتوى
String _imgUrl(String url, {bool thumb = false}) {
  if (url.isEmpty) return '';
  if (url.contains('image.tmdb.org')) {
    if (thumb) return url
        .replaceAll('/original/', '/w342/')
        .replaceAll('/w1280/',    '/w500/')
        .replaceAll('/w780/',     '/w342/');
    return url;
  }
  return url;
}

// ════════════════════════════════════════════════════════════════
//  PlayUrlCache — كاش روابط التشغيل (24 ساعة)
// ════════════════════════════════════════════════════════════════
class PlayUrlCache {
  static const _k        = 'play_urls_v1';
  static const _maxItems = 500;
  static const _ttl      = 24 * 3600 * 1000;

  static Map<String, _CachedUrl> _cache = {};
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    try {
      final p   = await SPref.i;
      final raw = p.getString(_k);
      if (raw != null) {
        final map = jsonDecode(raw) as Map;
        _cache = map.map((k, v) =>
            MapEntry(k.toString(), _CachedUrl.fromJson(v as Map)));
      }
    } catch (e) { debugPrint('[constants] $e'); }
    _loaded = true;
  }

  static String? get(String id) {
    final e = _cache[id];
    if (e == null) return null;
    if (DateTime.now().millisecondsSinceEpoch - e.ts > _ttl) {
      _cache.remove(id); return null;
    }
    return e.url;
  }

  /// إبطال رابط فاشل (put(id, '') لا يفعل شيئاً لأنه يتجاهل الرابط الفارغ)
  static void remove(String id) {
    if (_cache.remove(id) != null) _saveToDisk();
  }

  static void put(String id, String url) {
    if (id.isEmpty || url.isEmpty) return;
    _cache[id] = _CachedUrl(url: url, ts: DateTime.now().millisecondsSinceEpoch);
    if (_cache.length > _maxItems) {
      final oldest = _cache.entries.toList()
        ..sort((a, b) => a.value.ts.compareTo(b.value.ts));
      for (final e in oldest.take(_cache.length - _maxItems)) _cache.remove(e.key);
    }
    _saveToDisk();
  }

  static void _saveToDisk() {
    Future.microtask(() async {
      try {
        final p = await SPref.i;
        await p.setString(_k, jsonEncode(
            _cache.map((k, v) => MapEntry(k, v.toJson()))));
      } catch (e) { debugPrint('[constants] $e'); }
    });
  }

  static Future<void> clear() async {
    _cache.clear();
    try {
      (await SPref.i).remove(_k);
    } catch (e) { debugPrint('[constants] $e'); }
  }
}

class _CachedUrl {
  final String url;
  final int    ts;
  const _CachedUrl({required this.url, required this.ts});
  factory _CachedUrl.fromJson(Map m) =>
      _CachedUrl(url: m['url']?.toString() ?? '', ts: (m['ts'] as int?) ?? 0);
  Map<String, dynamic> toJson() => {'url': url, 'ts': ts};
}

// ════════════════════════════════════════════════════════════════
//  TV LAYOUT
// ════════════════════════════════════════════════════════════════
/// ★ v4.0: اتجاه التطبيق — الشاشة (تطبيق TV أو جهاز Android TV) بالعرض دائماً، الهاتف عمودي
class Orient {
  static bool get tv => appFlavor == 'tv' || TVLayout.leanback;
  static List<DeviceOrientation> get app => tv
      ? const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
      : const [DeviceOrientation.portraitUp];
  static Future<void> restore() => SystemChrome.setPreferredOrientations(app);
}

class TVLayout {
  static bool leanback  = false;
  static bool _isTV     = false;
  static bool _detected = false;

  static Future<void> detect() async {
    if (_detected) return;
    _detected = true;
    try {
      if (!kIsWeb && Plat.isAndroid) {
        final info    = await DeviceInfoPlugin().androidInfo;
        final display = WidgetsBinding.instance.platformDispatcher.views.first;
        final ratio   = display.physicalSize.shortestSide / display.devicePixelRatio;
        leanback = info.systemFeatures.contains('android.software.leanback');
        _isTV = ratio >= 700 || leanback;
      }
    } catch (e) { debugPrint('[constants] $e'); }
  }

  static bool get isTV          => _isTV || Plat.isTV;
  static double get titleFontSize => isTV ? 24.0 : 16.0;
  static double get bodyFontSize  => isTV ? 18.0 : 13.0;
  static double get cardWidth     => isTV ? 220.0 : 130.0;
  static double get cardHeight    => isTV ? 130.0 : 75.0;
  static EdgeInsets get pagePadding => isTV
      ? const EdgeInsets.symmetric(horizontal: 48.0, vertical: 24.0)
      : const EdgeInsets.all(16.0);
}

// ════════════════════════════════════════════════════════════════
//  SOUND & HAPTICS
// ════════════════════════════════════════════════════════════════
class Sound {
  static AudioPlayer? _p;
  static bool _init = false;

  static Future<void> init() async {
    if (_init) return;
    try { _p = AudioPlayer(); _init = true; } catch (e) { debugPrint('[constants] $e'); }
  }

  static void hapticL() { try { HapticFeedback.lightImpact();  } catch (e) { debugPrint('[constants] $e'); } }
  static void hapticM() { try { HapticFeedback.mediumImpact(); } catch (e) { debugPrint('[constants] $e'); } }

  static Future<void> hapticOk() async {
    try {
      HapticFeedback.heavyImpact();
      await Future.delayed(const Duration(milliseconds: 100));
      HapticFeedback.mediumImpact();
    } catch (e) { debugPrint('[constants] $e'); }
  }

  static void hapticNotif() {
    try {
      HapticFeedback.mediumImpact();
      Future.delayed(const Duration(milliseconds: 100),
          () => HapticFeedback.lightImpact());
    } catch (e) { debugPrint('[constants] $e'); }
  }

  // ★ تشغيل أصوات التطبيق (تنقّل / صح / كاش)
  //   3.0: مشغّل واحد محفوظ لكل صوت يُعاد استخدامه.
  //   سابقاً كان كل لمسة تُنشئ مشغّلاً أصلياً جديداً، ووضع lowLatency لا يُبلغ
  //   بانتهاء الصوت فلا يُحذف المشغّل أبداً ⇐ تتراكم مئات المشغّلات ⇐ تجمّد اللمس.
  static bool soundOn = true;
  static final Map<String, AudioPlayer> _players = {};
  static final Map<String, Future<void>> _ready = {};

  static Future<void> _play(String asset, {double vol = 1.0, bool lowLatency = true}) async {
    if (!soundOn) return;
    try {
      var p = _players[asset];
      if (p == null) {
        p = AudioPlayer();
        _players[asset] = p;
        final pl = p;
        _ready[asset] = () async {
          await pl.setReleaseMode(ReleaseMode.stop);
          await pl.setPlayerMode(lowLatency ? PlayerMode.lowLatency : PlayerMode.mediaPlayer);
          await pl.setSource(AssetSource('sounds/$asset'));
        }();
      }
      await _ready[asset];
      await p.stop();
      await p.setVolume(vol);
      await p.resume();
    } catch (e) {
      debugPrint('[sound] $e');
      // مشغّل معطوب ⇐ نحذفه ليُنشأ من جديد في المرة القادمة
      try { await _players.remove(asset)?.dispose(); } catch (_) {}
      _ready.remove(asset);
    }
  }
  /// ★ v3.6.1: التنقل بلا صوت (كان مزعجاً) — اهتزاز خفيف فقط
  static void nav() {
    hapticL();
  }
  static void check() { _play('check.wav', vol: 0.8); }
  /// ★ الصوت المميّز لـ TOTV+ — يُشغَّل عند اختيار الملف الشخصي بعد الدخول
  static void signature() { _play('signature.wav', vol: 1.0, lowLatency: false); }
  static void cash()  { _play('cash.wav', vol: 0.9); }
  static void sent()  { _play('order_sent.wav', vol: 0.8); }
  static void intro() { _play('intro.wav', vol: 0.85, lowLatency: false); }
  /// ★ v3.5: صوت تفعيل الاشتراك (احتفالي) وصوت رفض الطلب (هادئ)
  static int _lastStatus = 0;
  static bool _dup() {   // الإشعار ومراقب الحساب قد يصلان معاً ⇐ صوت واحد
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastStatus < 8000) return true;
    _lastStatus = now;
    return false;
  }
  static void activated() { if (!_dup()) _play('activated.wav', vol: 1.0, lowLatency: false); }
  static void rejected()  { if (!_dup()) _play('rejected.wav', vol: 0.85, lowLatency: false); }
}

// ════════════════════════════════════════════════════════════════
//  SmartPoster — صورة المحتوى مع fallback لـ TMDB
// ════════════════════════════════════════════════════════════════
class SmartPoster extends StatefulWidget {
  final dynamic item;
  final bool isTv;
  final BoxFit fit;
  final double? memH, memW;
  final BorderRadius? radius;
  final bool showShimmer;
  const SmartPoster({
    required this.item,
    this.isTv       = false,
    this.fit        = BoxFit.cover,
    this.memH, this.memW,
    this.radius,
    this.showShimmer = true,
  });
  @override State<SmartPoster> createState() => _SmartPosterState();
}

class _SmartPosterState extends State<SmartPoster> {
  String _url = '';
  bool _triedTmdb = false;

  /// ★ v4.5: مفتاح يميّز النوع والاسم (أرقام الأفلام والمسلسلات والقنوات تتكرر بينها)
  String _key(dynamic it) => SmartPosterCache.keyOf(it);

  /// ★ v4.5: العنصر تغيّر (القوائم تعيد استخدام نفس المكان لعنوان آخر) ⇐ صورة العنوان الجديد
  @override
  void didUpdateWidget(SmartPoster old) {
    super.didUpdateWidget(old);
    if (_key(old.item) != _key(widget.item) || '${old.item['stream_icon'] ?? old.item['cover']}' != '${widget.item['stream_icon'] ?? widget.item['cover']}') {
      _url = ''; _triedTmdb = false; _init();
    }
  }

  @override
  void initState() { super.initState(); _init(); }

  void _init() {
    // ── أولاً: تحقق من SmartPosterCache (أسرع) ──
    final id = _key(widget.item);
    if (id.isNotEmpty) {
      final cached = SmartPosterCache.get(id);
      if (cached != null && cached.isNotEmpty) {
        _url = cached;
        return;
      }
    }
    _url = _getPrimaryUrl();
    // احفظ في الكاش إذا وجد
    if (_url.isNotEmpty && id.isNotEmpty) {
      SmartPosterCache.put(id, _url);
    }
    if (_url.isEmpty) _fetchTmdb();
  }

  String _getPrimaryUrl() {
    final icon  = widget.item['stream_icon']?.toString() ?? '';
    final cover = widget.item['cover']?.toString()       ?? '';
    return icon.isNotEmpty ? icon : cover;
  }

  Future<void> _fetchTmdb() async {
    if (_triedTmdb) return;
    _triedTmdb = true;
    final name = widget.item['name']?.toString() ?? '';
    if (name.isEmpty) return;
    try {
      final forItem = _key(widget.item);
      final info = await TMDB.search(name, isTv: widget.isTv || widget.item['series_id'] != null)
          .timeout(const Duration(seconds: 5));
      final u = info['poster'] ?? info['poster_sm'] ?? '';
      if (u.isNotEmpty && mounted && forItem == _key(widget.item)) {   // لم يتغير العنصر أثناء الانتظار
        final id = forItem;
        if (id.isNotEmpty) SmartPosterCache.put(id, u);
        if (mounted) setState(() => _url = u);
      }
    } catch (e) { debugPrint('[constants] $e'); }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.item['name']?.toString() ?? '';
    if (_url.isEmpty) return _placeholder(name);
    // ★ v4.7: بلا مقاس محدد ⇐ نفك الصورة بعرض مكانها على الشاشة (كانت تُفك بحجمها الأصلي
    //   1000–3000 بكسل لكل بوستر ⇐ ثقل وتقطيع في التصفح وذاكرة تمتلئ فتُعاد الصور)
    if (widget.memW == null && widget.memH == null) {
      return LayoutBuilder(builder: (c, box) {
        final dpr = MediaQuery.devicePixelRatioOf(c);
        final w = box.maxWidth.isFinite ? box.maxWidth : 180.0;
        return _img(name, (w * dpr).clamp(96.0, 720.0).round(), null, w < 260);
      });
    }
    return _img(name, widget.memW?.toInt(), widget.memH?.toInt(), (widget.memW ?? 999) < 520);
  }

  Widget _img(String name, int? mw, int? mh, bool small) {
    Widget img = CachedNetworkImage(
      imageUrl: _imgUrl(_url, thumb: small),
      fit: widget.fit,
      memCacheHeight: mh,
      memCacheWidth:  mw,
      fadeInDuration: const Duration(milliseconds: 150),
      placeholder: (_, __) => widget.showShimmer
          ? _Shimmer(radius: widget.radius)
          : Container(color: C.surface),
      errorWidget: (_, __, ___) {
        if (!_triedTmdb) { _fetchTmdb(); return _Shimmer(radius: widget.radius); }
        return _placeholder(name);
      },
    );
    if (widget.radius != null) img = ClipRRect(borderRadius: widget.radius!, child: img);
    return img;
  }

  Widget _placeholder(String name) => Container(
    decoration: BoxDecoration(
      color: C.surface,
      borderRadius: widget.radius,
    ),
    child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(widget.isTv ? Icons.tv_rounded : Icons.movie_rounded,
          color: C.dim, size: 24),
      const SizedBox(height: 6),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text(name, style: T.caption(c: C.dim),
            maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center)),
    ])),
  );
}

class _Shimmer extends StatefulWidget {
  final BorderRadius? radius;
  const _Shimmer({this.radius});
  @override State<_Shimmer> createState() => _ShimmerState();
}
class _ShimmerState extends State<_Shimmer> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double>   _anim;
  @override void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
    _anim = Tween(begin: -1.5, end: 2.5)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }
  @override void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: widget.radius ?? BorderRadius.zero,
    child: AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => Container(
        decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.centerLeft, end: Alignment.centerRight,
          stops: [
            (_anim.value - 0.5).clamp(0.0, 1.0),
            _anim.value.clamp(0.0, 1.0),
            (_anim.value + 0.5).clamp(0.0, 1.0),
          ],
          colors: const [C.card, C.border, C.card],
        )),
      ),
    ),
  );
}

// ════════════════════════════════════════════════════════════════

// ════════════════════════════════════════════════════════════════
//  COMPAT + STUBS — طبقة التوافق الكاملة والنهائية
//  هذا هو المصدر الوحيد لجميع الرموز — لا تكرار
// ════════════════════════════════════════════════════════════════

// ─────────────────────────────────────────────────────────────
//  C EXTENSIONS
// ─────────────────────────────────────────────────────────────

// All C color stubs in one place — no extensions-on-extensions
class CC {
  // ★ CC → design token aliases (Color literals to avoid circularity)
  static const success  = Color(0xFF4DAF7C);
  static const goldBg   = Color(0xFF1C1508);
  static const goldBg2  = Color(0xFF1C1508);
  static const goldGrad = LinearGradient(
    colors: [Color(0xFFF5A623), Color(0xFFC8860A)],
    begin: Alignment.centerLeft, end: Alignment.centerRight,
  );
  static const goldLight= Color(0xFFFFCC66);
  static const goldDark = Color(0xFFB07A18);
  static const textPri  = Color(0xFFF5F5F7);
  static const textSec  = Color(0xFF9E9893);
  static const info     = Color(0xFF4A9EDA);
  static const glass    = Color(0x12FFFFFF);
  static const glassBdr = Color(0x1EFFFFFF);
  static const live     = Color(0xFFE05252);
  static const border   = Color(0xFF232326);
  static const white    = Color(0xFFF5F5F7);
}

// ════════════════════════════════════════════════════════════════
//  CExtra — extended color tokens (series_sports + player)
// ════════════════════════════════════════════════════════════════
class CExtra {
  static const live     = Color(0xFFE05252); // Live indicator (same as C.live)
  static const border   = Color(0xFF232326); // border (same as C.border)
  static const heroGrad = LinearGradient(
    begin: Alignment.topCenter, end: Alignment.bottomCenter,
    stops: [0.0, 0.4, 1.0],
    colors: [Color(0x00000000), Color(0x88000000), Color(0xFF000000)],
  );
}


// ─────────────────────────────────────────────────────────────
//  T EXTENSIONS
// ─────────────────────────────────────────────────────────────
extension TExtra on T {
  static final _cairo = GoogleFonts.cairo().fontFamily;

  // h1 — large page headings
  static TextStyle h1({Color c = const Color(0xFFF5F5F7), double s = FS.x2l}) =>
      TextStyle(fontFamily: _cairo, fontSize: s, fontWeight: FontWeight.w800, color: c, letterSpacing: -0.5);

  // h2 — section headings
  static TextStyle h2({Color c = const Color(0xFFF5F5F7), double s = FS.lg}) =>
      TextStyle(fontFamily: _cairo, fontSize: s, fontWeight: FontWeight.w700, color: c);

  // display — hero/cinematic large title
  static TextStyle display({Color c = const Color(0xFFF5F5F7), double s = FS.x3l}) =>
      TextStyle(fontFamily: _cairo, fontSize: s, fontWeight: FontWeight.w900, color: c,
          letterSpacing: -0.5, shadows: [const Shadow(blurRadius: 20, color: Colors.black)]);

  // label — small pill/badge text
  static TextStyle label({Color c = const Color(0xFFF5F5F7), double s = FS.xs,
      FontWeight w = FontWeight.w700}) =>
      TextStyle(fontFamily: _cairo, fontSize: s, fontWeight: w, color: c, letterSpacing: 0.4);

  // mont — monospaced-feel labels (ratings, timestamps)
  static TextStyle mont({double s = FS.md, FontWeight w = FontWeight.w400,
      Color c = const Color(0xFF9E9893), double ls = 0}) =>
      TextStyle(fontFamily: _cairo, fontSize: s, fontWeight: w, color: c, letterSpacing: ls);

  // cinzel — decorative brand/title text
  static TextStyle cinzel({double s = FS.lg, Color c = const Color(0xFFF5F5F7),
      FontWeight w = FontWeight.w700}) =>
      GoogleFonts.cinzelDecorative(fontSize: s, fontWeight: w, color: c);

  // num — numbers & stats
  static TextStyle num({double s = FS.lg, Color c = const Color(0xFFF5F5F7),
      FontWeight w = FontWeight.w700}) =>
      TextStyle(fontFamily: _cairo, fontSize: s, fontWeight: w, color: c, letterSpacing: 0.3);

  // tag — small uppercase labels
  static TextStyle tag({double s = FS.xs, Color c = const Color(0xFF9E9893),
      FontWeight w = FontWeight.w700}) =>
      TextStyle(fontFamily: _cairo, fontSize: s, fontWeight: w, color: c, letterSpacing: 0.5);
}


// ─────────────────────────────────────────────────────────────
//  SOUND
// ─────────────────────────────────────────────────────────────
extension SoundSuccess on Sound {
  static Future<void> success() async {
    try {
      HapticFeedback.heavyImpact();
      await Future.delayed(const Duration(milliseconds: 80));
      HapticFeedback.heavyImpact();
      await Future.delayed(const Duration(milliseconds: 80));
      HapticFeedback.mediumImpact();
    } catch (e) { debugPrint('[constants] $e'); }
  }
}

// ─────────────────────────────────────────────────────────────
//  RC COMPAT
// ─────────────────────────────────────────────────────────────
extension RCCompat on RC {
  static String get settingsBuyUrl =>
      RC.whatsapp.isNotEmpty ? 'https://wa.me/${RC.whatsapp}' : '';
  static String get proxyUrl  => '';
  static String get serverUrl => RC.serverHost;
  static String get username  => Sub.username;
  static String get password  => Sub.password;
  static String getStr(String key, [String fallback = '']) => fallback;
}

// ─────────────────────────────────────────────────────────────
//  SUB COMPAT
// ─────────────────────────────────────────────────────────────
extension SubCompat on Sub {
  static bool   get isPremium    => Sub.isActive;
  static bool   get isFree       => !Sub.isActive;
  static bool   get isTOTV       => false;
  static bool   get isPremiumSub => Sub.isActive;
  static bool   get isNormal     => Sub.isActive;

  /// رابط الشراء — يأتي من RC.buyUrl (Firestore) أولاً
  static String get buyUrl    => RC.buyUrl;
  static String get vipBuyUrl => RC.buyUrl;
  static String get whatsapp  => RC.whatsapp;
  static String get telegram  => RC.telegram;
  static String get email     => '';

  static String get xtreamUser => Sub.username;
  static String get xtreamPass => Sub.password;
  static String get xtreamBase => RC.serverHost;
  static String get xtreamHost => RC.serverHost;

  static Future<SubResult> validateCode(String code) async {
    final parts = code.split(':');
    if (parts.length == 2) {
      return Sub.activate(username: parts[0].trim(), password: parts[1].trim());
    }
    return const SubResult(false, 'أدخل اسم المستخدم وكلمة المرور');
  }

  static Future<void> saveTOTVDirect({
    required String host, required String username, required String password,
  }) async {
    await Sub.activate(username: username, password: password);
  }

  static Future<void> restoreFromFirestore(String uid) async => Sub.load();
}

// ─────────────────────────────────────────────────────────────
//  kAppVersion — global getter
// ─────────────────────────────────────────────────────────────
String get kAppVersion => AppVersion.version;

// ListCache — defined in core section above

// ─────────────────────────────────────────────────────────────
//  WatchHistory
// ─────────────────────────────────────────────────────────────
class WatchHistory {
  static const _kHistory  = 'wh_history_v1';
  static const _kProgress = 'wh_progress_v1';
  static const int _maxItems = 200;

  static List<Map<String, dynamic>> _history  = [];
  static Map<String, int>           _progress = {};
  /// ★ v4.7: يتغيّر حين يتغيّر السجل ⇐ الرئيسية تُحدّث «متابعة المشاهدة» فور الرجوع من المشغّل
  static final ValueNotifier<int> rev = ValueNotifier(0);
  static List<Map<String, dynamic>>? _cw;
  static void touch() { _cw = null; rev.value++; }
  /// قراءة وقت التوقف (للعرض في الواجهة فقط)
  static int getPositionSecs(String id) => _progress[id] ?? 0;
  static bool _loaded = false;

  static List<Map<String, dynamic>> get recentHistory => _history;
  static List<Map<String, dynamic>> get recent        => _history.take(20).toList();

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    try {
      final p    = await SPref.i;
      final hRaw = p.getString(_kHistory);
      final pRaw = p.getString(_kProgress);
      if (hRaw != null) _history  = (jsonDecode(hRaw) as List).cast<Map<String, dynamic>>();
      if (pRaw != null) {
        final raw = jsonDecode(pRaw) as Map<String, dynamic>;
        _progress = raw.map((k, v) => MapEntry(k, (v as num).toInt()));
      }
      final dRaw = p.getString('wh_dur_v1');
      if (dRaw != null) {
        (jsonDecode(dRaw) as Map<String, dynamic>).forEach((k, v) => _dur[k] = (v as num).toInt());
      }
    } catch (e) { debugPrint('[constants] $e'); }
    _loaded = true;
    touch();
  }

  /// ★ أول صورة غير فارغة — كان '' في stream_icon يمنع الرجوع إلى cover
  ///   فتظهر بطاقات «تابع ما بدأت» بلا صور.
  static String posterOf(dynamic item) {
    if (item == null) return '';
    String pick(Object? v) => (v?.toString() ?? '').trim();
    for (final k in ['stream_icon', 'cover', 'icon', 'cover_big', '_series_cover', 'backdrop']) {
      final v = pick(item[k]);
      if (v.isNotEmpty && v != 'null') return v;
    }
    final info = item['info'];
    if (info is Map) {
      for (final k in ['movie_image', 'cover_big', 'still_path']) {
        final v = pick(info[k]);
        if (v.isNotEmpty && v != 'null') return v;
      }
    }
    return '';
  }

  /// يبحث عن البوستر في قوائم السيرفر حين لا يحمل السجل صورة
  static String _lookupPoster(Map h) {
    final sid = h['_series_id']?.toString() ?? '';
    if (sid.isNotEmpty) {
      for (final e in AppState.allSeries) {
        if (e['series_id']?.toString() == sid) return posterOf(e);
      }
    }
    final id = h['id']?.toString() ?? '';
    final name = h['name']?.toString() ?? '';
    for (final e in AppState.allMovies) {
      if (e['stream_id']?.toString() == id || (name.isNotEmpty && e['name']?.toString() == name)) {
        return posterOf(e);
      }
    }
    return '';
  }

  static void addItem(dynamic item, String type) {
    if (item == null) return;
    final id   = item['stream_id']?.toString() ?? item['series_id']?.toString() ?? item['id']?.toString() ?? '';
    final name = item['name']?.toString() ?? item['title']?.toString() ?? '';
    if (id.isEmpty) return;
    final icon = posterOf(item);
    final sid  = item['_series_id']?.toString() ?? '';
    _history.removeWhere((h) => h['id'] == id);
    _history.insert(0, {
      'id': id, 'name': name, 'type': sid.isNotEmpty ? 'episode' : type,
      'icon':      icon,
      'stream_id': id,
      if ((item['container_extension'] ?? '').toString().isNotEmpty) 'container_extension': item['container_extension'].toString(),
      '_type':     sid.isNotEmpty ? 'series' : type,
      if (sid.isNotEmpty) '_series_id': sid,
      if (sid.isNotEmpty) '_series_name': item['_series_name']?.toString() ?? '',
      'ts':        DateTime.now().millisecondsSinceEpoch,
    });
    if (_history.length > _maxItems) _history = _history.take(_maxItems).toList();
    _cw = null;
    _saveToDisk();
  }

  static final Map<String, int> _dur = {};

  static void saveProgress(String id, int posSecs, int durSecs) {
    if (id.isEmpty) return;
    _progress[id] = posSecs;
    if (durSecs > 60) _dur[id] = durSecs;   // ★ المدة الحقيقية بدل 90 دقيقة ثابتة
    _cw = null;
    _saveToDisk();
  }

  static int durationOf(String id) => _dur[id] ?? 0;

  /// Returns progress in milliseconds as int
  static int getProgressMs(String id) => (_progress[id] ?? 0) * 1000;

  static double getPercent(String id, int fallbackDurSecs) {
    final posSecs = _progress[id] ?? 0;
    final known   = _dur[id] ?? 0;
    final durSecs = known > 0 ? known : (fallbackDurSecs > 0 ? fallbackDurSecs : 3600);
    return (posSecs / durSecs).clamp(0.0, 1.0);
  }

  static bool isCompleted(String id) => getPercent(id, 3600) >= 0.92;

  static List<Map<String, dynamic>> continueWatching() => _cw ??= _computeCw();
  static List<Map<String, dynamic>> _computeCw() =>
      _history.where((h) {
        if ((h['type'] ?? '') == 'live' || (h['_type'] ?? '') == 'live') return false;
        final id  = h['id']?.toString() ?? '';
        final pct = getPercent(id, 3600);
        // ★ v4.7: دقيقة واحدة تكفي (كان 2% من ساعة افتراضية ⇐ لا يظهر قبل 72 ثانية بلا مدة معروفة)
        return (_progress[id] ?? 0) >= 60 && !isCompleted(id);
      }).take(10).map((h) {
        // ★ تأكد أن جميع حقول البوستر والنوع موجودة للعرض
        var icon = h['icon']?.toString() ?? '';
        if (icon.isEmpty) icon = _lookupPoster(h);
        return {
          ...h,
          '_type':       h['type']?.toString() ?? 'movie',
          'stream_icon': icon,
          'cover':       icon,
          'stream_id':   h['id']?.toString() ?? '',
        };
      }).toList();

  static List<Map<String, dynamic>> recommend(List<dynamic> pool) {
    final seen = _history.take(5).map((h) => h['name']?.toString() ?? '').toSet();
    return pool
        .where((item) => !seen.contains(item['name']?.toString() ?? ''))
        .take(20)
        .cast<Map<String, dynamic>>()
        .toList();
  }

  static void _saveToDisk() {
    SPref.i.then((p) {
      p.setString(_kHistory,  jsonEncode(_history));
      p.setString(_kProgress, jsonEncode(_progress));
      p.setString('wh_dur_v1', jsonEncode(_dur));
    }).catchError((_) {});
    _syncToFirestore();
  }

  static DateTime _lastSync = DateTime.fromMillisecondsSinceEpoch(0);

  static void _syncToFirestore() {
    if (!FsLite.writes) return;   // ★ v3.8: كان يكتب كل دقيقتين أثناء المشاهدة
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    // ★ كان يكتب في Firestore مع كل حفظ للتقدّم أثناء المشاهدة — الآن مرة كل دقيقتين
    final now = DateTime.now();
    if (now.difference(_lastSync).inSeconds < 120) return;
    _lastSync = now;
    // Save last 20 items + progress to Firestore
    final recent = _history.take(20).toList();
    FirebaseFirestore.instance.collection('users').doc(uid).set({
      'watch_history': recent,
      'watch_history_updated': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true)).catchError((_) {});
  }

  static Future<void> syncProgressToFirestore(String uid, String id, int secs) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'watch_progress': {id: secs},
      }, SetOptions(merge: true));
    } catch (e) { debugPrint('[constants] $e'); }
  }
}

// ─────────────────────────────────────────────────────────────
//  Recommendations
// ─────────────────────────────────────────────────────────────
class Recommendations {
  static List<dynamic> continueWatching() => WatchHistory.continueWatching();

  static List<dynamic> forYou({int limit = 15}) {
    final pool = [...AppState.allMovies, ...AppState.allSeries];
    pool.shuffle();
    return WatchHistory.recommend(pool).take(limit).toList();
  }
}

// ─────────────────────────────────────────────────────────────
//  WL — Watchlist / Favorites
// ─────────────────────────────────────────────────────────────
class WL {
  static const _k = 'wl_items_v1';
  static List<Map<String, dynamic>> _items = [];
  static bool _loaded = false;

  static List<Map<String, dynamic>> get all => List.from(_items);

  static Future<void> _ensureLoaded() async {
    if (_loaded) return;
    try {
      final raw = (await SPref.i).getString(_k);
      if (raw != null) _items = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    } catch (e) { debugPrint('[constants] $e'); }
    // Sync from Firestore if logged in
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users').doc(uid).get()
            .timeout(const Duration(seconds: 4));
        final remote = (doc.data()?['watchlist'] as List?)?.cast<Map<String, dynamic>>();
        if (remote != null && remote.isNotEmpty) {
          // Merge local + remote
          final merged = <String, Map<String, dynamic>>{};
          for (final item in [...remote, ..._items]) {
            final id = item['id']?.toString() ?? '';
            if (id.isNotEmpty) merged[id] = item;
          }
          _items = merged.values.toList();
          _saveLocal();
        }
      } catch (e) { debugPrint('[constants] $e'); }
    }
    _loaded = true;
  }

  static bool has(dynamic item) {
    final id = item['stream_id']?.toString() ?? item['series_id']?.toString() ?? item['id']?.toString() ?? '';
    return _items.any((i) => i['id']?.toString() == id);
  }

  static Future<bool> toggle(dynamic item, String type) async {
    await _ensureLoaded();
    final id   = item['stream_id']?.toString() ?? item['series_id']?.toString() ?? item['id']?.toString() ?? '';
    final name = item['name']?.toString() ?? '';
    if (id.isEmpty) return false;
    final icon = WatchHistory.posterOf(item);
    if (has(item)) {
      _items.removeWhere((i) => i['id']?.toString() == id);
    } else {
      _items.insert(0, {
        'id': id, 'name': name, 'type': type, 'icon': icon,
        'added_at': DateTime.now().toIso8601String(),
      });
    }
    _saveLocal();
    _syncToFirestore();
    return has(item);
  }

  static void _saveLocal() {
    SPref.i.then((p) => p.setString(_k, jsonEncode(_items)))
        .catchError((_) {});
  }

  static void _syncToFirestore() {
    if (!FsLite.writes) return;   // ★ v3.8: كان يكتب كل دقيقتين أثناء المشاهدة
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    FirebaseFirestore.instance.collection('users').doc(uid).set({
      'watchlist': _items,
      'watchlist_count': _items.length,
      'watchlist_updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true)).catchError((_) {});
  }

  /// Force reload from Firestore
  static Future<void> reload() async {
    _loaded = false;
    _items = [];
    await _ensureLoaded();
  }
}

// ─────────────────────────────────────────────────────────────
//  Ads stub
// ─────────────────────────────────────────────────────────────
class Ads {
  static void show() {}
  static void init() {}
}

// ─────────────────────────────────────────────────────────────
//  EpgService stub
// ─────────────────────────────────────────────────────────────
class EpgService {
  static String? currentProgram(String channelId) => null;
}

// ─────────────────────────────────────────────────────────────
//  SecurityLayer stub
// ─────────────────────────────────────────────────────────────
class SecurityLayer {
  // ★ v4.6: منع تصوير/تسجيل الشاشة داخل المشغّل (أندرويد: الصورة تظهر سوداء في اللقطة والتسجيل)
  //   يُفعَّل عند فتح المشغّل ويُلغى عند الخروج ⇐ باقي التطبيق يُصوَّر عادي
  static const _ch = MethodChannel('totv_secure');
  static int _n = 0;
  static void _set(bool on) {
    if (kIsWeb || !Plat.isAndroid) return;
    _ch.invokeMethod('setSecureFlag', {'enable': on}).catchError((_) => null);
  }
  static void enableScreenRecord()  { if (++_n == 1) _set(true); }
  static void disableScreenRecord() { _n = math.max(0, _n - 1); if (_n == 0) _set(false); }
  static Map<String, String> streamHeaders({bool isLive = false}) =>
      {'User-Agent': RC.streamUa.isNotEmpty ? RC.streamUa : 'VLC/3.0.20 LibVLC/3.0.20'};
}

// ─────────────────────────────────────────────────────────────
//  VpnGuard stub
// ─────────────────────────────────────────────────────────────
class VpnGuard {
  static Future<bool> isVpnActive() async => false;
}

// ─────────────────────────────────────────────────────────────
//  DeviceId.isBanned extension
// ─────────────────────────────────────────────────────────────
extension DeviceIdBanned on DeviceId {
  static Future<bool> isBanned() async {
    try {
      final id  = await DeviceId.get();
      final doc = await FirebaseFirestore.instance
          .collection('banned_devices').doc(id)
          .get().timeout(const Duration(seconds: 4));
      return doc.exists && doc.data()?['banned'] == true;
    } catch (_) { return false; }
  }
}

// ─────────────────────────────────────────────────────────────
//  LiveLoadBalancer
// ─────────────────────────────────────────────────────────────
class LiveLoadBalancer {
  static final Map<String, int>      _fails    = {};
  static final Map<String, DateTime> _lastFail = {};
  static int _rr = 0;

  static void markSuccess(String host) { _fails.remove(host); }
  static void markFail(String host)    {
    _fails[host]    = (_fails[host] ?? 0) + 1;
    _lastFail[host] = DateTime.now();
  }
  static bool isHealthy(String host) {
    final f = _fails[host] ?? 0;
    if (f < 3) return true;
    final t = _lastFail[host];
    if (t == null) return true;
    return DateTime.now().difference(t).inSeconds >= 60;
  }
  static String pickBest(List<String> urls) {
    if (urls.isEmpty) return '';
    if (urls.length == 1) return urls.first;
    final healthy = urls.where((u) {
      try { return isHealthy(Uri.parse(u).host); } catch (_) { return true; }
    }).toList();
    if (healthy.isEmpty) return urls.first;
    _rr = (_rr + 1) % healthy.length;
    return healthy[_rr];
  }
}

// ─────────────────────────────────────────────────────────────
//  VoduSearchService + VoduResult
// ─────────────────────────────────────────────────────────────
class VoduResult {
  final bool   found;
  final String url;
  const VoduResult({this.found = false, this.url = ''});
}

class VoduSearchService {
  static Future<VoduResult> search({
    required String title,
    String? type,
    String? season,
    String? episode,
  }) async {
    // Stub — returns not found in new system
    return const VoduResult(found: false, url: '');
  }
}

// ─────────────────────────────────────────────────────────────
//  CmsService stub
// ─────────────────────────────────────────────────────────────
class CmsService {
  static bool get hasServerData => Server.hasHost;

  static String buildStreamUrl(String type, String id, String ext) =>
      Server.streamUrl(type, id, ext,
          username: Sub.username, password: Sub.password);

  static String buildApiUrl(String action, [Map<String, dynamic>? extra]) =>
      Server.apiUrl(action,
          username: Sub.username, password: Sub.password,
          extra: extra?.map((k, v) => MapEntry(k, v.toString())));

  static void startHeartbeat() {}
  static void stopHeartbeat()  {}
}

// ─────────────────────────────────────────────────────────────
//  TVFocusHelper
// ─────────────────────────────────────────────────────────────
class TVFocusHelper {
  static Widget withDpad({
    required Widget child,
    VoidCallback? onUp, VoidCallback? onDown,
    VoidCallback? onLeft, VoidCallback? onRight,
    VoidCallback? onOk, VoidCallback? onBack,
  }) {
    if (!TVLayout.isTV) return child;
    return Focus(
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.arrowUp)    { onUp?.call();    return KeyEventResult.handled; }
        if (event.logicalKey == LogicalKeyboardKey.arrowDown)  { onDown?.call();  return KeyEventResult.handled; }
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft)  { onLeft?.call();  return KeyEventResult.handled; }
        if (event.logicalKey == LogicalKeyboardKey.arrowRight) { onRight?.call(); return KeyEventResult.handled; }
        if (event.logicalKey == LogicalKeyboardKey.select ||
            event.logicalKey == LogicalKeyboardKey.enter)      { onOk?.call();    return KeyEventResult.handled; }
        if (event.logicalKey == LogicalKeyboardKey.goBack)     { onBack?.call();  return KeyEventResult.handled; }
        return KeyEventResult.ignored;
      },
      child: child,
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  TMDB.fromWorker extension
// ─────────────────────────────────────────────────────────────
extension TMDBFromWorker on TMDB {
  static Future<Map<String, String>> fromWorker(
      String id, String name, {bool isTv = false}) =>
      TMDB.search(name, isTv: isTv);
}

// ─────────────────────────────────────────────────────────────
//  WatchTimer
// ─────────────────────────────────────────────────────────────
class WatchTimer {
  static const int _maxMs = 60 * 60 * 1000;
  static const _kUsed = 'wt_used_v1';
  static const _kDate = 'wt_date_v1';

  static int  _savedMs = 0;
  static int? _startMs;
  static bool _loaded  = false;

  static int get totalLiveMs => _startMs == null
      ? _savedMs
      : _savedMs + (DateTime.now().millisecondsSinceEpoch - _startMs!);

  static int    get remainingSecs  => ((_maxMs - totalLiveMs) / 1000).ceil().clamp(0, 86400);
  static bool   get isExpired      => !Sub.isActive && totalLiveMs >= _maxMs;
  static double get usedFraction   => (totalLiveMs / _maxMs).clamp(0.0, 1.0);

  static String get remainingStr {
    if (Sub.isActive) return '∞';
    final s = remainingSecs;
    if (s <= 0) return 'انتهى الوقت';
    final m   = (s % 3600) ~/ 60;
    final sec = s % 60;
    return '${m.toString().padLeft(2, "0")}:${sec.toString().padLeft(2, "0")}';
  }

  static Future<void> load() async {
    if (_loaded) return;
    if (Sub.isActive) { _loaded = true; return; }
    final today = DateTime.now().toIso8601String().substring(0, 10);
    try {
      final p = await SPref.i;
      if (p.getString(_kDate) == today) {
        _savedMs = p.getInt(_kUsed) ?? 0;
      } else {
        await p.setString(_kDate, today);
        await p.setInt(_kUsed, 0);
        _savedMs = 0;
      }
    } catch (e) { debugPrint('[constants] $e'); }
    _loaded = true;
  }

  static void startPlayback() {
    if (Sub.isActive || _startMs != null) return;
    _startMs = DateTime.now().millisecondsSinceEpoch;
  }

  static void stopPlayback() {
    if (_startMs == null) return;
    _savedMs = totalLiveMs;
    _startMs = null;
    SPref.i.then((p) {
      final today = DateTime.now().toIso8601String().substring(0, 10);
      p.setString(_kDate, today);
      p.setInt(_kUsed, _savedMs);
    }).catchError((_) {});
  }
}

// ─────────────────────────────────────────────────────────────
//  AuthResult & UserStatus
// ─────────────────────────────────────────────────────────────
// NOTE: AuthResult is defined in profile_player.dart
// UserStatus and UserStatusService defined here:
enum UserStatus { active, banned, unknown }

class UserStatusService {
  static Future<UserStatus> checkStatus(String uid) async {
    try {
      final data = await UserDoc.get(uid);   // ★ كاش مشترك
      if (data == null) return UserStatus.active;
      if (data['status']?.toString() == 'banned') return UserStatus.banned;
    } catch (e) { debugPrint('[constants] $e'); }
    return UserStatus.active;
  }
}

// ─────────────────────────────────────────────────────────────
//  PlayUrlCache
// PlayUrlCache and _CachedUrl — defined in core section above

// ─────────────────────────────────────────────────────────────
//  PricingPage → SubscriptionPage
// ─────────────────────────────────────────────────────────────
class PricingPage extends StatelessWidget {
  const PricingPage({super.key});
  @override
  Widget build(BuildContext context) => const SubscriptionPage();
}

// ─────────────────────────────────────────────────────────────
//  OrderTrackingPage — تتبع الطلبات
// ─────────────────────────────────────────────────────────────
class OrderTrackingPage extends StatelessWidget {
  const OrderTrackingPage({super.key});

  static const _tgBotToken = '7929309914:AAGsv_xZFX1I-KvFQUd8_xtGAeubH2YiReE';
  static const _tgChatId   = '1418184484';

  Color _statusColor(String s) {
    switch (s) {
      case 'active':    return C.green;
      case 'rejected':  return Colors.red;
      case 'pending':   return Colors.orange;
      default:          return Colors.grey;
    }
  }

  String _statusLabel(String s) {
    switch (s) {
      case 'active':   return '✅ مفعّل';
      case 'rejected': return '❌ مرفوض';
      case 'pending':  return '⏳ قيد المراجعة';
      default:         return s;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return Scaffold(
        backgroundColor: C.bg,
        appBar: AppBar(backgroundColor: C.bg, elevation: 0,
          leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            onPressed: () => Navigator.pop(context))),
        body: Center(child: Text('سجّل الدخول لعرض طلباتك', style: T.body(c: CC.textSec))));
    }

    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg, elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: Colors.white),
          onPressed: () => Navigator.pop(context)),
        title: Text('تتبع الطلبات', style: T.cairo(s: FS.lg, w: FontWeight.w700)),
      ),
      body: Column(children: [
        const CardOrdersStrip(),   // ★ v3.5: طلبات بطاقات الشحن (Supabase)
        Expanded(child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('orders')
            .where('uid', isEqualTo: user.uid)
            .limit(20)
            .snapshots(),
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: C.gold, strokeWidth: 2));
          }
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) {
            return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.receipt_long_outlined, color: Colors.white24, size: 56),
              const SizedBox(height: 16),
              Text('لا توجد طلبات بعد', style: T.cairo(s: FS.lg, w: FontWeight.w600)),
              const SizedBox(height: 6),
              Text('طلبات الاشتراك ستظهر هنا', style: T.caption(c: CC.textSec)),
            ]));
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final d      = docs[i].data() as Map<String, dynamic>;
              final status = d['status']?.toString() ?? 'pending';
              final plan   = d['plan_title']?.toString() ?? d['plan']?.toString() ?? '';
              final price  = d['price']?.toString() ?? '';
              final method = d['method']?.toString() ?? '';
              final ordId  = d['order_id']?.toString() ?? docs[i].id;
              final ts     = (d['created'] as Timestamp?)?.toDate();
              final dateStr = ts != null
                ? '${ts.day.toString().padLeft(2,'0')}/${ts.month.toString().padLeft(2,'0')}/${ts.year} ${ts.hour.toString().padLeft(2,'0')}:${ts.minute.toString().padLeft(2,'0')}'
                : '—';

              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: C.surface, borderRadius: BorderRadius.circular(R.md),
                  border: Border.all(color: _statusColor(status).withOpacity(0.2))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('اشتراك $plan',
                        style: T.cairo(s: FS.md, w: FontWeight.w700))),
                    Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: _statusColor(status).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(R.md),
                        border: Border.all(color: _statusColor(status).withOpacity(0.35))),
                      child: Text(_statusLabel(status),
                          style: T.cairo(s: FS.sm, c: _statusColor(status), w: FontWeight.w700))),
                  ]),
                  const SizedBox(height: 10),
                  Wrap(spacing: 16, runSpacing: 6, children: [
                    _info('💰', '$price د.ع'),
                    _info('💳', method),
                    _info('📅', dateStr),
                  ]),
                  const SizedBox(height: 8),
                  Text('رقم الطلب: $ordId',
                      style: T.caption(c: Colors.white24)),
                  if (status == 'pending') ...[ const SizedBox(height: 10),
                    Container(padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(R.sm),
                        border: Border.all(color: Colors.orange.withOpacity(0.2))),
                      child: Row(children: [
                        const Icon(Icons.access_time_rounded, color: Colors.orange, size: 14),
                        const SizedBox(width: 8),
                        Expanded(child: Text(
                          'طلبك قيد المراجعة — سيتم التفعيل خلال دقائق بعد تأكيد التحويل',
                          style: T.cairo(s: FS.sm, c: Colors.orange.withOpacity(0.9)))),
                      ])),
                  ],
                  if (status == 'active') ...[ const SizedBox(height: 10),
                    Container(padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: C.green.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(R.sm),
                        border: Border.all(color: C.green.withOpacity(0.2))),
                      child: Row(children: [
                        const Icon(Icons.check_circle_outline_rounded,
                            color: C.green, size: 14),
                        const SizedBox(width: 8),
                        Text('تم تفعيل اشتراكك بنجاح 🎉',
                            style: T.cairo(s: FS.sm, c: C.green)),
                      ])),
                  ],
                ]));
            });
        })),
      ]),
    );
  }

  Widget _info(String emoji, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
    Text(emoji, style: const TextStyle(fontSize: FS.sm)),
    const SizedBox(width: 5),
    Text(text, style: T.caption(c: CC.textSec)),
  ]);
}

// ─────────────────────────────────────────────────────────────
//  SubscriptionPage — صفحة الاشتراك الموحّدة
// ─────────────────────────────────────────────────────────────
class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({super.key});
  @override State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  static const _kTgBot  = '7929309914:AAGsv_xZFX1I-KvFQUd8_xtGAeubH2YiReE';
  static const _kTgChat = '1418184484';
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool   _busy     = false;
  bool   _showPass = false;
  String _msg      = '';
  bool   _ok       = false;

  @override void dispose() { _userCtrl.dispose(); _passCtrl.dispose(); super.dispose(); }

  Future<void> _activate() async {
    final u = _userCtrl.text.trim();
    final p = _passCtrl.text.trim();
    if (u.isEmpty || p.isEmpty) {
      setState(() { _msg = 'أدخل اسم المستخدم وكلمة المرور'; _ok = false; });
      return;
    }
    setState(() { _busy = true; _msg = ''; });
    final result = await Sub.activate(username: u, password: p);
    if (!mounted) return;
    setState(() { _busy = false; _msg = result.msg; _ok = result.ok; });
    if (result.ok) {
      // ★ صوت واهتزاز مزدوج عند نجاح التفعيل
      await Sound.hapticOk();
      await Future.delayed(const Duration(milliseconds: 80));
      await Sound.hapticOk();

      // ★ إشعار Telegram عند التفعيل اليدوي
      final user = FirebaseAuth.instance.currentUser;
      try {
        final msg = '🔑 *تفعيل اشتراك يدوي*\n\n'
          '👤 المستخدم: ${user?.email ?? 'غير معروف'}\n'
          '🆔 UID: ${user?.uid ?? '—'}\n'
          '🔐 username: $u\n'
          '⏰ الوقت: ${DateTime.now().toLocal().toString().substring(0,16)}\n\n'
          '✅ تم تفعيل الاشتراك بنجاح';
        await DioClient.telegram.post(
          'https://api.telegram.org/bot${_SubscriptionPageState._kTgBot}/sendMessage',
          data: {'chat_id': _SubscriptionPageState._kTgChat, 'text': msg, 'parse_mode': 'Markdown'})
            .timeout(const Duration(seconds: 6));
      } catch (e) { debugPrint('[constants] $e'); }

      AppState.loadAll(force: true);
      await Future.delayed(const Duration(milliseconds: 1200));
      if (mounted) Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    // ★ توحيد التصميم: افتح بطاقات الاشتراك الجديدة بدل الصفحة القديمة
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pop();
      PayPlansSheet.show(context);
    });
    return const Scaffold(backgroundColor: C.bg,
      body: Center(child: CircularProgressIndicator(color: C.gold)));
  }

  Widget _legacyBuild(BuildContext context) {
    final wa = RC.whatsapp;
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('تفعيل الاشتراك', style: T.cairo(s: FS.lg, w: FontWeight.w700)),
        elevation: 0,
      ),
      // ★ v2: علامة TOTV+ المائية خلف المحتوى
      body: Watermark(
        opacity: 0.045,
        align: Alignment.bottomCenter,
        child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: C.surface,
              borderRadius: BorderRadius.circular(T.rLg),
              border: Border.all(color: Colors.white.withOpacity(0.07)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.info_outline_rounded, color: C.gold, size: 18),
                const SizedBox(width: 8),
                Text('كيف يعمل الاشتراك؟', style: T.cairo(s: FS.md, w: FontWeight.w700, c: C.gold)),
              ]),
              const SizedBox(height: 10),
              Text(
                'أدخل اسم المستخدم وكلمة المرور للاتصال بالسيرفر وتفعيل اشتراكك.',
                style: T.body(c: CC.textSec), textDirection: TextDirection.rtl,
              ),
            ]),
          ),
          const SizedBox(height: 24),
          Text('اسم المستخدم', style: T.cairo(s: FS.md, c: CC.textSec)),
          const SizedBox(height: 8),
          _buildField(_userCtrl, 'username'),
          const SizedBox(height: 16),
          Text('كلمة المرور', style: T.cairo(s: FS.md, c: CC.textSec)),
          const SizedBox(height: 8),
          _buildField(_passCtrl, 'password', obscure: !_showPass,
            suffix: IconButton(
              icon: Icon(_showPass ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: Colors.white38, size: 18),
              onPressed: () => setState(() => _showPass = !_showPass),
            ),
          ),
          const SizedBox(height: 28),
          // ── زر تفعيل الاشتراك (إدخال username/password) ──
          GestureDetector(
            onTap: _busy ? null : _activate,
            child: Container(
              height: 54,
              decoration: BoxDecoration(
                gradient: _busy ? null : C.playGrad,
                color: _busy ? C.surface : null,
                borderRadius: BorderRadius.circular(T.rMd),
              ),
              child: Center(child: _busy
                  ? const SizedBox(width: 22, height: 22,
                      child: CircularProgressIndicator(color: C.gold, strokeWidth: 2))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.verified_user_rounded, color: Colors.black, size: 20),
                      const SizedBox(width: 8),
                      Text('تفعيل اشتراكي',
                          style: T.cairo(s: FS.lg, c: Colors.black, w: FontWeight.w800)),
                    ])),
            ),
          ),
          const SizedBox(height: 10),
          // ── زر شراء اشتراك جديد ──
          GestureDetector(
            onTap: () {
              final url = RC.buyUrl;
              launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
            },
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                color: C.gold.withOpacity(0.1),
                borderRadius: BorderRadius.circular(T.rMd),
                border: Border.all(color: C.gold.withOpacity(0.5), width: 1.2),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                ShaderMask(
                  shaderCallback: (r) => C.playGrad.createShader(r),
                  child: const Icon(Icons.shopping_cart_rounded,
                      color: Colors.white, size: 20),
                ),
                const SizedBox(width: 8),
                Text('شراء اشتراك جديد',
                    style: T.cairo(s: FS.lg, c: C.gold, w: FontWeight.w800)),
              ]),
            ),
          ),
          if (_msg.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: _ok ? CC.success.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(T.rSm),
                border: Border.all(
                  color: _ok ? CC.success.withOpacity(0.3) : Colors.red.withOpacity(0.3)),
              ),
              child: Row(children: [
                Icon(_ok ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
                    color: _ok ? CC.success : Colors.redAccent, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(_msg, style: T.body(c: _ok ? CC.success : Colors.redAccent))),
              ]),
            ),
          ],
          const SizedBox(height: 32),
          const Divider(color: C.border),
          const SizedBox(height: 20),
          if (wa.isNotEmpty) ...[
            GestureDetector(
              onTap: () => launchUrl(
                Uri.parse('https://wa.me/$wa?text=${Uri.encodeComponent("مرحباً، أريد الاشتراك في TOTV+")}'),
                mode: LaunchMode.externalApplication),
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  color: C.whatsapp.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(T.rMd),
                  border: Border.all(color: C.whatsapp.withOpacity(0.3)),
                ),
                child: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.support_agent_rounded, color: C.whatsapp, size: 20),
                  const SizedBox(width: 8),
                  Text('اشترك عبر المحادثة',
                      style: T.cairo(s: FS.md, c: C.whatsapp, w: FontWeight.w700)),
                ])),
              ),
            ),
            const SizedBox(height: 12),
          ],
          GestureDetector(
            onTap: () => launchUrl(Uri.parse(RC.telegram), mode: LaunchMode.externalApplication),
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                color: C.telegram.withOpacity(0.1),
                borderRadius: BorderRadius.circular(T.rMd),
                border: Border.all(color: C.telegram.withOpacity(0.3)),
              ),
              child: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.telegram, color: C.telegram, size: 20),
                const SizedBox(width: 8),
                Text('القناة الرسمية',
                    style: T.cairo(s: FS.md, c: C.telegram, w: FontWeight.w700)),
              ])),
            ),
          ),
          const SizedBox(height: 40),
        ]),
      ),
      ),
    );
  }

  Widget _buildField(TextEditingController c, String hint,
      {bool obscure = false, Widget? suffix}) =>
      TextField(
        controller: c, obscureText: obscure, textAlign: TextAlign.left,
        style: T.cairo(s: FS.md, c: Colors.white),
        decoration: InputDecoration(
          hintText: hint, hintStyle: T.cairo(s: FS.md, c: Colors.white38),
          filled: true, fillColor: C.surface,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(T.rSm),
              borderSide: const BorderSide(color: C.border, width: 0.5)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(T.rSm),
              borderSide: const BorderSide(color: C.border, width: 0.5)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(T.rSm),
              borderSide: const BorderSide(color: C.gold, width: 1)),
          suffixIcon: suffix,
        ),
      );
}

// ─────────────────────────────────────────────────────────────
//  _VpnBlockPage stub
// ─────────────────────────────────────────────────────────────
class _VpnBlockPage extends StatelessWidget {
  const _VpnBlockPage();
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.vpn_lock_rounded, color: C.gold, size: 72),
      const SizedBox(height: 24),
      Text('يُرجى إيقاف VPN للمتابعة', style: T.cairo(s: FS.lg, w: FontWeight.w700)),
    ])));
}

// ─────────────────────────────────────────────────────────────
//  _ShimmerBox
// ─────────────────────────────────────────────────────────────
class _ShimmerBox extends StatefulWidget {
  final BorderRadius? radius;
  const _ShimmerBox({this.radius});
  @override State<_ShimmerBox> createState() => _ShimmerBoxState();
}
class _ShimmerBoxState extends State<_ShimmerBox>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double>   _anim;
  @override void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
    _anim = Tween(begin: -1.5, end: 2.5)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }
  @override void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: widget.radius ?? BorderRadius.zero,
    child: AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => Container(
        decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.centerLeft, end: Alignment.centerRight,
          stops: [
            (_anim.value - 0.5).clamp(0.0, 1.0),
            _anim.value.clamp(0.0, 1.0),
            (_anim.value + 0.5).clamp(0.0, 1.0),
          ],
          colors: const [C.card, C.border, C.card],
        )),
      ),
    ),
  );
}

// ════════════════════════════════════════════════════════════════
//  GuestSession — إدارة جلسة المستخدم المجاني (ساعة مجانية)
//  القواعد:
//  - ضيف (بدون حساب): يرى المحتوى فقط، عند الضغط للتشغيل → تسجيل دخول
//  - مستخدم مسجّل مجاني: ساعة واحدة من التشغيل يومياً
//  - مشترك مدفوع: بلا حدود
// ════════════════════════════════════════════════════════════════
class GuestSession {
  static const int freeMinutes = 60; // ساعة واحدة
  static const int _maxMs = freeMinutes * 60 * 1000;
  static const _kUsed     = 'gs_used_ms_v1';
  static const _kDate     = 'gs_date_v1';
  static const _kUid      = 'gs_uid_v1';

  static int  _usedMs  = 0;
  static int? _startMs;
  static bool _loaded  = false;

  // ── وقت المشاهدة الكلي الحالي ─────────────────────────────
  static int get totalMs =>
      _usedMs + (_startMs != null
          ? DateTime.now().millisecondsSinceEpoch - _startMs!
          : 0);

  static int    get remainingMs   => (_maxMs - totalMs).clamp(0, _maxMs);
  static int    get remainingSecs => (remainingMs / 1000).ceil();
  static bool   get isExpired     => Sub.isActive ? false : totalMs >= _maxMs;
  static double get usedFraction  => (totalMs / _maxMs).clamp(0.0, 1.0);

  static String get remainingStr {
    if (Sub.isActive) return '∞';
    final s = remainingSecs;
    if (s <= 0) return 'انتهى الوقت المجاني';
    final m   = s ~/ 60;
    final sec = s % 60;
    return '${m.toString().padLeft(2,'0')}:${sec.toString().padLeft(2,'0')}';
  }

  // ── تحميل وقت المشاهدة من Firestore + Local ───────────────
  static Future<void> load(String uid) async {
    if (_loaded) return;
    if (Sub.isActive) { _loaded = true; return; }

    final today = _today();
    int localMs = 0;

    try {
      final p = await SPref.i;
      final savedUid  = p.getString(_kUid) ?? '';
      final savedDate = p.getString(_kDate) ?? '';
      // إعادة تعيين إذا تغيّر اليوم أو المستخدم
      if (savedDate == today && savedUid == uid) {
        localMs = p.getInt(_kUsed) ?? 0;
      } else {
        await p.setString(_kDate, today);
        await p.setString(_kUid, uid);
        await p.setInt(_kUsed, 0);
      }
    } catch (e) { debugPrint('[constants] $e'); }

    // جلب من Firestore (المصدر الرئيسي للحقيقة)
    try {
      final data = await UserDoc.get(uid);   // ★ كاش مشترك — بلا قراءة جديدة
      if (data != null) {
        final gw = data['free_watch'] as Map<String, dynamic>?;
        if (gw != null && gw['date'] == today) {
          final fbMs = (gw['used_ms'] as num?)?.toInt() ?? 0;
          localMs = localMs > fbMs ? localMs : fbMs;
        }
      }
    } catch (e) { debugPrint('[constants] $e'); }

    _usedMs = localMs;
    _loaded = true;
  }

  // ── بدء التشغيل ────────────────────────────────────────────
  static void startPlayback() {
    if (Sub.isActive || _startMs != null) return;
    _startMs = DateTime.now().millisecondsSinceEpoch;
  }

  // ── إيقاف التشغيل وحفظ الوقت ──────────────────────────────
  static Future<void> stopPlayback(String uid) async {
    if (_startMs == null) return;
    _usedMs = totalMs;
    _startMs = null;
    await _save(uid);
  }

  // ── حفظ في Local + Firestore ───────────────────────────────
  static Future<void> _save(String uid) async {
    final today = _today();
    try {
      final p = await SPref.i;
      await p.setString(_kDate, today);
      await p.setString(_kUid, uid);
      await p.setInt(_kUsed, _usedMs);
    } catch (e) { debugPrint('[constants] $e'); }
    // حفظ في Firestore
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'free_watch': {
          'used_ms':    _usedMs,
          'date':       today,
          'expires_ms': _maxMs,
          'updated_at': FieldValue.serverTimestamp(),
        },
      }, SetOptions(merge: true));
    } catch (e) { debugPrint('[constants] $e'); }
  }

  // ── مزامنة دورية مع Firestore ──────────────────────────────
  static Future<void> syncToFirestore(String uid) async {
    if (!_loaded || Sub.isActive) return;
    await _save(uid);
  }

  static void reset() {
    _usedMs = 0; _startMs = null; _loaded = false;
  }

  /// مزامنة من Firestore stream (استدعاء من UserDataWatcher)
  static void _syncFromRemote(int remoteMs) {
    if (Sub.isActive) return;
    // خذ القيمة الأكبر (الجهاز أو السيرفر)
    if (remoteMs > _usedMs) {
      _usedMs = remoteMs;
      debugPrint('GuestSession: synced from remote = $_usedMs ms');
    }
  }

  static String _today() => DateTime.now().toIso8601String().substring(0, 10);
}
