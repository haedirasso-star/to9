part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  التوقعات · الدعوات · المحادثة
//  كل الطلبات تمر عبر دالة push في Supabase، وهي تتحقق من حساب Firebase
//  ثم تكتب في القاعدة. لا مفاتيح سرية داخل التطبيق.
//  لا قراءة دورية: الرسائل الجديدة تصل كإشعار، والتوقعات تُحفظ على الجهاز.
// ════════════════════════════════════════════════════════════════════

class EngageErr implements Exception {
  final String msg;
  final int code;
  EngageErr(this.msg, [this.code = 0]);
  @override
  String toString() => msg;
}

class Engage {
  /// ★ v3.9: أوامر عامة بلا حساب (مثل القناة المجانية)
  static Future<Map<String, dynamic>> pub(String action, [Map<String, dynamic> body = const {}]) async {
    Response r;
    try {
      r = await _dio.post(_fn, data: {...body, 'action': action}, options: Options(headers: {'apikey': kSupaPublicKey}));
    } on DioException {
      throw EngageErr('تحقّق من اتصال الإنترنت وحاول مجدداً');
    }
    final raw = r.data;
    Map<String, dynamic> d = {};
    try {
      if (raw is Map) { d = Map<String, dynamic>.from(raw); }
      else if (raw is String && raw.isNotEmpty) { final j = jsonDecode(raw); if (j is Map) d = Map<String, dynamic>.from(j); }
    } catch (_) {}
    if ((r.statusCode ?? 0) >= 200 && (r.statusCode ?? 0) < 300 && d['error'] == null) return d;
    throw EngageErr('${d['error'] ?? 'الخدمة غير متاحة حالياً'}', r.statusCode ?? 0);
  }

  static final _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 25),
    contentType: 'application/json',
    validateStatus: (_) => true,
  ));
  static String get _fn => '$kSupaUrl/functions/v1/push';

  static Future<Map<String, dynamic>> call(String action, [Map<String, dynamic> body = const {}]) async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) throw EngageErr('سجّل الدخول أولاً', 401);
    String? t;
    try { t = await u.getIdToken(); } catch (_) {}
    if (t == null) throw EngageErr('تعذّر التحقق من حسابك — حاول مجدداً', 401);
    Response r;
    try {
      r = await _dio.post(_fn,
          data: {...body, 'action': action, 'idToken': t, 'my_name': (u.displayName ?? '').trim()},
          options: Options(headers: {'apikey': kSupaPublicKey}));
    } on DioException {
      throw EngageErr('تحقّق من اتصال الإنترنت وحاول مجدداً');
    }
    Map<String, dynamic> d = {};
    try {
      final raw = r.data;
      if (raw is Map) {
        d = Map<String, dynamic>.from(raw);
      } else if (raw is String && raw.isNotEmpty) {
        final j = jsonDecode(raw);
        if (j is Map) d = Map<String, dynamic>.from(j);
      }
    } catch (_) {}
    final code = r.statusCode ?? 0;
    if (code >= 200 && code < 300 && d['error'] == null) return d;
    final e = '${d['error'] ?? ''}';
    if (code == 401) throw EngageErr('انتهت الجلسة — أعد فتح التطبيق', 401);
    throw EngageErr(e.isNotEmpty ? e : 'الخدمة غير متاحة حالياً ($code)', code);
  }
}

// ── التوقعات ────────────────────────────────────────────────────────
class PredStats {
  final int total, home, draw, away;
  final List<(int, int, int)> top;   // (أهداف المستضيف، أهداف الضيف، العدد)
  const PredStats({this.total = 0, this.home = 0, this.draw = 0, this.away = 0, this.top = const []});
  factory PredStats.from(Object? j) {
    if (j is! Map) return const PredStats();
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    final top = <(int, int, int)>[];
    for (final t in (j['top'] as List?) ?? const []) {
      if (t is Map) top.add((n(t['h']), n(t['a']), n(t['n'])));
    }
    return PredStats(total: n(j['total']), home: n(j['home']), draw: n(j['draw']), away: n(j['away']), top: top);
  }
}

class Predictions {
  static const _k = 'pred_mine_v1';
  static Map<String, dynamic> _m = {};
  static bool _loaded = false;

  /// ★ v3.9.4: التوقع مفتوح دائماً ويُقفل قبل الانطلاق بـ 5 دقائق
  static const lockBefore = Duration(minutes: 5);
  static bool isOpen(FxMatch m) => !m.isOff && m.secsToKick > lockBefore.inSeconds;
  static bool notYet(FxMatch m) => false;

  static Future<void> _load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final s = (await SPref.i).getString(_k);
      if (s != null && s.isNotEmpty) _m = Map<String, dynamic>.from(jsonDecode(s) as Map);
    } catch (_) {}
  }

  static Future<(int, int)?> mine(int id) async {
    await _load();
    final v = _m['$id'];
    if (v is Map) return ((v['h'] as num).toInt(), (v['a'] as num).toInt());
    return null;
  }

  static Future<void> _save(int id, int h, int a) async {
    await _load();
    _m['$id'] = {'h': h, 'a': a, 't': DateTime.now().millisecondsSinceEpoch};
    if (_m.length > 80) {
      int t(String k) => ((_m[k] as Map?)?['t'] as num?)?.toInt() ?? 0;
      final ks = _m.keys.toList()..sort((x, y) => t(x).compareTo(t(y)));
      for (final k in ks.take(_m.length - 60)) { _m.remove(k); }
    }
    try { await (await SPref.i).setString(_k, jsonEncode(_m)); } catch (_) {}
  }

  static Future<PredStats> submit(FxMatch m, int h, int a) async {
    final r = await Engage.call('predict', {
      'match_id': m.id, 'h': h, 'a': a, 'ts': m.ts,
      'home_name': m.h.label, 'away_name': m.a.label,
      'league': SportsFeed.leagues[m.lg]?.ar ?? '',
    });
    await _save(m.id, h, a);
    return PredStats.from(r['stats']);
  }

  /// توقعي المحفوظ في القاعدة + إحصائيات المباراة (عند فتح صفحة المباراة فقط)
  static Future<({(int, int)? mine, PredStats stats})> fetch(FxMatch m) async {
    final r = await Engage.call('pred_get', {'match_id': m.id});
    (int, int)? mine;
    final x = r['mine'];
    if (x is Map) {
      mine = ((x['home_goals'] as num).toInt(), (x['away_goals'] as num).toInt());
      await _save(m.id, mine.$1, mine.$2);
    }
    return (mine: mine, stats: PredStats.from(r['stats']));
  }
}

// ── الدعوات ─────────────────────────────────────────────────────────
class Referral {
  static const _k = 'ref_code_v1';
  static const days = 16;

  static Future<String> cached() async {
    try { return (await SPref.i).getString('${_k}_${FirebaseAuth.instance.currentUser?.uid ?? ''}') ?? ''; } catch (_) { return ''; }
  }

  static Future<Map<String, dynamic>> me() async {
    final r = await Engage.call('ref_me');
    final c = '${r['code'] ?? ''}';
    if (c.isNotEmpty) {
      try { await (await SPref.i).setString('${_k}_${FirebaseAuth.instance.currentUser?.uid ?? ''}', c); } catch (_) {}
    }
    return r;
  }

  static Future<String> apply(String code) async {
    final r = await Engage.call('ref_apply', {'code': code.trim().toUpperCase()});
    return '${r['referrer'] ?? ''}';
  }

  static String shareText(String code) {
    final link = RC.updateUrl.isNotEmpty ? RC.updateUrl : RC.telegram;
    return '🎬 جرّب تطبيق TOTV+ — أفلام ومسلسلات ومباريات مباشرة.\n'
        'حمّل التطبيق، ثم افتح «المزيد ← ادعُ صديقك» واكتب كود الدعوة:\n\n'
        '$code\n'
        '${link.isNotEmpty ? '\nرابط التحميل: $link' : ''}';
  }
}

// ── المحادثة ────────────────────────────────────────────────────────
class ChatMsg {
  final int id;
  final String sender, body, kind;
  final DateTime at;
  // ★ v3.9.1: رد على رسالة · محذوفة · صورة · المساعد الذكي
  final bool deleted;
  final String media, replyBody, replySender;
  final int replyTo;
  const ChatMsg(this.id, this.sender, this.body, this.kind, this.at,
      {this.deleted = false, this.media = '', this.replyTo = 0, this.replyBody = '', this.replySender = ''});
  bool get mine => sender == 'user';
  bool get ai => kind == 'ai';
  factory ChatMsg.from(Map j) {
    final rp = j['reply'] is Map ? j['reply'] as Map : const {};
    return ChatMsg(
        (j['id'] as num?)?.toInt() ?? 0, '${j['sender'] ?? ''}', '${j['body'] ?? ''}', '${j['kind'] ?? 'text'}',
        DateTime.tryParse('${j['created_at'] ?? ''}')?.toLocal() ?? DateTime.now(),
        deleted: j['deleted'] == true, media: '${j['media_url'] ?? ''}', replyTo: (j['reply_to'] as num?)?.toInt() ?? 0,
        replyBody: '${rp['body'] ?? ''}', replySender: '${rp['sender'] ?? ''}');
  }
}

class ChatInbox {
  static const kUnread = 'chat_unread_v1';
  static final unread = ValueNotifier<int>(0);
  static final rev = ValueNotifier<int>(0);
  static bool pageOpen = false;

  static Future<void> load() async {
    try {
      final p = await SPref.i;
      await p.reload();
      unread.value = p.getInt(kUnread) ?? 0;
    } catch (_) {}
  }

  static Future<void> bump() async {
    if (!pageOpen) unread.value++;
    rev.value++;
    try { await (await SPref.i).setInt(kUnread, unread.value); } catch (_) {}
  }

  static Future<void> clear() async {
    unread.value = 0;
    try { await (await SPref.i).setInt(kUnread, 0); } catch (_) {}
  }

  static void open() {
    final nav = rootNavKey.currentState;
    if (nav == null) return;
    if (pageOpen) { rev.value++; return; }
    nav.push(_fade(const ChatPage()));
  }

  /// آخر وقت قرأت فيه الإدارة المحادثة (✓✓ زرقاء لما قبله) · هل المساعد الذكي يعمل
  static DateTime? adminReadAt;
  static bool aiOn = false;

  static Future<List<ChatMsg>> list({int before = 0}) async {
    final r = await Engage.call('chat_list', {if (before > 0) 'before': before});
    if (before == 0) {
      adminReadAt = DateTime.tryParse('${r['admin_read_at'] ?? ''}')?.toLocal();
      aiOn = r['ai'] == true;
    }
    return ((r['messages'] as List?) ?? const []).whereType<Map>().map(ChatMsg.from).toList();
  }

  /// يعيد رسالتي + رد المساعد الذكي (إن ردّ)
  static Future<(ChatMsg, ChatMsg?)> send(String text, {int replyTo = 0, String photoB64 = ''}) async {
    final r = await Engage.call('chat_send', {'text': text, if (replyTo > 0) 'reply_to': replyTo, if (photoB64.isNotEmpty) 'photo_b64': photoB64});
    final m = r['message'];
    final a = r['ai'];
    return (m is Map ? ChatMsg.from(m) : ChatMsg(0, 'user', text, 'text', DateTime.now()), a is Map ? ChatMsg.from(a) : null);
  }

  static Future<void> delete(int id) => Engage.call('chat_delete', {'id': id});

  /// ★ v3.9.1: كل أزرار واتساب ⇐ محادثة التطبيق (مع نص الرسالة إن وُجد)
  static String pendingText = '';
  static void openWith(String text) {
    pendingText = text;
    open();
  }
}


// ════════════════════════════════════════════════════════════════════
//  ★ v3.9.1 — كل روابط واتساب تفتح محادثة التطبيق بدل واتساب
//  (تصريح في نفس المكتبة يحجب launchUrl المستورد ⇐ يشمل كل الأزرار القديمة والجديدة تلقائياً)
//  مشاركة رابط الدعوة للأصدقاء (wa.me/?text= بلا رقم) تبقى عبر واتساب.
// ════════════════════════════════════════════════════════════════════
Future<bool> launchUrl(Uri url, {LaunchMode mode = LaunchMode.platformDefault, WebViewConfiguration webViewConfiguration = const WebViewConfiguration(),
    BrowserConfiguration browserConfiguration = const BrowserConfiguration(), String? webOnlyWindowName}) async {
  final h = url.host.toLowerCase();
  final isWa = (h == 'wa.me' || h.endsWith('whatsapp.com') || url.scheme == 'whatsapp') &&
      !(h == 'wa.me' && url.path.replaceAll('/', '').isEmpty);
  if (isWa) {
    ChatInbox.openWith(url.queryParameters['text'] ?? '');
    return true;
  }
  return ul.launchUrl(url, mode: mode, webViewConfiguration: webViewConfiguration,
      browserConfiguration: browserConfiguration, webOnlyWindowName: webOnlyWindowName);
}
