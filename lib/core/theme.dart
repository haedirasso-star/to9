part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  نظام التصميم — نفس هوية TOTV: أسود سينمائي + ذهب عنبري + خط Cairo
// ════════════════════════════════════════════════════════════════════
class C {
  static const bg = Color(0xFF000000);
  static const surface = Color(0xFF0A0A0B);
  static const card = Color(0xFF121213);
  static const raised = Color(0xFF1A1A1C);
  static const border = Color(0xFF232326);

  static const gold = Color(0xFFF5A623);
  static const goldDim = Color(0xFFB07A18);
  static const goldBg = Color(0xFF1C1508);
  static const goldText = Color(0xFFFFCC66);
  static const imdb = Color(0xFFF5C518);

  static const textPri = Color(0xFFF5F5F7);
  static const textSec = Color(0xFF9B9BA1);
  static const textDim = Color(0xFF5A5A61);

  static const red = Color(0xFFE05252);
  static const green = Color(0xFF4DAF7C);
  static const blue = Color(0xFF4A9EDA);
  static const live = Color(0xFFE05252);

  static const glass = Color(0x12FFFFFF);
  static const glassBdr = Color(0x1EFFFFFF);

  static const playGrad = LinearGradient(colors: [Color(0xFFF5A623), Color(0xFFC8860A)]);
  static const goldText3 = LinearGradient(colors: [gold, imdb, goldDim]);
}

class R {
  static const double tiny = 3, sm = 6, md = 12, xl = 20, pill = 100;
}

class FS {
  static const double xs = 9, sm = 11, md = 13, lg = 16, xl = 20, x2l = 26, x3l = 34;
}

class T {
  static final String? _cairo = GoogleFonts.cairo().fontFamily;

  static TextStyle cairo({double s = FS.md, FontWeight w = FontWeight.w600, Color c = C.textPri, double? h, double? ls}) =>
      TextStyle(fontFamily: _cairo, fontSize: s, fontWeight: w, color: c, height: h, letterSpacing: ls);

  static TextStyle body({Color c = C.textSec, double s = FS.md}) => cairo(s: s, w: FontWeight.w400, c: c);
  static TextStyle caption({Color c = C.textDim, double s = FS.sm}) => cairo(s: s, w: FontWeight.w400, c: c);
  static TextStyle heading({double s = FS.lg}) => cairo(s: s, w: FontWeight.w700);

  /// شعار TOTV بخط Cinzel (نفس التطبيق الأساسي)
  static TextStyle brand({double s = FS.xl, Color c = C.textPri, FontWeight w = FontWeight.w900}) =>
      GoogleFonts.cinzelDecorative(fontSize: s, fontWeight: w, color: c, letterSpacing: 4);
}

ThemeData appTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    colorScheme: base.colorScheme.copyWith(primary: C.gold, secondary: C.gold, surface: C.surface, onPrimary: Colors.black),
    textTheme: GoogleFonts.cairoTextTheme(base.textTheme).apply(bodyColor: C.textPri, displayColor: C.textPri),
    appBarTheme: AppBarTheme(
      backgroundColor: C.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: T.cairo(s: FS.xl, w: FontWeight.w900),
      iconTheme: const IconThemeData(color: C.textPri),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: C.raised,
      contentTextStyle: T.cairo(s: FS.md),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.md)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: C.surface, surfaceTintColor: Colors.transparent),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: C.gold),
    splashFactory: InkRipple.splashFactory,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.android: ZoomPageTransitionsBuilder(),
    }),
  );
}

/// انتقال ناعم بين الصفحات
Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: SlideTransition(
          position: Tween(begin: const Offset(0, .03), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
          child: child,
        ),
      ),
    );

void toast(String msg, {Color? color}) {
  final ctx = navKey.currentContext;
  if (ctx == null) return;
  ScaffoldMessenger.of(ctx)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      duration: const Duration(seconds: 2),
      backgroundColor: color ?? C.raised,
      content: Text(msg, style: T.cairo(s: FS.md, c: Colors.white)),
    ));
}
