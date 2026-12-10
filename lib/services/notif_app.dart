part of '../main.dart';

// ════════════════════════════════════════════════════════════════
//  NOTIFICATIONS SERVICE — v1 Clean
// ════════════════════════════════════════════════════════════════
class NotifService {
  /// ★ طلب إذن الإشعارات — مطلوب على Android 13+ (API 33)
  static Future<void> requestNotifPermission() async {
    if (!Plat.isAndroid) return;
    try {
      final info = await DeviceInfoPlugin().androidInfo;
      if (info.version.sdkInt >= 33) {
        final plugin = FlutterLocalNotificationsPlugin();
        await plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
      }
    } catch (e) { debugPrint('[notif] permission: $e'); }
  }

  static bool _inited = false;
  static final _ln = FlutterLocalNotificationsPlugin();
  static const _chId   = 'totv_main';
  static const _chName = 'TOTV+ Notifications';
  static const _chOrders = 'totv_orders';
  static const _chMatch  = 'totv_matches';   // ★ صافرة الحكم عند انطلاق المباريات
  static const _chScore  = 'totv_scores';    // ★ v3.9.9: الأهداف/التشكيلة/البداية — صوت ورق الصحيفة
  static const _chOn     = 'totv_activated'; // ★ v3.5: تفعيل الاشتراك — صوت احتفالي
  static const _chRej    = 'totv_rejected';  // ★ v3.5: رفض الطلب — صوت هادئ
  static const _chStatus = 'totv_status';    // نفس الإشعارين والتطبيق مفتوح (الصوت من داخل التطبيق)

  static Future<void> init() async {
    if (_inited) return;
    try {
      if (!kIsWeb) {
        // ★ طلب إذن الإشعارات على Android 13+
        await requestNotifPermission();
        // ★ إصلاح: '@mipmap/launcher_icon' غير موجود في المشروع ⇐ كانت التهيئة تفشل
        //   فيتوقف كل ما بعدها (ومنه الاشتراك في إشعارات المباريات)
        const android = AndroidInitializationSettings('@drawable/ic_notification');
        const ios     = DarwinInitializationSettings();
        await _ln.initialize(const InitializationSettings(android: android, iOS: ios),
            onDidReceiveNotificationResponse: (r) { if (r.payload == 'chat') ChatInbox.open(); });
        await _ln
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(const AndroidNotificationChannel(
              _chId, _chName,
              importance: Importance.high,
              playSound: true,
            ));
        // ★ قناة الطلبات — بصوت مخصّص (كاش/طلب) للإشعار مثل واتساب
        await _ln
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(const AndroidNotificationChannel(
              _chOrders, 'طلبات الاشتراك',
              importance: Importance.max,
              playSound: true,
              sound: RawResourceAndroidNotificationSound('cash'),
            ));
        // ★ قناة المباريات — صوت صافرة الحكم (res/raw/whistle.wav)
        await _ln
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(const AndroidNotificationChannel(
              _chMatch, 'انطلاق المباريات',
              description: 'إشعار بصافرة البداية عند انطلاق المباريات',
              importance: Importance.max,
              playSound: true,
              sound: RawResourceAndroidNotificationSound('whistle'),
            ));
        final and = _ln.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        await and?.createNotificationChannel(const AndroidNotificationChannel(
              _chScore, 'أهداف وتشكيلات أنديتك',
              description: 'الأهداف والتشكيلة الرسمية وصافرة البداية — بصوت ورق الصحيفة',
              importance: Importance.max, playSound: true,
              sound: RawResourceAndroidNotificationSound('paper'),
            ));
        await and?.createNotificationChannel(const AndroidNotificationChannel(
              _chOn, 'تفعيل الاشتراك',
              description: 'إشعار بصوت مميّز عند تفعيل اشتراكك',
              importance: Importance.max, playSound: true,
              sound: RawResourceAndroidNotificationSound('activated'),
            ));
        await and?.createNotificationChannel(const AndroidNotificationChannel(
              _chStatus, 'حالة الاشتراك (التطبيق مفتوح)',
              importance: Importance.high, playSound: false,
            ));
        await and?.createNotificationChannel(const AndroidNotificationChannel(
              _chRej, 'حالة الطلبات',
              description: 'إشعار عند رفض طلب الاشتراك أو الكارت',
              importance: Importance.high, playSound: true,
              sound: RawResourceAndroidNotificationSound('rejected'),
            ));
      }
    } catch (e) { debugPrint('[notif_app] local: $e'); }
    // ★ FCM في كتلة مستقلة: فشل الإشعارات المحلية لا يمنع الاشتراك في المواضيع
    try {
      final m = FirebaseMessaging.instance;
      // الويب (آيفون): الإذن لا يُطلب إلا بضغطة من المستخدم ⇐ نافذة «فعّل الإشعارات» (WebPush.maybePrompt)
      if (!kIsWeb) await m.requestPermission(alert: true, badge: true, sound: true);
      FirebaseMessaging.onMessage.listen((msg) {
        // ★ رسالة صامتة من الإدارة: حالة قناة TOTV Live تغيّرت ⇐ حدّث البطاقة فوراً
        if (msg.data['type'] == 'live_sync' || msg.data['type'] == 'live') TotvLive.refresh(force: true);
        final n = msg.notification;
        if (n == null) return;
        if (msg.data['type'] == 'match') { showMatch(n.title ?? 'TOTV+', n.body ?? ''); return; }
        if (msg.data['type'] == 'score') {
          LiveScores.load(force: true);
          showScore(n.title ?? 'TOTV+', n.body ?? '', n.android?.imageUrl ?? n.apple?.imageUrl ?? msg.data['img']);
          return;
        }
        if (msg.data['type'] == 'chat') {
          ChatInbox.bump();
          if (!ChatInbox.pageOpen) show(n.title ?? 'رسالة من TOTV+', n.body ?? '', payload: 'chat');
          return;
        }
        // ★ v3.5: تفعيل/رفض الاشتراك — صوت مميّز + الرسالة في المحادثة
        if (msg.data['type'] == 'sub_on' || msg.data['type'] == 'sub_rejected') {
          final on = msg.data['type'] == 'sub_on';
          ChatInbox.bump();
          showStatus(n.title ?? (on ? '✅ تم تفعيل اشتراكك' : '❌ تم رفض الطلب'), n.body ?? '', activated: on);
          if (!on) {
            final ctx = rootNavKey.currentContext;
            if (ctx != null) showAdminMessageDialog(ctx, n.title ?? '❌ تم رفض الطلب', n.body ?? '');
          }
          return;
        }
        show(n.title ?? 'TOTV+', n.body ?? '');
      });
      // الضغط على إشعار مباراة يفتح قسم «رياضة»
      FirebaseMessaging.onMessageOpenedApp.listen((msg) {
        if (msg.data['type'] == 'match') ShellNav.go(3);
        if (msg.data['type'] == 'score') LiveMatchPage.openFromPush('${msg.data['id'] ?? ''}');
        if (msg.data['type'] == 'chat' || msg.data['type'] == 'sub_on' || msg.data['type'] == 'sub_rejected') ChatInbox.open();
        if (msg.data['type'] == 'live') { TotvLive.ensure(); Future.delayed(const Duration(milliseconds: 1200), TotvLive.open); }
      });
      try {
        final first = await m.getInitialMessage();
        if (first?.data['type'] == 'match') ShellNav.go(3);
        if (first?.data['type'] == 'score') {
          final id = '${first?.data['id'] ?? ''}';
          Future.delayed(const Duration(milliseconds: 2500), () => LiveMatchPage.openFromPush(id));
        }
        if (first?.data['type'] == 'live') { TotvLive.ensure(); Future.delayed(const Duration(milliseconds: 3500), TotvLive.open); }
        if (first?.data['type'] == 'chat' || first?.data['type'] == 'sub_on' || first?.data['type'] == 'sub_rejected') {
          Future.delayed(const Duration(milliseconds: 2500), ChatInbox.open);
        }
      } catch (_) {}
      // ★ iOS: الاشتراك في المواضيع وجلب الرمز يفشلان قبل وصول رمز APNs من Apple
      //   (يتأخر ثوانٍ بعد الإقلاع). كان الفشل يُسقط بقية الكتلة كلها.
      _inited = true;   // المستمعات سُجّلت — لا نكررها إن استُدعيت التهيئة مرة أخرى
      if (kIsWeb) { unawaited(WebPush.refresh()); WebPush.maybePrompt(); return; }
      if (!await _apnsReady()) {
        debugPrint('[notif_app] APNs غير جاهز — سنعيد الاشتراك في الإقلاع القادم');
        return;
      }
      try { await Push.sub('all_users'); } catch (e) { debugPrint('[notif_app] all_users: $e'); }
      // ★ إشعارات انطلاق المباريات (قابلة للإيقاف من «المزيد»)
      try { if (await MatchNotifPref.get()) await Push.sub('matches'); } catch (_) {}
      // ★ v3.9.3: مواضيع الأندية المفضلة (إعادة الاشتراك بعد إعادة التثبيت/تغيّر الرمز)
      unawaited(LiveScores.init().then((_) => LiveScores.resubscribe()));
      await bindUser();
      // المشرفون يشتركون في topic admins لتلقّي إشعار كل طلب جديد
      try {
        final email = (FirebaseAuth.instance.currentUser?.email ?? '').trim().toLowerCase();
        if (email == 'haedirasso@gmail.com' || email == 'admin@totv.com' || email.endsWith('@totv.com')) {
          await Push.sub('admins');
        }
      } catch (_) {}
      final token = await m.getToken();
      final user  = FirebaseAuth.instance.currentUser;
      if (token != null && user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set({
          'fcm_token':         token,
          'last_token_update': FieldValue.serverTimestamp(),
          'platform':          Plat.name,
        }, SetOptions(merge: true));
      }
      _inited = true;
    } catch (e) { debugPrint('[notif_app] $e'); }
  }

  /// iOS: ينتظر رمز APNs (حتى 15 ثانية). أندرويد: جاهز دائماً.
  static Future<bool> _apnsReady() async {
    if (!Plat.isIOS) return true;
    for (int i = 0; i < 15; i++) {
      try {
        if (await FirebaseMessaging.instance.getAPNSToken() != null) return true;
      } catch (_) {}
      await Future.delayed(const Duration(seconds: 1));
    }
    return false;
  }

  /// قناة خاصة بكل مستخدم (u_<uid>) — لرسائل الإدارة والتذكيرات والجوائز
  static Future<void> bindUser() async {
    if (kIsWeb) { unawaited(WebPush.refresh()); return; }   // الويب: موضوع المستخدم ضمن WebPush
    if (!await _apnsReady()) return;   // يُعاد لاحقاً (لا يُحفظ الموضوع إلا بعد نجاح الاشتراك)
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
      final p = await SPref.i;
      final old = p.getString('fcm_user_topic') ?? '';
      final topic = uid.isEmpty ? '' : 'u_${uid.replaceAll(RegExp(r'[^A-Za-z0-9_.~%-]'), '')}';
      if (old == topic) return;
      if (old.isNotEmpty) { try { await FirebaseMessaging.instance.unsubscribeFromTopic(old); } catch (_) {} }
      if (topic.isNotEmpty) await FirebaseMessaging.instance.subscribeToTopic(topic);
      await p.setString('fcm_user_topic', topic);
    } catch (e) { debugPrint('[notif] user topic: $e'); }
  }

  static Future<String?> getToken() async {
    try {
      if (!await _apnsReady()) return null;
      return await FirebaseMessaging.instance.getToken();
    } catch (_) {
      return null;
    }
  }

  static void show(String title, String body, {String? payload}) {
    if (kIsWeb) { debugPrint('📲 $title — $body'); return; }
    Sound.hapticNotif();
    try {
      _ln.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title, body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _chId, _chName,
            importance: Importance.high,
            priority:   Priority.high,
            icon: '@drawable/ic_notification',
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: payload,
      );
    } catch (e) { debugPrint('[notif_app] $e'); }
  }

  // ★ إشعار انطلاق مباراة والتطبيق مفتوح — بصوت الصافرة
  static void showMatch(String title, String body) {
    if (kIsWeb) return;
    Sound.hapticNotif();
    try {
      _ln.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title, body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _chMatch, 'انطلاق المباريات',
            importance: Importance.max,
            priority:   Priority.max,
            icon: '@drawable/ic_notification',
            sound: RawResourceAndroidNotificationSound('whistle'),
            playSound: true,
          ),
          iOS: DarwinNotificationDetails(sound: 'whistle.wav'),
        ),
      );
    } catch (e) { debugPrint('[notif_app] match: $e'); }
  }

  // ★ v3.9.9: إشعار هدف/تشكيلة/بداية والتطبيق مفتوح — صوت الورق + صورة بطاقة المباراة إن وُجدت
  static Future<void> showScore(String title, String body, String? img) async {
    if (kIsWeb) return;
    Sound.hapticNotif();
    Uint8List? pic;
    String? file;
    if (img != null && img.startsWith('https://')) {
      try {
        final r = await Dio().get<List<int>>(img, options: Options(responseType: ResponseType.bytes,
            receiveTimeout: const Duration(seconds: 6), sendTimeout: const Duration(seconds: 6)));
        final b = r.data;
        if (b != null && b.length > 800 && b.length < 4000000) {
          pic = Uint8List.fromList(b);
          if (Plat.isIOS) {
            final f = io.File('${io.Directory.systemTemp.path}/sc_${DateTime.now().millisecondsSinceEpoch}.jpg');
            await f.writeAsBytes(pic);
            file = f.path;
          }
        }
      } catch (_) {}
    }
    try {
      await _ln.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title, body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _chScore, 'أهداف وتشكيلات أنديتك',
            importance: Importance.max,
            priority: Priority.max,
            icon: '@drawable/ic_notification',
            sound: const RawResourceAndroidNotificationSound('paper'),
            playSound: true,
            styleInformation: pic == null ? BigTextStyleInformation(body) : BigPictureStyleInformation(
              ByteArrayAndroidBitmap(pic), largeIcon: ByteArrayAndroidBitmap(pic),
              contentTitle: title, summaryText: body, hideExpandedLargeIcon: true),
          ),
          iOS: DarwinNotificationDetails(sound: 'paper.wav',
              attachments: file == null ? null : [DarwinNotificationAttachment(file)]),
        ),
      );
    } catch (e) { debugPrint('[notif_app] score: $e'); }
  }

  // ★ v3.5: إشعار تفعيل الاشتراك / رفض الطلب — بصوتهما المميّز (والتطبيق مفتوح يُسمع داخله أيضاً)
  static void showStatus(String title, String body, {required bool activated}) {
    if (kIsWeb) {
      // الويب (آيفون): لا إشعار محلي ⇐ نعرض الرسالة داخل التطبيق مباشرة
      try {
        if (activated) { Sound.activated(); } else { Sound.rejected(); }
        final ctx = rootNavKey.currentContext;
        if (ctx != null && ctx.mounted) showAdminMessageDialog(ctx, title, body);
      } catch (_) {}
      ChatInbox.bump();
      return;
    }
    if (activated) { Sound.activated(); } else { Sound.rejected(); }
    Sound.hapticNotif();
    try {
      _ln.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title, body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _chStatus, 'حالة الاشتراك (التطبيق مفتوح)',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@drawable/ic_notification',
            // الصوت يُسمع من داخل التطبيق ⇐ الإشعار نفسه صامت (لا يتكرر الصوت)
            playSound: false,
          ),
          iOS: const DarwinNotificationDetails(presentSound: false),
        ),
        payload: 'chat',
      );
    } catch (e) { debugPrint('[notif_app] status: $e'); }
  }

  // ★ إشعار طلب اشتراك جديد (للأدمن) — بصوت الكاش
  static void showOrder(String title, String body) {
    if (kIsWeb) { debugPrint('📲 $title — $body'); return; }
    Sound.hapticNotif();
    try {
      _ln.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title, body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _chOrders, 'طلبات الاشتراك',
            importance: Importance.max,
            priority:   Priority.max,
            icon: '@drawable/ic_notification',
            sound: RawResourceAndroidNotificationSound('cash'),
            playSound: true,
          ),
          iOS: DarwinNotificationDetails(sound: 'cash.wav'),
        ),
      );
    } catch (e) { debugPrint('[notif_app] order: $e'); }
  }

  static Future<void> subscribeToTopic(String t) async {
    try { await Push.sub(t); } catch (e) { debugPrint('[notif_app] $e'); }
  }
}

// ════════════════════════════════════════════════════════════════
//  مراقب طلبات الأدمن — إشعار فوري بصوت عند وصول طلب جديد
//  (يعمل ما دام تطبيق الأدمن مفتوحاً/بالخلفية — بلا حاجة لدوال سحابية)
// ════════════════════════════════════════════════════════════════
class AdminOrderWatcher {
  static StreamSubscription? _sub;
  static bool _first = true;

  static void start() {
    final email = (FirebaseAuth.instance.currentUser?.email ?? '').trim().toLowerCase();
    final isAdmin = email == 'haedirasso@gmail.com' || email == 'admin@totv.com' || email.endsWith('@totv.com');
    if (!isAdmin) return;
    _sub?.cancel();
    _first = true;
    _sub = FirebaseFirestore.instance.collection('orders')
        .orderBy('created', descending: true)
        .limit(8)
        .snapshots()
        .listen((snap) {
      if (_first) { _first = false; return; }
      for (final ch in snap.docChanges) {
        if (ch.type == DocumentChangeType.added) {
          final m = ch.doc.data() ?? {};
          if ((m['status'] ?? 'pending').toString() != 'pending') continue;
          final name = (m['name'] ?? 'مستخدم').toString();
          final plan = (m['plan_title'] ?? m['plan'] ?? '').toString();
          final price = (m['price'] ?? '').toString();
          NotifService.showOrder('🔔 طلب اشتراك جديد',
              '$name — باقة $plan${price.isNotEmpty ? ' ($price)' : ''}');
        }
      }
    }, onError: (e) => debugPrint('[AdminOrderWatcher] $e'));
  }

  static void stop() { _sub?.cancel(); _sub = null; }
}

// ════════════════════════════════════════════════════════════════
//  GATE PAGES — Maintenance / Lock
// ════════════════════════════════════════════════════════════════
class _LockPage extends StatelessWidget {
  final String msg;
  const _LockPage(this.msg);
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Center(child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.lock_clock_rounded, color: C.gold, size: 80),
        const SizedBox(height: 20),
        Text('التطبيق مغلق مؤقتاً',
            style: T.cairo(s: FS.lg, w: FontWeight.w800),
            textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(msg.isNotEmpty ? msg : 'يرجى المحاولة لاحقاً',
            style: T.body(c: C.grey), textAlign: TextAlign.center),
        const SizedBox(height: 24),
        GestureDetector(
          onTap: () => launchUrl(Uri.parse(RC.telegram),
              mode: LaunchMode.externalApplication),
          child: Text('تواصل معنا', style: T.caption(c: C.gold)),
        ),
      ]),
    )),
  );
}

class _MaintenancePage extends StatelessWidget {
  final String msg;
  const _MaintenancePage(this.msg);
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Center(child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const CircularProgressIndicator(color: C.gold, strokeWidth: 2),
        const SizedBox(height: 30),
        Text('خاضع للصيانة', style: T.cairo(s: FS.lg, w: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(
          msg.isNotEmpty ? msg : 'نعمل على تحسين التطبيق، سنعود قريباً',
          style: T.body(c: C.grey),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        GestureDetector(
          onTap: () => launchUrl(Uri.parse(RC.telegram),
              mode: LaunchMode.externalApplication),
          child: Text('تابعنا على تيليجرام', style: T.caption(c: C.gold)),
        ),
      ]),
    )),
  );
}


/// تفضيل إشعارات «صافرة البداية» (مفعّل افتراضياً)
class MatchNotifPref {
  static const _k = 'notif_matches_v1';
  static Future<bool> get() async {
    try { return (await SPref.i).getBool(_k) ?? true; } catch (_) { return true; }
  }
  static Future<void> set(bool on) async {
    try { await (await SPref.i).setBool(_k, on); } catch (_) {}
    try {
      if (on) { await Push.sub('matches'); }
      else    { await Push.unsub('matches'); }
    } catch (e) { debugPrint('[notif] matches topic: $e'); }
  }
}


/// ★ إشعار فوري لتطبيق الإدارة عند إرسال طلب اشتراك
///   عبر Supabase Edge Function «push» (تتحقق من توكن Firebase للمستخدم).
///   لا مفاتيح سرية هنا — مفتاح Firebase في Secrets الدالة فقط.
class AdminOrderPush {
  static Future<void> send({required String orderId, required String name,
      required String plan, required String price, required String method}) async {
    try {
      if (!kSupaReady) return;
      String token = '';
      try { token = await FirebaseAuth.instance.currentUser?.getIdToken() ?? ''; } catch (_) {}
      final dio = Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
        validateStatus: (_) => true,
      ));
      // ★ 3 محاولات: الدالة تقرأ الطلب من Firestore نفسه، فيكفي رقم الطلب
      for (var i = 0; i < 3; i++) {
        try {
          final r = await dio.post('$kSupaUrl/functions/v1/push',
            data: {
              'action': 'order', 'idToken': token, 'order_id': orderId,
              'name': name, 'plan': plan, 'price': price, 'method': method,
            },
            options: Options(headers: {'apikey': kSupaPublicKey}, contentType: 'application/json'),
          );
          final c = r.statusCode ?? 0;
          if (c >= 200 && c < 300) return;
          if (c == 400 || c == 401 || c == 403) { debugPrint('[admin push] HTTP $c ${r.data}'); return; }
        } catch (e) { debugPrint('[admin push] $e'); }
        await Future.delayed(Duration(seconds: 2 + i * 4));
      }
    } catch (e) { debugPrint('[admin push] $e'); }
  }
}


// ════════════════════════════════════════════════════════════════════
//  ★ مواضيع الإشعارات — التطبيق: FCM مباشرة · الويب (آيفون): عبر خادمنا (FCM لا يسمح بها من المتصفح)
// ════════════════════════════════════════════════════════════════════
class Push {
  Push._();
  static Future<void> sub(String t) async {
    if (kIsWeb) return WebPush.topic(t, true);
    await FirebaseMessaging.instance.subscribeToTopic(t);
  }
  static Future<void> unsub(String t) async {
    if (kIsWeb) return WebPush.topic(t, false);
    await FirebaseMessaging.instance.unsubscribeFromTopic(t);
  }
}

class WebPush {
  WebPush._();
  static const _kTopics = 'webpush_topics_v1';
  static const _kAsked = 'webpush_asked_v1';
  static String? _tok;

  static String get _userTopic {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    return uid.isEmpty ? '' : 'u_${uid.replaceAll(RegExp(r'[^A-Za-z0-9_.~%-]'), '')}';
  }

  static Future<bool> get granted async {
    try {
      final s = await FirebaseMessaging.instance.getNotificationSettings();
      return s.authorizationStatus == AuthorizationStatus.authorized;
    } catch (_) { return false; }
  }

  static Future<String?> _token({bool ask = false}) async {
    if (!kIsWeb) return null;
    final m = FirebaseMessaging.instance;
    try {
      if (ask) {
        final s = await m.requestPermission(alert: true, badge: true, sound: true);
        if (s.authorizationStatus != AuthorizationStatus.authorized) return null;
      } else if (!await granted) {
        return null;
      }
      return _tok = await m.getToken();
    } catch (e) { debugPrint('[webpush] token: $e'); return null; }
  }

  static Future<Set<String>> _saved() async {
    try { return ((await SPref.i).getStringList(_kTopics) ?? const <String>[]).toSet(); } catch (_) { return {}; }
  }
  static Future<void> _save(Set<String> t) async {
    try { await (await SPref.i).setStringList(_kTopics, t.toList()); } catch (_) {}
  }

  /// كل المواضيع التي يجب أن يكون عليها هذا المستخدم
  static Future<Set<String>> _wanted() async {
    final t = await _saved();
    t.add('all_users');
    if (await MatchNotifPref.get()) { t.add('matches'); } else { t.remove('matches'); }
    t.removeWhere((x) => x.startsWith('u_'));
    if (_userTopic.isNotEmpty) t.add(_userTopic);
    return t;
  }

  static Future<void> _send(String token, Set<String> add, Set<String> remove) async {
    if (FirebaseAuth.instance.currentUser == null) return;
    try {
      await Engage.call('web_push', {'token': token, 'topics': add.toList(), 'remove': remove.toList()});
    } catch (e) { debugPrint('[webpush] send: $e'); }
  }

  /// تفعيل/إلغاء موضوع (يُحفظ حتى لو لم يُمنح الإذن بعد ويُرسل عند التفعيل)
  static Future<void> topic(String t, bool on) async {
    final s = await _saved();
    on ? s.add(t) : s.remove(t);
    await _save(s);
    final k = _tok ?? await _token();
    if (k != null) await _send(k, on ? {t} : {}, on ? {} : {t});
  }

  /// عند كل فتح: إن كان الإذن ممنوحاً ⇐ نجدد الرمز والمواضيع (الرمز قد يتغير)
  static Future<void> refresh() async {
    final k = await _token();
    if (k == null) return;
    await _send(k, await _wanted(), {});
  }

  /// يطلب الإذن (يجب أن يُستدعى من ضغطة المستخدم)
  static Future<bool> enable() async {
    final k = await _token(ask: true);
    if (k == null) return false;
    await _send(k, await _wanted(), {});
    return true;
  }

  /// نافذة لطيفة مرة واحدة يومياً حتى يقرر المستخدم
  static void maybePrompt() {
    if (!kIsWeb) return;
    Future.delayed(const Duration(seconds: 7), () async {
      try {
        final st = (await FirebaseMessaging.instance.getNotificationSettings()).authorizationStatus;
        if (st != AuthorizationStatus.notDetermined) return;
        final p = await SPref.i;
        final today = DateTime.now().toIso8601String().substring(0, 10);
        if (p.getString(_kAsked) == today) return;
        final ctx = rootNavKey.currentContext;
        if (ctx == null || !ctx.mounted) return;
        await p.setString(_kAsked, today);
        await showModalBottomSheet<void>(
          context: ctx,
          backgroundColor: const Color(0xFF111114),
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
          builder: (c) => SafeArea(child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 64, height: 64, decoration: BoxDecoration(color: const Color(0x22F5C451), borderRadius: BorderRadius.circular(20)),
                  child: const Icon(Icons.notifications_active_rounded, color: Color(0xFFF5C451), size: 34)),
              const SizedBox(height: 14),
              const Text('فعّل الإشعارات', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              const Text('تنبيه قبل كل مباراة، الأهداف أول بأول، وتفعيل اشتراكك ورسائل الدعم.',
                  textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFBDB5A3), fontSize: 14, height: 1.6)),
              const SizedBox(height: 18),
              SizedBox(width: double.infinity, height: 52, child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF5C451), foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                onPressed: () async { Navigator.pop(c); await enable(); },
                child: const Text('تفعيل', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)))),
              TextButton(onPressed: () => Navigator.pop(c),
                  child: const Text('لاحقاً', style: TextStyle(color: Color(0xFF8D8676)))),
            ]))),
        );
      } catch (e) { debugPrint('[webpush] prompt: $e'); }
    });
  }
}
