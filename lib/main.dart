// ════════════════════════════════════════════════════════════════════
//  TOTV Player — مشغّل Xtream Codes عام بتصميم TOTV
//  ──────────────────────────────────────────────────────────────────
//  • يعمل مع أي سيرفر Xtream: المستخدم يُدخل الهوست واليوزر والباسوورد
//  • لا يحتوي التطبيق أي قنوات أو أفلام — كل المحتوى من سيرفر المستخدم
//  • الريلز: مقاطع قصيرة من صنّاع محتوى TOTV (ترفيه وأخبار) مع إبلاغ وإخفاء
//  • مشغّل بمحركين: مشغّل آبل الأصلي للبث + libmpv لكل الصيغ الأخرى
// ════════════════════════════════════════════════════════════════════
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:media_kit/media_kit.dart' as mk;
import 'package:media_kit_video/media_kit_video.dart' as mkv;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

part 'core/theme.dart';
part 'core/store.dart';
part 'core/xtream.dart';
part 'services/reels.dart';
part 'ui/widgets.dart';
part 'ui/login_page.dart';
part 'ui/shell.dart';
part 'ui/home_page.dart';
part 'ui/browse_page.dart';
part 'ui/live_page.dart';
part 'ui/detail_page.dart';
part 'ui/player_engine.dart';
part 'ui/player_page.dart';
part 'ui/reels_page.dart';
part 'ui/search_page.dart';
part 'ui/more_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  mk.MediaKit.ensureInitialized();
  await Store.init();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
  ));
  runApp(const TotvPlayerApp());
}

const kAppVersion = '1.0.0';

final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();

class TotvPlayerApp extends StatelessWidget {
  const TotvPlayerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'TOTV Player',
        navigatorKey: navKey,
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child ?? const SizedBox()),
        home: const Gate(),
      );
}

/// البوابة: حساب محفوظ ⇐ الواجهة مباشرة · لا حساب ⇐ شاشة إضافة السيرفر
class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  @override
  void initState() {
    super.initState();
    Accounts.current.addListener(_on);
  }

  @override
  void dispose() {
    Accounts.current.removeListener(_on);
    super.dispose();
  }

  void _on() { if (mounted) setState(() {}); }

  @override
  Widget build(BuildContext context) {
    final a = Accounts.current.value;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: a == null ? const LoginPage(key: ValueKey('login')) : Shell(key: ValueKey('shell_${a.id}')),
    );
  }
}
